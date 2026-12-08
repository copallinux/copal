# Debugging the Copal Guest Desktop Visually: Black Surfaces, a Spinning Bar, and a Display That Only Half Refreshes Under UTM on Apple Silicon

*Paul Richeson · Lab Report — IEEE Format · 2 September 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

Companions: `docs/menu-lab-report.md` (the same guest, the same day: its
menu); `docs/integration-lab-report.md` (the same guest as the integration
bench); `tools/copal-gfx-probe.sh` (the probe, §VII).

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-visual-debugging/form/seal.html)

**TL;DR.** Two of three faults on a Copal guest under UTM were found by measuring the compositor's own screenshots and fixed without a restart: Hyprland's color-management pass drew translucent bars black on llvmpipe (1 color in the bar strip, 610 with the pass off), and waybar's custom/menu module spun at 100 % of a CPU (0 % made static). The guest draws in software because Alpine's Mesa has no virgl driver; the patchy host window was left open.

**Question.** Why did a Copal guest under UTM show black rectangles, a bar at 100 % of a CPU and a host window that refreshed only in patches, and how can each be found from inside the guest?

**Summary.** A Copal aarch64 guest (Alpine 3.24.1, Hyprland 0.54.3, Mesa 26.1.6) under UTM on an Apple Silicon Mac showed three faults at its first desktop login. Each was located from inside the guest: grim asked Hyprland for the frame it composes, ImageMagick counted the colors in it, and two reads of /proc/PID/stat gave each process's CPU. Every frame is drawn on the CPU by llvmpipe: the host offers virgl, but Alpine builds Mesa without the virgl driver on every architecture, so Hyprland sat at 100–130 % CPU with a busy terminal and at 3 % with it off-screen. The black bar was Hyprland's color-management pass: the bar strip held 1 color, black, with it on and 610 with it off. The spinning bar was waybar's custom/menu module, exec with "interval": "once": 100 % of a CPU in every bisected pair that held it, 0 % as a static format. Both fixes went into the user's own files without a restart; after them, waybar used 0 % and Hyprland about 55 %. The patchy host window never showed in a grim capture, so its fault lies after the compositor; it was left open, with a five-step procedure and a probe to run after every restart. Two later sections add a clipboard relay between the Mac and the guest, since folded into copal-clip, and terminal colors for each theme at alpha 0.9, at a cost under 1 % of a core.

!html(copal-visual-debugging/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later reports changed parts of this story. On 30 November, *The Display That Does Not Finish Drawing* saw the same unfinished screen on a bare-metal Super Micro server, which rules out UTM as the sole cause of Section IV.D's partial refresh: the common factor is the software renderer feeding a dumb-buffer kernel driver, with the compositor's frame scheduling on top. The same day, *Giving Hyprland the Host's GPU on Alpine* took Section V's route 2: Mesa 26.1.6 was built with virgl in about nine minutes, and Hyprland, which asks for GLES 3.2, accepted ANGLE's 3.0 and drew correctly, so the open risk did not come true; render time fell from 22.4 to 2.8 ms and backward frames from 71 to 0. *Putting virgl Into the Installer* moved that build into copal-prep.sh. Whether render:cm_enabled can go back on under virgl is still an open test in both. On 5 December, *Typing That Runs Backwards on a Server's Console* traced the out-of-order frames to Hyprland itself, which before 0.57 judges its renderer by the kernel driver's name, and found that Copal's hyprland.conf, which now turns render:cm_enabled off when Hyprland's log names llvmpipe, leaves it on on bare metal, where no such line is written.

<!-- /form:update -->

**Abstract.** A Copal aarch64 guest (Alpine 3.24.1, Hyprland 0.54.3, Mesa 26.1.6) running
under UTM on an Apple Silicon Mac presented three visual faults at first
desktop login: large black rectangles where the top bar and other overlays
should be, a bar process pinned at 100 % of one CPU, and a UTM window that
refreshed only in patches. This report records how each fault was located from
*inside* the guest — by asking the compositor for screenshots and measuring the
pixels, rather than by looking at the host window — and what was found. Two
faults were reproduced, root-caused, and fixed without a restart: Hyprland's
color-management render pass draws every alpha-carrying layer-shell surface
black when the renderer is Mesa's llvmpipe, and waybar's `custom/menu` module
busy-loops when it combines `exec` with `"interval": "once"` alongside any
Hyprland IPC module. The underlying condition — that the guest renders in
software at all, although the host offers virgl 3D — is traced to Alpine's
Mesa package, which is built without the virgl driver on every architecture.
The third fault, partial refresh of the host window, is host-side and remains
under test; the experiments to settle it, and the confirmation procedure to run
after every restart, are given as procedures with a probe script.

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** Think of a computer living inside another computer, like a dollhouse inside a real house. The little computer's screen had three problems. The strip across the top, where its buttons should be, was just black. One small program kept running in circles, never resting, and tired the computer out. And the big computer's window showed the little screen only in patches. We could not look at that window, so we asked the little computer to take a photo of what it was drawing, and we counted the colors in the photo: only one color means a black block. Two of the problems were inside the little computer, and we fixed them by turning off one switch and making one program simpler. The third is outside, in the big computer, and is still being tested. (Figs. P1 and P2.)

!html(copal-visual-debugging/form/pass1.html)

**For everyone.** The guest is Copal, an Alpine Linux machine running in UTM on an Apple Silicon Mac. Hyprland, its compositor, gathers every window and bar into one frame and hands it to the host; waybar draws the top bar; Mesa's llvmpipe paints every pixel on the CPU, because Alpine's Mesa has no driver for virgl, the host's offer of 3D. The agent worked over a text channel and could not see the Mac's window, so it asked Hyprland for screenshots with grim and measured them with ImageMagick. Anything wrong in a screenshot is the guest's fault; anything the host shows that the screenshot does not is the host's. Each guess was tested by flipping one setting live, measuring, and flipping it back. Two faults were the guest's: the color-management pass blacked out the bar, and one waybar module spun a CPU. Both were fixed in the user's own files. The patchy window is the host's, left to a procedure. (Figs. P3 and P4.)

!html(copal-visual-debugging/form/pass2.html)

**For the engineer.** The virtio-gpu device offers bit 0, VIRGL, and bit 1, EDID, but not bits 3 and 4, RESOURCE_BLOB and CONTEXT_INIT; Alpine's Mesa builds no virgl driver, so EGL falls back to llvmpipe. U = (b − a) ÷ 3 percent, where U is a process's share of one CPU and a and b are its utime plus stime, in hundredths of a second, read 3 s apart. A region is a flat block when k = 1, where k is ImageMagick's count of colors: the bar strip gave k = 1 with render:cm_enabled at 1 and k = 610 at 0. A premultiplied buffer stores S = α × C, where S is the stored value, C a color channel and α the alpha: the terminal's pale gray, 234 a channel, at α = 0.2 is stored as 46. A frame's budget is t = 1000 ÷ f milliseconds, where f is the refresh rate: 13.3 ms at 75 Hz. (Figs. P5 and P6.)

!html(copal-visual-debugging/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-visual-debugging/form/map1.html)

<!-- /form:map1 -->

1. Capture what the guest's own compositor believes is on screen, so a person
   and an agent working over a text channel can *see* the desktop without
   trusting the host window.
2. Explain the black rectangles, and fix them.
3. Explain why the desktop costs two CPUs at idle, and reduce it.
4. Establish whether the emulated GPU can do better than software rendering,
   and what it would take.
5. Leave a repeatable confirmation procedure, because the fix loop involves
   restarting the guest and changing host settings, and memory does not survive
   that.

<!-- form:s1 -->

!html(copal-visual-debugging/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-visual-debugging/form/map2.html)

<!-- /form:map2 -->

| Item | Detail |
|---|---|
| Host | Apple Silicon Mac, UTM (QEMU backend), `Copal-aarch64` VM built by `utm/utm-vm.sh` |
| Display card (host side) | `virtio-gpu-pci` per the generated plist; the guest sees the VIRGL feature bit set, so UTM is running the GL-capable variant |
| Guest | Alpine Linux 3.24.1, kernel 6.18.48-0-virt, aarch64, 4 vCPU, 5.9 GB RAM |
| Compositor | Hyprland 0.54.3 (aquamarine 0.12), Wayland, one output `Virtual-1` 1280x800@75 |
| Renderer | Mesa 26.1.6, EGL on GBM, `llvmpipe (LLVM 22.1.3, 128 bits)` |
| Kernel driver | `virtio_gpu`, `/dev/dri/card0` + `renderD128`; atomic modesetting; no plane modifiers; explicit-sync timelines supported |
| Bar | waybar 0.15.0 (GTK 3, gtk-layer-shell), two instances: the top bar and the desktop widgets |
| Terminal | foot, theme alpha 0.2 with Hyprland blur behind it |
| Capture tools | `grim`, `slurp`, `hyprctl`, ImageMagick (`magick`), `copal-shot` (bound to Super+Shift+S) |
| Probe | `tools/copal-gfx-probe.sh` (this report, §VII) |

<!-- form:s2 -->

!html(copal-visual-debugging/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-visual-debugging/form/map3.html)

<!-- /form:map3 -->

<!-- form:s3 -->

!html(copal-visual-debugging/form/s3.html)

<!-- /form:s3 -->

### A. Seeing the screen from inside

The agent cannot look at the UTM window. It can ask Hyprland for the frame it
composes, which is the same frame it scans out:

<!-- form:g1 -->

!html(copal-visual-debugging/form/g1.html)

<!-- /form:g1 -->

```sh
grim /tmp/shot.png                  # whole output
grim -g "0,0 1280x26" /tmp/bar.png  # a region: x,y WxH
hyprctl layers                      # every layer-shell surface and its geometry
hyprctl clients -j                  # every window, as JSON
```

A screenshot is then *measured*, not just viewed. ImageMagick's histogram
answers "is this region a flat block?" in one line:

<!-- form:g2 -->

!html(copal-visual-debugging/form/g2.html)

<!-- /form:g2 -->

```sh
magick /tmp/bar.png -format '%k colours\n' info:-           # 1 = flat
magick /tmp/bar.png -format '%c' histogram:info:- | sort -rn | head -3
```

Because the grim frame is what the guest sends to the host, anything wrong in
it is a guest-side fault; anything the host shows that grim does *not* show is
a host-side (scanout, virtio transfer, UTM renderer) fault. That division is
the whole method.

<!-- form:s4 -->

!html(copal-visual-debugging/form/s4.html)

<!-- /form:s4 -->

### B. Measuring cost without `top`

`top` in a VM samples badly. Reading `/proc/<pid>/stat` twice gives a clean
per-process CPU figure over any window:

```sh
cpu3() { a=$(awk '{print $14+$15}' /proc/$1/stat); sleep 3
         b=$(awk '{print $14+$15}' /proc/$1/stat); echo $(( (b-a)/3 ))%; }
cpu3 $(pgrep -x Hyprland); cpu3 $(pgrep -f '^waybar$')
```

<!-- form:s5 -->

!html(copal-visual-debugging/form/s5.html)

<!-- /form:s5 -->

### C. Toggling live, bisecting, then persisting

Every Hyprland option can be flipped at runtime and reverted, so each
hypothesis was tested in seconds:

```sh
hyprctl keyword render:cm_enabled 0        # test
grim -g "0,0 1280x26" /tmp/t.png && magick /tmp/t.png -format '%k\n' info:-
hyprctl keyword render:cm_enabled 1        # revert
```

waybar was bisected by generating one-module and two-module configs from the
real one and measuring each for three seconds. Only once a cause was isolated
was anything written to disk, and then only to the files Copal reserves for the
user: `~/.config/hypr/local.conf` (sourced last, never rewritten by stage 17)
and `~/.config/waybar/config`.

<!-- form:s6 -->

!html(copal-visual-debugging/form/s6.html)

<!-- /form:s6 -->

## IV. Results

<!-- form:map4 -->

!html(copal-visual-debugging/form/map4.html)

<!-- /form:map4 -->

<!-- form:s7 -->

!html(copal-visual-debugging/form/s7.html)

<!-- /form:s7 -->

### A. The renderer is software, and why

`eglinfo -B` on the GBM platform reports:

```
virtio_gpu: driver missing
libEGL warning: egl: failed to create dri2 screen
OpenGL core profile renderer: llvmpipe (LLVM 22.1.3, 128 bits)
```

The virtio device (`/sys/bus/virtio/devices/virtio1`, device id `0x0010`)
advertises feature bits:

<!-- form:g3 -->

!html(copal-visual-debugging/form/g3.html)

<!-- /form:g3 -->

| bit | feature | offered |
|---|---|---|
| 0 | VIRGL — 3D over OpenGL | **yes** |
| 1 | EDID | yes |
| 3 | RESOURCE_BLOB | no |
| 4 | CONTEXT_INIT | no |

So the host is offering virgl, and the guest declines it. The reason is in
Alpine's `main/mesa/APKBUILD` (3.24-stable):

```
_gallium_drivers="r300,r600,radeonsi,nouveau,llvmpipe,zink"
aarch64) _gallium_drivers="$_gallium_drivers,vc4,v3d,freedreno,lima,panfrost,etnaviv,tegra,asahi,svga"
```

`virgl` is in no architecture's list. The `virtio_gpu_dri.so` symlink is
installed, but the gallium library behind it contains only the stub that
prints `driver missing`. Alpine does build `mesa-vulkan-virtio` (Venus), but
Venus needs RESOURCE_BLOB and CONTEXT_INIT, which UTM does not offer. Hence:
every frame of this desktop is rasterized on the CPU by llvmpipe, and Hyprland
appears as `llvmpipe-1..3` threads in `/proc`.

<!-- form:s8 -->

!html(copal-visual-debugging/form/s8.html)

<!-- /form:s8 -->

<!-- form:b1 -->

!html(copal-visual-debugging/form/b1.html)

<!-- /form:b1 -->

Consequence measured: with the terminal running Claude Code (whose spinner
redraws and retitles the window several times a second), Hyprland sat at
100–130 % CPU. Moving that one window to another workspace dropped Hyprland to
**3 %**. The compositor is not broken; it is paying llvmpipe's price for every
damaged pixel.

<!-- form:g4 -->

!html(copal-visual-debugging/form/g4.html)

<!-- /form:g4 -->

### B. Black rectangles: Hyprland color management on llvmpipe

The first screenshot showed the terminal intact and the wallpaper intact, but
the 1280x26 strip at the top — the waybar layer — was 100 % `#000000`. The
desktop clock, a second waybar on the *bottom* layer with a transparent
background, rendered its digits **black** although its CSS colors them gold
`#fccf8a`. A mako notification's background came out `#030303` instead of its
`#191919`. A normal toplevel (nemo) kept every color.

<!-- form:g5 -->

!html(copal-visual-debugging/form/g5.html)

<!-- /form:g5 -->

Live toggles, bar strip measured each time:

<!-- form:g6 -->

!html(copal-visual-debugging/form/g6.html)

<!-- /form:g6 -->

| state | colors in bar strip | dominant pixel |
|---|---|---|
| baseline (`cm_enabled 1`, blur on) | 1 | `#000000` |
| blur off, cm on | 1 | `#000000` |
| **cm off**, blur on | **610** | `#181818` (the bar's CSS background) |
| cm off, blur off | 607 | `#181818` |

And the clock crop with `cm_enabled 0`: dominant pixel `#fccf8a`, the gold the
theme asked for.

<!-- form:g7 -->

!html(copal-visual-debugging/form/g7.html)

<!-- /form:g7 -->

| before | after |
|---|---|
| ![bar, cm on](img/gfx-bar-cm-on.png) | ![bar, cm off](img/gfx-bar-cm-off.png) |
| ![clock, cm on](img/gfx-clock-cm-on.png) | ![clock, cm off](img/gfx-clock-cm-off.png) |
| ![desktop, cm on](img/gfx-desktop-cm-on.png) | ![desktop, cm off](img/gfx-desktop-cm-off.png) |

Interpretation: Hyprland 0.54 enables its color-management pass by default
(`render:cm_enabled = 1`). On llvmpipe, that pass returns zero RGB for surfaces
that carry an alpha channel and sit on the layer-shell path (bar, widgets,
notifications, launcher), while leaving opaque toplevels alone. Nothing in the
Hyprland log warns about it. Whether the fault is in the shader, in llvmpipe's
handling of the intermediate format the pass uses, or in their combination is
not established here; disabling the pass is a complete workaround, and on a
virtual display with no HDR or wide-gamut path there is nothing to lose.

<!-- form:s9 -->

!html(copal-visual-debugging/form/s9.html)

<!-- /form:s9 -->

<!-- form:b2 -->

!html(copal-visual-debugging/form/b2.html)

<!-- /form:b2 -->

A side effect worth knowing: with the pass on, foot's window had been rendered
as an opaque dark terminal with light text. That was never the theme: foot.ini
asks for `background=eaeaea`, `foreground=000000`, `alpha=0.2` — a pale
terminal, black text, mostly wallpaper. With the pass off that is what
appears, and black text over a pale, blurred wallpaper is hard to read. The fix
is `alpha=1.0` in `~/.config/foot/foot.ini` (applied), which gives a solid
`#eaeaea` terminal — verified by opening a new window and sampling it: 337,811
of its pixels are `#eaeaea`. It applies to *new* foot windows only; foot does
not reload its config. Hyprland cannot repair a running window either, and the
attempts are instructive: `opacity 1.0 override` leaves per-pixel alpha alone
(sampled: unchanged), and `force_rgbx on` displays the *premultiplied* buffer,
in which `#eaeaea` at 0.2 is stored as `#2e2e2e` — black text on dark gray,
worse than before. Both rules were reverted.

<!-- form:g8 -->

!html(copal-visual-debugging/form/g8.html)

<!-- /form:g8 -->

### C. The bar at 100 % CPU: `custom/menu`

The main waybar consumed 98–100 % of a CPU continuously (37 CPU-minutes in 37
minutes of uptime). The desktop-widget waybar, same binary, sat at 0 %.

<!-- form:g9 -->

!html(copal-visual-debugging/form/g9.html)

<!-- /form:g9 -->

Bisection, each configuration measured for three seconds:

<!-- form:g10 -->

!html(copal-visual-debugging/form/g10.html)

<!-- /form:g10 -->

| modules in the bar | waybar CPU |
|---|---|
| every module of `modules-right`, one at a time | 0 % each |
| `hyprland/workspaces` + `wlr/taskbar` | 0 % |
| `hyprland/submap` + `wlr/taskbar` | 0 % |
| `custom/menu` + `wlr/taskbar` | **100 %** |
| `custom/menu` + `hyprland/workspaces` | **100 %** |
| full config, with the default stylesheet | 100 % |

Then variants of `custom/menu` alone in the full config:

<!-- form:g11 -->

!html(copal-visual-debugging/form/g11.html)

<!-- /form:g11 -->

| `custom/menu` definition | waybar CPU |
|---|---|
| `"exec": "echo ≡", "interval": "once"` (as shipped) | 100 % |
| same, `"tooltip": false` | 100 % |
| `"exec": "echo ≡", "interval": 3600` | 0 % |
| static `"format": "≡"`, no `exec` | **0 %** |

A custom module with `exec` and `"interval": "once"` re-arms itself on every
Hyprland IPC event the bar receives — and a terminal whose title changes several
times a second supplies those events without pause. The static format is the
right definition anyway: the glyph never changes.

<!-- form:s10 -->

!html(copal-visual-debugging/form/s10.html)

<!-- /form:s10 -->

<!-- form:b3 -->

!html(copal-visual-debugging/form/b3.html)

<!-- /form:b3 -->

The fix does not by itself cure the black bar — a non-spinning bar with
`cm_enabled 1` is still one color — but the two together give a bar that
draws and idles.

<!-- form:g12 -->

!html(copal-visual-debugging/form/g12.html)

<!-- /form:g12 -->

### D. Partial refresh of the host window — open

The user reports that the UTM window updates only in patches, every so often.
Every grim capture taken during this session was complete and coherent, which
places the fault after the compositor: in the virtio-gpu transfer of damaged
rectangles to the host, or in UTM's presentation of them. Two facts bear on it:

- Hyprland's default `debug:damage_tracking = 2` sends the host only the
  rectangles that changed. Setting it to `0` forces whole frames; measured cost
  on llvmpipe was Hyprland at **198 %** CPU against 53 % — usable as a
  diagnostic, not as a fix.
- The host is running the GL-capable card while the guest uses it as a 2D
  framebuffer. A card with no GL path (`virtio-ramfb`) removes virglrenderer
  and UTM's GL texture path from the loop entirely, which is the cheapest
  possible experiment on the host side.

<!-- form:g13 -->

!html(copal-visual-debugging/form/g13.html)

<!-- /form:g13 -->

Procedure §VI.B settles which.

<!-- form:s11 -->

!html(copal-visual-debugging/form/s11.html)

<!-- /form:s11 -->

### E. Costs, after the two fixes

| process | before | after |
|---|---|---|
| waybar (main bar) | 100 % | 0 % |
| Hyprland, terminal busy | 100–130 % | ~55 % |
| Hyprland, terminal off-screen | 3 % | — |
| blur on vs off (cm off) | 53 % vs 69 % — within noise | — |

<!-- form:s12 -->

!html(copal-visual-debugging/form/s12.html)

<!-- /form:s12 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-visual-debugging/form/map5.html)

<!-- /form:map5 -->

Two separate bugs produced one symptom, and the method that separated them was
measuring pixels rather than describing them. "Black blocks" was a true
description of the bar, of the notifications, and of the launcher, and it was
caused by the compositor; "parts of the screen render every so often" is a true
description of the host window, and grim proves the compositor is not the
cause. Had the two been treated as one fault, the first fix would have looked
like a failure.

<!-- form:s13 -->

!html(copal-visual-debugging/form/s13.html)

<!-- /form:s13 -->

<!-- form:b4 -->

!html(copal-visual-debugging/form/b4.html)

<!-- /form:b4 -->

The root condition — no virgl driver — is not something the guest can change
with a setting. Three routes exist:

1. **Live with llvmpipe** (the current state). Correct, after the two fixes,
   at 1280x800; the compositor's cost tracks how much of the screen changes per
   frame. Higher resolutions or dynamic-resolution scaling raise it linearly.
2. **Build Mesa with `virgl`**, install it under `~/opt/mesa-virgl`, and start
   Hyprland with `LD_LIBRARY_PATH` and `LIBGL_DRIVERS_PATH` pointing at it. No
   system package is replaced, so reverting is unsetting two variables. The
   guest has gcc, clang, meson, ninja, python3-mako, libdrm-dev and the Wayland
   and X11 headers; it lacks `bison` and `flex`, which Mesa's build needs and
   which are one `apk add` away. Open risk: UTM's virgl host is ANGLE over
   Metal, whose OpenGL ES level is 3.0; Hyprland asks for ES 3.2 and may refuse
   the context. That is a fifteen-minute build to find out, and the outcome
   either way belongs in this report.
3. **Ask UTM for a display card the guest can drive natively.** There is none
   for aarch64 Linux beyond virtio-gpu; the choice is only GL or not-GL.

<!-- form:s14 -->

!html(copal-visual-debugging/form/s14.html)

<!-- /form:s14 -->

The upstream fix for both guest-side bugs belongs in `copal-prep.sh`'s
stage-16 heredocs. In the generated `/boot/copal-init.sh` on this guest they
are the `custom/menu` block near line 8549 (replace `"format": "{}"`, `exec`
and `interval` with `"format": "≡"`) and the Hyprland `cursor { }` block
near line 9869, beside which a `render { cm_enabled = false }` block should be
emitted whenever the DRM driver is `virtio_gpu`. The guest's checkout of the
repository predates the installer that built it, so those edits are made on the
Mac.

<!-- form:g14 -->

!html(copal-visual-debugging/form/g14.html)

<!-- /form:g14 -->

## VI. Procedures

<!-- form:map6 -->

!html(copal-visual-debugging/form/map6.html)

<!-- /form:map6 -->

<!-- form:s15 -->

!html(copal-visual-debugging/form/s15.html)

<!-- /form:s15 -->

### A. Debugging visually — the loop

1. **Capture**: `grim ~/shot.png`, or a region with `grim -g "x,y WxH"`.
   `hyprctl layers` gives every overlay's geometry; `hyprctl clients -j` every
   window's.
2. **Look**: open the PNG (an agent reads it directly; a person uses any image
   viewer, or `imv`). A screenshot that shows the fault is a *guest* fault.
   A screenshot that does not, while the host window does, is a *host* fault.
3. **Measure**: `magick region.png -format '%k' info:-` — one color is a
   block; `histogram:info:-` names the color. Compare against the CSS or
   theme value you expected.
4. **Toggle**: `hyprctl keyword <option> <value>`; recapture; measure; revert.
   For a client, generate a reduced config and run it beside the real one.
5. **Persist** only what the measurement proved, and only in
   `~/.config/hypr/local.conf` or the client's own config — never in
   `hyprland.conf`, which stage 17 rewrites.
6. **Record**: run the probe (§VII) with a label, and paste its summary line
   into the restart log (§VIII).

<!-- form:s16 -->

!html(copal-visual-debugging/form/s16.html)

<!-- /form:s16 -->

### B. Settling the partial-refresh fault

Run in order; stop at the first step that changes the host window's behavior.
Each step names who does it.

| step | who | action | judge by |
|---|---|---|---|
| 1 | guest | `hyprctl keyword debug:damage_tracking 0` | does the UTM window now refresh whole? then `hyprctl keyword debug:damage_tracking 2` to revert |
| 2 | Mac | UTM → the VM → Edit → Display → Emulated Display Card → **virtio-ramfb**; restart the guest | probe §VII should report `virgl=0`; watch for patchy refresh over five minutes of terminal use |
| 3 | Mac | same menu → **virtio-gpu-gl-pci** explicitly (if step 2 fixed it, this confirms GL is the variable) | as above; probe should report `virgl=1` |
| 4 | Mac | Display → turn off **Dynamic Resolution**, keep the card that won | rules out the resize path |
| 5 | guest | in `local.conf`: `monitor = , 1280x800@60, auto, 1` | a 60 Hz mode gives llvmpipe 16.7 ms per frame instead of 13.3 |

If step 1 fixes it and steps 2–3 do not, the fault is in the damage
rectangles the kernel sends and a kernel or Hyprland bug report is the next
move; `debug:damage_tracking 1` (monitor-level damage, cheaper than 0) is the
interim setting.

<!-- form:s17 -->

!html(copal-visual-debugging/form/s17.html)

<!-- /form:s17 -->

### C. Integration test — confirming a restart

After every guest restart or host settings change:

```sh
sh ~/code/copal/tools/copal-gfx-probe.sh "what changed"
```

The probe prints and saves a report under `~/copal-gfx/`, takes a screenshot
and a bar strip, and appends one summary line to `~/copal-gfx/log.txt`. Its
exit status is the number of failed checks. The checks, and what a pass means:

| check | pass condition | why |
|---|---|---|
| renderer | `virgl` (hardware) — or `llvmpipe`, reported as WARN, not FAIL | §IV.A |
| color management | `render:cm_enabled = 0` | §IV.B |
| software cursor | `cursor:no_hardware_cursors = 1` | virtio-gpu's cursor plane |
| waybar idle | main bar under 50 % CPU over 3 s | §IV.C |
| bar strip | more than two colors in the waybar layer's pixels | §IV.B, the objective test for "black block" |
| screenshot | grim succeeded | the capture path itself works |

<!-- form:s18 -->

!html(copal-visual-debugging/form/s18.html)

<!-- /form:s18 -->

<!-- form:b5 -->

!html(copal-visual-debugging/form/b5.html)

<!-- /form:b5 -->

A human check remains: open the UTM window, type in the terminal for a minute,
and confirm the window refreshes whole. The probe cannot see the host.

<!-- form:g15 -->

!html(copal-visual-debugging/form/g15.html)

<!-- /form:g15 -->

## VII. The probe

<!-- form:map7 -->

!html(copal-visual-debugging/form/map7.html)

<!-- /form:map7 -->

`tools/copal-gfx-probe.sh` — read-only, POSIX sh, runs as the desktop user
inside a Hyprland session. Sample output from this guest, after the fixes:

```
copal-gfx-probe  20260902-101500  [after cm-off + menu fix]
== virtio-gpu
  kernel driver: virtio_gpu
  features: virgl=1 blob=0 context_init=0
  host offers VIRGL 3D
== renderer (EGL on GBM, the path Hyprland takes)
  renderer: llvmpipe (LLVM 22.1.3, 128 bits)
  mesa loader: 'virtio_gpu: driver missing' x4 (virgl not compiled into this Mesa)
  WARN  software rendering (llvmpipe): every frame is drawn on the CPU
== hyprland settings
  render:cm_enabled=0  decoration:blur:enabled=1  debug:damage_tracking=2  cursor:no_hardware_cursors=1
  PASS  colour management off
  PASS  software cursor
== cpu over 3 s
  Hyprland: 5x%   waybar (main bar): 0%
  PASS  waybar idle
== screenshot
  bar strip 0,0 1280x26 : 6xx colours, dominant #181818
  PASS  bar has content
== verdict: 0 failed check(s)
```

<!-- form:s19 -->

!html(copal-visual-debugging/form/s19.html)

<!-- /form:s19 -->

## VIII. Restart log

<!-- form:map8 -->

!html(copal-visual-debugging/form/map8.html)

<!-- /form:map8 -->

One line per probe run, copied from `~/copal-gfx/log.txt`, with what was
changed before it. Newest last.

| when | change before this run | probe summary | host window (human) |
|---|---|---|---|
| 2026-09-02 09:52 | none — first login after deploy | renderer=llvmpipe virgl=1 cm=1 waybar=100% bar=1col | black bar; patchy refresh |
| 2026-09-02 10:08 | `render { cm_enabled = false }` in local.conf; `custom/menu` made static; bar restarted | renderer=llvmpipe virgl=1 cm=0 hypr≈55% waybar=0% bar=609col fails=0 | *to be confirmed by the user* |
| 2026-09-02 10:14 | probe fixed (driver name, bar geometry); foot `alpha=1.0` | `20260902-101441 renderer=llvmpipe virgl=1 cm=0 blur=1 dmg=2 hypr=66% waybar=0% bar=632col fails=0` | *to be confirmed by the user* |

<!-- form:s20 -->

!html(copal-visual-debugging/form/s20.html)

<!-- /form:s20 -->

## IX. Clipboard with the host

<!-- form:map9 -->

!html(copal-visual-debugging/form/map9.html)

<!-- /form:map9 -->

Copy on the Mac, paste in the guest, and back. Copal already binds Super+C,
Super+X and Super+V (and Ctrl+Alt+C/X/V as the fallback when the host keeps
the Cmd key) to `copal-clip`, which sends the right chord to the focused
window. What was missing was the host half. UTM shares the clipboard over
SPICE, and the guest needs two programs for that: `spice-vdagentd`, the root
daemon on the virtio port (running, OpenRC), and `spice-vdagent`, the
per-session client — which was not running, and which is X11-only.

<!-- form:s21 -->

!html(copal-visual-debugging/form/s21.html)

<!-- /form:s21 -->

Measured: with the client running against Xwayland, neither selection crossed
between X and Wayland on its own. Xwayland bridges them only while an X window
has keyboard focus, which on this desktop is never (`xclip -o` after `wl-copy`
gave `target STRING not available`; `wl-paste` after `xclip -i` was
unchanged).

<!-- form:g16 -->

!html(copal-visual-debugging/form/g16.html)

<!-- /form:g16 -->

<!-- form:b6 -->

!html(copal-visual-debugging/form/b6.html)

<!-- /form:b6 -->

`tools/copal-vmclip.sh` — installed as `~/.local/bin/copal-vmclip`, started
from `local.conf` by `exec-once` — starts `spice-vdagent -x` against `:0` and
relays text between the Wayland and X clipboards every 0.3 s, in both
directions, remembering what it last placed on each side so a change never
echoes back. On a machine with no SPICE port it exits at once. Verified in
the guest: `wl-copy` → `xclip -o` in under a second, and `xclip -i` →
`wl-paste` likewise. The host leg is confirmed by pasting on the Mac.

<!-- form:s22 -->

!html(copal-visual-debugging/form/s22.html)

<!-- /form:s22 -->

To check it after a restart: `pgrep -a spice-vdagent copal-vmclip`, then
`wl-copy hello` and paste on the Mac.

<!-- form:g17 -->

!html(copal-visual-debugging/form/g17.html)

<!-- /form:g17 -->

> **Superseded, 2026-09-11.** `copal-vmclip` was folded into `copal-clip`,
> the unified clipboard (`6a1984e`), whose `bridge` verb is the same relay and
> whose `copy`, `cut`, `paste` and `history` are the keys around it.
> `copal-prep.sh` writes `copal-clip` to `/usr/local/bin` and starts
> `copal-clip bridge` from hyprland.conf's `exec-once`, guarded on the SPICE
> port and waiting for Xwayland; `tools/copal-vmclip.sh` was installed by
> nothing after that date and has been deleted. **The measurement above stands
> and is why the relay exists at all** — Xwayland bridges the two selections
> only while an X window has focus — so the check is now
> `pgrep -af 'copal-clip bridge'`. Nothing else in this section changed.

<!-- form:g18 -->

!html(copal-visual-debugging/form/g18.html)

<!-- /form:g18 -->

## X. Files touched in this session

<!-- form:map10 -->

!html(copal-visual-debugging/form/map10.html)

<!-- /form:map10 -->

| file | change |
|---|---|
| `~/.config/hypr/local.conf` | appended `render { cm_enabled = false }` with the reason |
| `~/.config/waybar/config` | `custom/menu`: static `"format": "≡"`, `exec` and `interval` removed |
| `~/.config/foot/foot.ini` | `alpha=0.2` → `alpha=1.0`; new terminals are solid `#eaeaea` |
| `tools/copal-gfx-probe.sh` | new |
| `tools/copal-vmclip.sh`, `~/.local/bin/copal-vmclip` | new: host clipboard over SPICE, started by `exec-once` in local.conf — *superseded 2026-09-11 by `copal-clip bridge`; the file is gone* |
| `docs/img/gfx-*.png` | before/after evidence for §IV.B |
| `docs/visual-debugging-lab-report.md` | this report |

<!-- form:s23 -->

!html(copal-visual-debugging/form/s23.html)

<!-- /form:s23 -->

All three config files are the user-owned copies; stage 17 will regenerate
`~/.config/waybar/config` and `~/.config/foot/foot.ini` from the installer
until the same changes are made in `copal-prep.sh` (§V). `local.conf`
survives stage 17 by design.

<!-- form:s24 -->

!html(copal-visual-debugging/form/s24.html)

<!-- /form:s24 -->

## XI. The terminal in the desktop's theme (2 Sep 2026, evening)

<!-- form:map11 -->

!html(copal-visual-debugging/form/map11.html)

<!-- /form:map11 -->

**Question.** §IV found foot drawn as glass: `alpha=0.2` from the theme's
kitty file, Hyprland blurring the wallpaper behind it, black text over a pale
collage. The stop-gap was `alpha=1.0` on a `#eaeaea` ground, then Copal Sand
(one light palette). Both threw the theme away. Could the terminal keep the
Linux Antiquity look, per theme, without the blur?

<!-- form:s25 -->

!html(copal-visual-debugging/form/s25.html)

<!-- /form:s25 -->

**What the theme actually specifies.** Each of the five themes (helios, eris,
priapus, eros, hades) is one *glass tint* (`glassTintColor` in
`quickshell/Config.qml`, the kitty `background`) at 20 % opacity, plus one
neon palette shared by all five: `color0 #9400ff`, `color7 #ff00ee`,
`color2 #00ff5d`. Opaque, that palette is what §IV's purple text was. Measured
on this wallpaper (`georges_riom_collage.png`, mean `#889170`), the glass as
seen is 20 % tint over 80 % wallpaper: `#9fa17c` for helios, `#797d6e` for
eros, a muddy olive for all five. So the *tint* is the theme's stated color,
and the blend is an accident of the wallpaper.

<!-- form:g19 -->

!html(copal-visual-debugging/form/g19.html)

<!-- /form:g19 -->

<!-- form:b7 -->

!html(copal-visual-debugging/form/b7.html)

<!-- /form:b7 -->

**Method.** `tools/copal-terminal-palettes.py` takes each theme's tokens
(text, accent, danger, warning, the humors and elements) as hue seeds and
moves each along its own hue, lightness only, until it reads at 4.5:1 on the
opaque tint; brights go one step further and 10 % more saturated. Color 0 on
the one dark ground (eros) is left at the theme's highlight shade because TUI
programs paint panels with it; bright black, the dim-text color, meets 4.5:1.
The tables are pasted into `tools/copal-terminal-theme`, which now takes a
theme name and, with none, follows `currentTheme` in
`~/.config/quickshell/settings.json` (helios until the Themes menu writes it).

<!-- form:g20 -->

!html(copal-visual-debugging/form/g20.html)

<!-- /form:g20 -->

**Cost.** The first cut was opaque everywhere. Paul found helios too yellow
and asked for a lighter ground "and maybe alpha", so alpha was measured
rather than assumed: foot redrawing a line ten times a second for six seconds,
Hyprland's utime+stime from `/proc/<pid>/stat` before and after, blur on as
configured.

<!-- form:g21 -->

!html(copal-visual-debugging/form/g21.html)

<!-- /form:g21 -->

| foot window | Hyprland CPU ticks in 6 s (100/s) |
|---|---|
| alpha 1.0 | 4 |
| alpha 0.9 | 4 |
| alpha 1.0, repeat | 2 |
| alpha 0.8 | 0 |

Noise, all of it: under 1 % of one core either way. With
`blur.new_optimizations` the compositor blurs the screen once per frame for
the bars' layer rules (§V) whether or not a window shares the result, so a
translucent terminal adds a blend, not a pass. The script now writes alpha 0.9
by default (`--alpha 1` for opaque) and helios's ground faded 60 % toward
white, `#fdf2da`. Nothing blinks (`[cursor] blink=no` in foot,
`cursor_blink_interval 0` in kitty, and the equivalents in the rest), so an
idle window never asks for a frame. The theme's own 0.2 stays out: that is
black text over 80 % wallpaper, §IV's finding.

<!-- form:s26 -->

!html(copal-visual-debugging/form/s26.html)

<!-- /form:s26 -->

<!-- form:b8 -->

!html(copal-visual-debugging/form/b8.html)

<!-- /form:b8 -->

**Result.** Two new foot windows, photographed with `grim` from inside each:

| | |
|---|---|
| ![helios](img/gfx-terminal-helios.png) | ![eros](img/gfx-terminal-eros.png) |
| `copal-terminal-theme helios` at alpha 0.9: cream ground with the wallpaper faintly through it, every color and bright legible, black-on-white and white-on-black both readable | `copal-terminal-theme eros`: the dark one, color 0 a panel shade, gold cursor from the theme's accent |

Applied to the bench with the default (helios). Backups:
`~/.config/foot/foot.ini.sand-bak`, `~/.Xresources.sand-bak`; the hades
originals from §IV are still beside them.

<!-- form:g22 -->

!html(copal-visual-debugging/form/g22.html)

<!-- /form:g22 -->

**Open.** Switching a theme in Antiquity's Themes menu writes `settings.json`
but does not re-run the script; `onCurrentThemeChanged` in `Config.qml` is
where a one-line `Process` would do it, on the antiquity-desktop branch, where
stage 17 also still writes the hades foot.ini and should call
`copal-terminal-theme` instead.

<!-- form:g23 -->

!html(copal-visual-debugging/form/g23.html)

<!-- /form:g23 -->

<!-- form:data -->

## Test Data and Simulations

Every number was measured inside the guest, on the live desktop, on 2 September 2026. Colors in a region were counted by ImageMagick, how many and which one dominates, in grim's captures of the bar strip, the top 1280 by 26 pixels, and of the clock. A process's CPU was read from utime plus stime in /proc/PID/stat, twice, 3 s apart (6 s in Section XI), in ticks of 100 a second. waybar was bisected with one-module and two-module configs made from the real one, three seconds each; each Hyprland option was toggled live, measured and reverted. The probe's summary lines at 09:52, 10:08 and 10:14 are the restart log.

| What was measured | First | Second |
|---|---|---|
| Colors in the bar strip: cm on, then cm off | 1, #000000 | 610, #181818 |
| waybar, main bar: as shipped, then static menu | 100 % | 0 % |
| Hyprland, terminal busy: before, then after the fixes | 100–130 % | ~55 % |
| Hyprland: terminal busy, then off-screen | 100–130 % | 3 % |
| Hyprland: damage tracking 2, then 0 | 53 % | 198 % |
| Hyprland, cm off: blur on, then off | 53 % | 69 %, within noise |
| Hyprland ticks in 6 s: foot alpha 1.0, then 0.8 | 4 | 0 |

!html(copal-visual-debugging/form/data.html)

Neither chart is a simulation. Fig. T1 is a replay of the color counts in Section IV.B's table of live toggles, and Fig. T2 a replay of the CPU figures of Sections IV.C, IV.D and IV.E. The report's own computed figures are each process's CPU, U = (b − a) ÷ 3 percent over three seconds (Pass 3), and a frame's budget, t = 1000 ÷ f: 13.3 ms at 75 Hz and 16.7 ms at 60 Hz.

<!-- /form:data -->

