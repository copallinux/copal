# The Display That Does Not Finish Drawing: Input Lag, Torn Typing and Mouse-Repaired Regions on a Software-Rendered Hyprland Desktop

*Lab Report — IEEE Format*

<!-- SPDX-License-Identifier: MIT -->
Copyright (c) 2026 Paul Richeson. MIT licensed — see `LICENSE`. Copal Linux is
an aggregation of Alpine Linux, not a derivative work of it; Alpine and its
packages remain under their own licences.

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on a Mac (the bench), and a
dual-socket Super Micro server board. 30 November 2026. Measured by the author
with an AI coding assistant (Claude) in one terminal on the bench. This report
follows `docs/visual-debugging-lab-report.md`, whose §IV.D left "partial
refresh" open and attributed it to the UTM host.*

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

## Abstract

Typing on the Copal desktop shows a visible delay, characters that arrive torn,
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

## I. Objective

1. Put numbers on "a delay of visual input" on the bench.
2. Decide whether the fault is the VM, the compositor or the renderer, now that
   bare metal shows it too.
3. Find out whether a setting, or an upgrade of Alpine or Copal, addresses it.
   This includes the user's suggestion of "the GPU buffer".
4. Explain why moving the mouse fixes stale regions.
5. Leave procedures that settle the open parts on both machines.

## II. Materials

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

## III. Method

All experiments ran live on the bench's running session. Every setting was
changed with `hyprctl keyword` and restored by a trap on exit. Each test window
went on workspace 3 and was closed afterwards. Hyprland renders only what is
visible, so the screen was switched to workspace 3 while measuring.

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

## IV. Results

### A. The renderer is still the CPU

Hyprland's log for this session reads `Renderer: llvmpipe (LLVM 22.1.3, 128
bits)`. The earlier report traced the cause to Alpine's `main/mesa/APKBUILD`,
which builds no `virgl` gallium driver on any architecture. Nothing has changed
since. `virtio_gpu_dri.so` is present, but it is the loader stub. Copal's
hyprland.conf already detects llvmpipe at line 97 and switches colour
management off; that was the fix for the black surfaces.

### B. The frame budget, measured

Under the typing load, with every setting at its normal value:

| Quantity (Hyprland overlay) | Value |
|---|---|
| Frames per second | **31** (output is 75 Hz) |
| Average frame time | **31.9 ms**, variance 61.8 ms |
| Average render time, overlay excluded | **22.4 ms**, variance 42.5 ms |
| Animation tick | **48.0 ms, 20.8 ticks/s** |

At 75 Hz a frame has 13.3 ms. A single changed character costs the compositor
about 1.7 frame budgets on average, and up to about 5 at the variance's edge.
Keystroke-to-glass latency is therefore about 22–32 ms of compositing,
plus foot's own render, the virtio transfer and UTM's presentation. The
spikes come close to 100 ms, which is where typing begins to feel delayed. The
animation clock runs at a quarter of its nominal rate, which is why workspace
slides and window fades look stepped.

### C. What the settings buy

Hyprland CPU under the same load. Two interleaved rounds, without the overlay:

| Setting | Round 1 | Round 2 |
|---|---|---|
| baseline | 76 % | 66 % |
| blur off | 76 % | 61 % |
| shadow off | 92 % | 63 % |
| blur and shadow off | 83 % | 64 % |
| `debug:damage_tracking 0` (whole frames) | **234 %** | **232 %** |

Render time without the overlay. Two rounds with the overlay on, which itself
costs CPU, so these are relative:

| Setting | Round 1 | Round 2 |
|---|---|---|
| baseline | 24.0 ms | 31.7 ms |
| animations off | 22.0 ms | 18.3 ms |
| terminal opaque (see note) | 27.1 ms | 19.7 ms |

Blur, shadows and animations each move cost by less than the spread between
two runs of the baseline. Partial damage already does its job: whole-frame
rendering costs 3.5 times as much. *Note:* the opaque run passed
`-o colors.alpha=1.0`, which foot 1.27 reports as deprecated (`[colors]` →
`[colors-dark]`). Copal's theme sets alpha under `[colors-light]`, so that run
may not have been opaque. Treat that row as unmeasured.

An earlier attempt to measure with no fixed load, using the Claude Code
spinner, read 74 % and then 16 % for the identical baseline. It was discarded.
It shows that the compositor's cost tracks whatever happens to be redrawing,
not the settings.

### D. Dropped commits

This session's log, with logging otherwise off, contains:

```
6  ERR from aquamarine ]: atomic drm: failed to commit ctm: no ctm prop support
2  ERR from aquamarine ]: drm: Cannot commit when a page-flip is awaiting
```

The `ctm` lines are harmless: virtio-gpu has no colour matrix, and the log says
so at startup. The second line is the signature of aquamarine issue #343. In
that bug an atomic commit is refused while a page flip is outstanding, and the
frame is lost. Omarchy's VM images hit it after moving to Hyprland 0.57 /
aquamarine 0.16 as a desktop that stayed black. They work around it with
`AQ_NO_ATOMIC=1`, legacy modesetting, until aquamarine PR #479 lands. On the
bench the failure is rare, two in this session, and it is not black. It is the
mechanism a partial, stale screen would need.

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

### F. Frames out of order: two buffers ping-pong on the glass (bench, 30 Nov)

While the typing load ran, the author took 38 macOS screenshots (⌘⇧3) of the
UTM window, 08:14:07–08:14:38. Flipped through in Finder, the typed line
appeared to run *backwards* at times, with the text cursor jumping back and
forth. Lateness alone cannot do that, so the shots were examined one by one.

**Inside the guest, the frames are in order.** The same load was captured with
30 `grim` shots of the typing window, 0.15 s apart. The text cursor's
position was read from each by eroding the image down to the solid cursor
block. The cursor advanced 2–3 characters a shot, **monotonically, in all
30**; the one apparent step back was the line wrapping.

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

Conclusion from the stills: they neither show nor rule out reordering on the
glass, because macOS's numbering explains their apparent disorder.

**The recording settles it: the glass does go back in time.** A ⌘⇧5 recording
of the UTM window was made during a second typing run, 09:28:20–09:28:40, with
the Mesa build running alongside. The recording starts at 09:28:27, runs
15.18 s, has 871 frames (about 57 fps) and is 2486x1294. Every frame was
extracted with its timestamp and cropped to the text lines. The cursor was
located in each by eroding to its solid block; 647 frames before the test
window closed at 12.3 s had a clean cursor.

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

The window alternates between **two pictures**. Each advances about 4
characters each time it reappears, and one runs **2 characters, about 100 ms
at 20 characters a second, behind the other**. That is the signature of two
alternating framebuffers in which the *older* one keeps being presented after
the newer one. The guest-side `grim` shots of the same load are monotonic, so
Hyprland's own output is in order. The stale buffer is chosen after it, in
how the page flips between aquamarine's two dumb buffers reach the screen. The
candidates are a flip that lands after the next one, or UTM showing the
resource that was just flipped away from. The candidate is not blur, CPU or
damage tracking, so none of §IV.C's settings could help. Two experiments
target it directly. One is virgl (§VI.D, now built), which replaces dumb
buffers with GPU resources. The other is legacy flips (`AQ_NO_ATOMIC=1`,
§VI.C), which replaces the atomic commit path. They are to be run one at a
time, re-recorded, and scored the same way.

A second recording was made with no build running, a clean baseline:
09:46:00, 14.83 s, 846 frames, 2556x1346. It shows the same thing:

| Recording | Background load | Clean frames | Backward steps | Step size |
|---|---|---|---|---|
| 09:28 | Mesa build, 3 jobs | 647 | 53 (8.2 %) | 1–2 characters |
| 09:46 | none | 826 | **71 (8.6 %)** | 61 × 2, 10 × 1 characters |

So load does not cause it. The ping-pong is also intermittent. Long stretches
track the typing perfectly, one character every three video frames (20 cps at
57 fps), and then a burst of two-buffer alternation follows:
`+0 +1 … +8 +9 | +13 +14 +12 +13 +17 +18`.

Two further facts tie in. The screenshot "8.14.10 AM 4"–"8" anomaly was in
macOS's naming, not this effect, so it is unrelated. And the user's live
impression of "time scrambled", with the cursor jumping back and forth, is
exactly this ping-pong, seen at 57 fps.

### G. Monitor-level damage is not usable (bench)

`debug:damage_tracking 1` was measured for §VI.B before leaving it on: **5
FPS, 167–191 ms per frame, Hyprland at 239 %**, against 43 FPS / 23 ms / 58 %
at level 2 in the same run. It was reverted at once. §VI.B is withdrawn as an
hour-long test; §IV.F's ordering test replaces it as the discriminator.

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

## V. Discussion

### A. One symptom, one cause, two machines

The earlier report put "partial refresh" on the UTM host, because the
compositor's screenshots were whole. A bare-metal machine with the same symptom
narrows the common factor to the software renderer feeding a dumb-buffer KMS
driver, plus the compositor's frame scheduling on top of it. The VM's transfer
to the host may still add its own share. The A/B in §IV.C shows that no amount
of trimming the desktop's looks fixes it: the floor is the CPU rasterising a
frame at all.

### B. "The GPU buffer"

There is no GPU buffer to enlarge. On both machines the framebuffers are
ordinary memory: dumb buffers that llvmpipe writes and the kernel copies. The
knobs that sound like buffer sizes all trade latency for smoothness on a real
GPU; examples are triple buffering, `render:explicit_sync` (gone in 0.54) and
direct scanout. Here they would add frames of delay to a pipeline that
already misses its budget. The upgrade that exists is a GPU, in hardware
(§V.C) or through virgl (§V.E).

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

### E. The VM: virgl is still the only GPU

UTM's host does offer VIRGL. The guest declines it because Alpine's Mesa lacks
the driver. The earlier report's route 2 still stands: build Mesa with
`-Dgallium-drivers=virgl` into `~/opt/mesa-virgl` and point `LIBGL_DRIVERS_PATH`
and `LD_LIBRARY_PATH` at it for Hyprland only. That report feared Hyprland would
demand GLES 3.2 against ANGLE-on-Metal's 3.0. Hyprland's 0.50 notes state a
GLES 3.0 floor, which lowers that risk. That has not been tried; it is
procedure §VI.D.

## VI. Procedures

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

### B. Is the stale region a damage-accounting fault? (bench, reversible)

```sh
hyprctl keyword debug:damage_tracking 1      # monitor-level: any change repaints the whole output
# use the desktop normally for an hour; note any stale patch, and whether the mouse is needed
hyprctl keyword debug:damage_tracking 2      # restore
```

Level 1 repaints everything whenever anything changes, so a lost region cannot
outlive the next change. If stale patches stop, §IV.E is confirmed. Level 1
costs less than level 0's 232 %, but it has not been measured. Measure it with
the overlay before adopting it in `local.conf`.

### C. Legacy modesetting (bench, one session)

Add `env = AQ_NO_ATOMIC,1` to `~/.config/hypr/local.conf` and log out and
back in. This is the Omarchy workaround. Then confirm `hyprland.log` says
`using the legacy drm iface` and that `Cannot commit when a page-flip is
awaiting` no longer appears over a day. Remove the line to revert.

### D. virgl Mesa (bench, an afternoon)

`apk add bison flex`, then build Mesa 26.1.6 with
`-Dgallium-drivers=virgl,llvmpipe -Dvulkan-drivers= -Dprefix=$HOME/opt/mesa-virgl`.
Start Hyprland with `LD_LIBRARY_PATH` and `LIBGL_DRIVERS_PATH` set to it, and
look for `Renderer: virgl` in the log. If Hyprland refuses the context, the log
says so; record that result here either way.

*Status, 30 Nov:* the source is in `~/src/mesa-26.1.6`. Its sha512 matches
Alpine 3.24-stable's APKBUILD; archive.mesa.org did not resolve, so it came
from mesa.freedesktop.org. The guest has no LLVM development files, so the
build pairs `virgl` with `softpipe` as the fallback, not llvmpipe. It also
needs `-Dllvm=disabled`, and in 26.1 the `gallium-vdpau` option no longer
exists. With stand-in `bison`/`flex` on the PATH, configure completes: EGL
platforms wayland, x11, surfaceless and drm; gallium `virgl softpipe`; GBM
built in. The only missing packages are `bison` and `flex`.

### E. A 60 Hz mode (bench, optional)

The output offers no 1280x800 mode at 60 Hz. A custom mode
`monitor = Virtual-1, 1280x800@60, 0x0, 1` in `local.conf` gives each frame
16.7 ms instead of 13.3 ms. That still does not fit the 22 ms measured, so
expect smoother pacing, not lower latency. It was not tried here, so as not to
modeset the live display.

## VII. Measurement scripts

The three scripts used are short shell scripts. They change only `hyprctl
keyword` values, restore them on exit, and close their own windows:

- `typer.sh`: prints 20 characters a second.
- `ab2.sh`: CPU A/B of blur, shadow and damage tracking.
- `ab3.sh`: overlay A/B of opacity and animations, plus grim crops.

They were kept in the session scratch directory. If §VI.A is to be run on the
server, fold them into `tools/copal-gfx-probe.sh` as a `--typing` mode first.

## VIII. References

1. Copal, `docs/visual-debugging-lab-report.md` — §IV.A (no virgl in Alpine's Mesa), §IV.D (partial refresh, open), §VI.B.
2. hyprwm/aquamarine issue #343 and PR #479, as cited by omacom/try-omarchy PR #442, "Keep the desktop drawing after Omarchy updates to Hyprland 0.57", merged 13 Nov 2026. <https://github.com/omacom/try-omarchy/pull/442>
3. omacom/try-omarchy issue #429. <https://github.com/omacom/try-omarchy/issues/429>
4. C. Hergert, "drm/virtio: preserve damage clips for rendered resources" and "drm/virtio: Recalculate ignore_damage_clips on every update", 3 Sep 2026, reviewed by L. Paul; applied to drm-misc-next 20 Sep 2026. <http://www.mail-archive.com/virtualization@lists.linux.dev/msg02743.html>, <http://www.mail-archive.com/virtualization@lists.linux.dev/msg02742.html>, <https://ratatoskr.run/virtualization/2026/09/17508122/t>
5. Launchpad bug 2068873, "[aspeed] gnome-shell using more than 50% of CPU by simply moving the mouse". <https://bugs.launchpad.net/bugs/2068873>
6. Red Hat bug 2253865, "drm/ast driver is not complete enough to run a Wayland compositor". <https://bugzilla.redhat.com/show_bug.cgi?id=2253865>
7. Launchpad bug 1933724, "Screen goes blank after login to Wayland session (Aspeed graphics)", Supermicro X11SAE-F. <https://bugs.launchpad.net/bugs/1933724>
8. Hyprland 0.50 release notes: `render:new_render_scheduling`; the legacy renderer dropped; GLES 3.0 minimum. <https://hypr.land/news/update50/>
