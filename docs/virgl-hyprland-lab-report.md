# Giving Hyprland the Host's GPU on Alpine: Building Mesa's virgl Driver, Measuring It, and Bringing It Into Copal

*Paul Richeson · Lab Report — IEEE Format · 30 November 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on an Apple M1 Mac (the
bench). 30 November 2026. Done by the author with an AI coding assistant
(Claude) in one terminal on the bench. Companion to
`docs/display-refresh-lab-report.md`, which found the fault this report fixes,
and `docs/visual-debugging-lab-report.md`, which first found that Alpine's Mesa
has no virgl driver.*

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-virgl-hyprland/form/seal.html)

**TL;DR.** Alpine's Mesa has no virgl driver, so a Copal guest under UTM drew its Hyprland desktop on the CPU with llvmpipe. Mesa 26.1.6 built with virgl in about nine minutes, and chosen at login by three variables, put Hyprland on the M1's GPU: 31 to 59 frames a second, render time from 22.4 to 2.8 ms, and backward steps from 71 in 826 frames to none in 1,368.

**Question.** Can a Copal guest's Hyprland desktop draw on the host's GPU without replacing any Alpine package, and does that cure its lag and its out-of-order frames?

**Summary.** Alpine builds Mesa without the virgl gallium driver on every architecture, so a Copal guest under UTM on an Apple M1 Mac drew its whole Hyprland desktop on the CPU with llvmpipe, although the host offers 3D through virtio-gpu. Typing lagged, with frames of 22 ms against a budget of 13.3 ms, and a screen recording caught the cursor stepping backward 71 times in 826 frames. Mesa 26.1.6, the version Alpine ships, from a tarball whose sha512 matches Alpine's APKBUILD, was built with virgl and softpipe in about 8 minutes 45 seconds, 1,054 steps, on the bench's four vCPUs, installed to a private prefix of 25 MB, and chosen for the Hyprland session by three environment variables at login. Hyprland asked for GLES 3.2, accepted 3.0, and reported its renderer as virgl on ANGLE over Metal. Under the same typing load, frames a second rose from 31 to 59, render time fell from 22.4 to 2.8 ms and its variance from 42.5 to 5.2 ms, Hyprland's CPU from between 61 and 92 % to 2 %, and the backward steps to 0 in 1,368 frames. The page-flip error still appeared under virgl, so it was not the cause. Desktop OpenGL stops at 2.1, and the prefix's fallback is softpipe. Of three routes to make it standard, the report recommends a prefix that Copal's installer puts in when the host offers VIRGL, alongside an Alpine merge request.

!html(copal-virgl-hyprland/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later reports carried this one forward. *Putting virgl Into the Installer*, committed on 1 December, built route 2: a copal virgl command, a build in stage 17 into /opt/copal/mesa-virgl on a guest whose host offers VIRGL, and a login script that chooses the prefix at every login, so taking the host's GPU away, or removing the prefix, puts the guest back on llvmpipe. Against Section V.C's advice it kept virgl and softpipe, without LLVM, because the prefix is chosen only where VIRGL is offered and llvmpipe stays the fallback everywhere else; QT_QUICK_BACKEND=software stays until MuseScore has been tried. The same day, *A Late Desktop With No Keyboard* found the bench's next two faults outside the graphics, a getty on tty0 and a switch from udev to mdev, and recorded the bench still on this report's hand build, with UTM offering VIRGL and EDID but neither RESOURCE_BLOB nor CONTEXT_INIT. On 5 December, *Typing That Runs Backwards on a Server's Console* isolated the mechanism Section IV.C left open: Hyprland before 0.57 judges a software renderer by the kernel driver's name, so on llvmpipe it calls glFlush where it means glFinish and commits a buffer that is still being drawn; virgl cured the bench by taking llvmpipe out of the path, not through a difference in buffers. It also found the Super Micro server's display to be a Matrox G200eW, not an ASPEED, and likewise without 3D; its fix, copal glfinish, went into the installer. *The Ping-Pong*, the post-mortem of the same day, keeps virgl as the better fix on a VM, being eight times faster, and counts five days with a cure and no cause among its lessons. No later report records route 1's merge request to Alpine, or the open tests of Section VI.D being run.

<!-- /form:update -->

**Abstract.** Alpine Linux builds Mesa without the `virgl` gallium driver on every
architecture. A Copal guest under UTM therefore draws its whole Hyprland
desktop on the CPU with llvmpipe, although the host offers 3D through
virtio-gpu. Typing in that desktop had two faults. It lagged: frames took 22 ms
against a 13.3 ms budget. And it showed time out of order: a screen recording
caught the window flipping between two framebuffers, 71 times in 826 frames,
always one or two characters apart. Mesa 26.1.6, the version Alpine ships, was
built from source with `virgl` and `softpipe` in about nine minutes on the
bench's four vCPUs. It was installed to a private prefix (25 MB) and selected
for the Hyprland session with three environment variables at login. Hyprland
then reported `Renderer: virgl (ANGLE (Apple, Apple M1, OpenGL 4.1 Metal))`.
Under the same typing load, results moved as follows:

<!-- form:g1 -->

!html(copal-virgl-hyprland/form/g1.html)

<!-- /form:g1 -->

- frame rate: **31 → 59 FPS**;
- render time: **22.4 → 2.8 ms**;
- render-time variance: **42.5 → 5.2 ms**;
- compositor CPU: **61–92 % → 2 %**;
- recorded backward steps: **71 of 826 frames → 0 of 1,368**.

<!-- form:g2 -->

!html(copal-virgl-hyprland/form/g2.html)

<!-- /form:g2 -->

<!-- form:b1 -->

!html(copal-virgl-hyprland/form/b1.html)

<!-- /form:b1 -->

The user's verdict: "It worked perfectly." This report gives the build, the
switch, the measurements and the limits. Desktop OpenGL stops at 2.1 under
ANGLE-on-Metal, and the prefix's software fallback is softpipe, not llvmpipe.
It then sets out three ways to make this standard: an Alpine merge request,
a Copal-built prefix installed by the installer when the VIRGL bit is offered,
and the per-user switch used today. It recommends the second, alongside the
first.

<!-- form:g3 -->

!html(copal-virgl-hyprland/form/g3.html)

<!-- /form:g3 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** Paul's computer has a pretend computer living inside it, and the pretend computer shows a desktop, the screen where you type. To draw that screen, it needs a helper that hands the drawing to the real computer's picture chip, which is very good at drawing. That helper had been left out, so the pretend computer drew every picture by itself, slowly, and the letters Paul typed sometimes jumped back and forward. So the helper was built from its recipe, kept in a box of its own, and switched on when Paul logs in. Now the picture chip does the drawing: twice as many pictures each second, and the letters never jump back. Paul said it worked perfectly. Next, Copal can give that helper to every pretend computer it sets up. (Figs. P1 and P2.)

!html(copal-virgl-hyprland/form/pass1.html)

**For everyone.** The bench is a Copal guest: Alpine Linux under UTM on an Apple M1 Mac. Its desktop, Hyprland, draws through Mesa, the library that turns drawing calls into pixels. The Mac offers its GPU through a virtual device, virtio-gpu, but only Mesa's virgl driver can use it, and Alpine leaves virgl out. So Mesa drew on the CPU with llvmpipe: typing lagged, and a recording caught the cursor stepping backward. Mesa 26.1.6, the version Alpine ships, was built with virgl into a private folder in about nine minutes, tried in a nested Hyprland, then switched on by three lines in the login profile. Measured as before, frames a second rose from 31 to 59, render time fell from 22.4 to 2.8 ms, and no frame went backward. Desktop OpenGL stops at 2.1. The report recommends that Copal's installer build it wherever the host offers VIRGL, and that Alpine be asked to build virgl too. (Figs. P3 and P4.)

!html(copal-virgl-hyprland/form/pass2.html)

**For the engineer.** The prefix is Mesa 26.1.6 built with -Dgallium-drivers=virgl,softpipe and -Dllvm=disabled: 1,054 steps in Δt = 09:27:48 − 09:19:03 = 8 min 45 s, 25 MB installed. Three variables choose it: LD_LIBRARY_PATH = m, where m is the prefix's lib folder, and LIBGL_DRIVERS_PATH and GBM_BACKENDS_PATH, the dri and gbm folders inside m. Refused GLES 3.2, Hyprland takes 3.0 from virgl on ANGLE over Metal. A frame's budget in milliseconds is b = 1000 ÷ f, where f is the output's refresh rate in hertz: a budget of 13.3 ms is f = 75 Hz. Render time fell from r₀ = 22.4 ms on llvmpipe to r₁ = 2.8 ms on virgl, so r₀ ÷ r₁ = 8. The backward share is p = k ÷ n, where k is the cursor's steps back and n the frames scored: 71 ÷ 826 = 8.6 % before, 0 ÷ 1,368 after. The installer's test is bit 0, VIRGL, of the device's features. (Figs. P5 and P6.)

!html(copal-virgl-hyprland/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-virgl-hyprland/form/map1.html)

<!-- /form:map1 -->

1. Get a GPU under Hyprland in the Copal guest without replacing any Alpine
   package.
2. Measure the result against the CPU-rendered baseline with the same load and
   the same scoring.
3. Settle whether the out-of-order frames of the companion report go away.
4. Lay out how Copal should ship this, and what Alpine itself could change.

<!-- form:s1 -->

!html(copal-virgl-hyprland/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-virgl-hyprland/form/map2.html)

<!-- /form:map2 -->

| Item | Detail |
|---|---|
| Host | Apple M1 Mac, UTM (QEMU backend), display device virtio-gpu with the VIRGL feature bit offered |
| Guest | Alpine 3.24.3 aarch64, `linux-lts` 6.18.58, 4 vCPU, 7.6 GiB, 1280x800 output `Virtual-1` |
| Compositor | Hyprland 0.54.3, aquamarine 0.12.0 |
| System Mesa | 26.1.6-r0 (`mesa-dri-gallium`, `mesa-egl`, `mesa-gles`, `mesa-gbm`, `mesa-gl`); gallium drivers r300, r600, radeonsi, nouveau, llvmpipe, zink (+ the aarch64 SoC drivers); **no virgl** |
| Source | `mesa-26.1.6.tar.xz` from mesa.freedesktop.org (archive.mesa.org did not resolve); sha512 `6746b73f…7f0b`, **identical to Alpine 3.24-stable's APKBUILD** |
| Build tools | gcc, meson, ninja, python3-mako, libdrm-dev, Wayland and X11 headers (present); `bison` and `flex` (added with `doas apk add bison flex`); no LLVM development files |
| Load | a foot window printing 20 characters a second on workspace 3 |
| Measures | Hyprland's `debug:overlay`; Hyprland CPU from `/proc/PID/stat`; a macOS ⌘⇧5 recording of the UTM window, about 57 fps, scored frame by frame (§VII) |

<!-- form:s2 -->

!html(copal-virgl-hyprland/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-virgl-hyprland/form/map3.html)

<!-- /form:map3 -->

<!-- form:s3 -->

!html(copal-virgl-hyprland/form/s3.html)

<!-- /form:s3 -->

### A. Build

```sh
doas apk add bison flex
mkdir -p ~/src && tar -C ~/src -xf mesa-26.1.6.tar.xz
cd ~/src/mesa-26.1.6
meson setup build-virgl --prefix=$HOME/opt/mesa-virgl --buildtype=release \
  -Dgallium-drivers=virgl,softpipe -Dvulkan-drivers= \
  -Dplatforms=wayland,x11 -Dgbm=enabled -Degl=enabled \
  -Dgles1=disabled -Dgles2=enabled -Dglx=dri -Dllvm=disabled \
  -Dvideo-codecs= -Dgallium-va=disabled -Dgallium-rusticl=false \
  -Dlibunwind=disabled -Dvalgrind=disabled
nice -n 10 ninja -C build-virgl -j3
ninja -C build-virgl install
```

<!-- form:s4 -->

!html(copal-virgl-hyprland/form/s4.html)

<!-- /form:s4 -->

Notes from the configure runs:

- `-Dgallium-vdpau` no longer exists in 26.1; passing it is an error.
- There is no `llvm-config` on the guest, so llvmpipe cannot be built here, and
  `softpipe` is the software fallback inside the prefix.
- Configure with stand-in `bison`/`flex` found no other missing dependency.
  Those two were the only packages the build needed.

<!-- form:g4 -->

!html(copal-virgl-hyprland/form/g4.html)

<!-- /form:g4 -->

<!-- form:b2 -->

!html(copal-virgl-hyprland/form/b2.html)

<!-- /form:b2 -->

Configure finished at 09:19:03 and the build at 09:27:48: **1,054 steps in
about 8 min 45 s** at 3 jobs and nice 10, while the desktop stayed in use. The
prefix is 25 MB, and its `libgallium-26.1.6.so` is 21.7 MB against the
system's 37.2 MB, because it holds two drivers, not a dozen. The source tree
with the build is 531 MB and can be deleted.

<!-- form:g5 -->

!html(copal-virgl-hyprland/form/g5.html)

<!-- /form:g5 -->

### B. Verification before touching the session

1. `eglinfo -B -p gbm` with the three variables set (§III.C): it returned
   `virgl (ANGLE (Apple, Apple M1, OpenGL 4.1 Metal - 90.5))`, GLES 3.0.
2. A **nested Hyprland** in a window on workspace 3, with the same variables
   and a minimal config. Its own log read `EGL: Failed to create a context with
   GLES3.2, retrying 3.0`, then `Renderer: virgl (…)`. It started its event
   loop, logged no shader or GL errors, and shut down cleanly. The user's
   session was untouched.

<!-- form:s5 -->

!html(copal-virgl-hyprland/form/s5.html)

<!-- /form:s5 -->

### C. The switch

Inserted into `~/.profile` above the `copal autostart` block. The original was
kept as `~/.profile.before-virgl`, and the paste-ready snippet is given in
§VI.B:

<!-- form:s6 -->

!html(copal-virgl-hyprland/form/s6.html)

<!-- /form:s6 -->

```sh
_m=$HOME/opt/mesa-virgl/lib
export LD_LIBRARY_PATH=$_m LIBGL_DRIVERS_PATH=$_m/dri GBM_BACKENDS_PATH=$_m/gbm
unset _m
```

A logout and login (a guest restart also works) starts Hyprland, and every
program it launches, with the prefix's `libEGL`, `libGL`, `libgbm` and
`libgallium`. The prefix is self-contained: it does not mix with the system's
Mesa libraries. Undo: `cp ~/.profile.before-virgl ~/.profile` and log in
again.

<!-- form:g6 -->

!html(copal-virgl-hyprland/form/g6.html)

<!-- /form:g6 -->

### D. Measurement

The load, overlay capture, CPU sampling and recording procedure are those of
the companion report, unchanged, so the numbers compare directly. The scoring
script is in §VII.

<!-- form:s7 -->

!html(copal-virgl-hyprland/form/s7.html)

<!-- /form:s7 -->

## IV. Results

<!-- form:map4 -->

!html(copal-virgl-hyprland/form/map4.html)

<!-- /form:map4 -->

<!-- form:s8 -->

!html(copal-virgl-hyprland/form/s8.html)

<!-- /form:s8 -->

### A. The renderer

```
CDRMRenderer: eglCreateContext failed with GLES 3.2, retrying GLES 3.0
Renderer: virgl (ANGLE (Apple, Apple M1, OpenGL 4.1 Metal - 90.5))
```

<!-- form:s9 -->

!html(copal-virgl-hyprland/form/s9.html)

<!-- /form:s9 -->

Hyprland 0.54.3 asks for GLES 3.2, accepts 3.0, and renders correctly on it.
The bar, wallpaper, blur, shadows, rounded corners and terminal text were all
correct in every captured frame. The earlier fear that Hyprland would refuse
ANGLE's ES 3.0 did not come true.

<!-- form:g7 -->

!html(copal-virgl-hyprland/form/g7.html)

<!-- /form:g7 -->

<!-- form:b3 -->

!html(copal-virgl-hyprland/form/b3.html)

<!-- /form:b3 -->

Xwayland programs get the GPU too: `glxinfo -B` reports the same virgl
renderer. They get **OpenGL 2.1**, though, which is the compatibility profile
ANGLE-on-Metal exposes (§V.B).

<!-- form:g8 -->

!html(copal-virgl-hyprland/form/g8.html)

<!-- /form:g8 -->

### B. Before and after

Same guest, same load, same output:

<!-- form:s10 -->

!html(copal-virgl-hyprland/form/s10.html)

<!-- /form:s10 -->

| Measure | CPU (llvmpipe) | GPU (virgl) | Change |
|---|---|---|---|
| Frames per second (overlay) | 31 | **59** | ×1.9 |
| Average frame time | 31.9 ms | 16.7 ms | holds 60 Hz |
| Average render time, overlay excluded | 22.4 ms | **2.8 ms** | ÷8 |
| Render-time variance | 42.5 ms | **5.2 ms** | ÷8 |
| Hyprland CPU while typing | 61–92 % | **2 %** | ÷30–45 |
| Recording: frames scored | 826 | 1,368 | |
| Recording: cursor stepped **back** | **71** (8.6 %) | **0** | gone |
| Recording: cursor stepped forward / held | 195 / 559 | 428 / 939 | |

*[Correction, 8 December 2026: At 16.7 ms a frame, 1000 ÷ 16.7 ≈ 60 frames a second, as the overlay's 59 shows. But the budget the Abstract gives, 13.3 ms, is 1000 ÷ 75: a 75 Hz output, as the companion report measured it. So under virgl the desktop held about 60 frames a second, not the output's 75; it is the render time, 2.8 ms, that fits inside 13.3 ms.]*

The forward-to-held ratio is close to 1:2 in the virgl recording. That is
exactly 20 characters a second sampled at about 57 fps, so every keystroke
reached the glass in its own frame, in order. *[Correction, 8 December 2026: at 20 characters a second and about 57 frames a second, 20 frames in 57 would step forward and 37 hold, a ratio of 1 to 1.85; the recording's 428 forward to 939 held is 1 to 2.19, and 428 forward steps in 1,367, at 57 frames a second, are about 17.8 a second. Both are near 1 to 2, but the match is not exact.]*

<!-- form:g9 -->

!html(copal-virgl-hyprland/form/g9.html)

<!-- /form:g9 -->

### C. What did not change

Under virgl, aquamarine still logged `drm: Cannot commit when a page-flip is
awaiting` 3 times in the first minutes of the session, yet no frame went
backward. So that error was **not** the cause of the out-of-order frames, and
the companion report's §IV.E hypothesis about it is weakened. The likelier
cause lies in the dumb-buffer path that llvmpipe uses, which virgl replaces
with host GPU resources. One possibility is how virtio-gpu flushes, or how UTM
presents, alternating dumb buffers. This is inferred from the before/after;
the mechanism was not isolated.

<!-- form:s11 -->

!html(copal-virgl-hyprland/form/s11.html)

<!-- /form:s11 -->

<!-- form:b4 -->

!html(copal-virgl-hyprland/form/b4.html)

<!-- /form:b4 -->

*Update (5 Dec):* isolated on bosporus, a bare-metal server with a Matrox G200eW.
Hyprland 0.54 decides "software renderer" from the KMS driver's name, so on
llvmpipe it calls `glFlush()`, not `glFinish()`, and commits a buffer that
llvmpipe's threads are still drawing. virgl cured it here by taking llvmpipe out
of the path. See `docs/bosporus-display-lab-report.md` §IV.F–G.

<!-- form:g10 -->

!html(copal-virgl-hyprland/form/g10.html)

<!-- /form:g10 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-virgl-hyprland/form/map5.html)

<!-- /form:map5 -->

<!-- form:s12 -->

!html(copal-virgl-hyprland/form/s12.html)

<!-- /form:s12 -->

### A. Why this is the fix and the settings were not

The companion report measured blur, shadows, animations and damage tracking:
none moved render time beyond the noise. The cost was the CPU rasterizing every
damaged pixel. The ordering fault sat in the buffer path, which no Hyprland
setting chooses. Moving rendering to the host GPU removed both at once,
because it removes the software path end to end.

<!-- form:s13 -->

!html(copal-virgl-hyprland/form/s13.html)

<!-- /form:s13 -->

### B. Limits

1. **Desktop OpenGL 2.1.** ANGLE-on-Metal gives virgl GLES 3.0 and GL 2.1. A
   program that needs GL 3.3 core or later will now **fail to create a
   context** rather than run slowly on llvmpipe. That includes Blender,
   Godot's GL renderer, some emulators and some Qt Quick 6 paths. In the
   prefix, `LIBGL_ALWAYS_SOFTWARE=1` gives softpipe, which is correct but very
   slow. Unsetting the three variables for one program gives the system's
   llvmpipe:
   `env -u LD_LIBRARY_PATH -u LIBGL_DRIVERS_PATH -u GBM_BACKENDS_PATH prog`.
2. **softpipe, not llvmpipe, as the fallback** inside the prefix. The fix is to
   build with LLVM, `apk add llvm-dev` and `-Dgallium-drivers=virgl,llvmpipe`,
   at the cost of a longer build and a larger prefix.
3. **`LD_LIBRARY_PATH` is inherited by everything** started from the
   session. This is intended, but it means a terminal-launched program and a
   menu-launched one behave the same. A program run over SSH or from a tty does
   not see it.
4. **Version drift.** The prefix is self-contained and links only libdrm,
   wayland, X11, expat, zlib and zstd, whose ABIs are stable. It will keep
   working across Alpine point releases, but it will not get Mesa's fixes.
   Rebuild it when Alpine moves Mesa.
5. **Copal's VM-specific workarounds now outlive their cause.**
   - `/etc/profile.d/copal-vm-gfx.sh` sets `QT_QUICK_BACKEND=software`,
     written by `configure_vm_graphics_env` because Qt Quick crashed on
     llvmpipe (MuseScore). Under virgl it may be unnecessary or, given GL
     2.1, still needed; it has not been tested.
   - `render:cm_enabled = false` in `local.conf` was a fix for llvmpipe's
     black layer surfaces; re-enabling it under virgl has not been tested.
6. **Bare metal is a different problem.** The Super Micro server's ASPEED
   display has no 3D at all. virgl is a virtual GPU and does not apply there;
   a real card does (companion report §V.C).

<!-- form:s14 -->

!html(copal-virgl-hyprland/form/s14.html)

<!-- /form:s14 -->

<!-- form:g11 -->

!html(copal-virgl-hyprland/form/g11.html)

<!-- /form:g11 -->

### C. Three ways to make it standard

| Route | Who changes what | Gain | Cost |
|---|---|---|---|
| 1. **Alpine merge request** | add `virgl` to `_gallium_drivers` in `main/mesa/APKBUILD` | every Alpine guest on QEMU, UTM, libvirt and GNOME Boxes gets 3D with no Copal code | Alpine's choice, on Alpine's schedule; virgl is small and is built by Debian, Fedora and Arch |
| 2. **Copal prefix, installed by the installer** | build `/opt/copal/mesa-virgl` per architecture once; the installer unpacks it and writes the three variables to `/etc/profile.d` **only** when the virtio-gpu device offers VIRGL | every Copal guest, now | a tarball per arch to build and keep current with Alpine's Mesa |
| 3. **Per user, today's switch** | `~/opt/mesa-virgl` and three lines in `~/.profile` | done, on this guest | by hand, per machine |

<!-- form:s15 -->

!html(copal-virgl-hyprland/form/s15.html)

<!-- /form:s15 -->

**Recommendation: 2 now, and 1 in parallel.** Route 2 fits the installer's
existing shape. `configure_vm_graphics_env` in `copal-prep.sh` already detects
a virtio-gpu guest. It needs one more test, the VIRGL bit, which is bit 0 of
`/sys/bus/virtio/devices/virtio*/features` for the device bound to
`virtio_gpu`, read as in the earlier report. Then two outcomes:

<!-- form:g12 -->

!html(copal-virgl-hyprland/form/g12.html)

<!-- /form:g12 -->

- **VIRGL offered:** install the prefix and write
  `/etc/profile.d/copal-virgl.sh` with the three exports. Drop
  `QT_QUICK_BACKEND=software` once MuseScore has been tried.
- **VIRGL not offered** (UTM's "virtio-ramfb", or a host without GL): keep
  today's llvmpipe and the Qt setting.

<!-- form:g13 -->

!html(copal-virgl-hyprland/form/g13.html)

<!-- /form:g13 -->

<!-- form:b5 -->

!html(copal-virgl-hyprland/form/b5.html)

<!-- /form:b5 -->

The prefix should be built with LLVM, so its fallback is llvmpipe. It should
live in `/opt`, not `$HOME`, so that every user and the greeter-less tty1
autologin share it. The build is deterministic from Alpine's own tarball and
checksum, so it can be done at install time on the guest (about 9 minutes on 4
vCPU) or fetched pre-built. Building on the guest keeps Copal free of binary
artifacts, at the price of `bison`, `flex`, `meson` and the headers in the
install set.

<!-- form:g14 -->

!html(copal-virgl-hyprland/form/g14.html)

<!-- /form:g14 -->

When Alpine takes route 1, route 2's installer step should detect a system
`virgl` (`strings /usr/lib/libgallium-*.so | grep -q virgl_`) and step aside.

<!-- form:g15 -->

!html(copal-virgl-hyprland/form/g15.html)

<!-- /form:g15 -->

## VI. Procedures

<!-- form:map6 -->

!html(copal-virgl-hyprland/form/map6.html)

<!-- /form:map6 -->

<!-- form:s16 -->

!html(copal-virgl-hyprland/form/s16.html)

<!-- /form:s16 -->

### A. Confirm a session is on the GPU

```sh
grep -h 'Renderer:' "$XDG_RUNTIME_DIR"/hypr/*/hyprland.log | tail -1
```

Expect `virgl (…)`. `llvmpipe` means the variables did not reach Hyprland:
check `~/.profile` and log out and in.

<!-- form:s17 -->

!html(copal-virgl-hyprland/form/s17.html)

<!-- /form:s17 -->

### B. Enable it on another Copal guest (per user, route 3)

Build the prefix as in §III.A, then paste:

```sh
cp ~/.profile ~/.profile.before-virgl &&
awk '/^# >>> copal autostart >>>/ {
  print "# virgl Mesa (docs/virgl-hyprland-lab-report.md). Undo: cp ~/.profile.before-virgl ~/.profile"
  print "_m=$HOME/opt/mesa-virgl/lib"
  print "export LD_LIBRARY_PATH=$_m LIBGL_DRIVERS_PATH=$_m/dri GBM_BACKENDS_PATH=$_m/gbm"
  print "unset _m"
}
{ print }' ~/.profile.before-virgl > ~/.profile &&
sh -n ~/.profile && grep -n -A3 "virgl Mesa" ~/.profile
```

Log out and in. If the desktop does not come up, press Ctrl-C at the 5-second
prompt, restore the backup, and log in again.

<!-- form:s18 -->

!html(copal-virgl-hyprland/form/s18.html)

<!-- /form:s18 -->

### C. Re-measure

Run the typing load on workspace 3 and record the UTM window with ⌘⇧5 for 10–15
s. On the Mac, run `chmod -R go+rX` on the shared folder, because macOS saves
recordings mode 600 and the guest reads them through group 20 (`staff` on the
Mac, `dialout` in the guest). Then score the recording (§VII). Pass: zero
backward steps.

<!-- form:s19 -->

!html(copal-virgl-hyprland/form/s19.html)

<!-- /form:s19 -->

### D. Open tests

1. MuseScore 4 with `QT_QUICK_BACKEND` unset, under virgl.
2. `render:cm_enabled` back on under virgl: are layer-shell surfaces still black?
3. A GL 3.3 program (e.g. `glxgears` is 2.1; try `blender --factory-startup`) to
   document the failure mode.
4. An x86_64 guest (QEMU/libvirt on a Linux host with virgl) to confirm the
   recipe is architecture-neutral.
5. The prefix built with LLVM (`virgl,llvmpipe`): time, size, and the fallback
   check with `LIBGL_ALWAYS_SOFTWARE=1`.

<!-- form:s20 -->

!html(copal-virgl-hyprland/form/s20.html)

<!-- /form:s20 -->

## VII. Measurement scripts

<!-- form:map7 -->

!html(copal-virgl-hyprland/form/map7.html)

<!-- /form:map7 -->

**Load** (`typer.sh`):

```sh
#!/bin/sh
# 20 characters a second, wrapping lines: a steady stand-in for typing.
t="the quick brown fox jumps over the lazy dog 0123456789 "
while :; do i=1; while [ $i -le ${#t} ]; do
  printf '%s' "$(printf '%s' "$t" | cut -c$i)"; sleep 0.05; i=$((i+1))
done; done
```

<!-- form:g16 -->

!html(copal-virgl-hyprland/form/g16.html)

<!-- /form:g16 -->

**Scoring a recording.** Crop the text lines, erode each frame down to the
solid cursor block, and count steps. Adjust the crop to the recording's size:

<!-- form:s21 -->

!html(copal-virgl-hyprland/form/s21.html)

<!-- /form:s21 -->

```sh
f=recording.mov; mkdir -p fr && cd fr
ffmpeg -v error -i "../$f" -vf "crop=iw:200:0:80,scale=iw/2:100" -fps_mode passthrough fr%05d.png
for p in fr*.png; do
  magick "$p" -chop 12x4 -colorspace gray -threshold 25% -negate \
    -morphology Erode Rectangle:5x12 -trim -format '%X %Y %w\n' info: | tr -d +
done > cur.txt
awk '$3==5 { p = int(($2+10)/20)*2000 + $1; n++
  if (n>1) { d=p-prev; if (d<0 && d>-1500) back++; else if (d>0) fwd++; else if (d==0) same++ }
  prev=p }
  END { printf "frames %d forward %d same %d backward %d\n", n, fwd, same, back }' cur.txt
```

`-chop 12x4` removes the UTM window's dark left edge, which would otherwise
survive the erosion. A width of 5 identifies the cursor block at this scale.
A row change of 20 px is a line wrap, not a step back.

<!-- form:g17 -->

!html(copal-virgl-hyprland/form/g17.html)

<!-- /form:g17 -->

<!-- form:data -->

## Test Data and Simulations

What was measured, and how. On the bench, under the companion report's load, a foot window printing 20 characters a second on workspace 3, three things were read: Hyprland's debug overlay, for frames a second, frame time, render time and its variance; Hyprland's CPU, from /proc/PID/stat; and a macOS ⌘⇧5 recording of the UTM window, at about 57 frames a second, scored frame by frame by cropping the text lines, eroding each frame to the cursor block and counting its steps forward, held and back (Section VII). The llvmpipe column is the companion report's baseline, taken with the same load and scoring; the virgl column was taken after the switch. The build was timed by the clock, from the end of configure at 09:19:03 to the end of the build at 09:27:48.

| Measure | CPU (llvmpipe) | GPU (virgl) |
|---|---|---|
| Frames per second (overlay) | 31 | 59 |
| Average frame time | 31.9 ms | 16.7 ms |
| Average render time, overlay excluded | 22.4 ms | 2.8 ms |
| Render-time variance | 42.5 ms | 5.2 ms |
| Hyprland CPU while typing | 61–92 % | 2 % |
| Recording: frames scored | 826 | 1,368 |
| Recording: cursor stepped back | 71 (8.6 %) | 0 |
| Recording: cursor stepped forward / held | 195 / 559 | 428 / 939 |

!html(copal-virgl-hyprland/form/data.html)

Figs. T1 and T2 are a replay of the measured numbers in the table above, not a simulation: the render times on llvmpipe and on virgl, drawn against the budget of 13.3 ms that the Abstract gives, 1000 ÷ 75 milliseconds; and the recordings' steps forward, held and back under each. The report models nothing, so nothing here is run forward.

<!-- /form:data -->

## VIII. References

<!-- form:map8 -->

!html(copal-virgl-hyprland/form/map8.html)

<!-- /form:map8 -->

1. Copal, `docs/display-refresh-lab-report.md` — the fault, the CPU baseline, the first two recordings.
2. Copal, `docs/visual-debugging-lab-report.md` §IV.A — the VIRGL feature bit; Alpine's `_gallium_drivers`.
3. Alpine aports, `main/mesa/APKBUILD`, 3.24-stable — `pkgver=26.1.6`, `_gallium_drivers="r300,r600,radeonsi,nouveau,llvmpipe,zink"`, the tarball's sha512. <https://gitlab.alpinelinux.org/alpine/aports/-/blob/3.24-stable/main/mesa/APKBUILD>
4. Mesa 26.1.6 source. <https://mesa.freedesktop.org/archive/mesa-26.1.6.tar.xz>
5. Hyprland 0.50 release notes — the GLES 3.0 floor. <https://hypr.land/news/update50/>
6. Copal, `copal-prep.sh` `configure_vm_graphics_env` — the virtio-gpu detection and `QT_QUICK_BACKEND=software`.
