# yamdrok: running log

*Started 9 December 2026, at Paul's request ("Each of these attempts: keep a
record, a running log"; and on this machine: "Keep track of [the mounts and
commands] in a lab report, and ask me"). Newest entries at the bottom. Times
are Pacific, from the Mac.*

The machine: a Raspberry Pi Compute Module 4 **Rev 1.0** (pukaki is Rev 1.1)
on an M.2 carrier, with a SAMSUNG MZALQ256HBJD-00BL1 NVMe (the same model as
pukaki's). DHCP 192.168.8.173 during the install. The card: 127.9 GB, the
Raspberry Pi OS 2023-05-03 card that was in the reader at 20:15, written as
Copal at 20:13 from `72ee618` (`copal-build`: `be9cc4f5`, clean tree).

## Changes to carry into the installer

| # | Found on yamdrok | Why | In the installer? |
| --- | --- | --- | --- |
| 1 | Stage 3's new `cmdline.txt` has no `console=tty1` (the live one had it) | The initramfs's messages, its emergency shell and OpenRC's output go to the serial port, not the screen: only kernel text (the panic) reaches HDMI | **Coded:** stage 3 adds `console=tty1` when setup-disk's line has no `console=` |
| 2 | Stage 3's transcript stops at the erase confirmation | The stages' output goes to the TUI's Output pane file in RAM, not `copal.log` on the card (pukaki's row 9) | **Coded (10 December, after kariba):** what is new in that file goes into `copal.log` at every step the screen announces, before each trim, and whenever the screen gives the terminal back (the last thing stage 3 does before it turns the computer off). The trim now works in place: its `mv` had left the stages writing into a deleted file, so the log kept 98 of 1,200 lines in a test, and now keeps all of them. See docs/kariba-log.md |
| 3 | The disk list calls the SD card `eMMC` | `removable=0` on a CM4's card slot | **Coded:** `disk_kind` reads `/sys/block/<disk>/device/type` (SD or MMC) |
| 4 | Stage 3 rebooted into a root whose files were all empty | Nothing read the new root back before the reboot | **Coded:** after `sync`, stage 3 drops the page cache, reads `busybox` and the C library back from the disk, and stops (no reboot) if either is empty or not a program, or under 50 MB are used, printing the kernel's disk messages |
| 5 | After stage 3, the screen did not say what to do with the power: Paul took the restart for a request to switch off | A warm restart does not cut the M.2 slot's power either | **Coded:** on a Pi with root on an NVMe, stage 3 turns the Pi off. A box says `STAGE 3 IS DONE ... TURNS ITSELF OFF`, with a 20-second countdown, and the RAM system's last words after `mount-ro` are `UNPLUG THE POWER NOW`. Elsewhere, the box says `RESTARTS BY ITSELF. Leave the power alone` |
| 6 | Stage 3's `sync` waited on an NVMe that had stopped taking writes, with the screen still on the line before it | Nothing on the screen moves, so the plug gets pulled, and the root is left as empty files | **Coded:** the sync runs watched: what is left to write every 10 s, and after a minute with nothing moving, "it has stopped answering. DO NOT UNPLUG YET", with the kernel's disk messages |
| 7 | The same drive stops mid-write on two CM4s (pukaki in stage 14, yamdrok in stage 3, twice) | First suspects: the drive's power saving (APST, 100 ms) and the PCIe link's (ASPM L1) | **Coded, untested as the cure:** on a Pi installing to an NVMe, stage 3 turns both off at run time before partitioning, and adds `nvme_core.default_ps_max_latency_us=0 pcie_aspm.policy=performance` to the installed `cmdline.txt` |
| 8 | A stage 3 cut off after setup-disk leaves the card's `cmdline.txt` pointing at a root that is not written yet | The next start is a kernel panic, not the install's own system | **To code:** keep the live boot files until the root reads back, then swap |

## Commands run, and mounts

Every command run on the card or the machine, in order. Read-only unless the
row says otherwise.

| Time | Where | Command | Changes anything? |
| --- | --- | --- | --- |
| 20:46 | Mac | `diskutil list external`; the card's FAT partition auto-mounted at `/Volumes/COPALBOOT` (`/dev/disk5s1`, msdos) | no |
| 20:46 | Mac | `ls -la`, `cat cmdline.txt cmdline.txt.bak copal-auto copal-timings config.txt usercfg.txt copal-build`, `sed -n` on `copal.log` | no |
| 20:47 | Mac | `cp -p cmdline.txt cmdline.txt.before-debug`, then `cmdline.txt` rewritten to `root=UUID=589684f2-3485-473e-ac88-b90ee5569edb modules=sd-mod,usb-storage,ext4,nvme rootfstype=ext4 console=tty1 single` (approved by Paul: "OK, so apply the updates") | **yes**: the card's boot line. To undo: copy `cmdline.txt.before-debug` back |
| 20:47 | Mac | `rm -f ._cmdline.txt ._cmdline.txt.before-debug` (macOS's side files from the copy), `sync`, `diskutil eject disk5` | removes only files the Mac had just made |
| 21:33 | Mac | `ping` of 192.168.8.1 to .254, `arp -an`, `nc -z` on port 22, `host 192.168.8.173`: found at .173, named **skagerrak** | no |
| 21:35 | skagerrak, by Paul over ssh as `user` | `cat /proc/cmdline; dmesg \| grep -i -e voltage -e nvme; grep -e 'sync took' -e 'Stage' /boot/copal.log \| tail -15` | no |

---

## Before 20:39 · Stages 1 to 3, read from the card

- `make sd-cm4` at 20:13 (`build/copal-prep-20261209-201359.log`). No KMS line
  in `usercfg.txt` (the fix of `72ee618`).
- Stage 1 drew the hostname **yamdrok** (`yamdrok.apkovl.tar.gz`), lease
  192.168.8.173. Full monty.
- Stage 3's disk list: `nvme0n1 238 GiB NVMe SAMSUNG MZALQ256HBJD-00B` holding
  FAT "COPALBOOT" and ext4 "COPALROOT" (an earlier Copal install, most likely
  the 19:45 card's), and `mmcblk0 119 GiB eMMC` (the card, mislabeled: row 3).
  Paul chose 1 and typed `nvme0n1`.
- The transcript ends at that confirmation (row 2). After it, the card shows
  stage 3 ran on: `cmdline.txt` =
  `root=UUID=589684f2-3485-473e-ac88-b90ee5569edb modules=sd-mod,usb-storage,ext4,nvme quiet rootfstype=ext4`
  (setup-disk's line, **no `console=tty1`**: row 1), a new `initramfs-rpi`
  and `vmlinuz-rpi` (6.18.64) at the card's root, `config.txt` and
  `usercfg.txt` pointing at them, `copal-auto` `DONE= 1 2 3`.

## 20:39 · Photo IMG_3988: a kernel panic in the handover

Paul: "I installed. I saw your new additions showing [the] file content of
[the] NVMe drive during [the] Copal install from [the] SD card on [the] CM4. We
did a power cycle, and the system is not booting, like this."

`Kernel panic - not syncing: Attempted to kill init! exitcode=0x00000100`,
`Comm: switch_root`, PID 1, kernel 6.18.64-0-rpi, "Raspberry Pi Compute
Module 4 Rev 1.0", at 1.684 s. The panic is the first text on the screen.

Read from Alpine 3.24.1's `init`: with `root=`, the initramfs waits for the
UUID, mounts it (a failed mount goes to the emergency shell, not here), then
`exec switch_root /sysroot /sbin/init`. With no `-x` check on that path,
`switch_root` exits 1 when it cannot execute `/sbin/init`, or when
`/sysroot` is not a mount point. Its message went to the serial port
(row 1), so the screen shows only the panic.

Theories, untested: (a) the NVMe's new root is incomplete, with `/sbin/init`
or `busybox` missing or empty; (b) the mount failed, the emergency shell ran on
the serial port and ended, and `switch_root` then found no mount.

Next (to ask Paul): on the card, save `cmdline.txt` as
`cmdline.txt.before-debug`, then add `console=tty1 single` and remove
`quiet`. The boot then stops at Alpine's single-mode shell, on the screen,
before the root is mounted, and the NVMe can be looked at there.

## 20:47 · The card set to stop at a shell

Paul approved. `cmdline.txt` saved as `cmdline.txt.before-debug` and given
`console=tty1 single` without `quiet`; the card ejected. Asked: "Do I need
to run make sd-cm4?" Not now: this card is the way to look at what stage 3
left on the NVMe, and a new card would only matter once that is known.

To type at the single-mode shell (each photographed):

1. `mount -o ro /dev/nvme0n1p2 /sysroot`
2. `ls -l /sysroot/sbin/init /sysroot/bin/busybox /sysroot/lib/ld-musl-aarch64.so.1`
3. `df -h /sysroot; ls /sysroot`
4. `umount /sysroot`
5. `exit` (the boot goes on, and switch_root's own message is on the screen)

## 20:53 · Photos IMG_3993 and IMG_3992: the root is empty files

IMG_3993: the boot with `console=tty1 single`. The rainbow's four
raspberries, then the kernel log on the screen: `nvme nvme0: 4/0/0
default/read/poll queues` at 1.581 s, `nvme0n1: p1 p2` at 2.012 s, `Alpine
Init 3.14.1-r0`, "Loading boot drivers: ok", "Mounting root...", and
"Entering single mode. Type 'exit' to continue booting." The card came up at
4.14 s (`mmcblk0: mmc0:e624 SN128 119 GiB`). A USB keyboard (INSTANT) and a
Logitech G203 mouse on the carrier's hub. `mmc1: Failed to initialize a
non-removable card`: the CM4's eMMC interface, empty on a Lite (or Wi-Fi's
SDIO), harmless.

IMG_3992: Paul's commands at the shell.

```
~ # mount -o ro /dev/nvme0n1p2 /sysroot
[   94.816543] EXT4-fs (nvme0n1p2): mounted filesystem 589684f2-3485-473e-ac88-b90ee5569edb ro with ordered data mode.
~ # ls -l /sysroot/sbin/init /sysroot/bin/busybox /sysroot/lib/ld-musl-aarch64.so.1
-rwxr-xr-x    1 root     root             0 Dec  1  2026 /sysroot/bin/busybox
-rwxr-xr-x    1 root     root             0 Oct 21  2026 /sysroot/lib/ld-musl-aarch64.so.1
lrwxrwxrwx    1 root     root            12 Dec 10  2026 /sysroot/sbin/init -> /bin/busybox
~ # df -h /sysroot ; ls /sysroot
/dev/nvme0n1p2          231.7G      5.8M    219.9G   0% /sysroot
bin  boot  dev  etc  home  lib  lost+found  media  mnt  opt  ...
~ # umount /sysroot
~ # exit
[  196.179620] Mounting root: ok.
switch_root: can't execute '/sbin/init': Exec format error
[  196.224768] Kernel panic - not syncing: Attempted to kill init! exitcode=0x00000100
```

**Found:** theory (a). The new root is all there as names and **empty as
contents**: `busybox` 0 bytes, the C library 0 bytes, 5.8 MB used of
231.7 GB (pukaki's new root used 93 MB). The mount itself is fine, so
`switch_root` executes a zero-byte `/sbin/init` and gets "Exec format
error". This is how ext4 looks when its journal committed the file entries
and the data blocks never reached the disk.

Why the data did not land is not known. Stage 3 runs `sync` and unmounts
the root before it offers the reboot, so either (1) the power went off before
stage 3 got there, or (2) the NVMe stopped taking writes during stage 3, as
pukaki's stopped in stage 14, and the warm reboot left it stuck until the
power cycle. Asked Paul.

**Coded (rows 1, 3, 4):** `console=tty1` kept, the card called SD, and
stage 3 reads the new root back from the disk before it will reboot.

Next: a new card from this installer (`make sd-cm4`), and stage 3 again.

## 21:05 · What happened after stage 3, and the power made obvious

Paul: "Last time, after it rebooted itself, I think I might have messed up. I
thought it was asking me to shut it off, so I did. Make it more obvious. It
needs a full power cycle for the M.2 NVMe."

So the power was cut around the restart after stage 3. Stage 3 runs `sync`
before it restarts, so the empty files are not yet explained: the data may
have been lost in the drive across the warm restart, or stage 3 may not have
reached its `sync`. The read-back check (row 4) now runs before the restart
and would show which.

Coded (row 5): a Pi with root on an NVMe is turned off, not restarted, and
told in plain words when to unplug it.

## 21:03 to 21:10 · A new card, the same stop: the sync never finished

The card was written from `ee898e5` (the read-back check and `console=tty1`).
The same CM4 (Rev 1.0, the same NVMe, still holding yamdrok's root); stage 1
drew the hostname **jinsha**. Photos IMG_3994 to IMG_3999 (Pacific time):

| Time | Photo | On the screen |
| --- | --- | --- |
| 21:03 | IMG_3994 | The live system's first start: OpenRC 0.63.1, kernel 6.18.35, clock skew warnings (no clock yet), "Not set up yet. Log in as root" |
| 21:05 | IMG_3995 | Stage 2 done; stage 3's disk list, the card now called **SD** (row 3's fix); Paul chose 1, `nvme0n1` |
| 21:06 | IMG_3996 | The NVMe's files listed (yamdrok's root), then the erase confirmation |
| 21:07 | IMG_3997 | Partitioning, setup-disk ("Installing system on /dev/nvme0n1p2: 3%"), the kernel at the card's root, fstab, `cmdline.txt after: root=UUID=54be2f47-0e07-48c4-8173-efbbffe9eee5 ... rootfstype=ext4 c...` (the `console=tty1`, cut off by the screen), auto-resume written, "root is on /dev/nvme0n1; the card stays in". **The last line before the sync** |
| 21:08 | IMG_3998 | `top` on another console: `sync` (PID 8299, child of copal-init.sh) in state **D**, `jbd2/nvme0n1p2` and `ext4lazyinit` waiting in D, 42% I/O wait, 0% CPU, load 2.55 / 1.03 / 0.40. 330 MB cached. Nothing moving |
| 21:09 | IMG_3999 | After the power was pulled and put back: `switch_root: can't execute '/sbin/init': Exec format error`, the panic at 1.678 s. This time the reason is on the screen (row 1's fix) |

Paul: "This is the sequence of the install. It may have crashed during the
blue screen. Look: I showed in top [that] nothing is happening. Then I pulled
the power and turned it on. It is like this now."

**Found:** the new root had not reached the NVMe when the plug was pulled:
setup-disk had put it in RAM, and the sync was still waiting on the drive.
(*Corrected at 21:30:* whether the drive had **stopped** or was only **slow**
is not known. `top` shows the same either way, and the load average, 2.55 /
1.03 / 0.40, says the wait had lasted a minute or two, not longer. A healthy
NVMe takes 330 MB in about a second, but `ext4lazyinit` was writing at the
same time.) The sync
waited on it with nothing on the screen saying so; the plug was pulled; the
card, already pointing at the NVMe, started a root of empty files. The first
attempt (20:39) fits the same story: "I thought it was asking me to shut it
off, so I did."

pukaki, the same drive model on a Rev 1.1 CM4, read at 21:15: up 1 h 42 min, no
disk errors since the power was pulled at 19:04, APST at 100000 µs, ASPM
`powersave` (L1). Its drive stopped once, in stage 14's long compile.

Not known: why the drive stops. The kernel's words at the time were not
captured (the photos have no `dmesg`). Suspects: the drive's and the link's
power saving (row 7), the M.2 slot's 3.3 V supply on this carrier under a
sustained write, or the drive itself.

**Coded (rows 6, 7):** the watched sync, and the power saving off.

Next: the card written again, and stage 3 again. If the alarm shows, wait,
and photograph the kernel's lines it prints.

## 21:24 · Third card: stage 3 finished, and the Pi turned itself off

Card written from `afd66c0` (the watched sync, APST and ASPM off). Photo
IMG_4001: the box, `STAGE 3 IS DONE. COPAL IS SAVED ON THE NVMe. The Pi now
TURNS ITSELF OFF ...`, and `Turning off in 5 seconds.` So the sync finished
and the new root read back from the NVMe (busybox and the C library are
programs, over 50 MB used), or stage 3 would have stopped before the box.
Paul unplugged it and plugged it back in: "And now we are installing."

The first time this drive has taken stage 3's write on this CM4. With the
power saving off, the suspects narrow, but one good run does not prove the
cure: pukaki's drive stopped in stage 14's long compile, hours in. To check
on the running system: `cat /proc/cmdline` should end with
`nvme_core.default_ps_max_latency_us=0 pcie_aspm.policy=performance`.

## 21:30 · Paul's reading: slow, not stopped

Paul: "So, I would say it's [because] maybe the CPU is throttled, or it was
just too slow for my liking, and its problem exists between keyboard and
screen. Yep, my fault: it was looking like it was done."

Either fits the photos (the 21:08 entry is corrected to say so). Not the CPU:
`top` showed 0% CPU and 42% waiting on the disk, so the wait was the drive's.
A power supply that sags (the Pi's "undervoltage") would slow or stop the
drive too, and the kernel logs it. The screen gave no sign either way, which
is what row 6 fixes: the MB count falls when the drive is slow, and stands
still when it has stopped. To read on the running system:
`grep 'sync took' /boot/copal.log` (if the transcript kept it), and
`dmesg | grep -i -e voltage -e nvme`.

## 21:35 · skagerrak on the network; the settings took

The third card drew the hostname **skagerrak**: the same CM4, the same lease,
192.168.8.173. Paul ran the read-only check over ssh himself. The login said
the install was running (process 2711).

- `/proc/cmdline` ends `... root=UUID=beb2a755-d3e4-4b95-8b08-c1b919806345
  modules=sd-mod,usb-storage,ext4,nvme quiet rootfstype=ext4 console=tty1
  nvme_core.default_ps_max_latency_us=0 pcie_aspm.policy=performance`:
  rows 1 and 7 took.
- `dmesg`: the NVMe found and mounted, nothing else; **no undervoltage**.
  ("mmc0: Skipping voltage switch" is the card's signaling, not the power.)
- `copal.log`: no `sync took` line. Either the sync took under ten seconds,
  or that part of the transcript was not kept (row 2). The `Stage` lines
  matched only the auto mode's explainer, which still said that stage 3
  reboots: now it says a Pi with an NVMe turns itself off.
