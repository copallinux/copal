# Giving Hyprland the Host's GPU on Alpine: Building Mesa's virgl Driver, Measuring It, and Bringing It Into Copal

*Lab Report — IEEE Format*

<!-- SPDX-License-Identifier: MIT -->
Copyright (c) 2026 Paul Richeson. MIT licensed — see `LICENSE`. Copal Linux is
an aggregation of Alpine Linux, not a derivative work of it; Alpine and its
packages remain under their own licences.

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on an Apple M1 Mac (the
bench). 30 November 2026. Done by the author with an AI coding assistant
(Claude) in one terminal on the bench. Companion to
`docs/display-refresh-lab-report.md`, which found the fault this report fixes,
and `docs/visual-debugging-lab-report.md`, which first found that Alpine's Mesa
has no virgl driver.*

---

## Abstract

Alpine Linux builds Mesa without the `virgl` gallium driver on every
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

- frame rate: **31 → 59 FPS**;
- render time: **22.4 → 2.8 ms**;
- render-time variance: **42.5 → 5.2 ms**;
- compositor CPU: **61–92 % → 2 %**;
- recorded backward steps: **71 of 826 frames → 0 of 1,368**.

The user's verdict: "IT WORKED PERFECT". This report gives the build, the
switch, the measurements and the limits. Desktop OpenGL stops at 2.1 under
ANGLE-on-Metal, and the prefix's software fallback is softpipe, not llvmpipe.
It then sets out three ways to make this standard: an Alpine merge request,
a Copal-built prefix installed by the installer when the VIRGL bit is offered,
and the per-user switch used today. It recommends the second, alongside the
first.

## I. Objective

1. Get a GPU under Hyprland in the Copal guest without replacing any Alpine
   package.
2. Measure the result against the CPU-rendered baseline with the same load and
   the same scoring.
3. Settle whether the out-of-order frames of the companion report go away.
4. Lay out how Copal should ship this, and what Alpine itself could change.

## II. Materials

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

## III. Method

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

Notes from the configure runs:

- `-Dgallium-vdpau` no longer exists in 26.1; passing it is an error.
- There is no `llvm-config` on the guest, so llvmpipe cannot be built here, and
  `softpipe` is the software fallback inside the prefix.
- Configure with stand-in `bison`/`flex` found no other missing dependency.
  Those two were the only packages the build needed.

Configure finished at 09:19:03 and the build at 09:27:48: **1,054 steps in
about 8 min 45 s** at 3 jobs and nice 10, while the desktop stayed in use. The
prefix is 25 MB, and its `libgallium-26.1.6.so` is 21.7 MB against the
system's 37.2 MB, because it holds two drivers, not a dozen. The source tree
with the build is 531 MB and can be deleted.

### B. Verification before touching the session

1. `eglinfo -B -p gbm` with the three variables set (§III.C): it returned
   `virgl (ANGLE (Apple, Apple M1, OpenGL 4.1 Metal - 90.5))`, GLES 3.0.
2. A **nested Hyprland** in a window on workspace 3, with the same variables
   and a minimal config. Its own log read `EGL: Failed to create a context with
   GLES3.2, retrying 3.0`, then `Renderer: virgl (…)`. It started its event
   loop, logged no shader or GL errors, and shut down cleanly. The user's
   session was untouched.

### C. The switch

Inserted into `~/.profile` above the `copal autostart` block. The original was
kept as `~/.profile.before-virgl`, and the paste-ready snippet is given in
§VI.B:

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

### D. Measurement

The load, overlay capture, CPU sampling and recording procedure are those of
the companion report, unchanged, so the numbers compare directly. The scoring
script is in §VII.

## IV. Results

### A. The renderer

```
CDRMRenderer: eglCreateContext failed with GLES 3.2, retrying GLES 3.0
Renderer: virgl (ANGLE (Apple, Apple M1, OpenGL 4.1 Metal - 90.5))
```

Hyprland 0.54.3 asks for GLES 3.2, accepts 3.0, and renders correctly on it.
The bar, wallpaper, blur, shadows, rounded corners and terminal text were all
correct in every captured frame. The earlier fear that Hyprland would refuse
ANGLE's ES 3.0 did not come true.

Xwayland programs get the GPU too: `glxinfo -B` reports the same virgl
renderer. They get **OpenGL 2.1**, though, which is the compatibility profile
ANGLE-on-Metal exposes (§V.B).

### B. Before and after

Same guest, same load, same output:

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

The forward-to-held ratio is close to 1:2 in the virgl recording. That is
exactly 20 characters a second sampled at about 57 fps, so every keystroke
reached the glass in its own frame, in order.

### C. What did not change

Under virgl, aquamarine still logged `drm: Cannot commit when a page-flip is
awaiting` 3 times in the first minutes of the session, yet no frame went
backward. So that error was **not** the cause of the out-of-order frames, and
the companion report's §IV.E hypothesis about it is weakened. The likelier
cause lies in the dumb-buffer path that llvmpipe uses, which virgl replaces
with host GPU resources. One possibility is how virtio-gpu flushes, or how UTM
presents, alternating dumb buffers. This is inferred from the before/after;
the mechanism was not isolated.

*Update (5 Dec):* isolated on bosporus, a bare-metal server with a Matrox G200eW.
Hyprland 0.54 decides "software renderer" from the KMS driver's name, so on
llvmpipe it calls `glFlush()`, not `glFinish()`, and commits a buffer that
llvmpipe's threads are still drawing. virgl cured it here by taking llvmpipe out
of the path. See `docs/bosporus-display-lab-report.md` §IV.F–G.

## V. Discussion

### A. Why this is the fix and the settings were not

The companion report measured blur, shadows, animations and damage tracking:
none moved render time beyond the noise. The cost was the CPU rasterising every
damaged pixel. The ordering fault sat in the buffer path, which no Hyprland
setting chooses. Moving rendering to the host GPU removed both at once,
because it removes the software path end to end.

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

### C. Three ways to make it standard

| Route | Who changes what | Gain | Cost |
|---|---|---|---|
| 1. **Alpine merge request** | add `virgl` to `_gallium_drivers` in `main/mesa/APKBUILD` | every Alpine guest on QEMU, UTM, libvirt and GNOME Boxes gets 3D with no Copal code | Alpine's choice, on Alpine's schedule; virgl is small and is built by Debian, Fedora and Arch |
| 2. **Copal prefix, installed by the installer** | build `/opt/copal/mesa-virgl` per architecture once; the installer unpacks it and writes the three variables to `/etc/profile.d` **only** when the virtio-gpu device offers VIRGL | every Copal guest, now | a tarball per arch to build and keep current with Alpine's Mesa |
| 3. **Per user, today's switch** | `~/opt/mesa-virgl` and three lines in `~/.profile` | done, on this guest | by hand, per machine |

**Recommendation: 2 now, and 1 in parallel.** Route 2 fits the installer's
existing shape. `configure_vm_graphics_env` in `copal-prep.sh` already detects
a virtio-gpu guest. It needs one more test, the VIRGL bit, which is bit 0 of
`/sys/bus/virtio/devices/virtio*/features` for the device bound to
`virtio_gpu`, read as in the earlier report. Then two outcomes:

- **VIRGL offered:** install the prefix and write
  `/etc/profile.d/copal-virgl.sh` with the three exports. Drop
  `QT_QUICK_BACKEND=software` once MuseScore has been tried.
- **VIRGL not offered** (UTM's "virtio-ramfb", or a host without GL): keep
  today's llvmpipe and the Qt setting.

The prefix should be built with LLVM, so its fallback is llvmpipe. It should
live in `/opt`, not `$HOME`, so that every user and the greeter-less tty1
autologin share it. The build is deterministic from Alpine's own tarball and
checksum, so it can be done at install time on the guest (about 9 minutes on 4
vCPU) or fetched pre-built. Building on the guest keeps Copal free of binary
artefacts, at the price of `bison`, `flex`, `meson` and the headers in the
install set.

When Alpine takes route 1, route 2's installer step should detect a system
`virgl` (`strings /usr/lib/libgallium-*.so | grep -q virgl_`) and step aside.

## VI. Procedures

### A. Confirm a session is on the GPU

```sh
grep -h 'Renderer:' "$XDG_RUNTIME_DIR"/hypr/*/hyprland.log | tail -1
```

Expect `virgl (…)`. `llvmpipe` means the variables did not reach Hyprland:
check `~/.profile` and log out and in.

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

### C. Re-measure

Run the typing load on workspace 3 and record the UTM window with ⌘⇧5 for 10–15
s. On the Mac, run `chmod -R go+rX` on the shared folder, because macOS saves
recordings mode 600 and the guest reads them through group 20 (`staff` on the
Mac, `dialout` in the guest). Then score the recording (§VII). Pass: zero
backward steps.

### D. Open tests

1. MuseScore 4 with `QT_QUICK_BACKEND` unset, under virgl.
2. `render:cm_enabled` back on under virgl: are layer-shell surfaces still black?
3. A GL 3.3 program (e.g. `glxgears` is 2.1; try `blender --factory-startup`) to
   document the failure mode.
4. An x86_64 guest (QEMU/libvirt on a Linux host with virgl) to confirm the
   recipe is architecture-neutral.
5. The prefix built with LLVM (`virgl,llvmpipe`): time, size, and the fallback
   check with `LIBGL_ALWAYS_SOFTWARE=1`.

## VII. Measurement scripts

**Load** (`typer.sh`):

```sh
#!/bin/sh
# 20 characters a second, wrapping lines: a steady stand-in for typing.
t="the quick brown fox jumps over the lazy dog 0123456789 "
while :; do i=1; while [ $i -le ${#t} ]; do
  printf '%s' "$(printf '%s' "$t" | cut -c$i)"; sleep 0.05; i=$((i+1))
done; done
```

**Scoring a recording.** Crop the text lines, erode each frame down to the
solid cursor block, and count steps. Adjust the crop to the recording's size:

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

## VIII. References

1. Copal, `docs/display-refresh-lab-report.md` — the fault, the CPU baseline, the first two recordings.
2. Copal, `docs/visual-debugging-lab-report.md` §IV.A — the VIRGL feature bit; Alpine's `_gallium_drivers`.
3. Alpine aports, `main/mesa/APKBUILD`, 3.24-stable — `pkgver=26.1.6`, `_gallium_drivers="r300,r600,radeonsi,nouveau,llvmpipe,zink"`, the tarball's sha512. <https://gitlab.alpinelinux.org/alpine/aports/-/blob/3.24-stable/main/mesa/APKBUILD>
4. Mesa 26.1.6 source. <https://mesa.freedesktop.org/archive/mesa-26.1.6.tar.xz>
5. Hyprland 0.50 release notes — the GLES 3.0 floor. <https://hypr.land/news/update50/>
6. Copal, `copal-prep.sh` `configure_vm_graphics_env` — the virtio-gpu detection and `QT_QUICK_BACKEND=software`.
