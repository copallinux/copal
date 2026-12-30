# A Late Desktop With No Keyboard: tty0, mdev and udev on the UTM Guest

*Paul Richeson · Lab Report — IEEE Format · 1 December 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

Companions: `docs/virgl-installer-lab-report.md` (route 2, whose stage 1
re-run caused the second fault); `docs/virgl-hyprland-lab-report.md` (the
hand-built virgl Mesa); `docs/display-refresh-lab-report.md` (the llvmpipe
lag and frame scramble).

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on an Apple M1 Mac (the
bench). 1 December 2026. Done by the author with an AI coding assistant
(Claude), first over the serial console (`ttyAMA0`), then in a terminal on
the repaired desktop. Follows `docs/virgl-installer-lab-report.md`, whose
stage 1 re-run caused the second fault described here.*

<!-- form:g1 -->

!html(copal-udev-boot/form/g1.html)

<!-- /form:g1 -->

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-udev-boot/form/seal.html)

**TL;DR.** The bench's desktop came up about 95 s late because a getty on tty0, which at boot is tty1, raced the autologin; and it took no keystrokes because a re-run of stage 1 had switched the device manager from udev to mdev, so libinput saw one input device of the kernel's five. Both were repaired by hand and changed in the installer.

**Question.** Why did the UTM guest's desktop come up about 95 seconds late and then ignore the keyboard, and how does the installer keep either from coming back?

**Summary.** After the virgl work of 30 November, the bench, a Copal Linux guest on Alpine 3.24.3 aarch64 under UTM on an M1 Mac, booted to Hyprland about 95 s late and then ignored the keyboard: two separate faults. In the first, /etc/inittab held a getty on tty0, a line Alpine had left there since at least 29 September. At boot tty0 is tty1, so it started one second after the tty1 autologin and printed a login prompt over it; only when that login timed out (busybox gives 60 s) did the hang-up end the stuck autologin, and init's restart of it won. In the second, a re-run of stage 1 with --auto answered yes to running setup-alpine again, and setup-alpine, which always bootstraps on mdev and moves on only when its answers name another device manager, left the machine on mdev at 17:00:33 on 30 November. udevd still ran at the next boot, but nothing ran udev-trigger, so only the SPICE tablet, created after udevd started, had a udev record: libinput saw one input device of the kernel's five. Repaired by hand, the bench starts Hyprland 6 s after the autologin, 5 of them a countdown, and hyprctl devices lists the QEMU keyboard, both QEMU pointers and the SPICE tablet. The installer now comments out the tty0 line in stages 4 and 17, sets DEVDOPTS="udev" in answers.txt and runs ensure_udev; when the report was written, these changes were not committed, and the installer's own path for them had not been run.

!html(copal-udev-boot/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** The installer changes that this report left uncommitted went into Copal the same day, at 11:13 on 1 December, in the commit "virgl in the installer; a UTM guest that boots straight to a working desktop" (8a49d65), together with this report and *Putting virgl Into the Installer*. Its message tells of a third effect of the stage 1 re-run that this report does not: it renamed the guest back to the name its September card gave it, the name of the i7 on the LAN, and setup_answers now keeps the hostname of a machine already set up. It also says that stage 17 then built the virgl Mesa on the bench, the first optimization of Section V; no later report says whether rc-update show and /etc/inittab were checked again after that run, as Section VI asks. As of 8 December, the question of Section III.D, whether --auto should keep the default No of a yes-or-no question, is not in Copal's backlog.

<!-- /form:update -->

**Abstract.** After the virgl work of 30 November, the bench booted with Hyprland about
95 s late, and once Hyprland was up it ignored the keyboard. These were two
separate faults:

<!-- form:g2 -->

!html(copal-udev-boot/form/g2.html)

<!-- /form:g2 -->

| # | Symptom | Cause | Fix |
|---|---|---|---|
| 1 | Desktop came up 95 s late; a `login:` prompt appeared over it | a getty on `tty0`, which at boot **is** `tty1`, competed with the autologin | stages 4/17 comment out the `tty0` line in `/etc/inittab` |
| 2 | Hyprland ran but took no keystrokes | stage 1 re-ran `setup-alpine`, which switched the device manager from udev to **mdev**; libinput can see devices only through udev | `DEVDOPTS="udev"` in `answers.txt`, and `ensure_udev` in stages 4/17 |

The bench was repaired by hand (`setup-devd udev`, the `inittab` line
commented out, a reboot) and checked: Hyprland starts 6 s after the tty1
autologin (5 of them are the countdown in `~/.profile`), and `hyprctl
devices` lists the QEMU keyboard, both QEMU pointers and the SPICE tablet. The
installer changes are in `copal-prep.sh` and are not committed. `make lint`
passes everything except two shellcheck warnings (lines 1070 and 39248),
which are older than this work.

<!-- form:g3 -->

!html(copal-udev-boot/form/g3.html)

<!-- /form:g3 -->

---

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** A computer was pretending to be another computer, inside a Mac. When it woke up, two things went wrong. First, two helpers went to the same front door at the same time: one to let the person in by themselves, and one to ask for a password. The password helper came second but stood in front, so the person waited a long time before the desktop came. Second, the desktop could not hear the keyboard. Every keyboard and mouse needs a name tag so that programs can find it, and a setup step had swapped the name-tag maker for a smaller one that writes no tags. The fix: send the extra helper away, and always keep the name-tag maker a desktop needs. (Figs. P1 and P2.)

!html(copal-udev-boot/form/pass1.html)

**For everyone.** The bench is a Copal Linux machine that runs as a virtual machine under UTM on an M1 Mac. On 1 December its desktop, Hyprland, came up about 95 seconds late, with a login prompt over it, and then ignored the keyboard. These were two faults, found from the logs and from file timestamps. One: /etc/inittab, the list of terminals init starts, held a line for tty0, which at boot is the same screen as tty1, where Copal logs the user in by itself. The two raced, and the login prompt held the screen until it timed out. Two: a re-run of the installer's first stage had re-run Alpine's setup-alpine, which switched the device manager from udev to mdev. mdev writes no udev records, and libinput, which finds keyboards for Hyprland, reads only those. The fixes: the desktop stages comment out the tty0 line and make sure udev is there, and the answers file asks for udev. (Figs. P3 and P4.)

!html(copal-udev-boot/form/pass2.html)

**For the engineer.** Fault 1: tty0 names the foreground virtual terminal, which at boot is tty1, so inittab's tty0 line, getty -L 0 tty0 vt100, the shape Alpine writes for console=tty0, put a second getty on the autologin's terminal. Its login timed out after busybox's 60 s, and the hang-up ended the stuck autologin too: the delay is Δ = t₂ − t₁ = 95 s, where t₁ is when that autologin started, 08:16:29, and t₂ when it exited, 08:18:04. Fault 2: setup-alpine leaves M = DEVDOPTS if DEVDOPTS is set and is not mdev, and M = mdev otherwise; Copal set none. libinput lists only devices with a udev record: N = L + T × B, where N is the devices it lists, L those added after udevd started (1, the SPICE tablet), B those present at boot (4), and T is 1 if udev-trigger replayed them, 0 if not. So N = 1 of 5; repaired, N = 5. (Figs. P5 and P6.)

!html(copal-udev-boot/form/pass3.html)

<!-- /form:passes -->

## I. Introduction

<!-- form:map1 -->

!html(copal-udev-boot/form/map1.html)

<!-- /form:map1 -->

The user restarted the guest after 30 November's session and saw the
console, not the desktop. They logged in on the serial console. The desktop
then appeared on its own a minute and a half later but did not respond to the
keyboard. This report traces both faults from the logs (`/var/log/messages`,
Hyprland's log in `$XDG_RUNTIME_DIR/hypr/`, `/boot/copal.log`) and from file
timestamps, and changes the installer so neither fault can come back.

<!-- form:s1 -->

!html(copal-udev-boot/form/s1.html)

<!-- /form:s1 -->

## II. Fault 1: two gettys on one screen

<!-- form:map2 -->

!html(copal-udev-boot/form/map2.html)

<!-- /form:map2 -->

<!-- form:s2 -->

!html(copal-udev-boot/form/s2.html)

<!-- /form:s2 -->

### A. Evidence

`/var/log/messages`, boot of 1 December 08:16:

```
08:16:29 init: starting pid 3087, tty '/dev/tty1': '/sbin/getty -n -l /usr/local/bin/copal-autologin 38400 tty1'
08:16:30 init: starting pid 3094, tty '/dev/tty0': '/sbin/getty -L 0 tty0 vt100'
08:17:11 login[3094]: invalid password for 'user' on 'tty0'
08:18:03 init: process '/sbin/getty -L 0 tty0 vt100' (pid 3094) exited. Scheduling for restart.
08:18:04 init: process '/sbin/getty -n -l …copal-autologin… tty1' (pid 3087) exited. Scheduling for restart.
08:18:05 init: starting pid 3261, tty '/dev/tty1': …copal-autologin…
```

<!-- form:s3 -->

!html(copal-udev-boot/form/s3.html)

<!-- /form:s3 -->

Only one Hyprland ran during that boot, and it started from the second
autologin (pid 3261). The first autologin never reached `copal-session`.

<!-- form:g4 -->

!html(copal-udev-boot/form/g4.html)

<!-- /form:g4 -->

### B. Mechanism

`/dev/tty0` is not a terminal of its own. It is an alias for whichever
virtual terminal is in front, and at boot that is `tty1`. A getty on `tty0`
is therefore a second getty on `tty1`. It started one second after the
autologin, took over the terminal and printed `login:` over it. The user saw
an ordinary login prompt and typed a password. That login timed out
(busybox `login` gives 60 s), its getty exited, and the hang-up it left on
the terminal ended the stuck autologin as well. init then restarted the
tty1 getty, and this time the autologin won.

<!-- form:s4 -->

!html(copal-udev-boot/form/s4.html)

<!-- /form:s4 -->

### C. Where the line came from

Copal never writes it. `/etc/inittab` and `/etc/inittab.bak` are
byte-identical, and both already contain the line. The `.bak` was taken by
`configure_desktop_autostart` on 29 September, so the line was there before
Copal touched the file. It has the shape Alpine's installer writes for each
`console=` on the kernel line (`-L 0 <console> vt100`), and this guest boots
with `console=tty0`. Whether it delays a given boot depends on which getty
reaches the terminal first. That is why the fault was intermittent and only
became visible now.

<!-- form:s5 -->

!html(copal-udev-boot/form/s5.html)

<!-- /form:s5 -->

### D. Fix

In `configure_desktop_autostart`, right after the tty1 line is rewritten:

```sh
if grep -q '^tty0::' /etc/inittab; then
    sed -i 's|^tty0::|#copal: tty0 is tty1 at boot# tty0::|' /etc/inittab
fi
```

<!-- form:s6 -->

!html(copal-udev-boot/form/s6.html)

<!-- /form:s6 -->

Serial gettys (`ttyAMA0`, `ttyS0`) are real terminals and are left alone.
The serial console is how this investigation was done.

<!-- form:g5 -->

!html(copal-udev-boot/form/g5.html)

<!-- /form:g5 -->

## III. Fault 2: Hyprland without a keyboard

<!-- form:map3 -->

!html(copal-udev-boot/form/map3.html)

<!-- /form:map3 -->

<!-- form:s7 -->

!html(copal-udev-boot/form/s7.html)

<!-- /form:s7 -->

### A. Evidence

Hyprland's log listed one input device:

```
libinput: New device spice vdagent tablet: 0-0
```

<!-- form:g6 -->

!html(copal-udev-boot/form/g6.html)

<!-- /form:g6 -->

But the kernel had five (`/proc/bus/input/devices`): the QEMU USB tablet,
mouse and keyboard, the power button, and the SPICE tablet. `udevadm info
/dev/input/event2` (the keyboard) printed no `ID_INPUT*` properties at all;
the SPICE tablet (`event4`) had `ID_INPUT=1, ID_INPUT_MOUSE=1`. The sysinit
runlevel held `mdev` and `hwdrivers`, both linked on **30 November
17:00:33**, and no udev services.

<!-- form:s8 -->

!html(copal-udev-boot/form/s8.html)

<!-- /form:s8 -->

### B. What switched it

The files changed around 17:00 on 30 November, in order:

```
17:00:23  /usr/local/bin/copal, copal-virgl, …      (copal -U: the front door)
17:00:25  /etc/conf.d/loadkmap, /etc/keymap         setup-keymap
17:00:26  /etc/hostname                             setup-hostname
17:00:33  /etc/runlevels/sysinit/{mdev,hwdrivers}   setup-devd -C mdev
17:00:33  /etc/network/interfaces                   setup-interfaces
17:00:37  /etc/localtime                            setup-timezone
17:00:52  /etc/apk/repositories                     setup-apkrepos
```

<!-- form:s9 -->

!html(copal-udev-boot/form/s9.html)

<!-- /form:s9 -->

That is `setup-alpine` running, step by step. `/boot/copal.log` confirms it:
stage 1 ran with `--auto`, which answered **yes** to its own
`Run setup-alpine again anyway? [y/N]`. Its transcript includes
`WARNING: you are stopping a boot service` (udev, on the running system),
`Starting busybox mdev`, and the install of `busybox-mdev-openrc`.

<!-- form:g7 -->

!html(copal-udev-boot/form/g7.html)

<!-- /form:g7 -->

<!-- form:b1 -->

!html(copal-udev-boot/form/b1.html)

<!-- /form:b1 -->

`/usr/sbin/setup-alpine` (alpine-conf) does this on every run:

```sh
setup-devd -C mdev # just to bootstrap                       # line 212
…
if [ "$rc_sys" != LXC ] && [ -n "$DEVDOPTS" -a "$DEVDOPTS" != mdev ]; then
        setup-devd ${DEVDOPTS}                                # line 309
fi
```

<!-- form:g8 -->

!html(copal-udev-boot/form/g8.html)

<!-- /form:g8 -->

It always starts with mdev, because mdev is inside busybox and needs no
packages from the network. It switches to another device manager only if the
answers file names one, and only after the mirrors work. Copal's
`answers.txt` set no `DEVDOPTS`, so the machine stayed on mdev.

<!-- form:g9 -->

!html(copal-udev-boot/form/g9.html)

<!-- /form:g9 -->

<!-- form:b2 -->

!html(copal-udev-boot/form/b2.html)

<!-- /form:b2 -->

udevd was still running at the next boot, and something in the default
runlevel probably started it as a dependency, but nothing ran `udev-trigger`.
So udev never replayed the devices that already existed at boot, and only a
device created after udevd started, the SPICE tablet at 08:18, got a record.
That is exactly the one device libinput found.

<!-- form:g10 -->

!html(copal-udev-boot/form/g10.html)

<!-- /form:g10 -->

### C. Fix

1. **`answers.txt`** gets `DEVDOPTS="udev"`. A fresh install or any stage 1
   re-run ends on udev. mdev is still used briefly during the bootstrap; that
   is setup-alpine's design and does no harm, because line 309 switches away
   before the stage ends.
2. **`ensure_udev`** is a new function, called at the top of
   `configure_desktop_autostart`, which both desktops' stages run (4 for X11,
   17 for Hyprland). If `/etc/runlevels/sysinit/udev` is missing, it runs
   `setup-devd udev`. That repairs a machine whose stage 1 predates fix 1,
   or one switched by hand, and it does nothing when udev is already there.
   It runs before the autostart question, so it runs even if autostart is
   declined.

<!-- form:s10 -->

!html(copal-udev-boot/form/s10.html)

<!-- /form:s10 -->

### D. A finding left for later

Stage 1's confirmation is `[y/N]`, meaning the safe answer is No, yet
`--auto` answered it yes. Re-running `setup-alpine` resets the keymap,
hostname, network, timezone, mirrors and device manager. A blanket "yes"
should not be able to do that. The fixes above make the re-run harmless for
the device manager only. Whether `--auto` should honor the default of
`[y/N]` questions is a separate decision.

<!-- form:s11 -->

!html(copal-udev-boot/form/s11.html)

<!-- /form:s11 -->

## IV. udev and mdev, outside in

<!-- form:map4 -->

!html(copal-udev-boot/form/map4.html)

<!-- /form:map4 -->

From what the user touches inward:

1. **The application**: Hyprland, Xorg, a game. It does not open
   `/dev/input/event2` by guessing. It asks **libinput** for "the keyboards
   and pointers of seat0".
2. **libinput** (and Mesa's device loader, PipeWire, Xorg's hot-plug code)
   uses **libudev** to enumerate devices and receive hot-plug events. It
   reads the properties udev attached: `ID_INPUT_KEYBOARD=1`,
   `ID_INPUT_MOUSE=1`, the seat, the calibration. If a device has no record,
   libinput skips it.
3. **The device manager** is the user-space daemon that turns the kernel's
   announcements into a usable `/dev`. It creates nodes with the right owner
   and mode (`root:input 0660`), loads kernel modules for new hardware, loads
   firmware, and in udev's case, writes the database in `/run/udev/data`.
4. **The kernel** announces every device twice: as a node in `devtmpfs`, and
   as a *uevent* over netlink (`add`, `remove`, `change`, with a few
   key=value pairs). Devices present at boot announced themselves before any
   daemon was listening, so a device manager must **coldplug**: replay
   `/sys` and act as if every device had just appeared. That is `udev-trigger`
   for udev, and `mdev -s` plus `hwdrivers` for mdev.

<!-- form:s12 -->

!html(copal-udev-boot/form/s12.html)

<!-- /form:s12 -->

<!-- form:b3 -->

!html(copal-udev-boot/form/b3.html)

<!-- /form:b3 -->

The device managers Alpine offers (`setup-devd mdev | mdevd | udev`):

<!-- form:g11 -->

!html(copal-udev-boot/form/g11.html)

<!-- /form:g11 -->

| | **mdev** | **mdevd** | **udev** (eudev) |
|---|---|---|---|
| What | a busybox applet | skarnet's standalone daemon | Gentoo's standalone fork of systemd-udevd |
| Rules | `/etc/mdev.conf`, regex → owner/mode/script | mdev.conf-compatible | `/lib/udev/rules.d`, hundreds of upstream rules |
| Database for libudev | **none** | none | yes, `/run/udev/data` |
| Size / start-up | ~0 (in busybox), fastest | tiny, netlink-driven | larger, slower to coldplug |
| Suits | diskless Pi, routers, containers, rescue | the same, done more efficiently | desktops, libinput, Wayland, Bluetooth, PipeWire |

**Is there a single direction? No, and there is a good reason for having
both.** Alpine's default is mdev because Alpine's default machine is small:
diskless, booted from RAM, often without a screen. There busybox's
few-kilobyte device manager is the right size. A graphical desktop is the
opposite case. Nearly every program in its stack (libinput, Mesa's loader,
PipeWire, bluez, Xorg hot-plug, Hyprland through aquamarine) is built
against libudev and expects udev's database. Alpine also packages
`libudev-zero`, a libudev replacement that works without a daemon, for
machines that want mdev and libinput together. Copal does not use it, and
should not start now: it is a second, less-tested path to one working
keyboard.

<!-- form:g12 -->

!html(copal-udev-boot/form/g12.html)

<!-- /form:g12 -->

<!-- form:b4 -->

!html(copal-udev-boot/form/b4.html)

<!-- /form:b4 -->

**Copal's direction, stated once:** every Copal machine runs a desktop, so
every Copal machine runs **udev**. mdev is used only for the few seconds
`setup-alpine` needs it to bootstrap. That is now what the installer does:
`answers.txt` says udev, and the desktop stages check for it.

<!-- form:g13 -->

!html(copal-udev-boot/form/g13.html)

<!-- /form:g13 -->

## V. Making video faster on the guest

<!-- form:map5 -->

!html(copal-udev-boot/form/map5.html)

<!-- /form:map5 -->

Measured state after the repair:

| Item | Value |
|---|---|
| Renderer | virgl, ANGLE on Metal (M1), from `~/opt/mesa-virgl` (still the hand build) |
| API | GLES 3.0 for Hyprland; desktop GL only 2.1 |
| virtio-gpu features offered by UTM | VIRGL (bit 0), EDID (bit 1); **no** RESOURCE_BLOB, **no** CONTEXT_INIT |
| Mode | 1280×800 @ 75 Hz, scale 1 (UTM offers up to 5120×2160) |
| CPUs / RAM | 4 vCPU / 7.9 GB |
| Hyprland effects | shadows on, blur on (size 3, 2 passes), animations on |
| Players | mpv 0.41.0, ffmpeg |

<!-- form:s13 -->

!html(copal-udev-boot/form/s13.html)

<!-- /form:s13 -->

Optimizations, in order of value for the effort:

1. **Finish the installer build of virgl** (route 2, already coded). Run
   stage 17 so `/opt/copal/mesa-virgl` exists, then remove the four
   "Display test" lines from `~/.profile`. Every user, and the autologin,
   then shares one Mesa that the installer maintains, instead of a copy in
   one home directory.
2. **Decode video on the CPU, draw it on the GPU.** virgl gives the guest
   OpenGL, not video decoding: there is no VA-API or Vulkan Video path
   through it. So mpv should decode in software (`hwdec=no`, which is
   already the default) and present through the GPU (`vo=gpu`,
   `gpu-api=opengl`), letting virgl do scaling and color conversion. That
   moves the per-pixel work off the four vCPUs.
3. **Choose codecs the CPU can afford.** Software decoding of H.264 is
   cheap, VP9 costs more, and AV1 costs the most. For downloads (ytq,
   yt-dlp), sorting formats by `vcodec:h264` at 1080p or below keeps
   playback smooth on 4 vCPUs. The format decision belongs in ytq's
   defaults for VM machines, not in each command line.
4. **Give the guest more of the M1.** The M1 has 8 cores (4 performance,
   4 efficiency). 6 vCPUs in UTM leaves the host two, and since software
   decoding scales with threads, that directly speeds up playback. 8 GB of
   RAM is enough.
5. **Keep the desktop's own cost low on a VM.** Hyprland's blur re-renders
   everything behind a translucent surface on every frame, twice
   (2 passes). On a VM, `blur:enabled = false`, or a single pass, saves GPU
   time for video. The cost has not been measured here; measure it with
   `hyprctl` FPS and render time before and after, as in the virgl report.
6. **Mind the resolution.** Every pixel goes through virgl, then ANGLE,
   then Metal, then UTM's window. 1280×800 is cheap. If you want a sharper
   picture on the Retina screen, raise the mode one step at a time and
   re-measure. Don't jump to 4K.
7. **Watch for Venus.** Vulkan in the guest (and with it, a route to Vulkan
   Video and to modern GL through Zink) requires the host to offer
   RESOURCE_BLOB and CONTEXT_INIT. UTM offers neither today (see the table
   above). `copal virgl status` already reads the feature bits, so it can
   report the day they appear.

<!-- form:g14 -->

!html(copal-udev-boot/form/g14.html)

<!-- /form:g14 -->

## VI. Verification

<!-- form:map6 -->

!html(copal-udev-boot/form/map6.html)

<!-- /form:map6 -->

After `doas setup-devd udev`, the `tty0` line commented out, and
`doas reboot`, on 1 December at 08:29:

| Check | Result |
|---|---|
| `rc-update show` | `udev`, `udev-trigger`, `udev-settle` in sysinit; `udev-postmount` in default; mdev and hwdrivers in no runlevel |
| `/etc/inittab` | line 25 is `#tty0::respawn:…`; tty1 autologin and the `ttyAMA0` getty unchanged |
| boot to desktop | autologin 08:29:11, Hyprland 6 s later; no second login prompt |
| `udevadm info /dev/input/event2` | `ID_INPUT=1, ID_INPUT_KEY=1, ID_INPUT_KEYBOARD=1` |
| `hyprctl devices` | qemu-usb-keyboard, power-button; qemu-usb-tablet, qemu-usb-mouse, spice-vdagent-tablet |
| typing | this report was finished from a terminal on the desktop |

<!-- form:s14 -->

!html(copal-udev-boot/form/s14.html)

<!-- /form:s14 -->

<!-- form:b5 -->

!html(copal-udev-boot/form/b5.html)

<!-- /form:b5 -->

Not yet run: the installer's own path for either fix. That needs
`doas copal -U --from ~/code/copal`, then `doas copal --stage 17 --auto` (which
also builds `/opt/copal/mesa-virgl`), then a reboot, then checking
`rc-update show` and `/etc/inittab` again.

<!-- form:g15 -->

!html(copal-udev-boot/form/g15.html)

<!-- /form:g15 -->

## VII. Conclusion

<!-- form:map7 -->

!html(copal-udev-boot/form/map7.html)

<!-- /form:map7 -->

Neither fault was in the graphics. One came from a line Alpine had
left in `inittab` since at least September. The other came from an installer stage that,
re-run, applied Alpine's minimal-machine default to a desktop machine. Both are
now handled where they arise: the desktop stages remove the stray getty and
ensure udev, and the answers file states the device manager Copal needs
rather than inheriting the one Alpine assumes. With them fixed, the bench
does what the virgl report measured: a desktop drawn on the Mac's GPU, with
no lag, no out-of-order frames, and a keyboard.

<!-- form:s15 -->

!html(copal-udev-boot/form/s15.html)

<!-- /form:s15 -->

<!-- form:data -->

## Test Data and Simulations

Everything here was read on the bench, first over the serial console and then in a terminal on the repaired desktop: the system log, /var/log/messages, for the boot of 1 December at 08:16; Hyprland's log in $XDG_RUNTIME_DIR/hypr/; the install log, /boot/copal.log; the file times of 30 November around 17:00; the kernel's list of input devices in /proc/bus/input/devices; udevadm info for each event device; and the runlevels. After the repair by hand and a reboot at 08:29 on 1 December, rc-update show, /etc/inittab, the boot to the desktop, udevadm info on the keyboard and hyprctl devices were read again, once.

| What was read | Before the repair | After the repair | Section |
|---|---|---|---|
| Desktop at boot | about 95 s late, with login: over it | Hyprland 6 s after the autologin (5 s countdown) | Abstract, VI |
| Gettys on tty1 | two: autologin 08:16:29, tty0 08:16:30 | one; the tty0 line is #tty0::respawn:… | II.A, VI |
| Device manager in sysinit | mdev and hwdrivers, linked 30 Nov 17:00:33 | udev, udev-trigger, udev-settle | III.A, VI |
| udevadm info /dev/input/event2 | no ID_INPUT* properties | ID_INPUT=1, ID_INPUT_KEY=1, ID_INPUT_KEYBOARD=1 | III.A, VI |
| Input devices, kernel | 5 | 5 | III.A |
| Input devices Hyprland lists | 1: spice vdagent tablet | 5: QEMU keyboard, power button, QEMU tablet and mouse, SPICE tablet | III.A, VI |

!html(copal-udev-boot/form/data.html)

Neither chart is a simulation. Fig. T1 is a replay of the input-device counts in the table above: five in the kernel's list, one in Hyprland's log on mdev, five in hyprctl devices after the repair. Fig. T2 is a replay of the system log of Section II.A, each time less 08:16:29, when the first autologin started. The report's own figures follow from it: the stuck autologin lived 95 s, the "about 95 s" of the Abstract, and the relation N = L + T × B of Pass 3, with L = 1 and B = 4, gives N = 1 on mdev with no udev-trigger (T = 0) and N = 5 with it (T = 1).

<!-- /form:data -->

## References

1. `docs/display-refresh-lab-report.md`: the llvmpipe lag and frame scramble.
2. `docs/virgl-hyprland-lab-report.md`: the hand-built virgl Mesa.
3. `docs/virgl-installer-lab-report.md`: route 2, the installer build.
4. alpine-conf `setup-alpine` (lines 212, 308–310) and `setup-devd`, as
   installed on the bench.
5. `/var/log/messages` and `/boot/copal.log` on the bench, 30 November and
   1 December 2026.
