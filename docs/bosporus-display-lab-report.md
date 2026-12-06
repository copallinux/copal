# Typing That Runs Backwards on a Server's Console: Finding, From a Terminal, Why Hyprland Shows Old Frames on a Matrox G200eW, and Fixing It

*Lab Report — IEEE Format*

<!-- SPDX-License-Identifier: MIT -->
Copyright (c) 2026 Paul Richeson. MIT licensed — see `LICENSE`. Copal Linux is
an aggregation of Alpine Linux, not a derivative work of it; Alpine and its
packages remain under their own licences.

*Copal Linux on bosporus, a Super Micro X8DT3 dual-Xeon server whose only
display is the baseboard management controller's Matrox G200eW. 5 December
2026. An exploratory session: the author at the server's VGA monitor and at
an ssh terminal on the iMac, an AI coding assistant (Claude) in a second ssh
terminal on the same machine. Follows `docs/display-refresh-lab-report.md`,
which first recorded the "ping-pong" on the UTM bench, and
`docs/virgl-hyprland-lab-report.md`, which cured it there by moving off
llvmpipe; neither cure is open to a card with no 3D engine.*

---

## Abstract

On bosporus the Copal desktop was, in the author's words, "horrendous bad ping
pong to unsable visual state": typed text ran backwards and forwards, and
parts of the screen stayed stale. The server's display is the BMC's Matrox
G200eW (`mgag200`), which has no 3D engine and no render node, so Mesa draws
every frame on the CPU with llvmpipe. Read-only discovery from a terminal
(the compositor's log, `/proc`, `nm`, and the sources of Hyprland 0.54.3 and
aquamarine 0.12.0) found the cause in Hyprland itself. Before it hands a frame
to the card it means to call `glFinish()` on a software renderer, but it
decides "software" by looking for "llvmpipe" in the **kernel DRM driver's
name**, which here is `mgag200`. The test never matches, so Hyprland calls
`glFlush()`, which on llvmpipe returns while 24 rasterizer threads are still
drawing, and commits at once. `mgag200` then copies the damaged rectangles of a
buffer that still holds the frame drawn into it two or three frames earlier.
Upstream fixed the test on 27 September 2026 (#16343, first in 0.57.0); Alpine
3.24 ships 0.54.3. A 30-line preloaded library whose `glFlush()` calls
`glFinish()` on a software renderer restored the order: "the last test made it
look fixed", "it might be perfect". Under the same fleet load the frame rate was
unchanged, at 34–35 FPS and 28–29 ms a frame. The library is now part of the
installer: `copal glfinish`, loaded by `copal-session` into Hyprland alone, and
built by stage 17 where no 3D GPU exists. A screen recording taken from the
card's own memory was blocked by the kernel's `IO_STRICT_DEVMEM`, and a
diagnostic boot entry with `iomem=relaxed` was prepared for it (§VII). This
report also records how each command was chosen and how its output was read.

## I. Objective

1. Find why the bosporus desktop shows old frames, from a terminal, without a
   camera, on bare metal where the bench's virgl cure does not apply.
2. Fix it, reversibly, on bosporus; then in the installer, for every Copal
   machine that draws its desktop on the CPU.
3. Work as a pair: the author runs scripts at the machine and watches its
   monitor; every script logs its output for the assistant to read.
4. Write down each discovery command, what it was looking for, and how its
   text was parsed.

## II. Materials

| Item | Detail |
|---|---|
| Machine | bosporus: Super Micro X8DT3, 2 × Xeon E5645 (24 threads), 48 GB, Samsung 850 EVO root |
| Display | Matrox G200eW on the WPCM450 BMC, PCI `102b:0532`, kernel driver `mgag200`, one output `VGA-1`, 1024x768@60 |
| DRM nodes | `/dev/dri/card0` only: **no render node** |
| OS | Alpine 3.24.4, `linux-lts` 6.18.66, Copal installed 4 November |
| Compositor | Hyprland 0.54.3, aquamarine 0.12.0, atomic KMS, swapchain of 3 GBM buffers (XR24, linear) |
| Renderer | Mesa 26.1.6 llvmpipe (LLVM 22.1.3), 24 rasterizer threads inside Hyprland |
| Settings | `debug:damage_tracking 2`, `misc:vfr 1`, `cursor:no_hardware_cursors 1`, `render:cm_enabled 1`, blur and animations on |
| Competing load | orrery's fleet: 17–20 `census-bin` jobs at nice 10 throughout |
| Lab kit | `~/copal-lab` on bosporus, from `tools/lab/bosporus/` (§III.A) |
| Sources read | Hyprland v0.54.3 `src/render/Renderer.cpp`, `OpenGL.cpp`, `ConfigManager.cpp`; Hyprland main `src/render/GLRenderer.cpp`; aquamarine v0.12.0 `src/backend/drm/DRM.cpp`, `impl/Atomic.cpp` |

## III. Method

### A. The working arrangement: scripts that keep their own logs

The author has a keyboard and eyes on bosporus; the assistant has ssh and no
password for `doas`. So every step that needs eyes or root is a script in
`~/copal-lab`, run by the author, and every script tees its output to
`~/copal-lab/logs/NAME-STAMP.log` (and `NAME.latest.log`), which the assistant
reads over ssh. The tee is done by the script re-running itself (`lab_tee` in
`lab.sh`), because busybox `sh` has no `>(tee …)`:

```sh
lab_tee() {
    [ -n "${LAB_TEED:-}" ] && return 0          # already inside the tee
    _log=$LOGS/$_name-$(date +%Y%m%d-%H%M%S).log
    LAB_TEED=$_log; export LAB_TEED
    { sh "$_self" "$@"; printf '### exit %s\n' "$?"; } 2>&1 | tee "$_log"
    ln -sf "${_log##*/}" "$LOGS/$_name.latest.log"; exit 0
}
```

Three helpers make a log read like a notebook: `step` names the question,
`why` says what the command is looking for, and `run` prints the command
before its indented output. A script that needs root asks `doas` once and
re-executes itself under it inside the user's tee, so the log stays the
user's file.

| Script | What it does | Root |
|---|---|---|
| `01-probe.sh` | the display path, card to compositor; changes nothing | no |
| `02-typing.sh` | a window types 20 characters/s for 30 s; counts commits and CPU; 8 s of Hyprland's overlay saved by `grim`; asks the viewer for a rating | no |
| `03-fix.sh` | `status`, `apply [finish\|serial]`, `revert` | no |
| `04-disks.sh` | the 8 TB drives, read only | doas |
| `05-glass.sh` | records the card's VRAM while a window types; `ab` records with and without the fix | doas |
| `06-diag-boot.sh` | the `iomem=relaxed` boot entry: `add`, `once`, `remove` | doas |

*A lesson of the session.* The author pasted several commands at once into the
ssh terminal. A rating prompt read the next pasted line as its answer, so
`03-fix.sh apply` became a rating and was never run, and `doas`'s password
prompt discarded the rest. Since then, prompts drop pasted-ahead input and say
so (`ask_tty` in `lab.sh`), accept only valid answers, and instructions are
given one command at a time.

### B. Reading Hyprland's overlay from a picture

`debug:overlay` draws FPS, frame time and render time in white over whatever
is behind it, here the light terminal theme. `grim` keeps the corner; the text
is recovered by keeping only near-white pixels and enlarging (Python, PIL):
`g.point(lambda v: 0 if v > 235 else 255)`. The FPS figure is coloured and is
read from a crop of the original. One anim-tick figure was read as the
reciprocal of its TPS where a digit was unclear.

### C. The eyes

Nothing on bare metal records what reached the glass: `grim` asks the
compositor, which always has the right picture. So the judge is the author at
the monitor, during a fixed load: the same 20 characters a second as the
bench, so a backward step is the fault and not the typist.

## IV. Discovery: Commands, Intentions, Parsing

Each entry gives the command, what it was looking for, and how the answer was
read.

### A. What draws the screen

```sh
ssh bosporus 'cat /sys/class/dmi/id/board_vendor /sys/class/dmi/id/board_name;
  lspci -nnk | grep -A3 -Ei "vga|3d|display"; ls /dev/dri'
```

*Looking for:* the card and whether it can render. *Read:* `Supermicro X8DT3`;
`Matrox ... MGA G200eW WPCM450 [102b:0532]`, `Kernel driver in use: mgag200`;
`/dev/dri` holds `card0` and **no `renderD128`**. A card with a 3D engine
registers a render node; this one is scan-out only. The earlier report's
advice for a server (an ASPEED, `ast`) applies to this Matrox unchanged: Mesa
draws on the CPU.

### B. Finding the session from outside it

```sh
pgrep -x Hyprland; tr '\0' '\n' < /proc/4123/environ | grep -E 'XDG|WAYLAND|HYPR|AQ_|LIBGL|LD_'
```

*Looking for:* where the compositor keeps its socket and log; `/run/user/1000`
did not exist. *Read:* `XDG_RUNTIME_DIR=/tmp/xdg-runtime-1000`, Copal's own
choice without elogind (`copal-session`). That gives `hyprctl` its instance
(`HYPRLAND_INSTANCE_SIGNATURE=$(ls /tmp/xdg-runtime-1000/hypr/)`) and the log.
No `LD_*`, `LIBGL_*` or `AQ_*` variable was set.

### C. Counting what the log says

```sh
L=$(ls /tmp/xdg-runtime-1000/hypr/*/hyprland.log)
sed -E 's/^\[[^]]*\] ?//; s/[0-9]+ms/Nms/g; s/0x[0-9a-f]+/0xN/g' "$L" \
  | grep -E 'ERR|WARN|CRIT' | sort | uniq -c | sort -rn | head
```

*Looking for:* which failures repeat, and how often, in 176,524 lines (28 MB
after 17.5 hours). *Parsing:* the `sed` strips each line's bracketed timestamp
and replaces the numbers that differ between otherwise identical messages
(milliseconds, hex codes), so that `sort | uniq -c` folds every repeat into
one counted row. *Read:*

```
59290 ERR from aquamarine ]: [EGL] Command eglQueryDeviceStringEXT errored out with EGL_BAD_PARAMETER
29644 ERR from aquamarine ]: CDRMRenderer(drm): Can't create renderer, no matching devices found
29643 ERR from aquamarine ]: drm: initMgpu: no renderer
29641 ERR from aquamarine ]: drm: Failed to update renderer state for VGA-1 on applyCommit
   19 ERR from aquamarine ]: atomic drm request: failed to commit: Resource busy, flags: ATOMIC_NONBLOCK PAGE_FLIP_EVENT
    1 ERR from aquamarine ]: drm: Cannot commit when a page-flip is awaiting
```

Hyprland's own lines stop at start-up (`debug:disable_logs = 1`), but
aquamarine's are written regardless, which is why the log grows. The
`applyCommit` line comes once per committed frame (§IV.E), so its count is a
frame counter: `02-typing.sh` uses it to count commits. The refused commits
(19 `Resource busy`, 1 page-flip) are too rare to explain a fault seen on
every line of typing. Also absent: a `Renderer:` line.

### D. The renderer, without a log line

```sh
cat /proc/$(pgrep -x Hyprland)/task/*/comm | sed -E 's/-[0-9]+$/-N/' | sort | uniq -c | sort -rn
```

*Looking for:* proof of llvmpipe when the log does not name the renderer.
*Parsing:* llvmpipe names each rasterizer thread `llvmpipe-0` … `llvmpipe-23`;
the `sed` folds the number so they count as one row. *Read:* `24 llvmpipe-N`,
one per CPU thread, inside Hyprland. The maps agree (`libgallium-26.1.6.so`),
and a test program on the same card printed Mesa's loader finding no driver
for the Matrox (`pci id for fd 3: 102b:0532, driver (null)`) and then
`llvmpipe (LLVM 22.1.3, 128 bits)`.

### E. What aquamarine sends the card

From the aquamarine 0.12.0 source, fetched with
`gh api repos/hyprwm/aquamarine/contents/src/backend/drm/DRM.cpp?ref=v0.12.0`:

- `impl/Atomic.cpp`: each commit carries the frame's damage as
  `FB_DAMAGE_CLIPS`, clipped to the mode. `mgag200` keeps its framebuffers in
  system memory and, at each commit, **copies only those rectangles** into the
  card's VRAM, which the card scans out.
- `DRM.cpp`, `applyCommit()`: after every commit,
  `updateSecondaryRendererState()` finds no renderer and calls `initMgpu()`,
  which opens the DRM node again, makes a GBM device and tries EGL device
  enumeration, all of which fails on a display-only card. Five log lines a
  frame, on the main thread, then the frame proceeds. Wasteful, not the fault.

### F. What Hyprland does before it commits

From Hyprland 0.54.3 `src/render/Renderer.cpp`, `endRender()`:

```cpp
if (!g_pHyprOpenGL->explicitSyncSupported()) {
    // nvidia doesn't have implicit sync, so we have to explicitly wait here,
    // llvmpipe and other software renderer seems to bug out aswell.
    if ((isNvidia() && *PNVIDIAANTIFLICKER) || isSoftware())
        glFinish();
    else
        glFlush(); // mark an implicit sync point
```

and the constructor, which sets `isSoftware()`:

```cpp
for (auto const& dev : g_pCompositor->m_aqBackend->session->sessionDevices) {
    const auto DRMV = drmGetVersion(dev->fd);
    std::string name = std::string{DRMV->name, DRMV->name_len};
    ...
    else if (name.contains("softpipe") || name.contains("Software Rasterizer") || name.contains("llvmpipe"))
        m_software = true;
```

*Reading:* `drmGetVersion()` names the **kernel** driver: `mgag200` here,
`virtio_gpu` on the bench. No kernel driver is called llvmpipe, so
`m_software` is never true, and Hyprland's own remedy for llvmpipe is dead
code. Two checks on bosporus confirmed the branch that runs:

```sh
nm -D /usr/bin/Hyprland | grep -E ' gl(Flush|Finish)$'     # U glFinish, U glFlush
./e    # EGL on GBM card0: native_fence_sync=no  KHR_fence_sync=yes
```

There is no `EGL_ANDROID_native_fence_sync`, so `explicitSyncSupported()` is
false, the implicit branch runs, and it calls `glFlush()`. Both symbols are
imported through the PLT, so a preloaded `glFlush` replaces Hyprland's.

Upstream: Hyprland main's `GLRenderer.cpp` now reads, "KMS can be
display-only; classify the active GL renderer instead of the DRM driver", and
tests `glGetString(GL_RENDERER)`. That is PR #16343, merged 27 September 2026.
Its author found it on Apple M3 machines running `simpledrm`, with "screen
tearing and incomplete renderings". `gh api …/compare/v0.57.0...4bb6844b0`
says `behind`, so the fix is in 0.57.0; against v0.56.0 it is `ahead`, so it
is not there.

### G. The mechanism

1. Hyprland draws frame *n* into GBM buffer *B* (one of three); *B* last held
   frame *n−3*.
2. `glFlush()` hands the frame to llvmpipe's 24 threads and returns at once.
3. Hyprland commits *B* with the frame's damage rectangles.
4. `mgag200` copies those rectangles from *B* to VRAM straight away, while the
   threads are still writing them. Where they have not yet reached, *B* still
   holds frame *n−3*.
5. The glass shows a mixture of frame *n* and frame *n−3*. On the next frame
   it shows the next mixture. A line of typing alternates between "now" and
   "three frames ago", which is the ping-pong.
6. Hyprland counts the damage as delivered. A rectangle copied stale stays
   stale until something damages it again: the software cursor passing over
   it, which is why the mouse "repaired" the screen.

The bench's recording fits the same mechanism. Its ping-pong alternated
between two pictures about two characters apart, roughly 100 ms at 20
characters a second, three frames at 31 FPS. virgl cured it because it removed
llvmpipe, not because of a difference in buffers. The earlier reports' open
question (`virgl-hyprland-lab-report.md` §IV.C: "the mechanism was not
isolated") is answered here.

`grim` showed nothing wrong at any point (bar, wallpaper and clock all
whole): it renders a fresh frame for the screenshot and reads its pixels back,
which waits for the drawing to finish.

## V. The Fix

### A. On bosporus, by hand: `03-fix.sh apply`

`glfinish.c`, built on the machine with its own `cc`:

```c
void glFlush(void)
{
    if (!real_glFinish)
        real_glFinish = (void (*)(void))dlsym(RTLD_NEXT, "glFinish");
    if (real_glFinish)
        real_glFinish();
}
```

It is preloaded through a marked block in `~/.profile.local`, which Copal's
`~/.profile` reads before it starts the desktop on tty1 (ssh logins are left
alone). A marked block in `~/.config/hypr/local.conf` holds `env =
LD_PRELOAD,`, which Hyprland applies at start-up, after its own libraries are
loaded, so the programs the desktop starts do not inherit the library. The
desktop was restarted with `hyprctl dispatch exit` (no window was open), and
tty1's autologin brought it back in 7 s:

```
-> glfinish.so IS loaded in Hyprland: frames are finished before commit
-> 24 llvmpipe threads in Hyprland
21590 swaybg LD_PRELOAD=[]   21591 mako LD_PRELOAD=[]   21634 Xwayland LD_PRELOAD=[]
```

### B. In the installer: `copal glfinish`

The by-hand version calls `glFinish()` for any renderer. The installer's
version (`tools/copal-glfinish`, written to `/usr/local/bin` by
`install_frontdoor`) builds `/usr/local/lib/copal-glfinish.so`, which applies
upstream's test itself:

- **`glFlush()`** asks `glGetString(GL_RENDERER)` once per context and thread.
  On llvmpipe, softpipe or "Software Rasterizer" it calls `glFinish()`;
  otherwise it calls the real `glFlush()`. On a real GPU nothing changes.
- **A constructor, only in a process named `Hyprland`**, removes the library's
  own path from `LD_PRELOAD`. The launchers in between (`start-hyprland`) keep
  it, or Hyprland would never get it.
- **`copal-session`** puts `env LD_PRELOAD=…` after `dbus-run-session`, so the
  session bus never loads it. It does this only when the library exists and
  apk's database says Hyprland is older than 0.57. From 0.57 Hyprland waits by
  itself, and the library steps aside with no change needed.
  `COPAL_NO_GLFINISH=1` starts the desktop without it.
- **Stage 17** runs `copal-glfinish build --if-needed`. That is quietly
  nothing on Hyprland 0.57 or later, or where any card has a 3D driver (i915,
  amdgpu, nouveau, v3d …). It builds the library where every card is
  display-only or virtual (mgag200, ast, simpledrm, virtio_gpu, …). A machine
  without `cc` gets `gcc musl-dev` as a virtual package for the build, deleted
  afterwards.
- `make sync-glfinish` copies the tool into `copal-prep.sh`, and `make lint`
  fails if they differ.

Tested on bosporus with a second preloaded "spy" library that reports which of
`glFlush`/`glFinish` reached Mesa:

```
== a GL program, llvmpipe, preload: glfinish then spy
spy: glFinish
spy: glFinish
renderer: llvmpipe (LLVM 22.1.3, 128 bits)
== same, no glfinish
spy: glFlush
spy: glFlush
== env inside Hyprland and start-hyprland
./Hyprland: LD_PRELOAD=[(unset)]
./Hyprland: LD_PRELOAD=[/tmp/gft/spy.so]          (another entry is kept)
./start-hyprland: LD_PRELOAD=[/tmp/gft/g.so]      (a launcher keeps it)
```

## VI. Results

### A. What the author saw

Stock is the state the session began from, "horrendous bad ping pong to
unsable visual state". The stock run of `02-typing.sh` recorded no rating
because of the paste (§III.A). With the fix:

- After the 14:24 run: "actually. the last test made it look fixed."
- The 14:26 run's note: "it might be perfect." Its rating field reads 3
  ("unusable") on the 0-is-clean scale. The note and the message say the
  opposite, so the 3 is taken as the scale misread. The prompt now spells the
  scale out and refuses anything but 0–3.

### B. What Hyprland measured

The same 20 characters a second. "Frames" is the count of aquamarine's
per-commit line over the run.

| Run | Config | Census jobs, load | FPS | Frame time (var) | Render, no overlay (var) | Hyprland CPU | Frames/s |
|---|---|---|---|---|---|---|---|
| 13:58 | stock | ~20, 14.7 at 13:53 | 35 | 28.30 ms (11.77) | 25.52 ms (10.59) | 230 % | 18.4 |
| 14:02 | glfinish | not recorded | 74 | 13.35 ms (1.66) | 10.87 ms (2.13) | 217 % | 19.4 |
| 14:24 | glfinish | not recorded | 31 | 31.69 ms (14.48) | 28.86 ms (13.31) | 248 % | 19.6 |
| 14:26 | glfinish | not recorded | 20 | 48.70 ms (129.95) | 38.37 ms (76.63) | 254 % | 19.4 |
| 14:35 | glfinish | 17, 12.9→16.4 | 34 | 28.92 ms (12.14) | 25.94 ms (10.06) | 241 % | 18.3 |
| 14:36 | glfinish | 17, 18.4→19.7 | 35 | 28.54 ms (13.17) | 25.57 ms (11.14) | 244 % | 18.4 |

*Reading:* under the fleet's load (14:35, 14:36), the fix runs at the stock
run's 35 FPS and 28 ms. The fix corrects the order; it neither costs nor buys
speed. The 74 FPS run at 14:02 was an outlier at an unrecorded load, most
likely a gap between fleet jobs. The 20 FPS run had a single long stall
(frame-time variance 130 ms). Neither is a property of the fix, and the
first, reported to the author at the time as "faster", is withdrawn. The
commit rate tracks the typing (18–19 frames a second for 20 characters) in
every configuration: the compositor keeps up. `02-typing.sh` now records the
load and the job count with every run.

## VII. A Recording From Inside the Machine

The G200's VRAM is PCI BAR0, `/sys/bus/pci/devices/0000:01:03.0/resource0`
(16 MiB), and the monitor is scanned out of it. Reading it as root would give
a frame-by-frame record of the glass, with no camera. `glass.py` maps it,
snaps a full frame (`mgag200` puts the plane at offset 0, XRGB8888, pitch =
width × 4), records a 640x240 region as fast as the bus allows, and finds
foot's block cursor in each frame. The cursor is the only dark area solid
enough to hold a 6×12 box, found by eroding with an integral image. It then
counts forward, held and backward steps, as the bench's scoring did.
Calibrated on a `grim` capture, the cursor was found at (32, 75): line 1,
after "wn fox ".

The first attempt failed: `mmap: [Errno 22] Invalid argument`. The kernel
config explains it:

```sh
grep -E 'STRICT_DEVMEM' /boot/config-6.18.66-0-lts   # CONFIG_STRICT_DEVMEM=y, CONFIG_IO_STRICT_DEVMEM=y
grep -i mga /proc/iomem                              # mgadrmfb_vram, mgadrmfb_mmio
```

With `IO_STRICT_DEVMEM`, `pci_mmap_resource()` refuses a BAR that a driver
holds busy, and `mgag200` holds the VRAM. The kernel parameter
`iomem=relaxed` lifts this for one boot. At the author's request it gets a
separate boot entry, not a change to the normal one:

- `06-diag-boot.sh add` copies the first entry, "Copal Linux", as
  "Copal Linux (diagnostic: iomem=relaxed)" with `--id copal-diag`. The
  default stays 0.
- `06-diag-boot.sh once` also writes `/boot/grub/copal-next.cfg` (`set
  default=copal-diag`), which `grub.cfg` sources if present, plus a
  `local.d` script that deletes it once the diagnostic boot is up. Copal's
  BIOS `core.img` has no `loadenv`, so GRUB's own one-shot (`grub-reboot`)
  is not available.
- `06-diag-boot.sh remove` restores `grub.cfg` byte for byte. This was tested
  on a copy of bosporus's file.

`05-glass.sh ab` then records with the fix, takes it out, restarts the
desktop, records stock, puts it back and restarts again. It ran at 15:45 on
the diagnostic boot. The first full snapshot matched `grim` with a mean
difference of 0.00, so the method holds. Reading every third row gave about
18 frames a second:

| Run | Frames | Backward steps | Frames with a ghost cursor |
|---|---|---|---|
| fix | 361 | **0** | 0 |
| stock | 379 | **44** (38 of exactly two characters) | 110, one ghost staying 3.25 s |

The author, watching the stock half: "it jumps around about 1 word length
constantly". The figures, the frames and the analysis are in
`docs/ping-pong-postmortem-lab-report.md` §II.C.

## VIII. Other Findings

1. **aquamarine retries a GPU renderer on every frame** on a display-only card
   (§IV.E). That is five error lines a frame, 28 MB of log in 17.5 hours,
   held in `/tmp`, which is RAM. While typing, about 90 lines a second.
   aquamarine's history to 0.16.0 shows no change to this path. To report
   upstream.
2. **Copal's colour-management switch does not fire on bare metal.**
   `hyprland.conf` turns `render:cm_enabled` off when the log's `Renderer:`
   line names llvmpipe. On bosporus there is no such line, because
   aquamarine never creates its renderer, so it stays on. No black surfaces
   were seen (`grim` showed bar, wallpaper and widgets whole), so nothing was
   changed. A test that does not depend on the log: `llvmpipe-N` threads in
   Hyprland (§IV.D).
3. **The fleet shares the rasterizer's CPUs.** With 17–20 census jobs at
   nice 10, Hyprland used 210–254 % of a core and drew 28 ms frames. Any
   speed comparison on this machine must record the load (§VI.B).

## IX. The Disks (in progress)

The author asked whether "twelveQuad" is a working ZFS pool and whether it can
be mounted at boot. It is not ZFS: it is **btrfs**, made of twelve 8 TB drives.

### A. What was read, and how

Before root, from `/proc/partitions` and `/sys`: nine 8 TB drives, none with a
partition table, and no ZFS installed. Then `04-disks.sh` (15:06), as root,
read only:

```sh
blkid -p -o export /dev/sdX     # -p: probe the device itself, not blkid's cache
wipefs /dev/sdX                 # without -a: list each signature and its offset
dd if=/dev/sdX bs=1024 skip=16 count=112 | strings -n 3   # a ZFS label is an nvlist at 16 KiB
smartctl -H -i -A /dev/sdX
```

*Read:* every one of the nine says `TYPE=btrfs LABEL=twelveQuad` with the
same `UUID` (`e6b78392-…`) and its own `UUID_SUB`. That is one filesystem, and
each drive is one of its devices. `wipefs` finds the btrfs magic at `0x10040`:
the superblock is at 64 KiB on the bare disk, so btrfs was made on the whole
drive with no partition. No drive has a ZFS label. `FSSIZE` is
96,018,758,664,192 bytes. Divided by one drive's 8,001,563,222,016 bytes,
that is exactly **12**: btrfs records the sum of its devices' sizes, so the
filesystem was built from twelve drives, and nine are in this machine.

| Where | Drives | Hours | CRC errors |
|---|---|---|---|
| ICH10, IDE mode (`ata_piix`) | 2 × WD80EFAX | 7,948–8,005 | 0 |
| SAS2008 PHYs 1–5 | 5 × WD80EDAZ | 1,961 | 150 on one, 0 on four |
| SAS2008 PHY 0 | 1 × ST8000DM004 | 1,990 | 71 |
| SAS2008 PHY 7 | 1 × WD80EMAZ | 4,836 | 0 |

SMART passes on all nine, with no reallocated, pending or uncorrectable
sectors. The UDMA CRC count increments when a transfer arrives corrupted on
the wire, so the two drives with counts point at a cable or backplane
connector, not at their platters. Serial numbers are in the log and not here.

### B. The tenth drive

The SAS2008's eight PHYs all report a negotiated link, but only seven SCSI
ports exist. The kernel log says what happened to the eighth:

```sh
dmesg | grep -iE 'mpt[23]sas|sd [0-9]|ata[0-9]+' | grep -iE 'error|fail|reset|timeout|offline|removed'
```

*Read:* from 7,464 s after boot, target `2:0:5` stopped finishing commands.
The driver aborted each one after 30–63 s, and the drive reset
("Power-on or device reset occurred") over and over. At 7,854 s the driver
removed the port (`mpt3sas_transport_port_remove`). That is roughly two hours
after the boot of 4 December, at about 22:20. This is the drive orrery's
inventory listed and lost. With it, ten of the twelve devices are accounted
for. Where the last two are is a question for the author.

A port number is only the order in which the driver found the drives; the PHY
is the connector. After the reboot into the diagnostic entry (15:16), each
port's PHY was read from sysfs:

```sh
for p in /sys/class/sas_port/port-2:*; do
  echo "${p##*/}: $(ls $p/device | grep -o 'phy-2:[0-9]*') $(ls -d $p/device/end_device-*/target*/*/block/* | sed 's#.*/##')"
done
cat /sys/class/sas_phy/phy-2:6/negotiated_linkrate     # 3.0 Gbit; every other PHY 6.0
```

*Read:* all eight ports exist again, but port 2:5, on **PHY 6**, has an end
device and no disk under it. Its SAS address is `0x4433221106000000`, the
address the driver removed the boot before. The SAS2008 synthesises one
address per PHY for a SATA drive, and the `06` is the PHY. So the drive on
PHY 6 is linked, but only at 3.0 Gbit where the others reach 6.0, and it never
gets as far as a disk. The 3.0 Gbit link in `04-disks.sh`'s list was this
drive's, not the Seagate's. Moving it to another PHY, cable or bay would tell
apart a bad connector from a bad drive.

### C. Can it mount? (`07-btrfs.sh`)

Whether btrfs can open with drives absent depends on how each block group
("chunk") is laid out:

- **single or RAID0:** a chunk is lost if its one drive is absent;
- **RAID1, RAID1C3, RAID1C4:** lost only if every copy is absent;
- **RAID10:** lost if both halves of a mirrored pair are absent;
- **RAID5 and RAID6:** survive one and two absent drives.

If any metadata chunk is lost, the filesystem does not mount at all, not even
with `-o degraded`.

`07-btrfs.sh` reads the answer without mounting anything:

1. It reads each superblock by hand (generation, number of devices, devid,
   and whether a log tree is waiting to be replayed).
2. It runs `btrfs filesystem show`.
3. It reads the chunk tree (`btrfs inspect-internal dump-tree -t chunk`),
   lists every device the filesystem has and which are absent, and counts
   each chunk as whole, degraded or lost.

The verdict, and how to mount at boot (read only first, then an `fstab` entry
with `nofail` so a missing drive cannot stop the machine booting), follow from
that log.

## X. Procedures

On bosporus, one command at a time:

```sh
~/copal-lab/07-btrfs.sh                  # twelveQuad: which drives, can it mount (doas)
~/copal-lab/06-diag-boot.sh once         # the diagnostic entry, next boot only (doas)
doas reboot                              # the fleet's jobs stop with it
~/copal-lab/05-glass.sh ab               # after the desktop is back; windows closed (doas)
```

To move bosporus from the by-hand fix to the installer's:

```sh
doas copal -U                            # the installer from main
doas copal --stage 17                    # copal-session and the library
~/copal-lab/03-fix.sh revert             # drop the ~/.profile.local block
```

Then, after the desktop restarts, `copal glfinish` should say `Hyprland …
has it loaded`.

On any other Copal machine: `copal glfinish` says whether it applies.

## XI. References

1. hyprwm/Hyprland PR #16343, "render: detect software rendering from the GL renderer", merged 27 Sep 2026, first released in v0.57.0. <https://github.com/hyprwm/Hyprland/pull/16343>
2. Hyprland v0.54.3, `src/render/Renderer.cpp`: `CHyprRenderer::CHyprRenderer()` (driver-name test) and `endRender()` (`glFinish` / `glFlush`). <https://github.com/hyprwm/Hyprland/blob/v0.54.3/src/render/Renderer.cpp>
3. aquamarine v0.12.0, `src/backend/drm/DRM.cpp` (`initMgpu`, `applyCommit`) and `src/backend/drm/impl/Atomic.cpp` (`FB_DAMAGE_CLIPS`). <https://github.com/hyprwm/aquamarine/tree/v0.12.0/src/backend/drm>
4. Linux, `drivers/pci/pci-sysfs.c` `pci_mmap_resource()` and `kernel/resource.c` `iomem_is_exclusive()`: `CONFIG_IO_STRICT_DEVMEM`, `iomem=relaxed`.
5. Copal, `docs/display-refresh-lab-report.md` §IV.F: the bench's ping-pong recording.
6. Copal, `docs/virgl-hyprland-lab-report.md` §IV.C: the open question this report answers.
