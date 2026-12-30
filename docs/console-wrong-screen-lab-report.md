# The Console on a Screen That Is Not There: a Two-GPU Laptop, and Reaching It over SSH

*Paul Richeson · Lab Report — IEEE Format · 27 October 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

Companion: `docs/legacy-bios-lab-report.md` (the install that led here).

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-console-wrong-screen/form/seal.html)

**TL;DR.** On an Acer Aspire 5750G, nouveau, the NVIDIA driver, took the first framebuffer and reported its VGA-1 connected with an EDID of 0 bytes, so Copal's text console was drawn on a screen that is not there while the panel, on the Intel GPU, stayed dark. The system was up all along, and the install ran on over SSH from the Mac.

**Question.** Why does Copal's screen go blank on a two-GPU laptop that is running, and how can its install still finish?

**Summary.** After its first install to its own disk, an Acer Aspire 5750G booted Copal to a blank panel, in the normal entry and in single-user mode, yet answered ping and SSH at 192.168.8.121. Read over SSH as user, without root: nouveau, the driver of the NVIDIA GeForce GT 520M, claimed card0 and fb0 first, and its VGA-1 said connected and enabled, at 1024 by 768, with an EDID of 0 bytes; the panel, LVDS-1, at 1366 by 768 with a 128-byte EDID, belongs to i915's fb1, which has no console. With a USB-powered VGA-to-HDMI converter plugged in, the Intel GPU's VGA-2 went connected and nouveau's VGA-1 did not change: every physical port is the Intel GPU's, a muxless Optimus laptop, so no monitor can show the console. Over SSH from the Mac, the install's auto-resume ran to the Desktop phase, 6 of 16 stages done; the display-switch key did nothing. A boot entry that blacklists nouveau was built and found harmless in QEMU; its test on the 5750G, and loading i915 first, are still to come.

!html(copal-console-wrong-screen/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** The laptop of this report, at 192.168.8.121, is the legacy PC that *Legacy BIOS from a Mac* installed the same day, under the name nasser. Worked over SSH, as Section V proposed, it was one of the fleet's Copal machines by 29 October (*Two Copal Machines Join the Fleet*, in orrery), and on 7 November *The Share and the Wire* (orrery) lists nasser at 192.168.8.121, an i3-2310M laptop on 1 GbE. As of 8 December, Copal's backlog still lists B-07, B-08 and B-09 as open, and no later report tells of the experiments of Section VI-B being run.

<!-- /form:update -->

**Abstract.** After the first install to its own disk, an Acer Aspire 5750G booted Copal
to a blank laptop screen, in the normal entry and, after `exit`, in single-user
mode. The machine was running: it answered ping and SSH at
192.168.8.121. It has two graphics processors. The NVIDIA one's driver,
`nouveau`, registers the first framebuffer, and reports its VGA port
connected although nothing is plugged in (an empty EDID). The kernel's text
console attaches to the first framebuffer, so the console was drawn on a
monitor that does not exist, while the laptop panel, on the Intel GPU, stayed
dark. Paul had seen it before: "It uses the old VGA screen before the laptop
screen." It is recorded as a known bug. The workaround is to reach the
machine over SSH from another Copal machine (the fleet's way of working) *[Correction, 8 December 2026: The session itself was run from the iMac (M1), as Sections II and V say, not from a Copal machine.]*, and
it is enough to finish the install: the resume ran in the SSH session.

<!-- form:g1 -->

!html(copal-console-wrong-screen/form/g1.html)

<!-- /form:g1 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** This laptop has two drawing chips inside. Only one of them, the Intel one, is joined to the laptop's own screen, and to every plug on its side. The other, the NVIDIA one, wakes up first and says, "I have a screen too!" But its screen is a plug on a map that goes nowhere. The computer believes it, and writes all its words on that screen that is not there. So the laptop's own screen stays black, even though the computer is awake and working. Paul could not see it, but he could still talk to it: from his Mac, over the home network, he typed to it, and it carried on setting itself up. The fix to try is to tell the computer to listen to the Intel chip first. (Figs. P1 and P2.)

!html(copal-console-wrong-screen/form/pass1.html)

**For everyone.** Four parties meet this laptop, an Acer Aspire 5750G: Paul, who watches its panel, plugs in monitors and presses keys; the Mac, which reaches it over SSH on the same network; the Linux kernel, which decides where the text console is drawn; and the install, which resumes by itself at each login. The laptop has two graphics chips. Intel's owns the panel and every port. NVIDIA's GT 520M starts first, and its driver, nouveau, claims a VGA port that is wired to nothing and says a monitor is there. The kernel puts the console on that first screen, so the panel stays dark while the system runs. Everything was read over SSH, without root. Monitors and the display-switch key changed nothing; logging in from the Mac let the install run on to the Desktop phase. The fixes to try load the Intel chip first, or keep nouveau out. (Figs. P3 and P4.)

!html(copal-console-wrong-screen/form/pass2.html)

**For the engineer.** Two PCI display devices: Intel HD Graphics 3000 (8086:0116, driver i915) and NVIDIA GeForce GT 520M (10de:1050, driver nouveau). The DRM drivers register framebuffers in probe order: nouveau's fb0 on card0, then i915's fb1 on card1. The framebuffer console, fbcon, takes c = fb0, where c is the console's framebuffer, unless the command line maps it elsewhere (fbcon=map:1). nouveau's VGA-1 reports connected with E = 0, where E is the length in bytes of the EDID a monitor sends back; E = 0 means no monitor answered, so its 1024 by 768 mode reaches no glass. The panel, LVDS-1, has E = 128 and 1366 by 768, on fb1. A converter lit i915's VGA-2 and left VGA-1 unchanged: every output is i915's, a muxless Optimus. Detection at install: a pair is one 0x8086 device and one 0x10de device, with LVDS or eDP on the 0x8086 one; then i915 is loaded first, i915drmfb becomes fb0, and c lands on the panel. (Figs. P5 and P6.)

!html(copal-console-wrong-screen/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-console-wrong-screen/form/map1.html)

<!-- /form:map1 -->

1. Find why the screen goes blank on this laptop while the system runs.
2. Record a workaround that lets the install finish.
3. Name the fixes to try, for later.

<!-- form:s1 -->

!html(copal-console-wrong-screen/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-console-wrong-screen/form/map2.html)

<!-- /form:map2 -->

| Item | Detail |
| --- | --- |
| Laptop | Acer Aspire 5750G (`/sys/class/dmi/id`) |
| GPUs | Intel HD Graphics 3000, `8086:0116`, driver `i915`; NVIDIA GeForce GT 520M, `10de:1050`, driver `nouveau` (an Optimus pair) |
| System | Copal on Alpine 3.24.3, kernel 6.18.59-lts, installed to `/dev/sda` by stage 3, booted by legacy BIOS |
| Reached from | the iMac (M1), on the same LAN |

<!-- form:s2 -->

!html(copal-console-wrong-screen/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-console-wrong-screen/form/map3.html)

<!-- /form:map3 -->

Everything was read over SSH, as `user`, without root and without changing
anything: `/sys/class/drm/*/status`, `enabled`, `modes` and `edid`;
`/proc/fb`; the driver behind each PCI display device; `/proc/cmdline`.
`dmesg` is restricted to root and was not read.

<!-- form:s3 -->

!html(copal-console-wrong-screen/form/s3.html)

<!-- /form:s3 -->

## IV. Results

<!-- form:map4 -->

!html(copal-console-wrong-screen/form/map4.html)

<!-- /form:map4 -->

| Connector | GPU (card) | Status | EDID | Mode |
| --- | --- | --- | --- | --- |
| `VGA-1` | nouveau (card0) | connected, enabled | **0 bytes** | 1024x768 |
| `LVDS-1` (the panel) | i915 (card1) | connected, enabled | 128 bytes | 1366x768 |
| `DP-1`, `HDMI-A-1`, `VGA-2` | i915 (card1) | disconnected | — | — |

`/proc/fb`: `0 nouveaudrmfb`, `1 i915drmfb`. Console: `tty0`. Command
line: `... console=tty0 single` (the single-user entry; the normal entry
behaves the same).

<!-- form:g2 -->

!html(copal-console-wrong-screen/form/g2.html)

<!-- /form:g2 -->

<!-- form:b1 -->

!html(copal-console-wrong-screen/form/b1.html)

<!-- /form:b1 -->

**The cause, as far as reading can take it.** `nouveau` claimed card0 and
fb0 first. Its VGA connector says "connected" with an empty EDID: no monitor
answered, so the connection is a guess (analog VGA has no reliable way to
say whether a monitor is there). The framebuffer console (`fbcon`) takes fb0
by default, so every console line went to a 1024x768 picture on a VGA port
with nothing on it. The panel belongs to `i915`'s fb1, which has no console.
The screen is "blank" only in that nothing is drawn on it; the system behind
it is up, on the network and running `sshd`.

<!-- form:s4 -->

!html(copal-console-wrong-screen/form/s4.html)

<!-- /form:s4 -->

## V. The workaround: reach it over SSH

<!-- form:map5 -->

!html(copal-console-wrong-screen/form/map5.html)

<!-- /form:map5 -->

The machine was on the network from its first boot (DHCP, 192.168.8.121), and
`sshd` was running. From the Mac:

<!-- form:g3 -->

!html(copal-console-wrong-screen/form/g3.html)

<!-- /form:g3 -->

```
ssh-copy-id user@192.168.8.121     # once, with the account's password
ssh user@192.168.8.121
```

The login ran `~/.profile`, and the install's auto-resume block in it started
the install where stage 3 had left it ("resuming the automatic install in 10
seconds"), in the SSH session, with `doas`. So the install does not need the
screen at all. This is the Copal fleet's way of working
(`docs/fleet-plan.md`): machines on one LAN, reached and driven from another;
here, one machine and plain SSH.

<!-- form:g4 -->

!html(copal-console-wrong-screen/form/g4.html)

<!-- /form:g4 -->

<!-- form:b2 -->

!html(copal-console-wrong-screen/form/b2.html)

<!-- /form:b2 -->

**The install ran to the Desktop phase this way** (Paul's screenshot,
14:06): the progress screen in the Mac's Terminal over SSH, "37% 6 of 16
stages done", System, Memory and Access ticked, Desktop under way
("Installing the X server", "Installing a file manager and a task manager":
pcmanfm, htop, ncdu, mc, jgmenu). The screen itself drew stray text down its
right edge in a 120x33 window ("100Execut", a wrapped mirror address); the
install was not affected, but the progress screen's redraw over SSH at that
size is a defect of its own (backlog B-09).

<!-- form:s5 -->

!html(copal-console-wrong-screen/form/s5.html)

<!-- /form:s5 -->

### The workarounds, all of them

| Workaround | How | State |
| --- | --- | --- |
| **SSH from another machine** | `ssh-copy-id user@<ip>` once, then `ssh user@<ip>`; the auto-resume continues the install in that session | **works**: the install ran to the Desktop phase this way |
| **A VGA monitor** | plug one into the laptop's VGA port: the console is drawn there (it is the screen `nouveau` thinks it has) | should work; not tried |
| **The display-switch key** | Fn plus the key with the two-screens icon (on Acer laptops usually F5) | **does not work**: tried on the 5750G, 27 October; some Fn keys responded, the display switch did not move the console to the panel. The key reaches the kernel as an ACPI video event, and nothing on a text console acts on it |
| **The BIOS** | a graphics setting such as "integrated only" or a switchable-graphics option, if this BIOS has one | unlikely: many laptops of this age have none |

*[Correction, 8 December 2026: Section VI-A, written later, found that the laptop's VGA port is VGA-2, on the Intel GPU, and that nouveau's VGA-1 is wired to nothing; so a monitor on that port cannot show the console, and the VGA monitor Paul plugged in stayed blank.]*

<!-- form:s6 -->

!html(copal-console-wrong-screen/form/s6.html)

<!-- /form:s6 -->

Two things made the SSH route harder than it should be, and both are worth
fixing:

1. **No key until stage 6.** The card carries `authorized_keys`
   (`ssh-ed25519 paulr@sdf.org`), but it is installed for `user` only at the
   SSH-key stage, so the first connection needed the password and
   `ssh-copy-id`. Installing the card's key at stage 1 would make a machine
   reachable from the Mac from its first boot.
2. **Finding it.** The address came from the console, before the screen
   went. The router's lease table, or the fleet's discovery, is the way when
   there is no screen at all.

<!-- form:g5 -->

!html(copal-console-wrong-screen/form/g5.html)

<!-- /form:g5 -->

## VI. Fixes to try (not made)

<!-- form:map6 -->

!html(copal-console-wrong-screen/form/map6.html)

<!-- /form:map6 -->

| Fix | How | For | Against |
| --- | --- | --- | --- |
| Intel first | add `i915` before the storage modules in `modules=` and the `kms` feature to the installed system's initramfs, so `i915drmfb` is fb0 | the console goes where the panel is, on any Intel+NVIDIA laptop; NVIDIA still works | the installed initramfs grows; needs a test on this laptop |
| map the console | `fbcon=map:1` | one word on the command line | depends on probe order, which is the thing that is unreliable |
| no NVIDIA | `modprobe.blacklist=nouveau` on a laptop whose panel is on Intel | certain, and simple | loses the NVIDIA GPU (and the VGA port) entirely |
| switch the phantom off | `video=VGA-1:d` | stops the false "connected" | the console stays on nouveau's fb0, now with no output: still blank |

The first is the one to try: it puts the console on the panel without giving
up the second GPU. The test is this laptop booting to a visible login.

<!-- form:s7 -->

!html(copal-console-wrong-screen/form/s7.html)

<!-- /form:s7 -->

## VI-A. Every port is the Intel GPU's: why no monitor shows the console

Paul plugged in a VGA monitor (inconclusive without a power cycle), an HDMI
monitor (blank) and a USB-powered VGA-to-HDMI converter (blank). Read again
over SSH with the converter in:

<!-- form:g6 -->

!html(copal-console-wrong-screen/form/g6.html)

<!-- /form:g6 -->

| Connector | GPU | Before | With the converter |
| --- | --- | --- | --- |
| `card0-VGA-1` | nouveau | connected, EDID 0 bytes | connected, EDID 0 bytes |
| `card1-VGA-2` | i915 | disconnected | **connected**, 1024x768 |
| `card1-HDMI-A-1` | i915 | disconnected | disconnected |
| `card1-LVDS-1` (panel) | i915 | connected, EDID 128 | connected, EDID 128 |

The physical VGA port is `VGA-2`, on the Intel GPU, and so are HDMI and the
panel. `nouveau`'s `VGA-1` answers "connected" whatever is plugged in: a
connector that exists in the NVIDIA VBIOS's tables and is wired to nothing.
This is a "muxless" Optimus laptop: under Windows the GT 520M renders and
hands its frames to the Intel GPU, which owns every output. So **no monitor
on any port can show the console**: all of them are fb1's, and the console
is on fb0, which reaches no glass at all. That is why the VGA monitor, HDMI
and the converter all stayed blank. Reports of the same family agree:
nouveau does not do Optimus output switching, and on Acer Optimus models of
this generation the NVIDIA card drives nothing unless a BIOS
discrete-graphics option exists and is set (sources in section X).

<!-- form:s8 -->

!html(copal-console-wrong-screen/form/s8.html)

<!-- /form:s8 -->

## VI-B. Development: force a choice

Copal leaves the kernel to pick the console's GPU, and on this class of
laptop the kernel picks the one with no outputs. Copal should choose, and
let the person override it.

<!-- form:g7 -->

!html(copal-console-wrong-screen/form/g7.html)

<!-- /form:g7 -->

1. **A boot entry, now, on every PC stick and installed disk:** "Copal
   Linux (Intel graphics only: two-GPU laptops)", the same entry with
   `modprobe.blacklist=nouveau`. Cheap, harmless on machines without
   NVIDIA, and a way through the menu on a 5750G today. Its test is the
   first experiment below.
2. **Detect the pair at install.** Two PCI display devices, one Intel
   (`0x8086`) and one NVIDIA (`0x10de`), with the internal panel (`LVDS` or
   `eDP`) on the Intel one: a muxless Optimus laptop. Then stage 3 makes the
   panel's GPU the console's:
   - **default:** load `i915` first (in `modules=` ahead of the storage
     drivers, and the `kms` feature in the installed initramfs), so
     `i915drmfb` is fb0 and the console is on the panel, while `nouveau`
     still loads for whoever wants the GT 520M (PRIME offload);
   - **if that does not hold:** `modprobe.blacklist=nouveau` as the
     installed default, with the NVIDIA entry kept in the menu.
3. **A question, asked once, in the guided install,** when the pair is
   found: "This laptop has two graphics chips; the screen is on the Intel
   one. Use only it (recommended), or keep the NVIDIA one too?" The answer
   goes in `answers.txt` like the rest (`COPAL_GPU=intel|both`), so an
   unattended install never stops to ask.
4. **The desktop phases** use the same choice: X and Hyprland on the
   Intel GPU, with the NVIDIA one as an offload GPU or not at all, so the
   phantom `VGA-1` does not appear as a second screen.

<!-- form:g8 -->

!html(copal-console-wrong-screen/form/g8.html)

<!-- /form:g8 -->

**Built (step 1), 27 October:** "Copal Linux (Intel graphics only: two-GPU
laptops)" on every PC stick (second in the menu) and on every installed disk
(after single user). Its command line adds `modprobe.blacklist=nouveau`
(honored by kmod's `modprobe`, which the 5750G uses: `/sbin/modprobe ->
../bin/kmod`) and `nouveau.modeset=0` (the module's own option, so the
driver keeps off the screen even where it is loaded by something else).
Tested in QEMU under SeaBIOS: the entry listed second, chosen, and the
stick booted to its login as the default entry does (QEMU has no NVIDIA GPU,
so this shows only that the entry is harmless). On the 5750G it is the first
experiment below, now one menu choice instead of an edit. A disk installed
before this has the entry only after the next install, or by editing at the
menu.

<!-- form:s9 -->

!html(copal-console-wrong-screen/form/s9.html)

<!-- /form:s9 -->

<!-- form:b3 -->

!html(copal-console-wrong-screen/form/b3.html)

<!-- /form:b3 -->

**Experiments on the 5750G, in order, each one boot:**

<!-- form:g9 -->

!html(copal-console-wrong-screen/form/g9.html)

<!-- /form:g9 -->

| # | What | How | Expect |
| --- | --- | --- | --- |
| 1 | no nouveau | at GRUB, `e` on "Copal Linux", add `modprobe.blacklist=nouveau` to the `linux` line, Ctrl+X | the console on the panel |
| 2 | Intel first | the same, with `i915` added at the front of `modules=` | the console on the panel, and nouveau loaded (`/proc/fb` lists both, i915 first) |
| 3 | the BIOS | F2 at power-on; look for a graphics, switchable or Optimus setting | probably none on this model |

## VII. Discussion

<!-- form:map7 -->

!html(copal-console-wrong-screen/form/map7.html)

<!-- /form:map7 -->

The bug shows only on two-GPU laptops where the GPU without the panel
registers first and guesses a monitor on an empty port. It is invisible in
QEMU (one GPU) and on the desktop PCs of `pc-install-lab-report.md`. What
saved the session was not a fix but a design choice: a Copal machine is on
the network with `sshd` from stage 1, so it can be driven without its
screen.

<!-- form:s10 -->

!html(copal-console-wrong-screen/form/s10.html)

<!-- /form:s10 -->

## IX. Open items

<!-- form:map8 -->

!html(copal-console-wrong-screen/form/map8.html)

<!-- /form:map8 -->

Backlog B-07 (the console on the panel), B-08 (the card's SSH key at
stage 1) and B-09 (the progress screen's redraw over SSH). Tried on the
5750G: the display-switch key, without effect. Still to try: a VGA monitor. *[Correction, 8 December 2026: Section VI-A tells of a VGA monitor plugged in (inconclusive without a power cycle) and shows why no monitor on any port can show the console: every port is the Intel GPU's, and the console is on nouveau's fb0.]*

<!-- form:s11 -->

!html(copal-console-wrong-screen/form/s11.html)

<!-- /form:s11 -->

<!-- form:data -->

## Test Data and Simulations

What was measured, and how. Everything was read over SSH as user, without root and without changing anything: the status, enabled, modes and edid files of each connector under /sys/class/drm, /proc/fb, the driver behind each PCI display device, and /proc/cmdline; dmesg is restricted to root and was not read. The connectors were read twice: once as found, and once with a USB-powered VGA-to-HDMI converter plugged in. The install's progress over SSH is from Paul's screenshot at 14:06. The display-switch key was tried once on the 5750G, and the new boot entry was tested once in QEMU under SeaBIOS.

| Test | What it showed | Section |
|---|---|---|
| Connectors, as found | VGA-1 (nouveau, card0): connected, enabled, EDID 0 bytes, 1024x768; LVDS-1 (i915, card1): connected, enabled, 128 bytes, 1366x768; DP-1, HDMI-A-1, VGA-2: disconnected | IV |
| /proc/fb and the command line | 0 nouveaudrmfb, 1 i915drmfb; console tty0; ... console=tty0 single | IV |
| SSH from the Mac | the install resumed in the session and ran to the Desktop phase: 37%, 6 of 16 stages done | V |
| The display-switch key | some Fn keys responded; the console did not move to the panel | V |
| A VGA monitor; an HDMI monitor | inconclusive without a power cycle; blank | VI-A |
| The VGA-to-HDMI converter | blank; card1-VGA-2 connected, 1024x768; card0-VGA-1 unchanged, EDID 0 bytes | VI-A |
| The new entry, QEMU under SeaBIOS | listed second, chosen, booted to its login as the default entry does | VI-B |

!html(copal-console-wrong-screen/form/data.html)

Figs. T1 and T2 are a replay of the measured numbers in the table above, not a simulation: the EDID lengths read from each connector, and the progress screen's count of 6 of 16 stages from Paul's screenshot; the 10 stages still to run are 16 minus 6. The report models nothing, so nothing here is run forward.

<!-- /form:data -->

## X. References

<!-- form:map9 -->

!html(copal-console-wrong-screen/form/map9.html)

<!-- /form:map9 -->

- [Avoiding NVIDIA Optimus? (CLUG list, 2011)](https://lists.samba.org/archive/linux/2011-July/030397.html): an Acer Optimus laptop of this generation; the NVIDIA card never shows up under Linux with Optimus on.
- [Avoiding NVIDIA Optimus? (follow-up)](https://lists.samba.org/archive/linux/2011-July/030394.html)
- [linux.org.ru: nouveau and Optimus](https://www.linux.org.ru/forum/linux-hardware/5970793): nouveau does not implement Optimus switching; use a discrete-only BIOS setting where there is one.
- [Arch forum: nouveau and a GT 520M](https://bbs.archlinux.org/viewtopic.php?id=143198)
- [freedesktop bug 33445: blank internal panel with nouveau](https://bugs.freedesktop.org/show_bug.cgi?id=33445)
- [LKML: KMS picks the wrong output on a laptop](https://lkml.iu.edu/hypermail/linux/kernel/0910.3/00826.html)
- [LKML: blank screen on boot with i915 and fbdev emulation](https://lkml.iu.edu/hypermail/linux/kernel/1603.3/01088.html): where `fbcon=map:` was tried.
