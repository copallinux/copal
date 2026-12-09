# The Ping-Pong: A Post-Mortem of Typing That Ran Backwards on Copal's Software-Rendered Desktop

*Paul Richeson · Lab Report and Post-Mortem — IEEE Format · 5 December 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

*Two machines, one fault. The bench is an Alpine 3.24.3 aarch64 guest under
UTM on a Mac. bosporus is a Super Micro X8DT3 server whose only display is the
BMC's Matrox G200eW. The fault ran from 30 November to 5 December 2026. The
work was done by the author at the machines and an AI coding assistant
(Claude) in ssh terminals. This report gathers what
`docs/display-refresh-lab-report.md`, `docs/virgl-hyprland-lab-report.md` and
`docs/bosporus-display-lab-report.md` found, adds the recording taken from
the Matrox's own memory, and says plainly what went wrong in the
investigation as well as in the software.*

<!-- form:g1 -->

!html(copal-ping-pong-postmortem/form/g1.html)

<!-- /form:g1 -->

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-ping-pong-postmortem/form/seal.html)

**TL;DR.** Hyprland before 0.57 decides whether it draws in software by the kernel display driver's name, so on Mesa's llvmpipe it calls glFlush() where it means glFinish(), and the screen is sent buffers still being drawn that hold a frame from three frames before. A 30-line preloaded library, now copal glfinish, fixed it at no cost in speed: read from the Matrox's video memory, stock made 44 backward steps in 375 frames, and the fix none in 354.

**Question.** Why did typed text run backwards on Copal's CPU-drawn Hyprland desktop, on a virtual machine and on a bare-metal server alike, and what fixed it?

**Summary.** On two machines, an Alpine 3.24.3 aarch64 guest under UTM (the bench) and bosporus, a Super Micro X8DT3 server whose only display is the BMC's Matrox G200eW, Hyprland 0.54.3 drawing through Mesa's llvmpipe showed text and cursor alternating with a picture about 100 ms old, and patches that stayed stale until the mouse passed over them. Hyprland means to wait with glFinish() for a software renderer, but it recognizes one by the kernel display driver's name (virtio_gpu, mgag200), which never says llvmpipe, so it only flushes and commits a buffer that llvmpipe's threads are still drawing into, a buffer that still holds a frame from three frames before. Upstream fixed the test in Hyprland 0.57.0 (#16343, merged 27 September 2026); Alpine 3.24 ships 0.54.3. The bench was cured on 30 November by virgl, 0 backward steps in 1,368 frames and render time from 22.4 to 2.8 ms, without naming the cause. On bosporus, a 30-line preloaded library that turns glFlush() into glFinish() on a software renderer fixed it on 5 December and went into the installer as copal glfinish. Read straight out of the card's video memory under the same load, stock made 44 backward steps in 375 frames, 38 of them exactly two characters, and left an old cursor on the screen for up to 3.25 s; the fix made none of either in 354 frames, at the same 34 to 35 frames a second. The post-mortem also counts what went wrong in the investigation: five days with a cure and no cause, the wrong suspect twice, a claim of speed withdrawn, a scorer that took a ghost for a jump, pasted commands eaten by prompts, and the same mistake in Copal's own configuration.

!html(copal-ping-pong-postmortem/form/films.html)

<!-- /form:front -->

**Abstract.** On a Copal desktop drawn by the CPU, typed text ran backwards: the cursor
jumped back two or three characters *[Correction, 8 December 2026: every backward step recorded was one or two characters, none three: on bosporus 38 of 44 were two and 6 were one, and on the bench 61 of 71 were two and 10 were one (Section II.C).]* and forward again, words vanished and
returned, and patches of the screen stayed old until the mouse passed over
them. The author's words on bosporus were "horrendously bad ping-pong to an
unusable visual state". The fault is in Hyprland before 0.57. It means to wait with
`glFinish()` for a software renderer to finish a frame before handing the
frame to the display. But it recognizes a software renderer by the **kernel
display driver's name** (`virtio_gpu`, `mgag200`), which never says
"llvmpipe". So it only flushes, and the display copies a buffer that Mesa's
llvmpipe threads are still drawing into, while that buffer still holds a frame
from three frames before. Upstream corrected the test in Hyprland 0.57.0
(#16343, merged 27 September 2026); Alpine 3.24 ships 0.54.3.

<!-- form:g2 -->

!html(copal-ping-pong-postmortem/form/g2.html)

<!-- /form:g2 -->

The bench was cured on 30 November by moving rendering to the host GPU (virgl),
which hid the cause without naming it. bosporus has no GPU to move to. There,
a 30-line preloaded library that turns `glFlush()` into `glFinish()` on a
software renderer fixed it on 5 December. It is now in the installer as
`copal glfinish`. The effect and the fix were measured three ways:

- by eye;
- with Hyprland's own counters: the same 34–35 frames a second as stock, so
  the fix costs no speed;
- by reading what the monitor was shown straight out of the card's video
  memory, with no camera, stock and fix one after the other (15:45–15:47).
  Stock: **44 backward steps in 375 frames, 38 of them exactly two
  characters**, and an old cursor left on the screen for up to 3.25 s. With
  the fix: **none of either in 354 frames.**

<!-- form:g3 -->

!html(copal-ping-pong-postmortem/form/g3.html)

<!-- /form:g3 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** When you type, the computer paints a new picture of the screen many times a second, and the screen shows each one. This computer has no painting helper, so its main chip paints every picture itself, with many small painters working at once. The program in charge should wait until the painters finish before it hands a picture to the screen. But it checks the wrong label to decide whether to wait, so it never waits. The screen gets a picture that is partly new and partly old, so the letters you typed jump back and then forward again, and old bits stay on the screen until the mouse passes over them. A tiny add-on that makes the program wait fixed it, and the screen stayed just as quick. (Figs. P1 and P2.)

!html(copal-ping-pong-postmortem/form/pass1.html)

**For everyone.** Copal's desktop, Hyprland, gathers the windows into one frame, and with no graphics chip that can draw, Mesa's llvmpipe draws every pixel on the CPU. The fault appeared on a virtual machine on a Mac, the bench, and on bosporus, a server whose only display is the Matrox chip on its management board. The author typed and watched, a script typed 20 characters a second so every run had the same load, and the AI assistant read the log, the running threads and Hyprland's source over ssh. Hyprland should wait for a frame drawn on the CPU to finish before handing it to the display, but it judges the renderer by the display driver's name, so it never waits, and the display copies a buffer still being drawn. The bench was cured by drawing on the Mac's GPU through virgl; bosporus got a small library that makes Hyprland wait, now copal glfinish in Copal's installer. (Figs. P3 and P4.)

!html(copal-ping-pong-postmortem/form/pass2.html)

**For the engineer.** In endRender(), when EGL lacks EGL_ANDROID_native_fence_sync, Hyprland 0.54.3 calls glFinish() only if isSoftware(), set from the kernel driver's name, virtio_gpu or mgag200, never llvmpipe. The fault needs H and S and not E: H, Hyprland older than 0.57; S, a software GL renderer; E, the fence extension. glFlush() returns at once, so the driver copies the damage while llvmpipe still writes buffer B, which last held frame n − 3. The step back is s = c × Δt, where c is the typing rate, 20 characters a second, and Δt the stale picture's age, about 100 ms: s = 2 characters, as in 38 of the 44 on bosporus. VRAM was read through PCI BAR0 at r = b ÷ (w × h × 4), where b is the bus's 4.4 MB/s, w × h the 640 × 240 region and 4 the bytes a pixel: 7.2 frames a second. The fix asks glGetString(GL_RENDERER), as 0.57.0 does. (Figs. P5 and P6.)

!html(copal-ping-pong-postmortem/form/pass3.html)

<!-- /form:passes -->

## I. Summary

<!-- form:map1 -->

!html(copal-ping-pong-postmortem/form/map1.html)

<!-- /form:map1 -->

| | |
|---|---|
| **Symptom** | Text and cursor alternate between the current frame and one about 100 ms older; stale regions persist until redrawn |
| **Severity** | The desktop is unusable for typing ("unusable visual state"); no data loss |
| **Affected** | Hyprland < 0.57 drawing with llvmpipe/softpipe through implicit sync: a display-only card (server BMCs: Matrox, ASPEED; `simpledrm`), or a VM without virgl |
| **Machines** | the bench (UTM, `virtio_gpu`) and bosporus (`mgag200`) |
| **Root cause** | Hyprland's software-renderer test reads the DRM driver's name instead of the GL renderer's, so `endRender()` calls `glFlush()` where it means `glFinish()` |
| **Fix** | bench: virgl, 30 Nov. bosporus and the installer: `copal glfinish`, 5 Dec (commit 8891d5d). Upstream: Hyprland 0.57.0 |
| **Duration** | first recorded 30 Nov; cause found and fixed on bare metal 5 Dec |

<!-- form:s1 -->

!html(copal-ping-pong-postmortem/form/s1.html)

<!-- /form:s1 -->

## II. The Effect

<!-- form:map2 -->

!html(copal-ping-pong-postmortem/form/map2.html)

<!-- /form:map2 -->

<!-- form:s2 -->

!html(copal-ping-pong-postmortem/form/s2.html)

<!-- /form:s2 -->

### A. What it looks like

The author's descriptions, collected across the reports:

- the text cursor jumps back and forth: "time scrambled";
- a typed line runs backwards, then catches up;
- a region of the screen stays old until the mouse is moved across it;
- the typing is late.

<!-- form:s3 -->

!html(copal-ping-pong-postmortem/form/s3.html)

<!-- /form:s3 -->

The last item is a separate fault: llvmpipe takes 22–28 ms a frame, and the
reports before this one deal with it. The first three are the ping-pong.

<!-- form:g4 -->

!html(copal-ping-pong-postmortem/form/g4.html)

<!-- /form:g4 -->

<!-- form:b1 -->

!html(copal-ping-pong-postmortem/form/b1.html)

<!-- /form:b1 -->

Every measurement here used the same load, so a backward step is the fault and
not the typist. A terminal types "the quick brown fox jumps over the lazy dog
0123456789 " at **20 characters a second** (`tools/lab/bosporus/typer.sh`).

<!-- form:g5 -->

!html(copal-ping-pong-postmortem/form/g5.html)

<!-- /form:g5 -->

### B. Recorded on the bench, from outside (30 November)

A macOS screen recording of the UTM window (⌘⇧5, about 57 frames a second) was
cut into frames. The text cursor was found in each frame by eroding the image
down to its one solid block. 71 of 826 steps from one frame to the next went
**backwards**, almost all by exactly two characters, in bursts like:

<!-- form:s4 -->

!html(copal-ping-pong-postmortem/form/s4.html)

<!-- /form:s4 -->

```
+2  0  +4  +5  +3  +7  +5  +9  +7  +11  +9  +13  +11  +15
    ^back       ^back   ^back   ^back    ^back    ^back
```

Two pictures alternate, each advancing as it reappears, one running two
characters (about 100 ms) behind the other. At the same moment, screenshots
taken inside the guest with `grim` were all in order. Hyprland had drawn the
right frames; the wrong ones reached the screen.
(`display-refresh-lab-report.md` §IV.F.)

<!-- form:g6 -->

!html(copal-ping-pong-postmortem/form/g6.html)

<!-- /form:g6 -->

### C. Recorded on bosporus, from inside (5 December)

There is no host window to record on bare metal, and a camera at a VGA monitor
was not practical. The Matrox scans the monitor out of its own 16 MiB of video
memory, which the kernel exposes as PCI BAR0:
`/sys/bus/pci/devices/0000:01:03.0/resource0`. A process that maps that file
reads what the monitor is being sent. `tools/lab/bosporus/glass.py` does this:

<!-- form:s5 -->

!html(copal-ping-pong-postmortem/form/s5.html)

<!-- /form:s5 -->

<!-- form:b2 -->

!html(copal-ping-pong-postmortem/form/b2.html)

<!-- /form:b2 -->

```sh
python3 glass.py snap  vram.png                 # one whole frame out of VRAM
grim grim.png                                   # what Hyprland drew
python3 glass.py compare vram.png grim.png      # -> mean difference 0.00 of 255: VRAM is the screen
python3 glass.py record 20 192 260 640 240 out.npz   # the typing window, as fast as the bus reads
python3 glass.py score out.npz                  # the cursor in every frame; each step forward or back
```

*How the frames are read.* `mgag200` puts the visible plane at offset 0 of
VRAM, in XRGB8888 with a pitch of width × 4 bytes. That was confirmed when the
first snapshot matched `grim`'s capture with a mean difference of **0.00**.
Reading through the PCI bus is slow, about 4.4 MB/s: a 640×240 region took
140 ms, so a full read samples at 7.2 frames a second. Reading every third
row triples that rate. *[Correction, 8 December 2026: the table below reads 7.2 frames a second for every row and 18.1 and 18.9 for every third row: 18.1 ÷ 7.2 = 2.5 and 18.9 ÷ 7.2 = 2.6 times, not three.]* The cursor stays found, because foot's block cursor is
about 20 rows tall and a glyph stroke is one or two rows.

<!-- form:g7 -->

!html(copal-ping-pong-postmortem/form/g7.html)

<!-- /form:g7 -->

*How a frame is scored.* A pixel is "dark" below 110 in green. Any place where
a solid 6×12 box of dark pixels fits, computed with an integral image, is a
cursor. Text strokes are too thin to hold the box. Positions closer than
12 px are one cursor. The cursor furthest along the text is "the cursor".
Steps from one frame to the next are counted as forward, held or backward,
and as wraps to the next line.

<!-- form:g8 -->

!html(copal-ping-pong-postmortem/form/g8.html)

<!-- /form:g8 -->

**A second cursor in the same frame is a ghost.** It is counted, and kept out
of the steps. A ghost that stays in one place across frames is a stale patch
on the screen. A ghost seen for a single frame can also be produced by the
read itself: line 1 of the region is read about 12 ms before line 2, so a line
wrap landing between the two reads shows both cursors at once. In the first
recording the scorer did not yet know about ghosts, and it scored such a frame
as a 65-character backward step (§IX.4).

<!-- form:g9 -->

!html(copal-ping-pong-postmortem/form/g9.html)

<!-- /form:g9 -->

<!-- form:b3 -->

!html(copal-ping-pong-postmortem/form/b3.html)

<!-- /form:b3 -->

| Run | Frames (rate) | Cursor found | Forward | Held | **Backward** | Ghost frames (longest in one place) |
|---|---|---|---|---|---|---|
| fix, 15:19 | 143 (7.2/s, every row) | 131 | 125 | 0 | **0** | 1 (1 frame: the read) |
| **fix, A/B, 15:45** | 361 (18.1/s, every 3rd row) | 354 | 321 | 27 | **0** | **0** |
| **stock, A/B, 15:46** | 379 (18.9/s, every 3rd row) | 375 | 289 | 36 | **44** (11.8 %) | **110** (61 frames, 3.25 s) |

`05-glass.sh ab` ran both halves of the A/B back to back. It recorded with the
fix, took the fix out, restarted the desktop (`hyprctl dispatch exit`; tty1
brought it back in 7 s), recorded stock, then put the fix back. The two
recordings are 48 s apart, under the same load: the fleet's census jobs had
resumed after the reboot, 20 of them, and the load average stood at 24.5 at
15:47.

<!-- form:g10 -->

!html(copal-ping-pong-postmortem/form/g10.html)

<!-- /form:g10 -->

**The backward steps are the bench's, to the character.** Of the 44, 38 are
exactly two characters and 6 are one. On the bench, 61 of 71 were two and 10
were one. At 20 characters a second, two characters is 100 ms: three frames
at Hyprland's ~30 frames a second, which is how old the buffer is when it
comes around again (§VI). *[Correction, 8 December 2026: on bosporus the overlay read 34 to 35 frames a second, and 18 to 19 frames were committed a second while typing (Section VIII), not about 30. Three frames is 3 ÷ 35 = 86 ms at the overlay's rate and 3 ÷ 19 = 158 ms to 3 ÷ 18 = 167 ms at the commit rate: 1.7, or 3.2 to 3.3, characters at 20 a second. The two-character step is measured; which rate sets the buffer's age is not shown here.]* The two machines have different kernel drivers,
different architectures and different ways of reaching the screen, and they
show the same two-character step. That is the signature of the cause they
share, in Hyprland.

<!-- form:g11 -->

!html(copal-ping-pong-postmortem/form/g11.html)

<!-- /form:g11 -->

**The ghosts are the stale patches.** In stock, three times, the old cursor
stayed at the end of a line after the typing had wrapped to the next one. The
longest stayed 3.25 s (61 frames). In those frames the cell at the end of the
line had been copied to the screen from a buffer that still held the cursor,
and nothing drew over it again for three seconds. This is the region "the
mouse repaired". The fix run has no ghost at all.

<!-- form:g12 -->

!html(copal-ping-pong-postmortem/form/g12.html)

<!-- /form:g12 -->

<!-- form:b4 -->

!html(copal-ping-pong-postmortem/form/b4.html)

<!-- /form:b4 -->

**What the author saw.** Watching the stock half, at 15:46: "It jumps around
about 1 word length constantly". In the frames, each jump is two characters
back, then forward four or five at once, as the newer buffer comes back around
(Fig. 2: "fox jumps", "fox jum", "jump", "jumps ov").

<!-- form:g13 -->

!html(copal-ping-pong-postmortem/form/g13.html)

<!-- /form:g13 -->

![Fig. 0](ping-pong/ab-slow.gif)

*Fig. 0. The two recordings played back at a quarter of real speed, 3 s of
each: stock above, fixed below, read from the card's VRAM. BACK marks a frame
whose cursor stood behind the frame before it. The real-time version, all
20 s, is `ping-pong/ab-realtime.gif`. A page with both, the frames and the
pseudocode is `ping-pong/index.html`.*

![Fig. 1](ping-pong/cursor-trace.svg)

*Fig. 1. The cursor on the glass, frame by frame, read from the Matrox's VRAM:
characters typed against time over the 3 s of the stock run with the most
backward steps, and the same stretch of the fix run. Ringed: a frame that
showed the cursor behind where the frame before had it. Stock: 11 in 55
frames. Fix: 0 in 51.*

![Fig. 2](ping-pong/frames.png)

*Fig. 2. Eight consecutive frames from the stock run, read out of the card's
memory: what the monitor was sent, 50–70 ms apart. Every third pixel row was
read, and the rows are repeated to restore the height. At 0.172 s the line
reads "fox jumps"; at 0.225 s the glass is back at "fox jum", two characters
behind; it catches up at 0.284 s and runs on.*

The figures are drawn from the recordings by `tools/lab/bosporus/figures.py`
(`figures.py STOCK.npz FIX.npz OUTDIR`). The animations are drawn by
`animate.py` (`animate.py OUT.gif [--slow 4] LABEL=RUN.npz ...`), which plays
each recording on its own clock, so the panels run in step.

<!-- form:g14 -->

!html(copal-ping-pong-postmortem/form/g14.html)

<!-- /form:g14 -->

## III. Versions

<!-- form:map3 -->

!html(copal-ping-pong-postmortem/form/map3.html)

<!-- /form:map3 -->

| Component | bench | bosporus | Fixed in |
|---|---|---|---|
| Hyprland | 0.54.3 | 0.54.3 | **0.57.0** (#16343, merged 27 Sep 2026) |
| aquamarine | 0.12.0 | 0.12.0 | not the cause |
| Mesa | 26.1.6, llvmpipe, LLVM 22.1.3 | 26.1.6, llvmpipe, LLVM 22.1.3 (24 threads) | not the cause |
| Kernel display driver | `virtio_gpu` | `mgag200` (G200eW, `102b:0532`), no render node | not the cause |
| Kernel | Alpine 3.24.3 aarch64 | Alpine 3.24.4, `linux-lts` 6.18.66 x86_64 | — |
| Copal | before 8891d5d | before 8891d5d | **8891d5d** (`copal glfinish`) |

<!-- form:s6 -->

!html(copal-ping-pong-postmortem/form/s6.html)

<!-- /form:s6 -->

All three of these must hold for the fault to appear:

1. Hyprland is older than 0.57;
2. the GL renderer is llvmpipe or softpipe;
3. Hyprland takes the implicit-sync branch, because EGL lacks
   `EGL_ANDROID_native_fence_sync`.

<!-- form:s7 -->

!html(copal-ping-pong-postmortem/form/s7.html)

<!-- /form:s7 -->

<!-- form:b5 -->

!html(copal-ping-pong-postmortem/form/b5.html)

<!-- /form:b5 -->

On bosporus, all three were checked directly. On the bench, the first two
were checked and the third was not (§X, item 4).

<!-- form:g15 -->

!html(copal-ping-pong-postmortem/form/g15.html)

<!-- /form:g15 -->

## IV. Timeline

<!-- form:map4 -->

!html(copal-ping-pong-postmortem/form/map4.html)

<!-- /form:map4 -->

| When | What |
|---|---|
| 2 Sep | The first visual debugging of the guest desktop leaves "partial refresh of the host window" open, as host-side |
| 27 Sep | Upstream: Hyprland #16343 detects software rendering from `GL_RENDERER` |
| 4 Nov | Copal installed on bosporus with Hyprland 0.54.3 |
| 30 Nov 08:14 | Bench: 38 screenshots seem to show typing going backwards; macOS's file naming explains them away |
| 30 Nov 09:28, 09:46 | Bench: two screen recordings show it for real, 53 and 71 backward steps; with no load, 8.6 % of steps |
| 30 Nov 10:04 | Bench: Hyprland moved to the host GPU through virgl: 0 backward steps in 1,368 frames. The mechanism is "not isolated" |
| 1 Dec | virgl in the installer, for UTM guests |
| 5 Dec, afternoon | bosporus: "horrendously bad ping-pong to an unusable visual state". No virgl possible: a display-only card |
| 5 Dec 13:5x | From a terminal: no render node, 24 `llvmpipe-N` threads in Hyprland, the log counted; Hyprland 0.54.3's source read; the `glFlush()` branch found |
| 5 Dec 13:58 | Stock typing test: 35 FPS, 28.3 ms a frame |
| 5 Dec 14:02 | The lab fix (`glFinish` preload) applied, desktop restarted remotely |
| 5 Dec 14:24–14:26 | The author: "Actually, the last test made it look fixed", "it might be perfect" |
| 5 Dec 14:41 | `copal glfinish` in the installer (8891d5d) |
| 5 Dec 15:16 | bosporus boots once with `iomem=relaxed`, so the card's memory can be read |
| 5 Dec 15:19 | Recorded from VRAM with the fix: 0 backward steps |
| 5 Dec 15:45–15:47 | Recorded from VRAM, A/B: fix 0 backward in 354 frames; stock 44 in 375, ghosts up to 3.25 s. The author, watching stock: "It jumps around about 1 word length constantly" |

<!-- form:s8 -->

!html(copal-ping-pong-postmortem/form/s8.html)

<!-- /form:s8 -->

## V. Diagnosis: How It Was Found

<!-- form:map5 -->

!html(copal-ping-pong-postmortem/form/map5.html)

<!-- /form:map5 -->

Each step below gives what was run, what it was looking for, and how its output
was read. The commands are in full in `bosporus-display-lab-report.md` §IV.

<!-- form:s9 -->

!html(copal-ping-pong-postmortem/form/s9.html)

<!-- /form:s9 -->

### A. The eyes, under a fixed load

Without a recording, the author's eyes were the instrument. A fixed load, and a
rating asked at the end of each run (0 clean … 3 unusable), made one run
comparable with the next. Every script in `~/copal-lab` writes its own log
through `tee`, so the assistant read each run over ssh as soon as it finished.

<!-- form:s10 -->

!html(copal-ping-pong-postmortem/form/s10.html)

<!-- /form:s10 -->

### B. Pictures that do and do not show it

| Picture | What it shows | Shows the ping-pong? |
|---|---|---|
| `grim` | what Hyprland drew. It renders a fresh frame and reads it back, which waits for the drawing | never |
| macOS screenshots of the UTM window | the host's picture, but named in save order within a second | appeared to, falsely |
| macOS screen recording | the host's picture, timestamped | yes, on the bench |
| bosporus VRAM through BAR0 | what the monitor is sent | yes: the only record from bare metal |

<!-- form:s11 -->

!html(copal-ping-pong-postmortem/form/s11.html)

<!-- /form:s11 -->

The first lesson of the fault: the compositor's own screenshot is the one
picture that can never show it.

<!-- form:g16 -->

!html(copal-ping-pong-postmortem/form/g16.html)

<!-- /form:g16 -->

### C. The log, counted

```sh
sed -E 's/^\[[^]]*\] ?//; s/[0-9]+ms/Nms/g; s/0x[0-9a-f]+/0xN/g' hyprland.log \
  | grep -E 'ERR|WARN|CRIT' | sort | uniq -c | sort -rn
```

<!-- form:s12 -->

!html(copal-ping-pong-postmortem/form/s12.html)

<!-- /form:s12 -->

The `sed` strips each line's timestamp and normalizes the numbers that differ
between repeats, so that `uniq -c` folds 176,524 lines into a handful of
counted messages. The refused commits (19 `Resource busy`) were too rare to
explain a fault seen on every line of typing. aquamarine's renderer retry, once
per commit, turned out to be a frame counter, not a cause.

<!-- form:g17 -->

!html(copal-ping-pong-postmortem/form/g17.html)

<!-- /form:g17 -->

### D. The renderer, from `/proc`

```sh
cat /proc/$(pgrep -x Hyprland)/task/*/comm | sed -E 's/-[0-9]+$/-N/' | sort | uniq -c
```

The result was `24 llvmpipe-N`. That proves llvmpipe is drawing, even though
the log never prints a `Renderer:` line.

<!-- form:s13 -->

!html(copal-ping-pong-postmortem/form/s13.html)

<!-- /form:s13 -->

### E. The source

Hyprland 0.54.3, `src/render/Renderer.cpp`, `endRender()`:

```cpp
if (!g_pHyprOpenGL->explicitSyncSupported()) {
    if ((isNvidia() && *PNVIDIAANTIFLICKER) || isSoftware())
        glFinish();
    else
        glFlush(); // mark an implicit sync point
```

`isSoftware()` is set in the constructor from `drmGetVersion(fd)->name`, the
kernel driver, tested for "llvmpipe", "softpipe" or "Software Rasterizer". No
kernel driver has such a name, so the test never matches and llvmpipe gets
`glFlush()`. Hyprland main replaces the test with `glGetString(GL_RENDERER)`:
"KMS can be display-only; classify the active GL renderer instead of the DRM
driver".

<!-- form:s14 -->

!html(copal-ping-pong-postmortem/form/s14.html)

<!-- /form:s14 -->

### F. Confirming the branch on the machine

```sh
nm -D /usr/bin/Hyprland | grep -E ' gl(Flush|Finish)$'   # U glFinish, U glFlush: imported, so a preload can replace them
./egl-ext                                                # native_fence_sync=no: explicitSyncSupported() is false
```

<!-- form:s15 -->

!html(copal-ping-pong-postmortem/form/s15.html)

<!-- /form:s15 -->

### G. The glass

The kernel refused the first VRAM read with `mmap: Invalid argument`. Alpine's
kernel has `CONFIG_IO_STRICT_DEVMEM=y`, and `mgag200` holds the BAR busy
(`/proc/iomem`: `mgadrmfb_vram`). The parameter `iomem=relaxed` lifts that for
one boot. `06-diag-boot.sh once` added a separate GRUB entry with it and set
GRUB to choose that entry once. A `local.d` script deleted the one-time file on
arrival, so the following boot is normal again.

<!-- form:s16 -->

!html(copal-ping-pong-postmortem/form/s16.html)

<!-- /form:s16 -->

## VI. Root Cause

<!-- form:map6 -->

!html(copal-ping-pong-postmortem/form/map6.html)

<!-- /form:map6 -->

In outline, what Hyprland 0.54.3 does with every frame:

```
at start:
    # "mgag200" on bosporus, "virtio_gpu" on the bench
    software = drm_driver_name() contains
        "llvmpipe" | "softpipe" | "Software Rasterizer"
    # so: always false

every frame:
    draw(frame n) into buffer B
        # llvmpipe queues it on 24 threads
    if not explicit_sync:   # no EGL_ANDROID_native_fence_sync
        if software:
            glFinish()      # wait until B is drawn: never taken
        else:
            glFlush()       # send the work, return at once
    commit(B, damage)
        # mgag200 copies the damage to VRAM now.
        # Undrawn rows still hold frame n-3: the ping-pong.
        # A cell copied stale stays stale: the ghost.
```

<!-- form:g18 -->

!html(copal-ping-pong-postmortem/form/g18.html)

<!-- /form:g18 -->

Step by step:

1. Hyprland draws frame *n* into a buffer that last held an older frame:
   *n−3* on bosporus, whose swapchain holds three GBM buffers.
2. `glFlush()` hands the frame to llvmpipe's threads and returns at once.
3. Hyprland commits the buffer to KMS with the frame's damage rectangles.
4. The display driver copies those rectangles toward the screen immediately:
   `mgag200` from system memory to VRAM, `virtio_gpu` to the host. The copy
   races the threads still drawing. Wherever they have not yet written, the
   buffer still holds frame *n−3*.
5. The screen shows a mixture of now and three frames ago; on the next frame,
   the next mixture. At 20 characters a second and about 30 frames a second,
   three frames is 100 ms, or two characters: the bench recording's step.
6. Hyprland counts the damage as delivered. A rectangle copied stale stays
   stale until something damages it again. The software cursor passing over
   it damages it, which is why **the mouse repaired the screen**.

<!-- form:s17 -->

!html(copal-ping-pong-postmortem/form/s17.html)

<!-- /form:s17 -->

<!-- form:b6 -->

!html(copal-ping-pong-postmortem/form/b6.html)

<!-- /form:b6 -->

The cause was found by reading the source, not by elimination. The earlier
hypotheses each fitted part of the evidence:

- the UTM host (2 Sep);
- aquamarine's buffers flipped out of order, or UTM showing the buffer just
  flipped away from (30 Nov).

<!-- form:g19 -->

!html(copal-ping-pong-postmortem/form/g19.html)

<!-- /form:g19 -->

Neither was tested to the end. The bare-metal case ruled out the first; the
source made the second unnecessary. Neither explained why the stale picture
was always about 100 ms old. The buffer reuse in step 1 does: on bosporus a
buffer comes back every third frame. The bench's buffer count was not read
(§X, item 4).

<!-- form:g20 -->

!html(copal-ping-pong-postmortem/form/g20.html)

<!-- /form:g20 -->

## VII. Resolution

<!-- form:map7 -->

!html(copal-ping-pong-postmortem/form/map7.html)

<!-- /form:map7 -->

<!-- form:s18 -->

!html(copal-ping-pong-postmortem/form/s18.html)

<!-- /form:s18 -->

### A. The bench: virgl (30 November)

Hyprland was moved to the host GPU through a virgl build of Mesa. This removed
llvmpipe from the path, and with it the race: 0 backward steps in 1,368 frames,
render time from 22.4 to 2.8 ms. It was the right fix for a VM, and it remains
the better one there, because it is also eight times faster. It explained
nothing about the cause, which is why the server had nowhere to go.

<!-- form:s19 -->

!html(copal-ping-pong-postmortem/form/s19.html)

<!-- /form:s19 -->

### B. bosporus, by hand (5 December, 14:02)

`~/copal-lab/03-fix.sh apply` built a library whose `glFlush()` calls
`glFinish()`, and preloaded it into the tty1 desktop only. Hyprland's
`local.conf` cleared `LD_PRELOAD` for the programs the desktop starts. The
desktop was restarted over ssh with `hyprctl dispatch exit` once no window was
open.

<!-- form:s20 -->

!html(copal-ping-pong-postmortem/form/s20.html)

<!-- /form:s20 -->

### C. The installer: `copal glfinish` (5 December, 8891d5d)

In outline, what changes:

```
# copal-glfinish.so, preloaded into Hyprland only
glFlush():
    if this thread's GL context is new:
        soft = glGetString(GL_RENDERER) contains
            "llvmpipe" | "softpipe" | "Software Rasterizer"
    if soft:
        real glFinish()   # every row of B is frame n before the commit
    else:
        real glFlush()    # a real GPU: unchanged

on load, in a process named Hyprland:
    remove itself from LD_PRELOAD   # the apps it starts run without it

# copal-session
if built and hyprland < 0.57 and not COPAL_NO_GLFINISH:
    exec dbus-run-session env LD_PRELOAD=copal-glfinish.so Hyprland

# Hyprland 0.57.0 (#16343): the same test, inside Hyprland
software = glGetString(GL_RENDERER) contains "llvmpipe" | ...
```

<!-- form:g21 -->

!html(copal-ping-pong-postmortem/form/g21.html)

<!-- /form:g21 -->

- **The library** applies upstream's own test. On each GL context it asks
  `GL_RENDERER` once. On llvmpipe, softpipe or "Software Rasterizer" its
  `glFlush()` calls `glFinish()`; on a real GPU it calls the real `glFlush()`.
- **Inside a process named Hyprland**, it removes itself from `LD_PRELOAD`, so
  the terminal, the bar and every program after them run without it.
- **`copal-session`** preloads it into Hyprland alone (after
  `dbus-run-session`), and only while apk says Hyprland is older than 0.57.
  `COPAL_NO_GLFINISH=1` starts the desktop without it.
- **Stage 17** builds it only where every card is display-only or virtual, and
  quietly does nothing elsewhere.
- **`copal glfinish`** reports Hyprland's version, the cards, the render node,
  the library, and whether the running desktop has it loaded.

<!-- form:s21 -->

!html(copal-ping-pong-postmortem/form/s21.html)

<!-- /form:s21 -->

### D. Upstream

Hyprland 0.57.0 waits by itself. When Alpine ships it, `copal-session` stops
preloading the library and stage 17 stops building it, with no change to
Copal.

<!-- form:s22 -->

!html(copal-ping-pong-postmortem/form/s22.html)

<!-- /form:s22 -->

## VIII. Verification

<!-- form:map8 -->

!html(copal-ping-pong-postmortem/form/map8.html)

<!-- /form:map8 -->

| Test | Result |
|---|---|
| The author's eyes, 20 cps typing | stock: "horrendously bad"; with the fix: "made it look fixed", "it might be perfect" |
| Hyprland's overlay at equal load (17 census jobs) | stock 35 FPS / 28.3 ms; with the fix 34–35 FPS / 28.5–28.9 ms: no cost |
| Frames committed while typing | 18–19 a second in every configuration: the compositor keeps up |
| The library, with a spy library behind it | `glFlush` on llvmpipe reaches Mesa as `glFinish`; without it, as `glFlush`; Hyprland drops it from `LD_PRELOAD`, its launcher keeps it |
| VRAM recording, fix | 0 backward in 143 frames; 1 single-frame ghost, from the read |
| VRAM recording, A/B at equal load | fix: 0 backward, 0 ghosts in 354 frames. Stock: 44 backward (38 of exactly two characters), 110 ghost frames, the longest 3.25 s |

*[Correction, 8 December 2026: in Typing That Runs Backwards on a Server's Console, Section VI.B, the stock run of 13:58 had about 20 census jobs, load 14.7 at 13:53; the 17 census jobs were the fix's runs at 14:35 and 14:36, whose load rose from 12.9 to 16.4 and from 18.4 to 19.7.]*

<!-- form:s23 -->

!html(copal-ping-pong-postmortem/form/s23.html)

<!-- /form:s23 -->

## IX. What Went Wrong in the Investigation

<!-- form:map9 -->

!html(copal-ping-pong-postmortem/form/map9.html)

<!-- /form:map9 -->

1. **Five days with a cure and no cause.** The bench was cured by virgl on
   30 November. Because the cure worked, the question "why are the old frames
   three frames old" was left open. Answering it then would have given every
   machine without a GPU its fix five days sooner.
2. **The wrong suspect, twice.** First UTM, then the page-flip path. Both
   suspects sat between Hyprland and the screen, while the fault was inside
   Hyprland, one call before the commit. `grim` being clean pointed away from
   Hyprland, but `grim` cannot show this fault at all (§V.B).
3. **A claim of speed, withdrawn.** After the first run with the fix (74 FPS,
   13.4 ms), the assistant told the author the fix made the desktop faster.
   Later runs at a recorded load gave 31, 20, 34 and 35 FPS, against
   stock's 35. The load from the fleet's census jobs on the same 24 threads
   decides the frame rate; the fix does not. `02-typing.sh` now records the load and
   the job count with every run. *[Correction, 8 December 2026: in Typing That Runs Backwards on a Server's Console, Section VI.B, the load of the 31 and 20 FPS runs (14:24 and 14:26) is marked not recorded; only the 34 and 35 FPS runs (14:35 and 14:36) were at a recorded load, 17 census jobs.]*
4. **A scorer that saw a ghost as a jump.** The first VRAM recording reported
   one backward step of 65 characters. That frame held two cursors, the old
   one at the end of line 1 and the new one at the start of line 2. The
   scorer took the top-most and the left-most dark box separately, so it
   combined the line of one cursor with the column of the other. It now finds
   every cursor, follows the newest, and counts ghosts and how long they stay.
5. **Pasted commands eaten by prompts.** Several commands pasted as one block
   into the ssh session were swallowed: a rating prompt took the next command
   as its answer, and `doas` discarded the rest. One run's rating reads
   `~/copal-lab/04-disks.sh`, and another reads 3 ("unusable") beside the note
   "it might be perfect". Prompts now drop typed-ahead input, accept only valid
   answers and spell out the scale. Instructions are given one command at a
   time.
6. **The same mistake in Copal.** Copal's `hyprland.conf` turns color
   management off on llvmpipe by looking for a `Renderer:` line in the log.
   On bare metal that line never appears, so the test never fires. That is
   Hyprland's error in another form: deciding about the renderer from
   something other than the renderer.

<!-- form:s24 -->

!html(copal-ping-pong-postmortem/form/s24.html)

<!-- /form:s24 -->

## X. Action Items

<!-- form:map10 -->

!html(copal-ping-pong-postmortem/form/map10.html)

<!-- /form:map10 -->

| # | Item | State |
|---|---|---|
| 1 | `copal glfinish` in the installer | done, 8891d5d |
| 2 | bosporus: replace the lab preload with the installer's (`doas copal -U`, stage 17, `03-fix.sh revert`) | open |
| 3 | Stock A/B recording from VRAM, and its figures in §II.C | done, 15:47 |
| 4 | The bench without virgl: confirm the same branch (EGL fence extensions) and the cure with `copal glfinish` | open |
| 5 | Copal's color-management switch: test the renderer (`llvmpipe-N` threads, or `GL_RENDERER`), not the log | open |
| 6 | aquamarine: report the renderer retry on every commit on a display-only card (five log lines a frame, 28 MB in 17 h, in RAM) | open |
| 7 | Remove the `iomem=relaxed` entry when recording is done: `06-diag-boot.sh remove` | open |
| 8 | When Alpine ships Hyprland ≥ 0.57: confirm the library steps aside, then delete it from the installer | waiting on Alpine |

<!-- form:s25 -->

!html(copal-ping-pong-postmortem/form/s25.html)

<!-- /form:s25 -->

<!-- form:data -->

## Test Data and Simulations

Every recording ran under one load: a terminal typing "the quick brown fox jumps over the lazy dog 0123456789 " at 20 characters a second (typer.sh). On the bench, on 30 November, a macOS screen recording of the UTM window, at about 57 frames a second, was cut into frames, and the cursor was found in each by eroding the image down to its one solid block. On bosporus, on 5 December, glass.py mapped the Matrox's 16 MiB of video memory through PCI BAR0 and read a 640 by 240 region of the typing window, every row at 7.2 frames a second or every third row at 18.1 and 18.9. A frame's cursor is any place a solid 6 by 12 box of pixels darker than 110 in green fits; a second cursor in the same frame is a ghost; each step from one frame to the next is counted as forward, held or backward. The two halves of the A/B were recorded 48 s apart, with 20 census jobs running. Hyprland's own overlay gave the frames a second and the milliseconds a frame.

| Recording | Machine | Frames | Backward steps | Of exactly two characters | Ghost frames (longest in one place) |
|---|---|---|---|---|---|
| macOS recording, 30 Nov | bench, llvmpipe | 826 steps | 71 | 61 | — |
| after virgl, 30 Nov 10:04 | bench, virgl | 1,368 | 0 | — | — |
| VRAM, fix, 15:19 | bosporus | 143 (7.2/s, every row) | 0 | — | 1 (1 frame: the read) |
| VRAM, fix, A/B, 15:45 | bosporus | 361 (18.1/s, every 3rd row) | 0 | — | 0 |
| VRAM, stock, A/B, 15:46 | bosporus | 379 (18.9/s, every 3rd row) | 44 (11.8 %) | 38 | 110 (61 frames, 3.25 s) |

!html(copal-ping-pong-postmortem/form/data.html)

Neither chart is a simulation: both are a replay of the measured numbers in the table above and in Section II.C, drawn again as bars. The report runs no model forward; its one relation, a step back of s = c × Δt characters at c = 20 characters a second, is checked against the measured steps, not simulated.

<!-- /form:data -->

## XI. References

<!-- form:map11 -->

!html(copal-ping-pong-postmortem/form/map11.html)

<!-- /form:map11 -->

1. hyprwm/Hyprland PR #16343, "render: detect software rendering from the GL renderer", merged 27 Sep 2026, first in v0.57.0. <https://github.com/hyprwm/Hyprland/pull/16343>
2. Hyprland v0.54.3, `src/render/Renderer.cpp`: `CHyprRenderer::CHyprRenderer()` and `endRender()`. <https://github.com/hyprwm/Hyprland/blob/v0.54.3/src/render/Renderer.cpp>
3. Copal, `docs/display-refresh-lab-report.md` §IV.F: the bench recording.
4. Copal, `docs/virgl-hyprland-lab-report.md`: the bench cure.
5. Copal, `docs/bosporus-display-lab-report.md`: the discovery on bosporus, command by command.
6. Copal, `tools/copal-glfinish`, `tools/lab/bosporus/` (`glass.py`, `05-glass.sh`, `06-diag-boot.sh`).
7. Linux, `drivers/pci/pci-sysfs.c` `pci_mmap_resource()`; `CONFIG_IO_STRICT_DEVMEM`, `iomem=relaxed`.
