# Typing That Runs Backwards on a Server's Console: Finding, From a Terminal, Why Hyprland Shows Old Frames on a Matrox G200eW, and Fixing It

*Paul Richeson · Lab Report — IEEE Format · 5 December 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

*Copal Linux on bosporus, a Super Micro X8DT3 dual-Xeon server whose only
display is the baseboard management controller's Matrox G200eW.
5 December 2026. An exploratory session: the author at the server's VGA
monitor and at an ssh terminal on the iMac, an AI coding assistant (Claude)
in a second ssh terminal on the same machine. Follows
`docs/display-refresh-lab-report.md`,
which first recorded the "ping-pong" on the UTM bench, and
`docs/virgl-hyprland-lab-report.md`, which cured it there by moving off
llvmpipe; neither cure is open to a card with no 3D engine.*

<!-- form:g1 -->

!html(copal-bosporus-display/form/g1.html)

<!-- /form:g1 -->

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-bosporus-display/form/seal.html)

**TL;DR.** Hyprland 0.54.3 decides whether it draws in software by the kernel driver's name, which on bosporus is mgag200, so it calls glFlush where it means glFinish and hands the card a buffer llvmpipe is still drawing. A 30-line preloaded library that finishes each frame first restored the order at the same 34 to 35 FPS; read from the card's memory, the glass showed 44 backward steps stock and 0 with the fix.

**Question.** Why does Hyprland show old frames on bosporus's Matrox G200eW, a card with no 3D engine, and how can that be found and fixed from a terminal?

**Summary.** On bosporus, a Super Micro X8DT3 whose only display is the BMC's Matrox G200eW, typed text ran backwards and forwards and patches of the screen stayed stale. The card has no 3D engine and no render node, so Mesa's llvmpipe draws every frame on the CPU, with 24 rasterizer threads inside Hyprland 0.54.3. Read-only discovery from a terminal (a compositor log of 176,524 lines, /proc, nm, and the sources of Hyprland 0.54.3 and aquamarine 0.12.0) found the cause in Hyprland itself: it calls glFinish() before a commit on a software renderer, but it decides "software" from the kernel DRM driver's name, here mgag200, so it calls glFlush(), which returns while llvmpipe is still drawing. mgag200 then copies the damaged rectangles of a buffer that still holds the frame drawn into it two or three frames earlier. Upstream fixed the test on 27 September 2026, first in Hyprland 0.57.0; Alpine 3.24 ships 0.54.3. A 30-line preloaded library whose glFlush() calls glFinish() restored the order: under the fleet's load it ran at 34 and 35 FPS and 28.92 and 28.54 ms a frame, against stock's 35 FPS and 28.30 ms. It is now in the installer as copal glfinish. A recording read from the card's VRAM on a diagnostic boot with iomem=relaxed counted 44 backward steps in 379 frames stock, 38 of exactly two characters, and 0 in 361 frames with the fix. The session also found aquamarine retrying a GPU renderer on every frame, five error lines a frame, and that twelveQuad is not ZFS but btrfs, built from twelve 8 TB drives, nine of them in bosporus and a tenth, on PHY 6, dropped by the SAS controller.

!html(copal-bosporus-display/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later work of the same day carried this report forward. *The Ping-Pong*, the post-mortem written that evening, gathers this report with *The Display That Does Not Finish Drawing* and *Giving Hyprland the Host's GPU*. It counts Section VII's recording over the frames in which the cursor was found, 0 backward steps in 354 with the fix and 44 in 375 stock, adds a first recording with the fix at 15:19, 0 backward steps in 143 frames, and finds bosporus's step back to be the bench's to the character: 38 of 44 here and 61 of 71 there are two characters long. Its action items leave open what Section X prescribes and what Section VIII found: moving bosporus from the lab's preload to the installer's copal glfinish, removing the iomem=relaxed entry, confirming the bench without virgl, a renderer test for Copal's color-management switch, a report of aquamarine's retry upstream, and deleting the library once Alpine ships Hyprland 0.57. *Screen Capture on a Server Console* (docs/screen-capture-tools.md), of the same evening, replaced glass.py's Python reader, 4.4 MB/s, with vramcap, a threaded C reader of the Matrox's memory, at up to 9.5 MB/s, about 3 full frames a second. No later report records 07-btrfs.sh's verdict on twelveQuad.

<!-- /form:update -->

**Abstract.** On bosporus the Copal desktop was, in the author's words, "horrendously bad
ping-pong to an unusable visual state": typed text ran backwards and forwards, and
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
diagnostic boot entry with `iomem=relaxed` was prepared for it (§VII). *[Correction, 8 December 2026: Section VII records that the recording was then made, at 15:45 on that diagnostic boot: with the fix, 0 backward steps in 361 frames; stock, 44 in 379, 38 of them exactly two characters.]* This
report also records how each command was chosen and how its output was read.

<!-- form:g2 -->

!html(copal-bosporus-display/form/g2.html)

<!-- /form:g2 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** A screen is like a flip book: the computer draws a new page many times a second. This big computer, bosporus, has no drawing helper, so its main chip draws every page, with many little workers painting at once. The program that runs the desktop is meant to wait until the workers finish a page before it hands that page to the screen. But to decide whether to wait, it reads the name of the screen's plug, not the name of the painter, so it never waits. The screen gets a page that is part new and part old, and the letters you type seem to jump back and forth. A tiny helper that says "wait until the page is done" fixed it, and the desktop is just as fast as before. (Figs. P1 and P2.)

!html(copal-bosporus-display/form/pass1.html)

**For everyone.** bosporus is a Super Micro server in orrery's fleet. Its only display is a Matrox G200eW on the board's management controller, a card that can show a picture but cannot draw one, so Mesa's llvmpipe draws every frame on the CPU, beside 17 to 20 of the fleet's census jobs. The author sat at the monitor and ran scripts that keep their own logs; the AI assistant read those logs, the compositor's log and /proc over ssh, and the sources from GitHub. The trail led to one test in Hyprland, the compositor: it waits for a software renderer to finish a frame only if the kernel driver's name says llvmpipe, and here the name is mgag200. A preloaded library that waits fixed it at the same frame rate, and it is now in Copal's installer as copal glfinish. A recording read from the card's own memory confirmed it. (Figs. P3 and P4.)

!html(copal-bosporus-display/form/pass2.html)

**For the engineer.** Hyprland 0.54.3's endRender() takes its implicit-sync branch, with no EGL_ANDROID_native_fence_sync; on a card that is not NVIDIA it calls glFinish() only if S is true, where S, its m_software flag, is set when the DRM driver's name, from drmGetVersion(), has llvmpipe, softpipe or Software Rasterizer. Here it is mgag200, so S is false, and glFlush() returns while llvmpipe's 24 threads still write. aquamarine commits buffer B with its FB_DAMAGE_CLIPS, and mgag200 copies those rectangles to VRAM at once. With N = 3 buffers, B last held frame n − N, n being the frame drawn, so the glass mixes frames n and n − 3. On the bench, a step back of s = 2 characters at w = 20 a second lasts s ÷ w = 100 ms, about 3 frames at 31 FPS. The preloaded glFlush() calls glFinish(); frame time stays near 1000 ÷ F milliseconds, F being frames a second: 28.54 ms at F = 35. (Figs. P5 and P6.)

!html(copal-bosporus-display/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-bosporus-display/form/map1.html)

<!-- /form:map1 -->

1. Find why the bosporus desktop shows old frames, from a terminal, without a
   camera, on bare metal where the bench's virgl cure does not apply.
2. Fix it, reversibly, on bosporus; then in the installer, for every Copal
   machine that draws its desktop on the CPU.
3. Work as a pair: the author runs scripts at the machine and watches its
   monitor; every script logs its output for the assistant to read.
4. Write down each discovery command, what it was looking for, and how its
   text was parsed.

<!-- form:s1 -->

!html(copal-bosporus-display/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-bosporus-display/form/map2.html)

<!-- /form:map2 -->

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

<!-- form:s2 -->

!html(copal-bosporus-display/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-bosporus-display/form/map3.html)

<!-- /form:map3 -->

<!-- form:s3 -->

!html(copal-bosporus-display/form/s3.html)

<!-- /form:s3 -->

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

<!-- form:s4 -->

!html(copal-bosporus-display/form/s4.html)

<!-- /form:s4 -->

Three helpers make a log read like a notebook: `step` names the question,
`why` says what the command is looking for, and `run` prints the command
before its indented output. A script that needs root asks `doas` once and
re-executes itself under it inside the user's tee, so the log stays the
user's file.

<!-- form:g3 -->

!html(copal-bosporus-display/form/g3.html)

<!-- /form:g3 -->

| Script | What it does | Root |
|---|---|---|
| `01-probe.sh` | the display path, card to compositor; changes nothing | no |
| `02-typing.sh` | a window types 20 characters/s for 30 s; counts commits and CPU; 8 s of Hyprland's overlay saved by `grim`; asks the viewer for a rating | no |
| `03-fix.sh` | `status`, `apply [finish\|serial]`, `revert` | no |
| `04-disks.sh` | the 8 TB drives, read only | doas |
| `05-glass.sh` | records the card's VRAM while a window types; `ab` records with and without the fix | doas |
| `06-diag-boot.sh` | the `iomem=relaxed` boot entry: `add`, `once`, `remove` | doas |

<!-- form:b1 -->

!html(copal-bosporus-display/form/b1.html)

<!-- /form:b1 -->

*A lesson of the session.* The author pasted several commands at once into the
ssh terminal. A rating prompt read the next pasted line as its answer, so
`03-fix.sh apply` became a rating and was never run, and `doas`'s password
prompt discarded the rest. Since then, prompts drop pasted-ahead input and say
so (`ask_tty` in `lab.sh`), accept only valid answers, and instructions are
given one command at a time.

<!-- form:g4 -->

!html(copal-bosporus-display/form/g4.html)

<!-- /form:g4 -->

### B. Reading Hyprland's overlay from a picture

`debug:overlay` draws FPS, frame time and render time in white over whatever
is behind it, here the light terminal theme. `grim` keeps the corner; the text
is recovered by keeping only near-white pixels and enlarging (Python, PIL):
`g.point(lambda v: 0 if v > 235 else 255)`. The FPS figure is colored and is
read from a crop of the original. One anim-tick figure was read as the
reciprocal of its TPS where a digit was unclear.

<!-- form:s5 -->

!html(copal-bosporus-display/form/s5.html)

<!-- /form:s5 -->

### C. The eyes

Nothing on bare metal records what reached the glass: `grim` asks the
compositor, which always has the right picture. So the judge is the author at
the monitor, during a fixed load: the same 20 characters a second as the
bench, so a backward step is the fault and not the typist.

<!-- form:s6 -->

!html(copal-bosporus-display/form/s6.html)

<!-- /form:s6 -->

## IV. Discovery: Commands, Intentions, Parsing

<!-- form:map4 -->

!html(copal-bosporus-display/form/map4.html)

<!-- /form:map4 -->

Each entry gives the command, what it was looking for, and how the answer was
read.

<!-- form:s7 -->

!html(copal-bosporus-display/form/s7.html)

<!-- /form:s7 -->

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

<!-- form:s8 -->

!html(copal-bosporus-display/form/s8.html)

<!-- /form:s8 -->

### B. Finding the session from outside it

```sh
pgrep -x Hyprland; tr '\0' '\n' < /proc/4123/environ | grep -E 'XDG|WAYLAND|HYPR|AQ_|LIBGL|LD_'
```

*Looking for:* where the compositor keeps its socket and log; `/run/user/1000`
did not exist. *Read:* `XDG_RUNTIME_DIR=/tmp/xdg-runtime-1000`, Copal's own
choice without elogind (`copal-session`). That gives `hyprctl` its instance
(`HYPRLAND_INSTANCE_SIGNATURE=$(ls /tmp/xdg-runtime-1000/hypr/)`) and the log.
No `LD_*`, `LIBGL_*` or `AQ_*` variable was set.

<!-- form:s9 -->

!html(copal-bosporus-display/form/s9.html)

<!-- /form:s9 -->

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

<!-- form:s10 -->

!html(copal-bosporus-display/form/s10.html)

<!-- /form:s10 -->

Hyprland's own lines stop at start-up (`debug:disable_logs = 1`), but
aquamarine's are written regardless, which is why the log grows. The
`applyCommit` line comes once per committed frame (§IV.E), so its count is a
frame counter: `02-typing.sh` uses it to count commits. The refused commits
(19 `Resource busy`, 1 page-flip) are too rare to explain a fault seen on
every line of typing. Also absent: a `Renderer:` line.

<!-- form:g5 -->

!html(copal-bosporus-display/form/g5.html)

<!-- /form:g5 -->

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

<!-- form:s11 -->

!html(copal-bosporus-display/form/s11.html)

<!-- /form:s11 -->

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

<!-- form:s12 -->

!html(copal-bosporus-display/form/s12.html)

<!-- /form:s12 -->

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

<!-- form:s13 -->

!html(copal-bosporus-display/form/s13.html)

<!-- /form:s13 -->

There is no `EGL_ANDROID_native_fence_sync`, so `explicitSyncSupported()` is
false, the implicit branch runs, and it calls `glFlush()`. Both symbols are
imported through the PLT, so a preloaded `glFlush` replaces Hyprland's.

<!-- form:g6 -->

!html(copal-bosporus-display/form/g6.html)

<!-- /form:g6 -->

<!-- form:b2 -->

!html(copal-bosporus-display/form/b2.html)

<!-- /form:b2 -->

Upstream: Hyprland main's `GLRenderer.cpp` now reads, "KMS can be
display-only; classify the active GL renderer instead of the DRM driver", and
tests `glGetString(GL_RENDERER)`. That is PR #16343, merged 27 September 2026.
Its author found it on Apple M3 machines running `simpledrm`, with "screen
tearing and incomplete renderings". `gh api …/compare/v0.57.0...4bb6844b0`
says `behind`, so the fix is in 0.57.0; against v0.56.0 it is `ahead`, so it
is not there.

<!-- form:g7 -->

!html(copal-bosporus-display/form/g7.html)

<!-- /form:g7 -->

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

<!-- form:s14 -->

!html(copal-bosporus-display/form/s14.html)

<!-- /form:s14 -->

<!-- form:b3 -->

!html(copal-bosporus-display/form/b3.html)

<!-- /form:b3 -->

The bench's recording fits the same mechanism. Its ping-pong alternated
between two pictures about two characters apart, roughly 100 ms at 20
characters a second, three frames at 31 FPS. virgl cured it because it removed
llvmpipe, not because of a difference in buffers. The earlier reports' open
question (`virgl-hyprland-lab-report.md` §IV.C: "the mechanism was not
isolated") is answered here.

<!-- form:g8 -->

!html(copal-bosporus-display/form/g8.html)

<!-- /form:g8 -->

`grim` showed nothing wrong at any point (bar, wallpaper and clock all
whole): it renders a fresh frame for the screenshot and reads its pixels back,
which waits for the drawing to finish.

<!-- form:g9 -->

!html(copal-bosporus-display/form/g9.html)

<!-- /form:g9 -->

## V. The Fix

<!-- form:map5 -->

!html(copal-bosporus-display/form/map5.html)

<!-- /form:map5 -->

<!-- form:s15 -->

!html(copal-bosporus-display/form/s15.html)

<!-- /form:s15 -->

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

<!-- form:g10 -->

!html(copal-bosporus-display/form/g10.html)

<!-- /form:g10 -->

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

<!-- form:s16 -->

!html(copal-bosporus-display/form/s16.html)

<!-- /form:s16 -->

<!-- form:g11 -->

!html(copal-bosporus-display/form/g11.html)

<!-- /form:g11 -->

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

<!-- form:s17 -->

!html(copal-bosporus-display/form/s17.html)

<!-- /form:s17 -->

<!-- form:g12 -->

!html(copal-bosporus-display/form/g12.html)

<!-- /form:g12 -->

<!-- form:b4 -->

!html(copal-bosporus-display/form/b4.html)

<!-- /form:b4 -->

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

<!-- form:g13 -->

!html(copal-bosporus-display/form/g13.html)

<!-- /form:g13 -->

## VI. Results

<!-- form:map6 -->

!html(copal-bosporus-display/form/map6.html)

<!-- /form:map6 -->

<!-- form:s18 -->

!html(copal-bosporus-display/form/s18.html)

<!-- /form:s18 -->

### A. What the author saw

Stock is the state the session began from, "horrendously bad ping-pong to
an unusable visual state". The stock run of `02-typing.sh` recorded no rating
because of the paste (§III.A). With the fix:

- After the 14:24 run: "Actually, the last test made it look fixed."
- The 14:26 run's note: "it might be perfect." Its rating field reads 3
  ("unusable") on the 0-is-clean scale. The note and the message say the
  opposite, so the 3 is taken as the scale misread. The prompt now spells the
  scale out and refuses anything but 0–3.

<!-- form:s19 -->

!html(copal-bosporus-display/form/s19.html)

<!-- /form:s19 -->

<!-- form:g14 -->

!html(copal-bosporus-display/form/g14.html)

<!-- /form:g14 -->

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

<!-- form:s20 -->

!html(copal-bosporus-display/form/s20.html)

<!-- /form:s20 -->

*Reading:* under the fleet's load (14:35, 14:36), the fix runs at the stock
run's 35 FPS and 28 ms. The fix corrects the order; it neither costs nor buys
speed. The 74 FPS run at 14:02 was an outlier at an unrecorded load, most
likely a gap between fleet jobs. The 20 FPS run had a single long stall
(frame-time variance 130 ms). Neither is a property of the fix, and the
first, reported to the author at the time as "faster", is withdrawn. The
commit rate tracks the typing (18–19 frames a second for 20 characters) in
every configuration: the compositor keeps up. `02-typing.sh` now records the
load and the job count with every run.

<!-- form:g15 -->

!html(copal-bosporus-display/form/g15.html)

<!-- /form:g15 -->

## VII. A Recording From Inside the Machine

<!-- form:map7 -->

!html(copal-bosporus-display/form/map7.html)

<!-- /form:map7 -->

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

<!-- form:s21 -->

!html(copal-bosporus-display/form/s21.html)

<!-- /form:s21 -->

The first attempt failed: `mmap: [Errno 22] Invalid argument`. The kernel
config explains it:

```sh
grep -E 'STRICT_DEVMEM' /boot/config-6.18.66-0-lts   # CONFIG_STRICT_DEVMEM=y, CONFIG_IO_STRICT_DEVMEM=y
grep -i mga /proc/iomem                              # mgadrmfb_vram, mgadrmfb_mmio
```

<!-- form:g16 -->

!html(copal-bosporus-display/form/g16.html)

<!-- /form:g16 -->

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

<!-- form:g17 -->

!html(copal-bosporus-display/form/g17.html)

<!-- /form:g17 -->

<!-- form:g18 -->

!html(copal-bosporus-display/form/g18.html)

<!-- /form:g18 -->

<!-- form:b5 -->

!html(copal-bosporus-display/form/b5.html)

<!-- /form:b5 -->

`05-glass.sh ab` then records with the fix, takes it out, restarts the
desktop, records stock, puts it back and restarts again. It ran at 15:45 on
the diagnostic boot. The first full snapshot matched `grim` with a mean
difference of 0.00, so the method holds. Reading every third row gave about
18 frames a second:

| Run | Frames | Backward steps | Frames with a ghost cursor |
|---|---|---|---|
| fix | 361 | **0** | 0 |
| stock | 379 | **44** (38 of exactly two characters) | 110, one ghost staying 3.25 s |

<!-- form:g19 -->

!html(copal-bosporus-display/form/g19.html)

<!-- /form:g19 -->

The author, watching the stock half: "It jumps around about 1 word length,
constantly." The figures, the frames and the analysis are in
`docs/ping-pong-postmortem-lab-report.md` §II.C.

<!-- form:g20 -->

!html(copal-bosporus-display/form/g20.html)

<!-- /form:g20 -->

## VIII. Other Findings

<!-- form:map8 -->

!html(copal-bosporus-display/form/map8.html)

<!-- /form:map8 -->

1. **aquamarine retries a GPU renderer on every frame** on a display-only card
   (§IV.E). That is five error lines a frame, 28 MB of log in 17.5 hours,
   held in `/tmp`, which is RAM. While typing, about 90 lines a second.
   aquamarine's history to 0.16.0 shows no change to this path. To report
   upstream.
2. **Copal's color-management switch does not fire on bare metal.**
   `hyprland.conf` turns `render:cm_enabled` off when the log's `Renderer:`
   line names llvmpipe. On bosporus there is no such line, because
   aquamarine never creates its renderer, so it stays on. No black surfaces
   were seen (`grim` showed bar, wallpaper and widgets whole), so nothing was
   changed. A test that does not depend on the log: `llvmpipe-N` threads in
   Hyprland (§IV.D).
3. **The fleet shares the rasterizer's CPUs.** With 17–20 census jobs at
   nice 10, Hyprland used 210–254 % of a core and drew 28 ms frames. Any
   speed comparison on this machine must record the load (§VI.B).

<!-- form:s22 -->

!html(copal-bosporus-display/form/s22.html)

<!-- /form:s22 -->

## IX. The Disks (in progress)

<!-- form:map9 -->

!html(copal-bosporus-display/form/map9.html)

<!-- /form:map9 -->

The author asked whether "twelveQuad" is a working ZFS pool and whether it can
be mounted at boot. It is not ZFS: it is **btrfs**, made of twelve 8 TB drives.

<!-- form:s23 -->

!html(copal-bosporus-display/form/s23.html)

<!-- /form:s23 -->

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

<!-- form:s24 -->

!html(copal-bosporus-display/form/s24.html)

<!-- /form:s24 -->

*Read:* every one of the nine says `TYPE=btrfs LABEL=twelveQuad` with the
same `UUID` (`e6b78392-…`) and its own `UUID_SUB`. That is one filesystem, and
each drive is one of its devices. `wipefs` finds the btrfs magic at `0x10040`:
the superblock is at 64 KiB on the bare disk, so btrfs was made on the whole
drive with no partition. No drive has a ZFS label. `FSSIZE` is
96,018,758,664,192 bytes. Divided by one drive's 8,001,563,222,016 bytes,
that is exactly **12**: btrfs records the sum of its devices' sizes, so the
filesystem was built from twelve drives, and nine are in this machine.

<!-- form:g21 -->

!html(copal-bosporus-display/form/g21.html)

<!-- /form:g21 -->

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

<!-- form:g22 -->

!html(copal-bosporus-display/form/g22.html)

<!-- /form:g22 -->

### B. The tenth drive

The SAS2008's eight PHYs all report a negotiated link, but only seven SCSI
ports exist. The kernel log says what happened to the eighth:

```sh
dmesg | grep -iE 'mpt[23]sas|sd [0-9]|ata[0-9]+' | grep -iE 'error|fail|reset|timeout|offline|removed'
```

<!-- form:s25 -->

!html(copal-bosporus-display/form/s25.html)

<!-- /form:s25 -->

*Read:* from 7,464 s after boot, target `2:0:5` stopped finishing commands.
The driver aborted each one after 30–63 s, and the drive reset
("Power-on or device reset occurred") over and over. At 7,854 s the driver
removed the port (`mpt3sas_transport_port_remove`). That is roughly two hours
after the boot of 4 December, at about 22:20. This is the drive orrery's
inventory listed and lost. With it, ten of the twelve devices are accounted
for. Where the last two are is a question for the author.

<!-- form:g23 -->

!html(copal-bosporus-display/form/g23.html)

<!-- /form:g23 -->

<!-- form:b6 -->

!html(copal-bosporus-display/form/b6.html)

<!-- /form:b6 -->

A port number is only the order in which the driver found the drives; the PHY
is the connector. After the reboot into the diagnostic entry (15:16), each
port's PHY was read from sysfs:

```sh
for p in /sys/class/sas_port/port-2:*; do
  echo "${p##*/}: $(ls $p/device | grep -o 'phy-2:[0-9]*') $(ls -d $p/device/end_device-*/target*/*/block/* | sed 's#.*/##')"
done
cat /sys/class/sas_phy/phy-2:6/negotiated_linkrate     # 3.0 Gbit; every other PHY 6.0
```

<!-- form:g24 -->

!html(copal-bosporus-display/form/g24.html)

<!-- /form:g24 -->

*Read:* all eight ports exist again, but port 2:5, on **PHY 6**, has an end
device and no disk under it. Its SAS address is `0x4433221106000000`, the
address the driver removed the boot before. The SAS2008 synthesizes one
address per PHY for a SATA drive, and the `06` is the PHY. So the drive on
PHY 6 is linked, but only at 3.0 Gbit where the others reach 6.0, and it never
gets as far as a disk. The 3.0 Gbit link in `04-disks.sh`'s list was this
drive's, not the Seagate's. Moving it to another PHY, cable or bay would tell
apart a bad connector from a bad drive.

<!-- form:g25 -->

!html(copal-bosporus-display/form/g25.html)

<!-- /form:g25 -->

### C. Can it mount? (`07-btrfs.sh`)

Whether btrfs can open with drives absent depends on how each block group
("chunk") is laid out:

- **single or RAID0:** a chunk is lost if its one drive is absent;
- **RAID1, RAID1C3, RAID1C4:** lost only if every copy is absent;
- **RAID10:** lost if both halves of a mirrored pair are absent;
- **RAID5 and RAID6:** survive one and two absent drives.

<!-- form:s26 -->

!html(copal-bosporus-display/form/s26.html)

<!-- /form:s26 -->

If any metadata chunk is lost, the filesystem does not mount at all, not even
with `-o degraded`.

<!-- form:g26 -->

!html(copal-bosporus-display/form/g26.html)

<!-- /form:g26 -->

<!-- form:b7 -->

!html(copal-bosporus-display/form/b7.html)

<!-- /form:b7 -->

`07-btrfs.sh` reads the answer without mounting anything:

1. It reads each superblock by hand (generation, number of devices, devid,
   and whether a log tree is waiting to be replayed).
2. It runs `btrfs filesystem show`.
3. It reads the chunk tree (`btrfs inspect-internal dump-tree -t chunk`),
   lists every device the filesystem has and which are absent, and counts
   each chunk as whole, degraded or lost.

<!-- form:g27 -->

!html(copal-bosporus-display/form/g27.html)

<!-- /form:g27 -->

The verdict, and how to mount at boot (read only first, then an `fstab` entry
with `nofail` so a missing drive cannot stop the machine booting), follow from
that log.

<!-- form:g28 -->

!html(copal-bosporus-display/form/g28.html)

<!-- /form:g28 -->

## X. Procedures

<!-- form:map10 -->

!html(copal-bosporus-display/form/map10.html)

<!-- /form:map10 -->

On bosporus, one command at a time:

```sh
~/copal-lab/07-btrfs.sh                  # twelveQuad: which drives, can it mount (doas)
~/copal-lab/06-diag-boot.sh once         # the diagnostic entry, next boot only (doas)
doas reboot                              # the fleet's jobs stop with it
~/copal-lab/05-glass.sh ab               # after the desktop is back; windows closed (doas)
```

<!-- form:s27 -->

!html(copal-bosporus-display/form/s27.html)

<!-- /form:s27 -->

<!-- form:b8 -->

!html(copal-bosporus-display/form/b8.html)

<!-- /form:b8 -->

To move bosporus from the by-hand fix to the installer's:

```sh
doas copal -U                            # the installer from main
doas copal --stage 17                    # copal-session and the library
~/copal-lab/03-fix.sh revert             # drop the ~/.profile.local block
```

Then, after the desktop restarts, `copal glfinish` should say `Hyprland …
has it loaded`.

<!-- form:g29 -->

!html(copal-bosporus-display/form/g29.html)

<!-- /form:g29 -->

On any other Copal machine: `copal glfinish` says whether it applies.

<!-- form:g30 -->

!html(copal-bosporus-display/form/g30.html)

<!-- /form:g30 -->

<!-- form:data -->

## Test Data and Simulations

Every number was measured on bosporus on 5 December 2026. Under one fixed load, 02-typing.sh's window typing 20 characters a second for 30 s, Hyprland's debug overlay gave frames a second, frame time and render time, read from 8 s of the overlay saved by grim; the script also counted Hyprland's CPU and, from aquamarine's per-commit log line, the frames committed. The fleet's census jobs and load average were recorded for the later runs. The glass itself was read from the Matrox's VRAM by glass.py on a diagnostic boot with iomem=relaxed, every third row, about 18 frames a second: the cursor was found in each frame and its steps counted as forward, held or backward. The first full snapshot matched grim with a mean difference of 0.00.

| Measured on bosporus, 5 December | Value |
|---|---|
| Stock, 13:58, about 20 census jobs | 35 FPS, 28.30 ms a frame, 230 % CPU |
| Fix, 14:02, load not recorded | 74 FPS, 13.35 ms (an outlier) |
| Fix, 14:26, load not recorded | 20 FPS, 48.70 ms (one long stall) |
| Fix, 14:35, 17 census jobs | 34 FPS, 28.92 ms, 241 % CPU |
| Fix, 14:36, 17 census jobs | 35 FPS, 28.54 ms, 244 % CPU |
| Frames committed a second, all six runs | 18.3 to 19.6, for 20 characters a second |
| Read from VRAM, fix (15:45) | 0 backward steps in 361 frames; 0 frames with a ghost cursor |
| Read from VRAM, stock | 44 backward steps in 379 frames (38 of exactly two characters); 110 frames with a ghost cursor |

!html(copal-bosporus-display/form/data.html)

Neither chart is a simulation: the report runs no model forward. Fig. T1 is a replay of the measured frame rates in Section VI.B's table, and Fig. T2 a replay of the counts read from the card's VRAM in Section VII's table.

<!-- /form:data -->

## XI. References

<!-- form:map11 -->

!html(copal-bosporus-display/form/map11.html)

<!-- /form:map11 -->

1. hyprwm/Hyprland PR #16343, "render: detect software rendering from the GL renderer", merged 27 Sep 2026, first released in v0.57.0. <https://github.com/hyprwm/Hyprland/pull/16343>
2. Hyprland v0.54.3, `src/render/Renderer.cpp`: `CHyprRenderer::CHyprRenderer()` (driver-name test) and `endRender()` (`glFinish` / `glFlush`). <https://github.com/hyprwm/Hyprland/blob/v0.54.3/src/render/Renderer.cpp>
3. aquamarine v0.12.0, `src/backend/drm/DRM.cpp` (`initMgpu`, `applyCommit`) and `src/backend/drm/impl/Atomic.cpp` (`FB_DAMAGE_CLIPS`). <https://github.com/hyprwm/aquamarine/tree/v0.12.0/src/backend/drm>
4. Linux, `drivers/pci/pci-sysfs.c` `pci_mmap_resource()` and `kernel/resource.c` `iomem_is_exclusive()`: `CONFIG_IO_STRICT_DEVMEM`, `iomem=relaxed`.
5. Copal, `docs/display-refresh-lab-report.md` §IV.F: the bench's ping-pong recording.
6. Copal, `docs/virgl-hyprland-lab-report.md` §IV.C: the open question this report answers.
