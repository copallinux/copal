# CM4 with an NVMe drive: running log

*Started 9 December 2026, at Paul's request: "Each of these attempts: keep a
record, a running log." Newest entries at the bottom. Times are Pacific, from
the Mac and the photos; the CM4's own clock is wrong (see 16:00).*

The machine: a Raspberry Pi Compute Module 4 on a carrier with an M.2 slot,
an NVMe drive in it, Ethernet `e4:5f:01:e2:e1:a8` (Raspberry Pi's range),
Wi-Fi `e4:5f:01:e2:e1:a9`. The card: 63.9 GB, reader "1081CS0", which held
Raspberry Pi OS (2023-05-03, 64-bit desktop) before; its Linux partition was
read on the Mac with `debugfs` and held nothing worth keeping.

## Changes to carry into the installer

Paul, 9 December: "Incorporate this into the Copal installer for CM4 when we
get it working with the next part of the install ... but also keep track of
the changes so we can code them for Raspberry Pis." Every change made by hand
on the CM4, and where it stands in the code. Kept up to date as the log grows.

| # | Changed on the CM4 | Why | In the installer? |
|---|---|---|---|
| 1 | `/etc/init.d/copal-bootwait`, linked into sysinit | The card is found about two seconds after the NVMe root; the boot-time fsck of `/boot` ran first and stopped the boot | **Coded:** `write_bootwait_service` in `copal-prep.sh`, called by stage 3 on a Pi with root on a disk of its own |
| 2 | `/var/cache/rc/deptree` deleted, rebuilt with `rc-update -u` | OpenRC reused a saved dependency list that did not know the new service (no battery clock, so the new file looked older) | **Coded:** `write_bootwait_service` deletes the saved list |
| 3 | `/etc/rc.conf`: `rc_logger="YES"`, `rc_verbose="YES"` | To read the boot | **Not to be coded.** Temporary; to be taken out (original: `/root/rc.conf.before-log`) |
| 4 | `/etc/inittab` line and `/root/copal-rescue-net.sh` | Network and ssh even when the boot stops | **Not to be coded.** Temporary; to be taken out (original: `/root/inittab.before-rescue`) |
| 5 | `/root/.ssh/authorized_keys` | The Mac's key for root, so the boot could be read before stage 6 | **Not to be coded.** Inert since stage 6 (`PermitRootLogin no`, `AllowUsers user`); the file is still there, to be deleted as root at the end |
| 6 | `ssh-keygen -A`, `/usr/sbin/sshd` by hand, `/` remounted read-write by hand | Getting in while the boot was stopped | Nothing to code: the boot does these once it runs to the end |
| 7 | (nothing changed: found in the record) | Stage 1's time in `/boot/copal-timings` reads 17,251,366 s, about 200 days: it started by the card's guessed clock (late May, the date `/etc/hostname` carries) and ended after `chronyd` set the real one | **To code:** time stages by a clock that does not jump (`/proc/uptime`), or start timing after the clock is set; a Pi has no battery clock |
| 8 | (nothing changed: found in the record) | Stage 14 was cut off by the hang (`START 14` at 18:30, no `END 14`), but `copal-auto` lists it as attempted, so the resume skipped it | **To decide:** retry a stage that has a START and no END, or say so loudly at the resume. On pukaki, run stage 14 again by hand after the install |
| 9 | (nothing changed: found in the record) | Everything stages 8 to 14 printed is gone: `copal.log` on the card jumps from the 16:17 resume to the 19:04 one, and `/var/log` (store logs, `copal/events`) is in RAM | **To code:** keep the install's transcript where an unclean stop cannot take it |
| 10 | (nothing changed: found in the record) | Both disks carry a COPALBOOT and a COPALROOT (the card's p1 and p2, the NVMe's p1 and p2) | **To decide.** Harmless now: every mount is by UUID and nothing in the installer looks up a label. A trap for anything that ever mounts by label |
| 11 | `/boot/usercfg.txt`: `dtoverlay=vc4-kms-v3d`, `max_framebuffers=2` (added 19:32 by `kms-on.sh`; original `/boot/usercfg.txt.before-kms`). **Works:** Hyprland is up | No KMS driver, so no `/dev/dri`: Hyprland quits at once and tty1's autologin loops | **Coded:** the two lines in `usercfg.txt` under `[pi4]` (`copal-prep.sh`); stage 17 adds them to an older card on a BCM2711 Pi and claims the session only where a KMS device exists or will at the next boot; `copal-session` starts X with a message when there is no `/dev/dri/card*`. Not coded: a guard against any other desktop that quits at once |

Earlier the same day, already in the code before the card was written: the
root-disk question on a Pi (stage 3), `[cm4] otg_mode=1` in `usercfg.txt`,
`MODEL_DTB=bcm2711-rpi-cm4.dtb`, stage 8 leaving the card alone when root is
elsewhere, and the scrollable file view before a disk is erased (written
after this card, so not on it).

---

## 15:24 · The card is written

`make sd-cm4`, onto `disk5` (the 63.9 GB card, not `disk4`, the 2 TB SSD).
Alpine 3.24.1 aarch64, kernel 6.18.35, checksum verified; partitioned, copied,
verified and ejected. Log: `build/copal-prep-20261209-152404.log`.

Built from the working tree, not a commit, so the card carries the changes
made earlier that day: the root-disk question asked on a Pi too (root may go
on the NVMe, `/boot` stays on the card), `[cm4] otg_mode=1` in
`usercfg.txt` for the carrier's USB ports, the CM4's own device tree checked
for, and the fixes for doas prompts and the second install.

## About 15:27 to 15:38 · Stages 1 to 3 run on the CM4

Not watched from here; read afterwards from what they left:

- Stage 1 drew the hostname **pukaki** (`/etc/hostname`).
- Stage 3 asked where root goes, and the NVMe was chosen. `nvme0n1p2` was
  made ext4 at 15:37:25 (its superblock's last-checked time), `setup-disk`
  installed the system onto it, and the card's `cmdline.txt` now says
  `root=UUID=8572fea6-ae5d-4277-9aa8-87bd1db63555 ... modules=sd-mod,usb-storage,ext4,nvme rootfstype=ext4`.
- `setup-disk` installed a newer kernel than the card came with: 6.18.64
  (from the network), into the card's boot partition.
- The machine rebooted.

**This part worked:** the card starts the kernel and the kernel finds root on
the NVMe. It is the first run of the Pi-with-NVMe path written that day.

## 15:39 · Photo IMG_3954: the first start from the NVMe

`Copal Linux on Alpine 6.18.64-0-rpi (/dev/tty1)`, login prompt with hostname
`(none)`. Root logs in; `/home/user` holds Desktop, Documents, Downloads,
Music, Pictures, Templates, Videos; `/usr/bin` has `mandoc`, `man-pages`'
scripts, `doas`, `chronyc`.

## 15:40 · Photo IMG_3955: no network

`ip addr`: `lo`, `eth0` and `wlan0` all exist and are all DOWN. The drivers
are there (unlike onega's that morning); nothing brought them up.

**Misread at the time:** that this was an older system from another disk,
because a fresh card has no `user` and cannot install `mandoc` offline (the
card's 96 packages do not include it). Corrected at 15:54.

## 15:50 · Photo IMG_3957: the network by hand

Typed on the CM4:

```
ip link set lo up; ip link set eth0 up; udhcpc -i eth0
```

Lease of **192.168.8.175** from 192.168.8.1. Writing `/etc/resolv.conf`
failed: **read-only file system**. The CM4 answers ping from the Mac; port 22
is closed.

## 15:54 · Photo IMG_3958: which disk is `/`

```
cat /proc/cmdline; df /; ls /sys/block /media
```

(`/sys/blocks` was typed, so the drive list did not print.) `/` is
`/dev/nvme0n1p2`, 242,959,092 1K blocks, 95,304 used; the command line is the
one above. `/media`: `cdrom floppy mmcblk0p2 usb`.

So the CM4 is running the install from that afternoon, root on the NVMe, and
its startup services never ran: `/` never made writable, no hostname, no
network, no ssh, no resume of the install.

## About 16:00 · ssh, by hand

Typed on the CM4:

```
mount -o remount,rw / && ssh-keygen -A && /usr/sbin/sshd
```

ssh as `user` refused: Copal installs the key in stage 6, which has not run.

```
mount /dev/mmcblk0p1 /boot && mkdir -p /root/.ssh && cp /boot/authorized_keys /root/.ssh/
```

ssh as root works.

## About 16:00 to 16:15 · What OpenRC did, read over ssh

- `/etc/inittab` is Alpine's: `openrc sysinit`, `openrc boot`,
  `openrc default`, then the gettys.
- Runlevels: sysinit `devfs dmesg hwdrivers udev udev-settle udev-trigger`;
  boot `bootmisc hostname loadkmap modules networking seedrng swclock sysctl
  syslog`; default `acpid chronyd crond local sshd udev-postmount`.
- **Started:** all of sysinit (and `sysfs`), at clock time
  1969-12-31 16:00:02. The CM4 has no battery clock, so it starts at zero.
- **Started in boot:** only `modules` and `swclock`, at 2026-06-14 04:40:14,
  the time `swclock` set (a guess from a file's date; the real date is
  9 December).
- **Nothing else** in boot started: not even `hostname` or `sysctl`, which do
  not wait for the disk checks. Nothing in default. **Nothing marked failed.**
- `/run/openrc/clock-skewed` says `init.d`: `/etc/init.d` (written at 15:37
  on 9 December) is "in the future" for a clock at June 14.
- OpenRC stopped processing the boot runlevel right after `swclock`. The one
  service that can do that is `fsck`, through `rc-abort`, and Alpine's
  `/etc/conf.d/fsck` has `fsck_abort_on_errors="YES"`: any fsck exit code
  other than 0, 1 or 8 aborts the runlevel.

## 16:15 · Testing the fsck theory

The boot's check, dry run (`fsck -N -A -p -T -t noopts=_netdev`):
`fsck.ext4 -p /dev/nvme0n1p2`, then `fsck.vfat -p /dev/mmcblk0p1`.

- **The card's boot partition**, copied to a file (3.7 GB, 166 s) and checked
  with `fsck.vfat -p`: dirty bit set and removed; the boot sector differs
  from its backup only at byte 65 (01 against 00, which is the dirty flag
  itself). **Exit 1, "repaired": not an abort.**
- **The NVMe root:** its superblock's last-checked time is still the mkfs
  time (2026-12-09 15:37:25), so no full check ran at boot. e2fsck 1.47.4 on
  a fresh ext4 image on the Mac, with its clock set to 2026-06-14 04:40:14
  (`E2FSCK_TIME`): **exit 0** clean, **exit 1** when marked not cleanly
  unmounted. The wrong clock alone does not make it fail.

**Not proven:** with the state found now, neither check returns an aborting
code. Either the state at 15:38 was different, or something other than fsck
stopped the boot. The boot's own messages are needed.

## About 16:25 · Ready for one logged reboot

Changed on the CM4, over ssh, each to be taken out once the boot works:

- `/etc/rc.conf`: `rc_logger="YES"` and `rc_verbose="YES"`, so OpenRC records
  the whole boot. While `/` is read-only the record stays in
  `/run/openrc/rc.log`. The file as it was: `/root/rc.conf.before-log`.
- `/etc/inittab`: one line, `::once:/root/copal-rescue-net.sh`. That script
  brings up `eth0` with DHCP and starts `sshd` if OpenRC did not, so the next
  boot can be read over the network without typing at the CM4. It writes
  `/run/copal-rescue-net.log`. The file as it was: `/root/inittab.before-rescue`.

The clock was left as it is (June 14), so the reboot meets the same
conditions as the failed one.

## 16:11 · Logged reboot: the cause, found

Rebooted from the Mac (`reboot` over ssh). ssh was back 22 seconds later,
through the rescue script; the screen showed the same `(none) login:`. The
failure repeated exactly: boot stopped after `modules` and `swclock`, `/`
read-only. OpenRC's record of it (`/run/openrc/rc.log`):

```
* Executing: /usr/libexec/rc/sh/openrc-run.sh /etc/init.d/fsck start
* Checking local filesystems  ...COPALROOT: clean, 8287/15499264 files, 1274304/61990230 blocks
fsck.fat 4.2 (2021-01-31)
open: No such file or directory
* Filesystems couldn't be fixed
[ !! ]
* rc: Aborting!
```

The NVMe passed. The card's boot partition **did not exist yet**. The kernel
log has the times:

| seconds after power-on | what |
|---:|---|
| 0.97 | `nvme0n1: p1 p2` |
| 1.57 | the NVMe root mounted (read-only, as always at first) |
| about 2 | OpenRC's boot runlevel; `fsck` runs on `/` and `/boot` |
| 4.05 | `mmcblk0: mmc0:aaaa SN64G 59.5 GiB`, `mmcblk0: p1 p2`: the card |

`fsck.fat` was asked to check a partition that appeared two seconds later,
and Alpine's `fsck_abort_on_errors="YES"` turned that into stopping the boot.

**Why no other Pi of ours has done this:** with root on the card, the
initramfs cannot mount root without the card, so by the time OpenRC runs the
card is always there. Root on the NVMe is the first layout where `/` comes up
before `/boot`'s disk.

**So the 15:54 theory was half right:** it was fsck, and the state at boot
was different from the state found later: the card was simply not there yet.

## 16:15 · The fix: wait for the card

A small OpenRC service, `copal-bootwait`, in the sysinit runlevel, `before
fsck localmount`: it reads `/boot`'s line in `/etc/fstab` and waits for that
partition (by `findfs`, up to 30 seconds) before the disk check runs.

- **In the installer:** `write_bootwait_service` in `copal-prep.sh`; stage 3
  writes it into the new root when the machine is a Pi and root goes on a
  disk of its own (`playbooks/Stages/03-stage-sys-install.sh`).
- **On this CM4:** the same file, generated from that code, copied in over
  ssh and linked into sysinit. Run by hand once: `Waiting for the boot card
  (UUID=456D-1702) ... [ ok ]`.

Next: reboot, and the boot should run to the end by itself.

## 16:14 · Reboot with the fix: same stop, and why

Rebooted from the Mac. The same `fsck.fat ... open: No such file or
directory`, the same abort. `copal-bootwait` was linked into sysinit but
**OpenRC never ran it**: OpenRC reuses the dependency list it saved at the
last shutdown (`/var/cache/rc/deptree`) unless an init script is newer than
that list. The list was dated 9 December 15:37:41; the new script was dated
by the CM4's clock, June 14. With no battery clock, every date at boot is a
guess, and the new script looked older than the list, so the list was reused
and the new service was not in it.

A fresh install does not meet this: nothing is saved before its first boot.
It met it here only because the service was added by hand afterwards.

**Fixed:** `write_bootwait_service` now also deletes the saved list, so the
next boot works the dependencies out from the scripts. On the CM4: the saved
list deleted and rebuilt (`rc-update -u`); `copal-bootwait` is in it now.

Next: reboot again.

## 16:15 · Reboot: the boot runs to the end

Rebooted from the Mac. From OpenRC's record:

```
* Executing: /usr/libexec/rc/sh/openrc-run.sh /etc/init.d/copal-bootwait start
* Waiting for the boot card (UUID=456D-1702) ... [ ok ]
rc sysinit logging stopped at Wed Dec 31 16:00:04 1969
...
* Checking local filesystems  ...COPALROOT: clean, 8289/15499264 files, 1274309/61990230 blocks
fsck.fat 4.2 (2021-01-31)
/dev/mmcblk0p1: 679 files, 44382/974655 clusters
```

The wait took about two seconds (sysinit ended at 4 s instead of 2), then both
checks passed. Every boot and default service started; hostname `pukaki`;
`/` read-write; the card's `/boot` mounted; `eth0` at 192.168.8.175 from
OpenRC's own networking; `sshd` from OpenRC; `chronyd` set the real date
(Wed Dec 9 16:16:11 PST 2026). The rescue script found networking and sshd
started and did nothing.

The install's state: `/boot/copal-auto` says `DONE= 1 2 3`; root's and
user's `.profile` hold the auto-resume block. Next: log in at the CM4's
keyboard, and the install carries on from stage 8.

## 16:18 · The install resumes

Paul logged in as root at the CM4's keyboard; the 10-second countdown ran and
the install carried on (`Resuming. Already attempted: 1 2 3`). Stage 8 found
nothing to grow (root is on the NVMe, laid out whole; the card was left
alone, as intended), stage 5 took 2 s, stage 6 installed the Mac's key for
`user`. Stage 4 started at 16:18.

16:19: deleting the Mac's key from root failed: stage 6 had already set `PermitRootLogin no`, `PasswordAuthentication no` and `AllowUsers user`, so root cannot log in over ssh at all and the key is inert. The file stays until someone with root deletes it (change 5). Watching continues as `user`.

## 16:48 · Stages 4, 17 under way to 7

My watcher from the Mac (a loop over ssh every 20 s) never connected after
its first try and reported nothing for 30 minutes; it was replaced by one
without ssh connection sharing. Read directly at 16:48:

- `DONE= 1 2 3 8 5 6 4 17 7`. Seconds per stage: 2: 36, 8: 0, 5: 2, 6: 1,
  4: 282, 17: 236. Stage 1's figure is wrong, about 200 days: it was timed
  across the clock being set (change 7 in the table).
- Stage 7 running: `copal-code`, then `copal-build`, then `cargo build
  --release` of orrery. This is the stage that ran twice at once on onega;
  here one install runs (one `copal --auto`), and the input watcher added
  that afternoon is running beside it.
- One warning in the whole log, stage 3's expected
  `/dev/nvme0n1 will be ERASED`.

## 19:02 · Booted again: "link down", and pukaki is off the network

Paul: "During Raspberry Pi make sd-cm4, I just booted, and it's saying
brcm-pcie fd5000000.pcie: link down."

No card was written since 15:24 (the newest `build/copal-prep-*.log`), so
this is the install from that afternoon starting again. From the Mac:
192.168.8.175 does not answer ping, and port 22 is closed.

What the line means: `brcm-pcie` is the CM4's PCIe controller (at
`0xfd500000`), the bus the M.2 slot hangs off. "Link down" means it tried to
bring the link up and nothing answered: **the NVMe was not found this boot.**
On every boot logged above it was found at about 1 s. With root on
`nvme0n1p2`, the kernel cannot find root, so the boot cannot go on; no network
and no ssh fit that.

Theories, most likely first, none tested yet:

1. The drive did not come up in time at power-on (a cold start; most of the
   good boots above were warm `reboot`s), or the supply sagged when it did.
2. The drive is loose in the M.2 slot.
3. Something changed `/boot` (kernel, device tree, `usercfg.txt`) during the
   stages after 16:48. Nothing in the installer touches PCIe settings (grep of
   `copal-prep.sh` and `playbooks/`), but an upgraded kernel would land on
   the card.

Next: a photo of the whole screen, then a full power-off and on.

## 19:10 · Power-on: the rainbow, then that one line

Paul: "I power on, and it shows a rainbow. Then it shows just this line with a
number in front of it."

- The rainbow is the Pi firmware's start screen: the card and the firmware
  are fine, and the kernel is loaded from the card.
- The number is the kernel's clock, seconds since power-on.
- Nothing after it: the cmdline has `root=UUID=8572fea6-...` (the NVMe), so
  Alpine's initramfs runs `nlplug-findfs` to wait for that disk, and prints
  nothing while it waits (read from the `init` in the 3.24.1 tarball's
  `initramfs-rpi`). The disk never comes, because the PCIe link never came up.

**Misread at the time:** that this power-on was a cold start that did not
bring the drive back, so the drive, its seating or `/boot` must have changed.
It was not a full power cut; pulling the plug did bring it back (next entry),
and `/boot` had not changed.

Next: power off, reseat the NVMe and its screw, power on. If it still says
"link down", the card goes in the Mac to read `/boot`: which kernel, what
`usercfg.txt` and `cmdline.txt` say now, and how far `copal-auto` got.

## 19:04 · Pulling the power: the drive is back

Paul: "Pulling the power changed it. It needed a full power cycle."

ssh answered at 19:04. From the kernel log: `brcm-pcie fd500000.pcie: link
up, 5.0 GT/s PCIe x1 (SSC)`, then the drive (`144d:a809`, SAMSUNG
MZALQ256HBJD-00BL1, firmware 7L1QFXM7), `nvme0n1: p1 p2` at 1.16 s. The boot
ran to the end, the install resumed (`Already attempted: 1 2 3 8 5 6 4 17 7 10
12 14`), and stage 18 started at 19:05:03 (OpenShot, from the store).

`/boot` is as stage 3 left it: `vmlinuz-rpi` from 13 November, `initramfs-rpi`
from 15:37, the same `cmdline.txt`. So theory 3 is out.

**What this shows:** a reboot of the CM4 does not cut the M.2 slot's power,
so a drive that has stopped answering stays stopped, and the next boot finds
"link down". Only taking the power away resets it. The warm reboots at 16:11
to 16:15 found the drive, so it went into that state during the install, not
because of rebooting.

**What happened before 19:00 is not on record.** Stage 14 (CAD, 3D printing,
EDA, LaTeX) started at 18:30:01 and never ended (no `END 14` in
`copal-timings`). The transcript is lost (row 9 in the table), and the root
filesystem was on the drive that stopped. Theory, not tested: the drive dropped
off the bus in the middle of stage 14's heavy writing, and the system froze
with its root gone. The drive is DRAM-less (it borrows 32 MiB of the CM4's
memory, `nvme.max_host_mem_size_mb=32`), with APST on
(`default_ps_max_latency_us=100000`) and ASPM `powersave`: drive power-saving
is the usual suspect when an NVMe disappears like this on Linux. Asked Paul
how the machine was when he restarted it.

Stage 14 is listed as attempted, so the resume will not run it again (row 8).

## 19:07 · "Already attempted": the resume, working as written

Paul: "So I logged in, and now it's saying Copal install already attempted,
and I'm at a terminal TUI install at the starter set after Copal Store."

This is the resume doing what it is written to do. It lists every stage in
`DONE=` as "already attempted, skipping" (`copal-prep.sh`, the `AUTO_SEQ`
loop) and counts them on the Total bar, then runs what is left. Stage 18 (13
of 16) began at 19:05:03; its starter set here is `openshot-qt`, answered yes
by itself; at 19:07 `ninja -j 4` was compiling `libopenshot-audio` on tty1. One
install running (`sh /boot/copal-init.sh --auto` from tty1's login), no second.
Left: 9, 16, 13, then the reboot. Nothing to press.

Watching from the Mac every 30 s, without ssh connection sharing: the kernel's
NVMe messages and `DONE=`, written down when they change, so that if the
drive drops again its last messages are kept off the drive.

## 19:20 · Which disk does what: read over ssh, and the lab report

Paul asked which disk pukaki runs from and boots from, what removing or
rewriting the card would do, and whether this step could be installing onto
the card by mistake. Read without root:

- `boot-mode` 1 in `/proc/device-tree/chosen/bootloader`: the firmware loaded
  from the **card**. `rsts` 0x1000, bit 12 alone (read as a power-on reset).
  The EEPROM was built 26 April 2022.
- `/` is `nvme0n1p2` (root=UUID=8572fea6-...), read-write; `/boot` is the
  card's p1. In 928 s, 825,408 sectors (422.6 MB) were written to `nvme0n1p2`,
  54 to the card's `/boot`, and none to the card's p2 (55.8 GB ext4
  COPALROOT, not mounted) or to the NVMe's p1 (2 GB FAT, empty by design).
  **Right mode: installing to the NVMe.**
- This boot's journal recovery on root (2 orphan inodes) confirms the stop
  before 19:00 was a hard one.
- The module: revision `d03141`, a CM4 Rev 1.1 with 8 GB; `mmcblk0` is type
  SD with no boot partitions (no eMMC), and Wi-Fi is present: CM4108000.
- `BOOT_ORDER` is not read: there is no `vcgencmd`, and `/dev/vcio` is root's.
  `~/copal-lab/gencmd` (a mailbox query, read-only) was built for Paul to run
  with doas.

Written up as `docs/cm4-boot-lab-report.md`, Markdown only. Paul: "We are low
on compute; let's go without a movie, just the Markdown report."

## 19:25 · The boot order, read

Paul ran `gencmd` with doas from the iMac (answers kept in
`~/copal-lab/gencmd-out.txt` on pukaki):

- Bootloader 2022/04/26, release `507b2360eb46af23c05844b289dc5ae4ecfc3cca`.
- `BOOT_ORDER=0xf25641`: SD first, then USB, NVMe, BCM-USB-MSD, network,
  start over. **The card always wins.** With the card out, the CM4 would
  reach the NVMe third and find its p1 empty: no boot.
- `WAKE_ON_GPIO=1`, `POWER_OFF_ON_HALT=0`, `ENABLE_SELF_UPDATE=1`,
  `DISABLE_HDMI=0`.
- `get_throttled` = 0x0 (no under-voltage or throttling since this boot; it
  cannot speak for the boot that stopped) and 34.5 °C while compiling.

Added to `docs/cm4-boot-lab-report.md`.

## 19:28 · The install ends, and the console loops

`DONE= 1 2 3 8 5 6 4 17 7 10 12 14 18 9 16 13`: stage 18 ended at 19:27:16,
stage 9 took 49 s, 16 and 13 a few seconds, and the install rebooted itself
at about 19:28. A **warm** reboot: the drive was found (link up at 0.799 s),
root mounted with no recovery. `rsts` read `00 00 10 20` this time against
`00 00 10 00` after the pulled plug, so `0x1000` alone does mean a power-on
start, and `0x20` marks the reboot.

Paul: "It's in some login loop."

`/var/log/messages`: tty1's getty (`copal-autologin`) exits and respawns
every 8 to 9 s. Each time: `login -f user`, `bash -l`, the profile's "starting
the desktop in 5 seconds", `exec copal-session`, which (session `wayland`)
starts Hyprland, which quits. Hyprland's log stops at "Seat opened with
backend 'seatd'" (further logging is off by default).

**Cause:** there is no `/dev/dri` and no `/sys/class/drm`; `/proc/fb` has only
`BCM2708 FB`, the firmware's framebuffer. Nothing in `config.txt` or
`usercfg.txt` loads the GPU's KMS driver (`dtoverlay=vc4-kms-v3d`), and
nothing in the installer writes it (grep: no `vc4-kms` anywhere). Everything
else is present: `vc4-kms-v3d.dtbo` and `-pi4.dtbo`, `overlay_map.dtb`, the
`vc4` and `v3d` modules, `mesa-dri-gallium`. Stage 17 took the session on any
aarch64 machine, without checking for a DRM device.

Prepared, not run: `~/copal-lab/kms-on.sh`, to run with doas: it saves
`usercfg.txt`, adds the two lines, and reboots (row 11).

## 19:33 · The desktop is up

Paul ran `doas sh copal-lab/kms-on.sh` from the iMac; it added the two lines
and rebooted (warm; the drive was found, link up at 0.806 s). Paul: "GG! The
GUI is up. Well done."

Read over ssh: `/dev/dri/card0`, `card1` and `renderD128`; `/proc/fb` now
`vc4drmfb`; `[drm] Initialized v3d 1.0.0` at 2.51 s and `vc4-drm` bound
to both HDMI ports. `start-hyprland` and `Hyprland` running since boot, and no
`copal-autologin ... exited` lines: the loop is gone.

Still to do on pukaki: run stage 14 again; take out changes 3, 4 and 5 of
the table (now that root is locked, with doas); delete `~/copal-lab` when done.

## 19:45 · Coded into the installer

Paul: "Fix it. Commit, push. Document. No YouTube. We've got to make this
quick."

- `copal-prep.sh`, the card's `usercfg.txt`: `[pi4]` `dtoverlay=vc4-kms-v3d`,
  `max_framebuffers=2`. Only `[pi4]` (Pi 4, Pi 400, CM4), the boards it was
  booted on.
- Stage 17: on a BCM2711 Pi with no `/dev/dri/card*`, adds the same lines to
  an older card (saving `usercfg.txt.before-kms`) and claims the session for
  the next boot. With no KMS device and no way to get one, it leaves the
  session as it was and says why.
- `copal-session`: `wayland` only when `/dev/dri/card*` exists; otherwise
  it starts X and says why on the console.
- Checked: `bash -n copal-prep.sh`, and `sh -n` on the generated
  `copal-init.sh` and on `copal-session`. `copal-session` was run on the Mac
  with its paths pointed at a test directory. With no `card*` it printed the
  message and chose `startx`; with a `card0` it chose
  `dbus-run-session Hyprland`. Not run on a Pi: no new card was written.
- `make sync-playbooks` carried stage 17 into `copal-prep.sh`. Its `lint`
  step fails on `sh -n copal-prep.sh` at line 1067, the bash-only
  `exec > >(tee ...)`. That line was already in HEAD, so the failure is not
  from this change.
- Documented in the handbook's troubleshooting section: the login loop, and
  "link down".

## 19:55 · The app queue, stage 14 and the cleanup

After the desktop came up, stage 18's queue (`copal-apps-queue`, started at
boot, process group 2815) was compiling darktable, with focuswriter,
pencil2d, ardour9, k3b, czkawka_gui, fdupes, jdupes, rdfind, xsane and
skanlite after it. Paul: "We can cancel and resume later? What command?"

The queue is safe to stop: `/var/lib/copal/apps-queue` is deleted only after
`copal-store install` returns, and the service stays in the default
runlevel, so it resumes at the next boot or with `doas rc-service
copal-apps-queue restart`; `copal-store pending` skips what is installed.
Stage 14 and the queue both use apk, so the queue is paused while stage 14
runs.

Prepared for Paul to run with doas: `/tmp/copal-finish.sh` pauses the queue
(waiting for any apk to finish, then TERM to its process group), deletes the
`rc_logger`/`rc_verbose` lines from `/etc/rc.conf` and the `::once` rescue line
from `/etc/inittab` (lines only: later stages changed both files, so the saved
originals are not restored), and deletes `/root/copal-rescue-net.sh`,
`/root/.ssh/authorized_keys`, the two saved originals and `~/copal-lab`.
Then stage 14 runs in tmux (`copal --stage 14 --auto`) and restarts the queue
when it ends.

## 19:45 to 20:20 · The next card: a dark screen, and the GPU line moved

`make sd-cm4` at 19:45 (`build/copal-prep-20261209-194535.log`), from the
installer as of 19:36 (`002155d`): a 31.9 GB card, Alpine 3.24.1, checksum
verified, 340 s. It went into another machine (not pukaki: pukaki stayed up
on its old card, compiling darktable). Paul chose the full monty; stages 1 to
3 ran with a picture.

Paul: "This time no display after reboot. It shows a rainbow screen for a
short time, then the screen turns off."

- A ping sweep of 192.168.8.0/24 found no Raspberry Pi but pukaki
  (`e4:5f:01:e2:e1:a8`, .175). The new machine is not on the network: its
  boot most likely stopped before userspace.
- **Why the screen is dark (theory, from the kernel config):** this card was
  the first written with `[pi4] dtoverlay=vc4-kms-v3d` in `usercfg.txt`
  (`002155d`). With it the firmware hands the screen to the kernel's `vc4`
  driver, a module (`CONFIG_DRM_VC4=m`), which loads only from the mounted
  root or the live system's modloop. Stages 1 to 3 ran from the modloop, so
  they had a picture. A boot that stops in the initramfs has no driver to draw
  with, and the monitor loses its signal. pukaki's 19:00 stop showed its
  `link down` line only because the firmware's framebuffer (`FB_BCM2708`)
  still had the console.
- **Fixed in the installer:** the card no longer carries the line. Stage 17
  adds it at the end of the install, as it already did for older cards. The
  handbook has the dark-screen entry: put a `#` before the line on the Mac and
  boot again to read the console.

Next: the new card in the Mac (the card in the reader at 20:15 was a 128 GB
Raspberry Pi OS card, 2023-05-03, left untouched). Take the line out, boot,
photograph the console.
