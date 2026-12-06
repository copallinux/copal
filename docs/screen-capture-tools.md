# Screen Capture on a Server Console: the Tools, and a Recorder That Reads the Card

<!-- SPDX-License-Identifier: MIT -->
Copyright (c) 2026 Paul Richeson. MIT licensed — see `LICENSE`. Copal Linux is
an aggregation of Alpine Linux, not a derivative work of it; Alpine and its
packages remain under their own licences.

*bosporus is a Super Micro X8DT3 with 24 threads. Its only display is the
BMC's Matrox G200eW, which Copal drives with `mgag200`, with Hyprland 0.54.3
drawn by llvmpipe on the CPU. This page lists every command-line tool that can
record its screen. For each it says what the tool reads, whether it is on the
machine, and what it did when tried. It then describes the recorder built for
the ping-pong post-mortem (`tools/lab/bosporus/vramcap.c`) and its pipe to
ffmpeg, and how to turn a recording into a slideshow. Figures marked
**measured** were taken on bosporus on 5 December 2026. **Not tried** means
just that.*

---

## 1. Where the picture is

A frame on bosporus passes through three places before it reaches the glass,
and a fourth buffer sits beside them:

1. **Hyprland's buffer.** llvmpipe draws the frame into a buffer in system
   RAM. With `mgag200` that buffer is a GEM SHMEM dumb buffer.
2. **The copy to the card.** Hyprland commits that buffer to KMS. `mgag200`
   then copies the damaged rectangles into the card's video memory
   (`drm_fb_memcpy`). In stock Hyprland 0.54.3 the copy can start before
   llvmpipe has finished drawing: that is the ping-pong.
3. **VRAM.** The G200eW sends its VRAM to the monitor, and the BMC's remote
   console sees the same memory. To the CPU it is PCI BAR0, 16 MiB at
   `f8000000`.
4. **/dev/fb0, beside them.** This is the kernel's fbdev emulation, the text
   console's buffer. Hyprland does not draw into it.

| Where | Tools that read it | Can it show the ping-pong? |
|---|---|---|
| Hyprland's frame, through the wlr-screencopy protocol | grim, wf-recorder, wl-screenrec | No. It is Hyprland's own picture, not the card's. |
| The framebuffer committed to KMS | ffmpeg `kmsgrab` | Not what reached the card. Not tried; it needs CAP_SYS_ADMIN. |
| `/dev/fb0` | fbgrab, fbcat, ffmpeg `-f fbdev` | No. It holds the text console. **Measured:** 2 colours, mean level 9.8 out of 255. |
| VRAM, BAR0 | **vramcap**; devmem2 and pcimem one word at a time | Yes: this is what the monitor shows. **Measured:** 44 backward steps stock, 0 with the fix. |

## 2. The tools

| Tool | On bosporus | Reads | Measured here | Good for |
|---|---|---|---|---|
| **vramcap** (ours, C) | built in `~/copal-lab` | VRAM through BAR0 | **measured:** 9.5 MB/s at best, 3.0 full frames a second (§2.1). Python before it: 4.4 MB/s | recording the glass |
| **ffmpeg** 8.1.4 | installed | fbdev, kmsgrab, a raw pipe, image sequences | §2.2 | encoding, the live pipe, the slideshow |
| **cc** (GCC 15.2.0) | installed | — | builds vramcap with no warnings (`-Wall -Wextra`) | building vramcap |
| **bpftrace** 0.26.1 | `doas apk add bpftrace` | kernel events, not pixels | not tried | when and how much `mgag200` copies |
| **grim** 1.5.0, **slurp** 1.5.0 | installed | Hyprland screencopy | 5 full-screen shots in 491 ms, about 10 a second | screenshots of what Hyprland drew |
| **wf-recorder** 0.6.0 | `doas apk add wf-recorder` | screencopy, continuously | not tried | video of what Hyprland drew; llvmpipe does the copies |
| **wl-screenrec** 0.3.2 | `doas apk add wl-screenrec` | screencopy plus VA-API | — | nothing here: there is no VA-API device |
| **fbgrab** 1.5 | `doas apk add fbgrab` | `/dev/fb0` | ffmpeg on the same device: the console, 2 colours | the text console |
| **fbcat** | not packaged for Alpine | `/dev/fb0` | — | the same as fbgrab |
| **lspci**, **setpci** (pciutils 3.15.0) | installed | PCI configuration space | §2.7 | finding BAR0, its size and type |
| **devmem** | not in Alpine's busybox | `/dev/mem`, one word | — | — |
| **devmem2** 0.2 | `doas apk add devmem2` | `/dev/mem`, one word | not tried | reading one pixel or register |
| **pcimem** | not packaged (source on GitHub) | `resource0`, one word | — | the same; vramcap is this with a frame loop |
| **glass.py**, **figures.py**, **animate.py** (ours) | Python 3, NumPy 2.4.6, Pillow 12.2.0 | vramcap's and glass.py's files | — | the cursor score, the figures, the GIFs |

### 2.1 vramcap: VRAM, a frame at a time

`vramcap` maps BAR0 read-only, through `/sys/bus/pci/devices/0000:01:03.0/`,
and copies the visible plane out row by row. The plane is XRGB8888 at offset
0, with a pitch of width × 4. Two things set the speed, and the program
measures both rather than assuming either.

**The mapping and the load.**
- `resource0` is uncached. Every 32-bit load is a PCI read that waits for the
  BMC to answer.
- `resource0_wc` is write-combining. Through it, SSE4.1 streaming loads
  (`MOVNTDQA`) can fill a whole 64-byte line in one request. The region is
  marked prefetchable, so the bridge may answer with a burst.
- vramcap tries three methods on each mapping: 32-bit loads, `memcpy` and
  streaming loads. It uses the fastest.

**How many reads are in flight.**
- One core issues uncached loads one after another.
- `-j N` splits each frame into N bands of rows and gives each band to its own
  thread. The threads meet at a barrier after every frame.
- Whether the 82801 PCI bridge and the BMC answer reads from several cores at
  once is what `bench` finds out.
- `-R` runs the readers at SCHED_FIFO priority 10, so a frame is not
  interrupted halfway. It is there to test, not because it is known to help.

The card sits on conventional PCI behind that bridge (§2.7). Its link peaks
at 133 MB/s, and reads from the BMC's memory get well under that.

**What the bench found (measured, 5 December, a 3.15 MB frame):**

| Mapping | Method | MB/s | Full screen | Every 3rd row | 640×240, every 3rd row |
|---|---|---:|---:|---:|---:|
| UC | 32-bit loads | 3.2 | 1.03 fps | 3.1 fps | 15.9 fps |
| UC | memcpy | 7.7 | 2.46 fps | 7.4 fps | 37.7 fps |
| UC | SSE4.1 streaming loads | 0.8 | 0.26 fps | 0.8 fps | 4.0 fps |
| WC | 32-bit loads | 3.3 | 1.04 fps | 3.1 fps | 15.9 fps |
| WC | memcpy | 7.8 | 2.47 fps | 7.4 fps | 37.9 fps |
| WC | SSE4.1 streaming loads | 0.7 | 0.23 fps | 0.7 fps | 3.5 fps |

| Threads (WC, memcpy, whole screen) | 1 | 2 | 3 | 4 | 6 | 8 |
|---|---:|---:|---:|---:|---:|---:|
| MB/s | 8.0 | 8.1 | 8.6 | 8.9 | 8.9 | 9.5 |
| Full frames a second | 2.54 | 2.58 | 2.73 | 2.82 | 2.84 | 3.01 |

**What the bench shows.**
- *The width of each load is what counts.* `memcpy` beat 32-bit loads by
  2.4×. musl's `memcpy` on x86-64 copies with `rep movsq`, 8 bytes a load.
  Each read pays the BMC's latency once, so wider reads carry more bytes for
  the same wait.
- *The streaming load is ten times slower, not faster.*
- *The write-combining mapping made no difference.* It measured the same as
  the uncached one.
- *Threads add 19 % at eight.* The bridge or the BMC takes reads almost one
  at a time.
- *Two more methods have been added since the bench:* explicit 64-bit loads,
  and plain 16-byte `MOVDQA` loads, to see whether 16 bytes a read beats 8.
  A recording picks whichever measures fastest when it starts.

**Practical rates.** About 3 full frames a second is the ceiling. A 640×480
region reads at about 8 a second, and every third row of a typing window at
about 38. The first treadcore recording took the whole screen: 142 frames in
60 s, 2.4 a second, on one thread.

**Changed frames only (`-c`).** A frame identical to the one before is not
written. On a mostly still screen that saves the disk, the pipe and the
encoder almost everything, and the time of each written frame still says
when the screen changed.

**Its outputs.**
- `OUT.raw` holds the frames back to back, BGRX.
- `OUT.times` has one line per written frame: when its read started and when
  it ended, in ms from the start of the recording. A frame is not an instant:
  it spans that interval, top to bottom.
- `OUT.info` holds the geometry, the frames read and written, the rates, and
  the mapping, method and number of threads used.
- `-p` writes each frame to stdout as well, for a pipe (§3).

It needs root, and the `iomem=relaxed` boot. The kernel has
`CONFIG_IO_STRICT_DEVMEM=y`, which refuses user space a region that a driver
holds. `06-diag-boot.sh` adds that boot entry. The lab script does the rest:

```sh
sh ~/copal-lab/08-vramcap.sh bench
```

```sh
sh ~/copal-lab/08-vramcap.sh 20
```

```sh
sh ~/copal-lab/08-vramcap.sh 20 -r 192,260,640,240 -s 3 -j 4
```

- `bench` tries each mapping and method on one thread, then 1 to 8 threads on
  the whole screen, and prints a `BEST` line.
- A plain recording takes the whole screen for 20 s.
- The last one records a region, every third row, with 4 threads.

`vramcap` itself:

```text
vramcap bench
vramcap record [-t SECS] [-r X,Y,W,H] [-s STEP] [-j N] [-o OUT] [-p] [-c] [-R]
```

Two environment variables point it elsewhere: `VRAMCAP_DEV` sets the device
directory, and `VRAMCAP_GEOM` sets the plane's size.

### 2.2 ffmpeg

ffmpeg 8.1.4 on bosporus has the `fbdev` and `kmsgrab` input devices. Its
encoders that matter here are libx264 and libx264rgb, ffv1, utvideo, qtrle,
libsvtav1, libvpx-vp9, png and libwebp. It also has `h264_vaapi`, which has
no device to run on.

**`/dev/fb0`** works without root, because the user is in the `video` group.
**Measured:** one frame in 322 ms, ffmpeg's start included. The picture is the
text console, not the desktop:

```sh
ffmpeg -f fbdev -i /dev/fb0 -frames:v 1 fb0.png
```

**`kmsgrab`** reads the framebuffer that was last committed. ffmpeg's manual
gives this form for a linear, mappable framebuffer, which `mgag200`'s dumb
buffers are. Not tried here: it needs root.

```sh
doas ffmpeg -device drm:/dev/dri/card0 -f kmsgrab -i - -vf hwdownload,format=bgr0 -frames:v 1 kms.png
```

**A raw pipe** is how vramcap's frames reach the encoder (§3). The slideshow
of §4 is ffmpeg too.

### 2.3 cc

`cc` on Alpine is GCC 15.2.0:

```sh
cc -O2 -msse4.1 -pthread -Wall -o vramcap vramcap.c
```

- `-msse4.1` enables the streaming load. The X8DT3's Xeons have SSE4.2.
- `-pthread` is for the reader threads.

C was chosen because the loop is bound by the bus. What the language must do
is stay out of the way: map the BAR, issue the right load, and copy a row
with nothing between the reads. Python reading through NumPy managed 4.4
MB/s. Rust or Zig would be as fast as C, but would add a toolchain to a lab
kit that is otherwise `sh` and `cc`.

### 2.4 bpftrace

bpftrace does not read pixels. It reads the kernel's own events, so it can
time `mgag200`'s copies into VRAM: how often they happen, how long each takes
and how large each is. Comparing stock Hyprland with `copal glfinish` that
way needs no picture at all.

- The kernel is 6.18.66-lts, with BTF.
- `drm_fb_memcpy` and `drm_fb_blit` can be probed.
- Not tried yet. First list the arguments the kernel's BTF gives the
  function, because their names change between kernels.

```sh
doas apk add bpftrace
```

```sh
doas bpftrace -lv 'fentry:drm_fb_memcpy'
```

How often and how long the copies take, until Ctrl-C:

```sh
doas bpftrace -e 'kprobe:drm_fb_memcpy { @t[tid] = nsecs; } kretprobe:drm_fb_memcpy /@t[tid]/ { @copy_us = hist((nsecs - @t[tid]) / 1000); @copies = count(); delete(@t[tid]); }'
```

The size of each damage rectangle. This one only works if the listing names
the argument `clip`:

```sh
doas bpftrace -e 'fentry:drm_fb_memcpy { @rect[args.clip->x2 - args.clip->x1, args.clip->y2 - args.clip->y1] = count(); }'
```

### 2.5 grim, slurp, wf-recorder, wl-screenrec

These ask Hyprland for its picture through the wlr-screencopy protocol, so
they need its socket. Over ssh, that means:

```sh
XDG_RUNTIME_DIR=/tmp/xdg-runtime-$(id -u) WAYLAND_DISPLAY=wayland-1 grim /tmp/shot.png
```

- **grim** takes one screenshot. **Measured:** 5 full-screen PPM shots in
  491 ms. The ping-pong's first evidence was a grim capture matched against
  VRAM, mean difference 0.00. That match is what proved the plane's layout.
- **slurp** picks a region with the mouse, for `grim -g "$(slurp)"`.
- **wf-recorder** records screencopy continuously. Each frame it takes is
  another copy drawn by llvmpipe, which is the renderer being measured.
- **wl-screenrec** encodes with VA-API. bosporus has none: `/dev/dri` has
  `card0` and no render node.

None of them can show the ping-pong. The fault happens after Hyprland's
picture exists, in the copy to the card.

### 2.6 fbgrab, fbcat

Both read `/dev/fb0` and write a picture: fbgrab writes PNG, fbcat writes PPM.
fbgrab 1.5 is in Alpine's packages; fbcat is not. Under Hyprland they show the
text console, which is what ffmpeg's `fbdev` showed (§2.2). They are the
right tool for a machine still at its console, before a compositor starts.

```sh
doas apk add fbgrab
```

```sh
fbgrab -d /dev/fb0 console.png
```

### 2.7 lspci, setpci

These say where the card is and what its regions are. **Measured:**

```text
01:03.0 VGA compatible controller [0300]: Matrox Electronics Systems Ltd. MGA G200eW WPCM450 [102b:0532] (rev 0a)
	Latency: 64 (4000ns min, 8000ns max), Cache Line Size: 256 bytes
	Region 0: Memory at f8000000 (32-bit, prefetchable) [size=16M]      <- VRAM, the picture
	Region 1: Memory at f9ffc000 (32-bit, non-prefetchable) [size=16K]  <- the registers
	Region 2: Memory at fa000000 (32-bit, non-prefetchable) [size=8M]
	Kernel driver in use: mgag200
```

The path to it is `00:1e.0` (Intel 82801 PCI Bridge) to `01:03.0`, which is
conventional 32-bit PCI. `resource0_wc` exists because Region 0 is
prefetchable.

```sh
lspci -vv -s 01:03.0
```

```sh
lspci -t
```

`setpci -s 01:03.0 COMMAND` reads one register. Read only: writing
configuration space on a live machine can hang it.

### 2.8 devmem, devmem2, pcimem

All three read one word of physical memory at a time.

- **devmem** is a busybox applet that Alpine's busybox does not build.
- **devmem2** reads through `/dev/mem`. `doas devmem2 0xf8000000 w` would
  return the top-left pixel. It needs `iomem=relaxed` for the same reason
  vramcap does. Not tried.
- **pcimem** maps `resource0` from sysfs, as vramcap does, but reads single
  words. It is not packaged.

A frame is 786,432 words, and one process per word is far too slow to record
with. These tools are for checking one value; vramcap is the frame loop they
lack.

## 3. The recorder: files and a pipe at once

```text
VRAM, BAR0 (16 MiB, PCI)
   |  N reader threads, a band of rows each, one barrier a frame
   v
two frame buffers, alternating --- the same as the last frame? --- skip it (-c)
   |
   +--> 1) files:  logs/vramcap-STAMP.times  .info  (.raw too with RAW=1: 3 MB a frame)
   |
   +--> 2) stdout --> ffmpeg: stamped with the wall clock to the millisecond
                      --> libx264rgb -qp 0 (lossless RGB), 4 threads --> logs/vramcap-STAMP.mkv
                      --> afterwards, libx264 CRF 18 --> logs/vramcap-STAMP.mp4 to watch
```

`08-vramcap.sh` runs both at once:

```sh
vramcap record -t SECS -c -o logs/vramcap-STAMP -N -p | ffmpeg -use_wallclock_as_timestamps 1 -f rawvideo -framerate 1000 -pixel_format bgr0 -video_size 1024x768 -i pipe:0 -fps_mode passthrough -c:v libx264rgb -preset ultrafast -qp 0 -threads 4 logs/vramcap-STAMP.mkv
```

**Why these settings.**
- *`-use_wallclock_as_timestamps 1`.* With `-c` the frames arrive at an
  uneven rate, so each is stamped with the time ffmpeg receives it.
- *`-framerate 1000`.* This is the stamp's clock, not a rate. Without it the
  raw demuxer counts in 1/25 s and every stamp is rounded to 40 ms.
- *Stamps checked against vramcap's own times.* **Measured** against the
  stand-in described in §6, within 5 ms: `.times` 1508.8, 1674.6, 1832.6 …
  ms; the MKV 1.505, 1.673, 1.827 … s.
- *`-fps_mode passthrough`.* It keeps the stamps instead of making the rate
  constant.
- *libx264rgb `-qp 0` `ultrafast`.* It is lossless and stays in RGB, with no
  4:2:0 colour loss on text. Between frames it codes only what changed, so a
  still screen costs next to nothing. It is the fastest x264 preset, so the
  live encode keeps up on a few cores.
- *`nice -n 5`.* The encode yields to the readers, which run first.
- *The MP4 to watch.* It is made afterwards with `-bf 0`. With B-frames an
  MP4 of a variable frame rate reports itself short: **measured** 1.768 s for
  a 3.007 s clip, and 3.007 s with `-bf 0`.

**Which encoder suits a mostly still screen.** Encoders that code only the
change between frames should win over encoders that code every frame whole:

| Codes the change | Codes every frame whole |
|---|---|
| libx264rgb (lossless) | ffv1 (lossless; this setting codes every frame on its own) |
| qtrle (lossless; only the changed lines) | utvideo (lossless) |
| libsvtav1 with `scm=1`, its screen-content mode (lossy) | |
| libvpx-vp9 with `-tune-content screen` (lossy) | |
| libx264 `-tune stillimage` (lossy) | |

`08-vramcap.sh encoders logs/vramcap-STAMP` runs one recording through all of
them, with the same frames and the same threads, and prints the size and
speed of each.

- Checked on a synthetic clip: colour bars with a moving square.
- Those numbers say the mode works, not which encoder wins. Colour bars
  compress unusually well even for coders that work frame by frame.
- The real comparison is the treadcore recording in §5.

## 4. A recording as a slideshow

```sh
sh ~/copal-lab/08-vramcap.sh slides logs/vramcap-STAMP
```

**What it makes.**
- **One PNG per frame** in `logs/vramcap-STAMP-slides/`. A recording made
  with `-s 3` has its skipped rows repeated, so the height is restored.
- **`slides.ffconcat`**, ffmpeg's concat list. It gives every picture its own
  duration: the time from its read to the next frame's, from `.times`. A
  frame that held, because the screen did not change, lasts until it did.
- **`logs/vramcap-STAMP-slides.mp4`**, made from that list.

The list looks like this:

```text
ffconcat version 1.0
file 000001.png
option framerate 1000
duration 0.055
file 000002.png
option framerate 1000
duration 0.409
…
```

**Two traps it avoids, both found while testing it.**
- *Rounding.* Each picture is opened at 25 frames a second unless told
  otherwise, so every time rounds to 40 ms: 0.464 s and 0.472 s became 0.48 s
  and 0.52 s. `option framerate 1000` gives each picture a millisecond clock,
  and the MP4's frames then fall at 0.055, 0.464, 0.472 … s, as recorded.
- *Length.* With `-bf 0` the MP4 reports its true length, as in §3.

Other ways to see the same frames:
- `python3 glass.py import logs/vramcap-STAMP` turns a recording made with
  `RAW=1` into an `.npz` for the cursor score and the figures.
- `animate.py` draws GIFs from `.npz` files on a 50 ms clock, labelled.

## 5. The test: treadcore, Europe, on autopilot

```sh
sh ~/copal-lab/08-vramcap.sh treadcore 60
```

Options for the recording go before `--`, and the game's own flags after it
(`--map europe` if none). `TREADCORE_ZOOM` sets the camera: the game's
default is 0.7, and larger is further out. The world map, with a rigged
side:

```sh
TREADCORE_ZOOM=1.0 sh ~/copal-lab/08-vramcap.sh treadcore 180 -r 192,144,640,480 -- --map world --team-sizes 10,3,3 --speed 2
```

`--team-sizes` deals the seats in order. Seat 0, New York, is the
autopilot's. Team 0 gets seats 0–9: New York, Tokyo, London, São Paulo,
Beijing, Cairo, Los Angeles, Delhi, Moscow and Sydney. Mexico City, Lagos and
Shanghai are team 1, and Buenos Aires, Tehran and Jakarta are team 2.

The region `-r 192,144,640,480` is the middle of the screen, where the
camera keeps the tank, at about 8 frames a second against the whole
screen's 3.

**What the script does.**
- Hyprland starts treadcore, so the game runs as the user, not as root:
  `treadcore --solo --map europe --autopilot --seconds 90 --mute`. The match
  is 30 s longer than the recording, so it is still on when the recording
  ends.
- It waits for the window (`org.treadcore.treadcore`), focuses it by its
  process and makes it full screen. It closes the game when the recording
  ends. The game keeps its window open after a match. The first recording,
  made before this was fixed, caught a finished test game tiled beside the
  new one.
- It records 60 s of the whole screen with changed frames only, to files and
  the live encode, then makes the MP4.

**Why this test.** It is the opposite of a terminal. The map scrolls under
the tank and shells and drones move in every frame, so nearly every frame
changes. That makes it the hardest case for the readers' rate and for the
encoder. A screen of text is the easy case.

**Then:**

```sh
sh ~/copal-lab/08-vramcap.sh encoders logs/vramcap-STAMP
```

```sh
sh ~/copal-lab/08-vramcap.sh slides logs/vramcap-STAMP
```

The game was built on bosporus with `make build` in `~/code/treadcore`: a
release build, 11 min 27 s on 24 threads, on 5 December. The launch was
checked without recording, as the user:
- the window appeared 3 s after `hyprctl dispatch exec`;
- `hyprctl clients` showed `class: org.treadcore.treadcore` and `fullscreen: 2`;
- grim's shot of it had 7,428 colours;
- the game drew on the CPU at about 620 % in `top`.

**The recordings (measured, 5 December).** Each took the 640×480 middle of
the screen at zoom 1.0, with `--team-sizes 10,3,3`, the autopilot seated in
team 0. `--speed 2` was meant for two of them, but the pasted line lost it, so
all three ran at normal speed.

| Map | Length | Reads a second (threads, method) | Times the picture changed | Moments | What happened |
|---|---:|---|---:|---:|---|
| world (1024×1024) | 180 s | 8.4 (4, memcpy) | 227 | 4 | The tank held its New York depot and shot longshots at two pillboxes. No foe came in sight. |
| atlantic (512×333) | 180 s | 7.5 (8, memcpy) | 821 | 8 | It drove from New York down the coast to the Gulf and fought `t1-ranger12` and hostile aircraft at the Houston refinery. |
| industry (128×128) | 120 s | 7.6 (8, 16-byte loads) | 505 | 8 | Fighting from the first seconds, with shells, strike lines and hostile rings throughout. |
| europe, six windows (`08-vramcap.sh team`) | 360 s | 2.87 (8, 16-byte loads), the whole 1024×768 screen | 1,035 | 8 | Six networked windows on team 0 against two teams of five bots; fire in all six from 0:11, the busiest moments between 3:04 and 3:23. |
| europe, six windows, half scale (`SCALE=0.5`) | 360 s | 2.88 (8, 16-byte loads) | 1,038 | 8 | The same match, each window's panels at half size; the machine 22.7 of 24 cores busy, 7.5 of them the readers. |
| europe, sixteen windows, quarter scale (`CLIENTS=16 SCALE=0.25`) | 360 s | 1.67 (1) | 600 | 8 | Every seat a window, teams of 8, 4 and 4, tiled 4×4; one host, fifteen peers. The games took 18.3 cores, the reader 1.0; on a full machine one reader gets 5.2 MB/s. |
| the same, `READERS=4` | 360 s | 2.04 (4) | 734 | 8 | Four readers: 22 % more frames for three more cores, which the games gave up (15.6). |

- The reader ran at 9.2–10.3 MB/s, the bench's ceiling.
- When the 16-byte loads won the start-up test, it was a tie with `memcpy`.
- The montages were cut on the Mac by orrery's
  `tools/report/screen_montage.py`: one for each map, and a reel of all
  three with a chapter each.
- The team recordings can be watched in `docs/vram-films/index.html`, at any
  speed, a moment a key: each one's fast-forward and moments films, and how it
  was recorded, cores included. The same page is in legacy-debug-utils as
  `docs/watch.html`, where the recorder is `vramcap/vramcap.sh`.
- From 18:30 a recording keeps no `.raw`: decoded, the lossless `.mkv` gives
  the very same pixels (the half-scale run: 1,038 frames each, the same MD5 at
  three places; a slideshow from each, 227 PNGs byte for byte the same) at a
  fifteenth of the size, and `/tmp` here is a tmpfs of a fifth of the RAM, which
  six recordings had filled. `.times` and `.info` sit beside the `.mkv` in
  `logs/`; `RAW=1` keeps the frames too.

## 6. What has been checked, and what has not

**Checked on 5 December.**
- `vramcap.c` builds with GCC 15.2.0 under `-Wall -Wextra` with no warnings.
- Recording, `-c`, `-j`, the pipe and the slideshow were run against a file
  standing in for BAR0 (`VRAMCAP_DEV`). Its rates are the page cache's, not
  the card's, and mean nothing for the card.
- **Changed frames only:** 8 frames written out of 426 read, while the
  stand-in changed 8 times.
- **The pipe's stamps:** within 5 ms of vramcap's own times.
- **The slideshow's times:** exact to the millisecond. The MP4's length was
  3.007 s.
- **grim, ffmpeg `fbdev`, lspci:** as measured above.

**Not yet.**
- A bench of the 64-bit and 16-byte loads on the card. A recording's
  start-up test found the 16-byte loads level with `memcpy`.
- The encoder comparison on a treadcore recording.
- kmsgrab, wf-recorder, devmem2 and the bpftrace probes.

## References

- `tools/lab/bosporus/vramcap.c`, `08-vramcap.sh`, `glass.py`, `figures.py`,
  `animate.py`, `README.txt`.
- `docs/ping-pong-postmortem-lab-report.md`, §II.C: the recording from VRAM.
- `docs/bosporus-display-lab-report.md`: the machine, and the
  `iomem=relaxed` entry.
- FFmpeg Devices Documentation: `fbdev`, `kmsgrab`. FFmpeg Formats
  Documentation: `concat`, `rawvideo`.
- Linux `drivers/gpu/drm/mgag200/` and `drivers/gpu/drm/drm_format_helper.c`
  (`drm_fb_memcpy`).
