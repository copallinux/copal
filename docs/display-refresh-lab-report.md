# The Display That Does Not Finish Drawing: Input Lag, Torn Typing and Mouse-Repaired Regions on a Software-Rendered Hyprland Desktop

*Paul Richeson · Lab Report — IEEE Format · 30 November 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on a Mac (the bench), and a
dual-socket Super Micro server board. 30 November 2026. Measured by the author
with an AI coding assistant (Claude) in one terminal on the bench. This report
follows `docs/visual-debugging-lab-report.md`, whose §IV.D left "partial
refresh" open and attributed it to the UTM host.*

<!-- form:g1 -->

!html(copal-display-refresh/form/g1.html)

<!-- /form:g1 -->

---

> **Update (5 Dec):** the ping-pong of §IV.F has a cause in Hyprland itself:
> before 0.57 it decides "software renderer" from the KMS driver's name
> (`virtio_gpu` here), so on llvmpipe it commits a frame before the frame is
> drawn. It appears on bare metal too, on a server's Matrox. See
> `docs/bosporus-display-lab-report.md` §IV.F–G and `copal glfinish`.
>
> **Outcome (30 Nov, 10:04):** fixed on the bench by moving Hyprland to the
> host GPU through a virgl build of Mesa. Render time fell from 22.4 to 2.8 ms
> and recorded backward steps from 71 to 0 in 1,368 frames. See
> `docs/virgl-hyprland-lab-report.md`. The Super Micro (ASPEED, no 3D) still
> needs a real GPU (§V.C).

<!-- form:g2 -->

!html(copal-display-refresh/form/g2.html)

<!-- /form:g2 -->

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-display-refresh/form/seal.html)

**TL;DR.** Copal's desktop lags because Hyprland draws every frame on the CPU through llvmpipe: 22.4 ms of rendering against a 13.3 ms budget at 75 Hz, 31 frames a second, and no setting trims it. A screen recording caught two buffers taking turns on the glass, 71 backward steps in 826 frames; moving Hyprland to the host GPU through virgl took render time to 2.8 ms and the backward steps to 0.

**Question.** Why does typing on Copal's Hyprland desktop lag, tear and leave regions stale until the mouse passes over them, and can a setting or an upgrade fix it?

**Summary.** On the bench, an Alpine 3.24.3 aarch64 guest under UTM, Hyprland 0.54.3 renders through Mesa's llvmpipe on the CPU, because Alpine's Mesa carries no virgl driver; the same symptoms appeared on a bare-metal Super Micro server. Under a steady load of 20 characters a second, Hyprland's overlay showed 31 frames a second against a 75 Hz output whose budget is 13.3 ms: frames averaged 31.9 ms, rendering 22.4 ms with a variance of 42.5 ms, and the animation clock ticked 20.8 times a second. Blur, shadows, animations and terminal opacity moved the cost both ways with no steady effect, while whole-frame rendering cost 234 % and 232 % of a CPU against baselines of 76 % and 66 %, so partial damage already does its job. The log held 2 refused commits, the signature of aquamarine issue #343. Thirty grim shots inside the guest advanced in order, but two macOS recordings of the UTM window caught the cursor stepping back 53 times in 647 clean frames and 71 times in 826, almost always by 2 characters: two pictures alternating, one about 100 ms behind. Monitor-level damage tracking cost 239 % at 5 frames a second and was withdrawn. The server's display was inferred to be an ASPEED with no 3D engine (it later proved to be a Matrox, also without one; see the update). There is no GPU buffer to enlarge, and the upgrades on offer bring known stalls; the remedies are a real card for the server and virgl for the VM, which on 30 November took render time from 22.4 to 2.8 ms and the backward steps from 71 to 0 in 1,368 frames.

!html(copal-display-refresh/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later reports changed parts of this story. The same morning, at 10:04, *Giving Hyprland the Host's GPU on Alpine* carried out Section VI.D: Mesa 26.1.6 was built with virgl and softpipe in about nine minutes, Hyprland accepted ANGLE's GLES 3.0, and under the same typing load the frame rate rose from 31 to 59 FPS, render time fell from 22.4 to 2.8 ms, and the backward steps fell from 71 in 826 frames to 0 in 1,368; *Putting virgl Into the Installer* then moved that build into copal-prep.sh, for every Copal guest whose host offers virgl. On 5 December, *Typing That Runs Backwards on a Server's Console* probed the Super Micro, bosporus, an X8DT3: its display is not an ASPEED but the BMC's Matrox G200eW, driven by mgag200, with no 3D engine and no render node, so Section IV.H's conclusion held while its chip did not; stock, it gave 35 FPS and 28.3 ms a frame under the fleet's load. It found the ping-pong's cause in Hyprland itself: before 0.57, Hyprland judges a software renderer by the kernel driver's name, so on llvmpipe it calls glFlush where it means glFinish and commits a buffer the CPU is still drawing into, which still holds a frame from three frames before. A preloaded library, now copal glfinish in the installer, restored the order at no cost in frame rate; Hyprland 0.57.0 carries the upstream fix, and Alpine 3.24 ships 0.54.3. *The Ping-Pong*, the post-mortem of the same day, counts this report's suspect, the page-flip path, as a wrong one: the refused commits were too rare to explain a fault on every line of typing, though a rectangle copied stale does stay stale until the software cursor damages it again, as Section IV.E supposed. It also found that Copal's hyprland.conf, which Section IV.A credits with turning color management off on llvmpipe, looks for a Renderer line that is never written on bare metal.

<!-- /form:update -->

**Abstract.** Typing on the Copal desktop shows a visible delay, characters that arrive torn,
and regions of the screen that stay stale until the mouse is moved across them.
The fault was first taken for the VM. It now appears on a bare-metal Super
Micro server as well, which rules out UTM as the sole cause. Measured on the
bench under a steady load of twenty characters a second, Hyprland composites a
frame in **22 ms on average with a variance of up to 43 ms**. It delivers
**31 frames a second** against a 75 Hz output, whose budget is 13.3 ms, and its
animation clock runs at **20.8 ticks a second**. The renderer is Mesa's
llvmpipe, which runs entirely on the CPU, because Alpine's Mesa carries no virgl
driver. A Super Micro server's on-board display is almost always the BMC's
ASPEED chip, which has no 3D engine, so the server is very likely in the same
condition. Blur, shadows and animations each move frame time by less than the
noise. No compositor setting enlarges a "GPU buffer", because there is no GPU in
the path. The aquamarine DRM backend logs `Cannot commit when a page-flip is
awaiting` on this guest. That is the error behind a known aquamarine bug in
which a dropped commit leaves the screen unredrawn until the next damage. With a
software cursor, a mouse move is exactly such damage, which explains why the
mouse "repairs" the screen. The report ranks the remedies. On the server, add
a real GPU. On the VM, run a damage-accounting test and a legacy-modesetting
test, both reversible; building a virgl Mesa is the only route to a GPU inside
the VM. Distribution upgrades are not a remedy today, and §V.D gives the
reasons.

<!-- form:g3 -->

!html(copal-display-refresh/form/g3.html)

<!-- /form:g3 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** A computer screen is like a flip book: the computer draws a new page many times a second, and you see them one after another. This computer has no drawing helper, so its main brain draws every page by hand, and it is too slow: when you type, the letters come late. Sometimes it even shows an older page after a newer one, so the letters seem to jump back and forth. And a patch of the screen can stay old until you move the mouse over it, because moving the mouse makes the computer draw that spot again. Making the pictures plainer did not help. The real fix is a drawing helper: the server needs a graphics card, and the little computer inside the Mac can borrow the Mac's own helper, which made it fast and in order. (Figs. P1 and P2.)

!html(copal-display-refresh/form/pass1.html)

**For everyone.** The bench is Copal, an Alpine Linux machine running inside UTM on a Mac, and the same symptoms appeared on a bare-metal Super Micro server. Hyprland, the compositor, gathers the windows into one frame; Mesa's llvmpipe paints every pixel of it on the CPU, because Alpine's Mesa has no virgl driver to reach the host's GPU. A terminal printing twenty characters a second was the fixed load. Hyprland's own overlay gave the frame rate and render time, /proc gave its CPU, and its log gave the refused commits; every setting was flipped live with hyprctl, measured and restored. The frames take longer than the screen allows, trimming the desktop's looks does not change that, and there is no GPU buffer to enlarge. A recording of the Mac's window then showed what lateness cannot: the cursor going backwards, two pictures taking turns. The remedies are a real graphics card for the server and virgl for the VM. (Figs. P3 and P4.)

!html(copal-display-refresh/form/pass2.html)

**For the engineer.** A frame's budget is B = 1000 ÷ f milliseconds, where f is the output's refresh rate: 13.3 ms at 75 Hz. With render time r = 22.4 ms and the overlay's variance v = 42.5 ms, a changed character costs r ÷ B ≈ 1.7 budgets, and (r + v) ÷ B ≈ 4.9 at the variance's edge. Hyprland's CPU is U = Δc ÷ (h × T), where Δc is the change in utime plus stime, h the clock ticks a second and T = 6 s. A step back of s = 2 characters at a typing rate w = 20 characters a second is a lag of s ÷ w = 100 ms; the backward share b ÷ N, with b backward steps among N clean frames, was 53 ÷ 647 = 8.2 % and 71 ÷ 826 = 8.6 %. The stale-patch mechanism, a commit refused during a page flip, was a hypothesis (see the update). (Figs. P5 and P6.)

!html(copal-display-refresh/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-display-refresh/form/map1.html)

<!-- /form:map1 -->

1. Put numbers on "a delay of visual input" on the bench.
2. Decide whether the fault is the VM, the compositor or the renderer, now that
   bare metal shows it too.
3. Find out whether a setting, or an upgrade of Alpine or Copal, addresses it.
   This includes the user's suggestion of "the GPU buffer".
4. Explain why moving the mouse fixes stale regions.
5. Leave procedures that settle the open parts on both machines.

<!-- form:s1 -->

!html(copal-display-refresh/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-display-refresh/form/map2.html)

<!-- /form:map2 -->

| Item | Detail |
|---|---|
| Bench | Alpine 3.24.3 aarch64 under UTM (QEMU) on Apple Silicon, kernel `linux-lts` 6.18.58, 4 vCPU, 7.6 GiB |
| Display device | `virtio_gpu` (PCI 1AF4:1050), `/dev/dri/card0` + `renderD128`, one output `Virtual-1` 1280x800@74.99 |
| Compositor | Hyprland 0.54.3, aquamarine 0.12.0, atomic modesetting, explicit sync supported, no async commit, no modifiers |
| Renderer | Mesa 26.1.6, `llvmpipe (LLVM 22.1.3, 128 bits)`: Hyprland's own log line `Renderer:` |
| Hyprland settings in force | `cursor:no_hardware_cursors = true`, `misc:vfr = true`, `debug:damage_tracking = 2` (full), `render:cm_enabled = 0` (local.conf, see the earlier report §IV.B), blur `size 3, passes 2`, shadow `range 12` |
| Terminals | foot 1.27.0 (theme alpha 0.9), alacritty 0.17.0, kitty 0.47.0 |
| Super Micro | dual-socket server board, Copal installed; graphics **not yet probed**, see §VI.A |
| Load generator | a foot window printing 20 characters a second, wrapping, on workspace 3 |

<!-- form:s2 -->

!html(copal-display-refresh/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-display-refresh/form/map3.html)

<!-- /form:map3 -->

All experiments ran live on the bench's running session. Every setting was
changed with `hyprctl keyword` and restored by a trap on exit. Each test window
went on workspace 3 and was closed afterwards. Hyprland renders only what is
visible, so the screen was switched to workspace 3 while measuring.

<!-- form:s3 -->

!html(copal-display-refresh/form/s3.html)

<!-- /form:s3 -->

<!-- form:b1 -->

!html(copal-display-refresh/form/b1.html)

<!-- /form:b1 -->

- **CPU**: Hyprland's `utime + stime` from `/proc/PID/stat` over 6 s, after 2 s
  to settle, as a percentage of one CPU. llvmpipe is multithreaded, so this can
  pass 100 %.
- **Frame time**: `debug:overlay true`, which draws Hyprland's FPS, frame time,
  render time and render time without the overlay. It was captured with `grim`
  after 4–5 s and read from the PNG.
- **Commit failures**: the session's `hyprland.log`, read with grep. Logging is
  normally off (`debug:disable_logs = 1`), so only what is printed regardless
  appears.
- **Literature**: Hyprland, aquamarine, Omarchy, Red Hat, Launchpad and the
  `virtualization@lists.linux.dev` archive. Sources are in §VIII.

<!-- form:g4 -->

!html(copal-display-refresh/form/g4.html)

<!-- /form:g4 -->

## IV. Results

<!-- form:map4 -->

!html(copal-display-refresh/form/map4.html)

<!-- /form:map4 -->

<!-- form:s4 -->

!html(copal-display-refresh/form/s4.html)

<!-- /form:s4 -->

### A. The renderer is still the CPU

Hyprland's log for this session reads `Renderer: llvmpipe (LLVM 22.1.3, 128
bits)`. The earlier report traced the cause to Alpine's `main/mesa/APKBUILD`,
which builds no `virgl` gallium driver on any architecture. Nothing has changed
since. `virtio_gpu_dri.so` is present, but it is the loader stub. Copal's
hyprland.conf already detects llvmpipe at line 97 and switches color
management off; that was the fix for the black surfaces.

<!-- form:s5 -->

!html(copal-display-refresh/form/s5.html)

<!-- /form:s5 -->

### B. The frame budget, measured

Under the typing load, with every setting at its normal value:

| Quantity (Hyprland overlay) | Value |
|---|---|
| Frames per second | **31** (output is 75 Hz) |
| Average frame time | **31.9 ms**, variance 61.8 ms |
| Average render time, overlay excluded | **22.4 ms**, variance 42.5 ms |
| Animation tick | **48.0 ms, 20.8 ticks/s** |

<!-- form:s6 -->

!html(copal-display-refresh/form/s6.html)

<!-- /form:s6 -->

At 75 Hz a frame has 13.3 ms. A single changed character costs the compositor
about 1.7 frame budgets on average, and up to about 5 at the variance's edge.
Keystroke-to-glass latency is therefore about 22–32 ms of compositing,
plus foot's own render, the virtio transfer and UTM's presentation. The
spikes come close to 100 ms, which is where typing begins to feel delayed. The
animation clock runs at a quarter of its nominal rate, which is why workspace
slides and window fades look stepped.

<!-- form:g5 -->

!html(copal-display-refresh/form/g5.html)

<!-- /form:g5 -->

### C. What the settings buy

Hyprland CPU under the same load. Two interleaved rounds, without the overlay:

| Setting | Round 1 | Round 2 |
|---|---|---|
| baseline | 76 % | 66 % |
| blur off | 76 % | 61 % |
| shadow off | 92 % | 63 % |
| blur and shadow off | 83 % | 64 % |
| `debug:damage_tracking 0` (whole frames) | **234 %** | **232 %** |

<!-- form:s7 -->

!html(copal-display-refresh/form/s7.html)

<!-- /form:s7 -->

Render time without the overlay. Two rounds with the overlay on, which itself
costs CPU, so these are relative:

<!-- form:g6 -->

!html(copal-display-refresh/form/g6.html)

<!-- /form:g6 -->

| Setting | Round 1 | Round 2 |
|---|---|---|
| baseline | 24.0 ms | 31.7 ms |
| animations off | 22.0 ms | 18.3 ms |
| terminal opaque (see note) | 27.1 ms | 19.7 ms |

Blur, shadows and animations each move cost by less than the spread between
two runs of the baseline. *[Correction, 8 December 2026: not every move is smaller than that spread. In round 1, shadow off read 92 % against the baseline's 76 %, 16 points, more than the 10 points between the two baseline runs (76 % and 66 %); in round 2, animations off read 18.3 ms against 31.7 ms, 13.4 ms, more than the 7.7 ms between the two baseline runs (24.0 and 31.7 ms). The moves go both ways, which reads as noise, but two of them exceed the baseline's spread.]* Partial damage already does its job: whole-frame
rendering costs 3.5 times as much. *[Correction, 8 December 2026: 234 % ÷ 76 % is 3.1 in round 1 and 232 % ÷ 66 % is 3.5 in round 2: whole frames cost 3.1 to 3.5 times as much, and 3.5 is round 2's figure.]* *Note:* the opaque run passed
`-o colors.alpha=1.0`, which foot 1.27 reports as deprecated (`[colors]` →
`[colors-dark]`). Copal's theme sets alpha under `[colors-light]`, so that run
may not have been opaque. Treat that row as unmeasured.

<!-- form:g7 -->

!html(copal-display-refresh/form/g7.html)

<!-- /form:g7 -->

<!-- form:b2 -->

!html(copal-display-refresh/form/b2.html)

<!-- /form:b2 -->

An earlier attempt to measure with no fixed load, using the Claude Code
spinner, read 74 % and then 16 % for the identical baseline. It was discarded.
It shows that the compositor's cost tracks whatever happens to be redrawing,
not the settings.

<!-- form:g8 -->

!html(copal-display-refresh/form/g8.html)

<!-- /form:g8 -->

### D. Dropped commits

This session's log, with logging otherwise off, contains:

```
6  ERR from aquamarine ]: atomic drm: failed to commit ctm: no ctm prop support
2  ERR from aquamarine ]: drm: Cannot commit when a page-flip is awaiting
```

<!-- form:s8 -->

!html(copal-display-refresh/form/s8.html)

<!-- /form:s8 -->

The `ctm` lines are harmless: virtio-gpu has no color matrix, and the log says
so at startup. The second line is the signature of aquamarine issue #343. In
that bug an atomic commit is refused while a page flip is outstanding, and the
frame is lost. Omarchy's VM images hit it after moving to Hyprland 0.57 /
aquamarine 0.16 as a desktop that stayed black. They work around it with
`AQ_NO_ATOMIC=1`, legacy modesetting, until aquamarine PR #479 lands. On the
bench the failure is rare, two in this session, and it is not black. It is the
mechanism a partial, stale screen would need.

<!-- form:g9 -->

!html(copal-display-refresh/form/g9.html)

<!-- /form:g9 -->

### E. Why the mouse repairs the screen (hypothesis)

Copal sets `cursor:no_hardware_cursors = true`. The cursor is drawn by the
compositor into the frame, so every mouse move damages a cursor-sized rectangle
and schedules a frame. Suppose a frame is lost as in §IV.D, after the
compositor has already counted its damage as delivered. The region it would
have repainted then stays stale until something damages it again. The cursor
passing over that region does exactly that. A frame that runs long (§IV.B) and
misses its slot behaves the same way. This explains both "use the mouse to fix
rendering" and stale regions that are patchy rather than whole-screen. It is
consistent with every grim capture in the earlier report being correct: grim
reads the compositor's state, not what reached the display. It is **not yet
proven**. Procedure §VI.B is the test.

<!-- form:s9 -->

!html(copal-display-refresh/form/s9.html)

<!-- /form:s9 -->

### F. Frames out of order: two buffers ping-pong on the glass (bench, 30 Nov)

While the typing load ran, the author took 38 macOS screenshots (⌘⇧3) of the
UTM window, 08:14:07–08:14:38. Flipped through in Finder, the typed line
appeared to run *backwards* at times, with the text cursor jumping back and
forth. Lateness alone cannot do that, so the shots were examined one by one.

<!-- form:g10 -->

!html(copal-display-refresh/form/g10.html)

<!-- /form:g10 -->

**Inside the guest, the frames are in order.** The same load was captured with
30 `grim` shots of the typing window, 0.15 s apart. The text cursor's
position was read from each by eroding the image down to the solid cursor
block. The cursor advanced 2–3 characters a shot, **monotonically, in all
30**; the one apparent step back was the line wrapping.

<!-- form:g11 -->

!html(copal-display-refresh/form/g11.html)

<!-- /form:g11 -->

**The Mac screenshots cannot order themselves within a second.** A screenshot's
name carries its capture time to the second. Collisions within that second are
numbered " 1", " 2" … **in the order the files are saved**, and saving lagged
and reordered. One shot captured at :09 was written after one captured at :10.
Shots ":10 AM 4"–":10 AM 8" were written after ":11 AM" and ":11 AM 1"; ":10
AM 4" was written at 08:14:15, five seconds after its capture second. Neither
the EXIF nor the XMP carries sub-second time. Grouped by capture second, all 38
are consistent with steady typing. Second :09 ends at "brown fox". Every shot
of second :10 lies between "fox ju" and "over the". Second :11 runs from "over
the" to "lazy dog 0123456". Every backward step in the sequence falls *inside*
one second, exactly where the numbering is save order and not capture order.
All 38 frames are also whole: no torn line, no half-drawn row, no stale patch.

<!-- form:g12 -->

!html(copal-display-refresh/form/g12.html)

<!-- /form:g12 -->

Conclusion from the stills: they neither show nor rule out reordering on the
glass, because macOS's numbering explains their apparent disorder.

<!-- form:g13 -->

!html(copal-display-refresh/form/g13.html)

<!-- /form:g13 -->

<!-- form:b3 -->

!html(copal-display-refresh/form/b3.html)

<!-- /form:b3 -->

**The recording settles it: the glass does go back in time.** A ⌘⇧5 recording
of the UTM window was made during a second typing run, 09:28:20–09:28:40, with
the Mesa build running alongside. The recording starts at 09:28:27, runs
15.18 s, has 871 frames (about 57 fps) and is 2486x1294. Every frame was
extracted with its timestamp and cropped to the text lines. The cursor was
located in each by eroding to its solid block; 647 frames before the test
window closed at 12.3 s had a clean cursor.

<!-- form:g14 -->

!html(copal-display-refresh/form/g14.html)

<!-- /form:g14 -->

| Step to the next video frame | Count |
|---|---|
| cursor unchanged | 436 |
| cursor forward | 157 |
| **cursor backward** | **53**, every one of 1–2 characters, almost all exactly 2 |

The backward steps are not random. They are a ping-pong. Positions in
characters, frames 536–582 (0.8 s), each value held for 3–4 video frames:

```
+2  0  +4  +5  +3  +7  +5  +9  +7  +11  +9  +13  +11  +15
    ^back       ^back   ^back   ^back    ^back    ^back
```

<!-- form:s10 -->

!html(copal-display-refresh/form/s10.html)

<!-- /form:s10 -->

The window alternates between **two pictures**. Each advances about 4
characters each time it reappears *[Correction, 8 December 2026: in the sequence printed above, the leading picture reads +5, +7, +9, +11, +13, +15 and the trailing one +3, +5, +7, +9, +11, so each advances 2 characters each time it reappears; 4 is the size of each forward step, from the trailing picture to the leading one (+3 to +7, +5 to +9).]*, and one runs **2 characters, about 100 ms
at 20 characters a second, behind the other**. That is the signature of two
alternating framebuffers in which the *older* one keeps being presented after
the newer one. The guest-side `grim` shots of the same load are monotonic, so
Hyprland's own output is in order. The stale buffer is chosen after it, in
how the page flips between aquamarine's two dumb buffers reach the screen. The
candidates are a flip that lands after the next one, or UTM showing the
resource that was just flipped away from. Neither candidate is blur, CPU or
damage tracking, so none of §IV.C's settings could help. Two experiments
target it directly. One is virgl (§VI.D, now built), which replaces dumb
buffers with GPU resources. The other is legacy flips (`AQ_NO_ATOMIC=1`,
§VI.C), which replaces the atomic commit path. They are to be run one at a
time, re-recorded, and scored the same way.

<!-- form:g15 -->

!html(copal-display-refresh/form/g15.html)

<!-- /form:g15 -->

<!-- form:b4 -->

!html(copal-display-refresh/form/b4.html)

<!-- /form:b4 -->

A second recording was made with no build running, a clean baseline:
09:46:00, 14.83 s, 846 frames, 2556x1346. It shows the same thing:

<!-- form:g16 -->

!html(copal-display-refresh/form/g16.html)

<!-- /form:g16 -->

| Recording | Background load | Clean frames | Backward steps | Step size |
|---|---|---|---|---|
| 09:28 | Mesa build, 3 jobs | 647 | 53 (8.2 %) | 1–2 characters |
| 09:46 | none | 826 | **71 (8.6 %)** | 61 × 2, 10 × 1 characters |

So load does not cause it. The ping-pong is also intermittent. Long stretches
track the typing perfectly, one character every three video frames (20 cps at
57 fps), and then a burst of two-buffer alternation follows:
`+0 +1 … +8 +9 | +13 +14 +12 +13 +17 +18`.

<!-- form:g17 -->

!html(copal-display-refresh/form/g17.html)

<!-- /form:g17 -->

Two further facts tie in. The screenshot "8.14.10 AM 4"–"8" anomaly was in
macOS's naming, not this effect, so it is unrelated. And the user's live
impression of "time scrambled", with the cursor jumping back and forth, is
exactly this ping-pong, seen at 57 fps.

<!-- form:g18 -->

!html(copal-display-refresh/form/g18.html)

<!-- /form:g18 -->

### G. Monitor-level damage is not usable (bench)

`debug:damage_tracking 1` was measured for §VI.B before leaving it on: **5
FPS, 167–191 ms per frame, Hyprland at 239 %**, against 43 FPS / 23 ms / 58 %
at level 2 in the same run. It was reverted at once. §VI.B is withdrawn as an
hour-long test; §IV.F's ordering test replaces it as the discriminator.

<!-- form:s11 -->

!html(copal-display-refresh/form/s11.html)

<!-- /form:s11 -->

### H. The Super Micro (inferred, to be probed)

Super Micro server boards drive their VGA port from the BMC's ASPEED chip
(AST2400/2500/2600) through the kernel's `ast` driver. That chip has no 3D
engine, so Mesa falls back to llvmpipe, as on the bench. A Launchpad report on
exactly this hardware ("ASPEED Graphics Family vendor: Super Micro driver: ast",
renderer llvmpipe) shows the compositor above 50 % CPU just from moving the
cursor. Canonical's triage was that "the system is using software rendering,
because there's no GPU". Red Hat's bug 2253865 calls `drm/ast` "not complete
enough to run a Wayland compositor" and notes that ASPEED does not maintain it.
The `ast` driver also presents frames by copying from a system-memory shadow
buffer into video memory, which makes tearing during fast text updates
plausible there. This section is inference until §VI.A is run on the server.
If the board instead has a real GPU in a slot, everything here should be
re-measured on it.

<!-- form:s12 -->

!html(copal-display-refresh/form/s12.html)

<!-- /form:s12 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-display-refresh/form/map5.html)

<!-- /form:map5 -->

<!-- form:s13 -->

!html(copal-display-refresh/form/s13.html)

<!-- /form:s13 -->

### A. One symptom, one cause, two machines

The earlier report put "partial refresh" on the UTM host, because the
compositor's screenshots were whole. A bare-metal machine with the same symptom
narrows the common factor to the software renderer feeding a dumb-buffer KMS
driver, plus the compositor's frame scheduling on top of it. The VM's transfer
to the host may still add its own share. The A/B in §IV.C shows that no amount
of trimming the desktop's looks fixes it: the floor is the CPU rasterizing a
frame at all.

<!-- form:s14 -->

!html(copal-display-refresh/form/s14.html)

<!-- /form:s14 -->

### B. "The GPU buffer"

There is no GPU buffer to enlarge. On both machines the framebuffers are
ordinary memory: dumb buffers that llvmpipe writes and the kernel copies. The
knobs that sound like buffer sizes all trade latency for smoothness on a real
GPU; examples are triple buffering, `render:explicit_sync` (gone in 0.54) and
direct scanout. Here they would add frames of delay to a pipeline that
already misses its budget. The upgrade that exists is a GPU, in hardware
(§V.C) or through virgl (§V.E).

<!-- form:s15 -->

!html(copal-display-refresh/form/s15.html)

<!-- /form:s15 -->

### C. The server: a real card

A server board has PCIe slots, and a low-profile AMD card is the cleanest fix.
Alpine's Mesa ships `radeonsi`, and `radeonsi_dri.so` is present on this guest.
The `amdgpu` kernel driver is mainline, so Copal needs only
`linux-firmware-amdgpu`. NVIDIA is a poor choice on Alpine: the proprietary
driver targets glibc, not musl, and nouveau is slow and incomplete for Wayland.
Server firmware usually keeps the on-board VGA primary; the BIOS setting for
the primary display (often "VGA priority: Offboard") must point at the slot.
Expected result: llvmpipe disappears from the path, and render time falls from
about 22 ms to well under 1 ms.

<!-- form:s16 -->

!html(copal-display-refresh/form/s16.html)

<!-- /form:s16 -->

### D. Upgrades: why not now

- **Alpine edge / Hyprland 0.57 / aquamarine 0.16.** This is the version jump
  that turned Omarchy's VMs black (try-omarchy #429, #442). The aquamarine fix
  (PR #479) was still open on 10 November 2026. Upgrading would trade a rare
  dropped frame for a known stall.
- **Kernel virtio-gpu damage patches.** Christian Hergert's two-patch series of
  3 September 2026 was applied to `drm-misc-next` on 20 September. It is about
  performance: it keeps damage clips on page flips so the host flushes less. It
  keeps ignoring clips for *dumb* buffers, which is what llvmpipe's display path
  allocates. It is not marked for stable, so 6.18 LTS will not receive it. It
  would not help this desktop as it stands.

<!-- form:s17 -->

!html(copal-display-refresh/form/s17.html)

<!-- /form:s17 -->

### E. The VM: virgl is still the only GPU

UTM's host does offer VIRGL. The guest declines it because Alpine's Mesa lacks
the driver. The earlier report's route 2 still stands: build Mesa with
`-Dgallium-drivers=virgl` into `~/opt/mesa-virgl` and point `LIBGL_DRIVERS_PATH`
and `LD_LIBRARY_PATH` at it for Hyprland only. That report feared Hyprland would
demand GLES 3.2 against ANGLE-on-Metal's 3.0. Hyprland's 0.50 notes state a
GLES 3.0 floor, which lowers that risk. That has not been tried; it is
procedure §VI.D.

<!-- form:s18 -->

!html(copal-display-refresh/form/s18.html)

<!-- /form:s18 -->

## VI. Procedures

<!-- form:map6 -->

!html(copal-display-refresh/form/map6.html)

<!-- /form:map6 -->

<!-- form:s19 -->

!html(copal-display-refresh/form/s19.html)

<!-- /form:s19 -->

### A. Probe the Super Micro (first, five minutes)

On the server, in its Hyprland session:

```sh
lspci -nnk | grep -A3 -Ei 'vga|3d|display'
grep -h 'Renderer:\|driver ' "$XDG_RUNTIME_DIR"/hypr/*/hyprland.log | head
tools/copal-gfx-probe.sh supermicro
```

Expect `ASPEED ... driver: ast` and `Renderer: llvmpipe`. If so, §V.C applies.
Then repeat §III's typing-load overlay measurement there for a bare-metal
number. The scripts are in §VII.

<!-- form:s20 -->

!html(copal-display-refresh/form/s20.html)

<!-- /form:s20 -->

### B. Is the stale region a damage-accounting fault? (bench, reversible)

```sh
hyprctl keyword debug:damage_tracking 1      # monitor-level: any change repaints the whole output
# use the desktop normally for an hour; note any stale patch, and whether the mouse is needed
hyprctl keyword debug:damage_tracking 2      # restore
```

<!-- form:s21 -->

!html(copal-display-refresh/form/s21.html)

<!-- /form:s21 -->

Level 1 repaints everything whenever anything changes, so a lost region cannot
outlive the next change. If stale patches stop, §IV.E is confirmed. Level 1
costs less than level 0's 232 %, but it has not been measured. *[Correction, 8 December 2026: Section IV.G measured level 1 at 239 %, more than level 0's 232 % (234 % in round 1), not less, at 5 FPS, and withdrew this test.]* Measure it with
the overlay before adopting it in `local.conf`.

<!-- form:g19 -->

!html(copal-display-refresh/form/g19.html)

<!-- /form:g19 -->

### C. Legacy modesetting (bench, one session)

Add `env = AQ_NO_ATOMIC,1` to `~/.config/hypr/local.conf` and log out and
back in. This is the Omarchy workaround. Then confirm `hyprland.log` says
`using the legacy drm iface` and that `Cannot commit when a page-flip is
awaiting` no longer appears over a day. Remove the line to revert.

<!-- form:s22 -->

!html(copal-display-refresh/form/s22.html)

<!-- /form:s22 -->

### D. virgl Mesa (bench, an afternoon)

`apk add bison flex`, then build Mesa 26.1.6 with
`-Dgallium-drivers=virgl,llvmpipe -Dvulkan-drivers= -Dprefix=$HOME/opt/mesa-virgl`.
Start Hyprland with `LD_LIBRARY_PATH` and `LIBGL_DRIVERS_PATH` set to it, and
look for `Renderer: virgl` in the log. If Hyprland refuses the context, the log
says so; record that result here either way.

<!-- form:s23 -->

!html(copal-display-refresh/form/s23.html)

<!-- /form:s23 -->

<!-- form:b5 -->

!html(copal-display-refresh/form/b5.html)

<!-- /form:b5 -->

*Status, 30 Nov:* the source is in `~/src/mesa-26.1.6`. Its sha512 matches
Alpine 3.24-stable's APKBUILD; archive.mesa.org did not resolve, so it came
from mesa.freedesktop.org. The guest has no LLVM development files, so the
build pairs `virgl` with `softpipe` as the fallback, not llvmpipe. It also
needs `-Dllvm=disabled`, and in 26.1 the `gallium-vdpau` option no longer
exists. With stand-in `bison`/`flex` on the PATH, configure completes: EGL
platforms wayland, x11, surfaceless and drm; gallium `virgl softpipe`; GBM
built in. The only missing packages are `bison` and `flex`.

<!-- form:g20 -->

!html(copal-display-refresh/form/g20.html)

<!-- /form:g20 -->

### E. A 60 Hz mode (bench, optional)

The output offers no 1280x800 mode at 60 Hz. A custom mode
`monitor = Virtual-1, 1280x800@60, 0x0, 1` in `local.conf` gives each frame
16.7 ms instead of 13.3 ms. That still does not fit the 22 ms measured, so
expect smoother pacing, not lower latency. It was not tried here, so as not to
modeset the live display.

<!-- form:s24 -->

!html(copal-display-refresh/form/s24.html)

<!-- /form:s24 -->

## VII. Measurement scripts

<!-- form:map7 -->

!html(copal-display-refresh/form/map7.html)

<!-- /form:map7 -->

The three scripts used are short shell scripts. They change only `hyprctl
keyword` values, restore them on exit, and close their own windows:

<!-- form:s25 -->

!html(copal-display-refresh/form/s25.html)

<!-- /form:s25 -->

- `typer.sh`: prints 20 characters a second.
- `ab2.sh`: CPU A/B of blur, shadow and damage tracking.
- `ab3.sh`: overlay A/B of opacity and animations, plus grim crops.

<!-- form:g21 -->

!html(copal-display-refresh/form/g21.html)

<!-- /form:g21 -->

They were kept in the session scratch directory. If §VI.A is to be run on the
server, fold them into `tools/copal-gfx-probe.sh` as a `--typing` mode first.

<!-- form:g22 -->

!html(copal-display-refresh/form/g22.html)

<!-- /form:g22 -->

<!-- form:data -->

## Test Data and Simulations

Every number was measured on the bench's live session on 30 November 2026 under one fixed load: a foot window printing 20 characters a second on workspace 3, shown while measuring. Frame rate, frame time and render time were read from Hyprland's debug overlay in a grim capture taken after 4 to 5 s. Hyprland's CPU was read from utime plus stime in /proc/PID/stat over 6 s, after 2 s to settle, in two interleaved rounds without the overlay. Commit failures were counted in the session's hyprland.log. Every setting was changed with hyprctl keyword and restored on exit. Frame order was tested with 30 grim shots 0.15 s apart inside the guest and with two macOS recordings of the UTM window at about 57 frames a second, the cursor found in every frame by eroding the image down to its solid block.

| Measured (bench, typing load) | Value |
|---|---|
| Frames per second | 31 (output is 75 Hz) |
| Average frame time | 31.9 ms, variance 61.8 ms |
| Average render time, overlay excluded | 22.4 ms, variance 42.5 ms |
| Animation tick | 48.0 ms, 20.8 ticks/s |
| Hyprland CPU, baseline then whole frames | 76 % then 234 %; 66 % then 232 % |
| Monitor-level damage (level 1) | 5 FPS, 167–191 ms per frame, 239 % |
| Backward steps, 09:28 recording (Mesa build running) | 53 of 647 clean frames (8.2 %) |
| Backward steps, 09:46 recording (no load) | 71 of 826 clean frames (8.6 %) |

!html(copal-display-refresh/form/data.html)

Neither chart is a simulation, and the report runs no model forward. Fig. T1 is a replay of the overlay's measured numbers in Section IV.B's table, set against the frame budget B = 1000 ÷ f computed for f = 75 Hz and, as Section VI.E does, for 60 Hz. Fig. T2 is a replay of the backward steps counted in Section IV.F: the 30 grim shots inside the guest, the two recordings of the UTM window, and the zero in 1,368 frames that the report's outcome note gives for Hyprland on virgl.

<!-- /form:data -->

## VIII. References

<!-- form:map8 -->

!html(copal-display-refresh/form/map8.html)

<!-- /form:map8 -->

1. Copal, `docs/visual-debugging-lab-report.md` — §IV.A (no virgl in Alpine's Mesa), §IV.D (partial refresh, open), §VI.B.
2. hyprwm/aquamarine issue #343 and PR #479, as cited by omacom/try-omarchy PR #442, "Keep the desktop drawing after Omarchy updates to Hyprland 0.57", merged 13 Nov 2026. <https://github.com/omacom/try-omarchy/pull/442>
3. omacom/try-omarchy issue #429. <https://github.com/omacom/try-omarchy/issues/429>
4. C. Hergert, "drm/virtio: preserve damage clips for rendered resources" and "drm/virtio: Recalculate ignore_damage_clips on every update", 3 Sep 2026, reviewed by L. Paul; applied to drm-misc-next 20 Sep 2026. <http://www.mail-archive.com/virtualization@lists.linux.dev/msg02743.html>, <http://www.mail-archive.com/virtualization@lists.linux.dev/msg02742.html>, <https://ratatoskr.run/virtualization/2026/09/17508122/t>
5. Launchpad bug 2068873, "[aspeed] gnome-shell using more than 50% of CPU by simply moving the mouse". <https://bugs.launchpad.net/bugs/2068873>
6. Red Hat bug 2253865, "drm/ast driver is not complete enough to run a Wayland compositor". <https://bugzilla.redhat.com/show_bug.cgi?id=2253865>
7. Launchpad bug 1933724, "Screen goes blank after login to Wayland session (Aspeed graphics)", Supermicro X11SAE-F. <https://bugs.launchpad.net/bugs/1933724>
8. Hyprland 0.50 release notes: `render:new_render_scheduling`; the legacy renderer dropped; GLES 3.0 minimum. <https://hypr.land/news/update50/>
