# Copal on a Real PC: Secure Boot, a Stick That Cannot See Itself, and a Save to the Wrong Place

*Paul Richeson · Lab Report — IEEE Format · 22–27 October 2026 · interim, in progress*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-pc-install/form/seal.html)

**TL;DR.** On its first real PCs, Copal's USB stick was refused by Secure Boot, because its GRUB is unsigned; could not see itself, because Alpine's netboot initramfs (347 modules) has no sd_mod; and saved its settings to /media/sda1 while it was mounted at /media/usb. Secure Boot was turned off, the other faults were fixed in the installer, and on a second PC the whole install finished in 20 minutes 43 seconds, with the desktop on an RTX 4060 Ti once NVK, Mesa's Vulkan driver, was added.

**Question.** Why did a Copal stick that installs cleanly under UTM fail on real PCs, and what did each fault need before a full install reached the desktop?

**Summary.** Copal's x86_64 path had only run under UTM on an Apple Silicon Mac. A stick written by make sd-pc, a 63.3 GB Mushkin, was booted on a 64-bit Intel PC in attempts 1 to 6 and on an MSI Aegis RS with an RTX 4060 Ti in attempts 7 and 8; attempts 0 and 2 failed on the Mac, on a checkout of the wrong repository and on a df line the writer could not parse. Secure Boot refused the stick because Alpine's GRUB carries no signature (its certificate table has size 0); the firmware's db held 4 keys in 304 bytes, 4 × 76, which fits four image hashes and no certificate, and Secure Boot was turned off. Alpine's netboot initramfs has 347 modules and no sd_mod, ahci or nvme, so the stick stayed a SCSI device and never became /dev/sda; Copal now takes initramfs-lts and modloop-lts from Alpine's standard ISO, 374 modules beside a byte-identical kernel, and refuses to write a stick whose initramfs lacks usb-storage, sd_mod and vfat. Stage 1 died at lbu commit because LBU_MEDIA was sda1 while Alpine had mounted the stick at /media/usb, and an empty exit status hid the cause as "Illegal number"; why the status was empty is still unexplained. A network check that passed on the stick's own repository now asks a remote mirror. On the second PC the new disk choice put root on an NVMe drive and left Windows read-only, and the install finished in 20 minutes 43 seconds; Hyprland then aborted in a loop, because nouveau draws OpenGL through zink on NVK and stage 17 installed no hardware Vulkan driver. After apk add mesa-vulkan-nouveau the desktop ran on the GPU at 3440 by 1440 and 100 Hz, and stage 17 now picks the Vulkan driver by the card's PCI vendor. Attempt 8 put root on the stick by a default; the list now has none, and a removable-disk screen stands before any erase, not yet run on hardware.

!html(copal-pc-install/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later reports carried this one forward. On 27 October, *Legacy BIOS from a Mac* made one PC stick boot both ways, with GRUB's BIOS boot code in sector 0, installed a legacy-BIOS PC to its own disk, and found why four machines in a row were called saskatchewan, the hostname of attempt 4: the name was fixed on the stick when it was written. That day *Writing a Card from Linux* ran make sd-pc on saskatchewan itself, and *Two Machines Called Saskatchewan* names it the census machine at 192.168.8.235, the address of attempt 7's PC. On 4 November, orrery's *An Old Server, Warm Again* booted Copal from such a stick on a board with no UEFI. On 8 November, *Every Part's Firmware* found saskatchewan's MSI board on BIOS B.D3, with BDA available. On 4 December, *Alpine CUDA Mode* blocked nouveau on saskatchewan and ran its RTX 4060 Ti under NVIDIA's open module and CUDA 12.9; while that mode is on, the screen is text only, so attempt 7's desktop on NVK is set aside there. No later report records attempt 8's removable-disk screen run on hardware, or the first PC's factory keys restored.

<!-- /form:update -->

**Abstract.** Until now, Copal's x86_64 code path had only run under UTM, emulated on an
Apple Silicon Mac. This report records its first runs on physical hardware: a
64-bit Intel PC booted from a USB stick written by `make sd-pc`. It is kept as
a log, one attempt at a time, because each fix uncovered the next fault.

Six faults have been found so far, two of them on the Mac: *[Correction, 8 December 2026: Section III records at least two more faults than the six listed here: the network check that passed with no network (attempt 6, Section III-G) and the disk list whose default was the stick (attempt 8, Section III-J), both fixed. Fault 6 in this list is attempt 7's.]*

1. The checkout's `origin` had been pointed at the wrong repository, and a
   pull plus a rebase replaced Copal with copal-tm.
2. Secure Boot refused the stick, because the GRUB Copal places is unsigned.
3. On the Mac, the writer could not find where macOS had mounted the stick.
   `df` printed its columns in a shape the parser did not expect.
4. With Secure Boot off, GRUB and the kernel loaded, the kernel found the stick,
   and then `Mounting boot media: failed`. The cause is in Alpine's netboot
   initramfs, which Copal uses for PCs: it does not contain `sd_mod`, the SCSI
   disk driver that turns a detected USB stick into `/dev/sda`.

5. With the stick booting, the installer ran stage 1 to its last step and
   died saving the configuration (`lbu commit`). On a real PC, Alpine mounts
   any USB boot medium at `/media/usb`, but Copal named the medium after its
   device, `sda1`. In the VM the two names were both `vda1`. The failure was
   also hidden: the progress screen captured the error into a file in RAM,
   and the wrapper turned an empty exit status into
   `exit: line 337: Illegal number:`.
6. On a second PC, with an NVIDIA RTX 4060 Ti, the whole install finished. The
   new disk choice put root on an NVMe drive and left Windows read-only. Then
   Hyprland aborted in a loop. The cause: nouveau draws OpenGL on this card
   through NVK, Mesa's Vulkan driver, and stage 17 never installs a hardware
   Vulkan driver. That was found over SSH, from the Mac.

All six are fixed in the installer. For fault 4, Copal now takes `initramfs-lts` and
`modloop-lts` from Alpine's *standard* ISO, which is built to boot from local
disks. For fault 5, `lbu` is pointed at the medium's real mount point, and a
failed run now keeps its screen output in `copal.log` on the stick. One
detail of attempt 4 is still unexplained: why the exit status was empty and
not 1. For fault 6, stage 17 now installs the Vulkan driver that matches the
card's PCI vendor.

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** Copal is a set of programs that makes a computer into a friendly desktop. Until now it had only been tried inside a pretend computer, one that runs as a program on the Mac. This time it went onto a little USB stick and into real computers, and real ones are pickier. The first one's guard at the door would not let in a program with no signature, so the guard was told to step aside. Then the computer could not see the stick it had started from, because a small helper it needed was missing; now Copal brings that helper along. Then it put its notes in the wrong drawer. On a second computer everything installed, but the picture would not start until the graphics card's own helper was added. Each fix went into Copal, so the next stick will not trip the same way. (Figs. P1 and P2.)

!html(copal-pc-install/form/pass1.html)

**For everyone.** Three parties do the work: the Mac writes the stick with make sd-pc; the PC's firmware starts it; and Copal's installer, a series of numbered stages, sets the machine up, with the operator at the keyboard and the Mac reading logs from the stick, and later over SSH. A stick boots in steps. The firmware runs GRUB; GRUB loads Linux and a small starter system, the initramfs, which must find the stick as a disk and mount it. Then stage 1 saves the settings to the stick, stage 3 installs Copal onto a disk, and stage 17 sets up the graphics. Each step failed once on real hardware: Secure Boot refused the unsigned GRUB, the initramfs had no disk driver, stage 1 saved under the wrong name, stage 3 trusted a network check that passed with no network, and stage 17 had no Vulkan driver for the card. UTM could show none of them: its firmware, disk and graphics are all virtual. (Figs. P3 and P4.)

!html(copal-pc-install/form/pass2.html)

**For the engineer.** The firmware's db held S = n × (h + g + d) = 4 × (28 + 16 + 32) = 304 bytes, where n is the number of entries, h an EFI signature list's header, g its owner GUID and d one SHA-256 digest, all in bytes: four image hashes and no certificate. With no Platform Key the firmware is in Setup Mode and does not enforce. The netboot initramfs waited Δt = 8.260053 − 2.246700 ≈ 6.01 s for a disk that only sd_mod could make; the standard one has 374 modules against 347, beside a byte-identical kernel, and a pc stick is now written only if its module list M contains usb-storage, sd_mod and vfat. Stage 1 now sets LBU_MEDIA = m, where m is the directory under /media at which the boot medium is mounted, usb on a USB boot, not its device name. Stage 17 maps each card's PCI vendor v to a driver: 0x10de to mesa-vulkan-nouveau, 0x8086 to mesa-vulkan-intel, 0x1002 to mesa-vulkan-ati. (Figs. P5 and P6.)

!html(copal-pc-install/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-pc-install/form/map1.html)

<!-- /form:map1 -->

1. Write a bootable Copal USB stick for an x86_64 UEFI PC from the Mac, using
   the repository's own target and not a hand-run `dd`.
2. Boot it on real Intel hardware and run the install stages to a desktop.
3. Record every place where real hardware behaves differently from UTM.

<!-- form:s1 -->

!html(copal-pc-install/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-pc-install/form/map2.html)

<!-- /form:map2 -->

| Item | Value |
|---|---|
| Writer | Apple Silicon Mac. First at `6d557cd`, then `514465c` plus the `copal-disk.sh` fix (III-C) |
| Target | `make sd-pc` → `MODEL=pc ./copal-prep.sh` |
| Stick | Mushkin `MKNUFDVP64GB`, USB, 63.3 GB, `/dev/disk4` on the Mac |
| Payload | `alpine-netboot-3.24.1-x86_64.tar.gz`, kernel `6.18.35-0-lts` |
| Bootloader | Alpine's GRUB, `efi/boot/bootx64.efi` from `alpine-virt-3.24.1-x86_64.iso`, 847,872 bytes, PE32+ |
| PC (attempts 1–6) | 64-bit Intel, UEFI, Intel xHCI at `0000:00:14.0`. *Make and model not yet recorded*. Seven disks: Windows on Disk 0, six empty NTFS volumes |
| PC (attempt 7) | MSI US Desktop Aegis RS, PRO B760-VC WIFI (MS-7D98). NVIDIA RTX 4060 Ti `10de:2805`. Seven drives: 3 NVMe, 4 SATA, Windows on the WD (`sda`). Alpine 3.24.3 after upgrade, kernel `6.18.58-0-lts`, Mesa 26.1.6, Hyprland v0.54.3 |
| Firmware | AMI Aptio Setup, version 2.22.1287 (2024) |
| Disk initramfs | `initramfs-lts` and `modloop-lts` from `alpine-standard-3.24.1-x86_64.iso` (369,098,752 bytes, SHA-256 `f4dd6132…f51dd26`). From attempt 4 on |
| Peripherals seen at boot | USB keyboard `04D9:A0CD`, Razer DeathAdder Essential mouse `1532:0071` |

<!-- form:s2 -->

!html(copal-pc-install/form/s2.html)

<!-- /form:s2 -->

## III. The hunt, attempt by attempt

<!-- form:map3 -->

!html(copal-pc-install/form/map3.html)

<!-- /form:map3 -->

<!-- form:s3 -->

!html(copal-pc-install/form/s3.html)

<!-- /form:s3 -->

### A. Attempt 0 — `make sd-pc`: "no make target"

**Symptom.** `make: *** No rule to make target 'sd-pc'`.

<!-- form:g1 -->

!html(copal-pc-install/form/g1.html)

<!-- /form:g1 -->

**Cause.** The checkout had copal-tm's code in it, not Copal's. Its `origin`
pointed at `vonglurt/copal-tm`. The operator ran a `git pull`, which
force-updated `origin/main` to copal-tm's unrelated history, and a rebase then
moved `main` onto it. copal-tm's Makefile has no `sd-%` rule.

<!-- form:s4 -->

!html(copal-pc-install/form/s4.html)

<!-- /form:s4 -->

**Fix.** The Copal history (233 commits, tip `6d557cd`) was still in the
reflog. It was saved to a backup branch, and `main` was reset to it. Before the
reset the untracked files were checked against the restored tree, and none
collided.

<!-- form:g2 -->

!html(copal-pc-install/form/g2.html)

<!-- /form:g2 -->

<!-- form:b1 -->

!html(copal-pc-install/form/b1.html)

<!-- /form:b1 -->

During this step I said that `vonglurt/copal-alpine-linux` returned 404, and
that this Mac might hold the only copy of the work. That was wrong. The
operator pointed out that the repository is `copal`, and it had been moved to
the `copallinux` organization, where GitHub held every local commit plus 119
newer ones. `origin` was repointed to `copallinux/copal` and `main` was
fast-forwarded to `514465c`. The backup branch was then deleted, along with
three copal-tm tags (`v0.1.2`–`v0.1.4`) that the bad pull had brought in.

<!-- form:g3 -->

!html(copal-pc-install/form/g3.html)

<!-- /form:g3 -->

### B. Attempt 1 — first boot: Secure Boot violation

**Symptom.** Written from `6d557cd`, the stick was refused by the PC's firmware
with a Secure Boot violation. *The exact message was not recorded.*

<!-- form:g4 -->

!html(copal-pc-install/form/g4.html)

<!-- /form:g4 -->

**Cause.** The GRUB binary has no signature at all. A UEFI binary carries its
Authenticode signature in the PE optional header's Certificate Table, which is
data directory entry 4. Read straight from the cached `BOOTX64.EFI`:

```
bytes 847872  PE32+  cert table size 0
```

<!-- form:g5 -->

!html(copal-pc-install/form/g5.html)

<!-- /form:g5 -->

`docs/copal-handbook.md` already says Secure Boot must be off ("the GRUB Copal
places is unsigned"). This was the first time real firmware enforced it.

<!-- form:g6 -->

!html(copal-pc-install/form/g6.html)

<!-- /form:g6 -->

<!-- form:b2 -->

!html(copal-pc-install/form/b2.html)

<!-- /form:b2 -->

**The firmware's view.** The operator photographed the Security pages
afterwards:

![Aptio Setup, Key Management: Platform Key and Key Exchange Keys hold no keys; Authorized Signatures (db) holds 4 keys in 304 bytes, marked Modified](media/pc-secure-boot-keys.jpg)

![Aptio Setup, Security: System Mode Setup, Secure Boot Enabled but Not Active, Secure Boot Mode Custom, with the Secure Boot option being set to Disabled](media/pc-secure-boot-toggle.jpg)

| Field | Value | What it means |
|---|---|---|
| Vendor Keys | Modified | The factory key set is no longer what is installed |
| Platform Key (PK) | 0 keys | No owner key. This is what puts the firmware in Setup Mode |
| Key Exchange Keys (KEK) | 0 keys | Nothing may update `db`/`dbx` with a signed request |
| Authorized Signatures (db) | 4 keys, 304 bytes, Modified | Four entries, none of them the factory certificates |
| dbx, dbt, dbr | 0 keys | No revocation list |
| System Mode | Setup | — |
| Secure Boot | [Enabled], **Not Active** | Switched on, but not enforcing |
| Secure Boot Mode | [Custom] | — |

Two readings follow from the table. The second is an inference, not
something the firmware states:

- **With no PK, Secure Boot is not enforcing.** UEFI only checks signatures
  in User Mode, which needs a Platform Key. "Enabled, Not Active" is the
  firmware saying exactly that. So in this state, the switch alone no longer
  decides whether the stick boots.
- **The four `db` entries are probably image hashes.** One SHA-256 hash in its
  own EFI signature list is 28 bytes of list header, a 16-byte owner GUID and
  the 32-byte hash: 76 bytes. 4 × 76 = 304, which matches exactly. That fits
  four uses of *Enroll Efi Image*, the "authorize the USB by loading the
  signatures manually" route the operator described, and it is too small to
  hold any certificate. The factory `db` (Microsoft's CA certificates among
  them) is gone.

<!-- form:g7 -->

!html(copal-pc-install/form/g7.html)

<!-- /form:g7 -->

<!-- form:b3 -->

!html(copal-pc-install/form/b3.html)

<!-- /form:b3 -->

The consequence is not obvious from the menus. **Restore Factory Keys** puts
PK, KEK and `db` back, which returns the firmware to User Mode, and from then
on Secure Boot enforces again. That is what Windows or any other
Microsoft-signed boot loader needs if this PC is to run one again with Secure
Boot on. It is also exactly what makes the firmware refuse Copal's GRUB, as in
attempt 1.

<!-- form:s5 -->

!html(copal-pc-install/form/s5.html)

<!-- /form:s5 -->

**Fix.** Turn Secure Boot off. In the second photo the option is being set to
*Disabled*. See V-A for why it has to stay off.

<!-- form:g8 -->

!html(copal-pc-install/form/g8.html)

<!-- /form:g8 -->

### C. Attempt 2 — rewriting the stick: the writer cannot find its own mount

**Symptom.** Run again at `514465c` to pick up the 119 newer commits,
`make sd-pc` partitioned the stick and then stopped at the boot-flag step:

```
error: expected /dev/disk4s1    7797248 2456   7794792     1%       0     0     -   /Volumes/COPALBOOT to be mounted after formatting
```

<!-- form:g9 -->

!html(copal-pc-install/form/g9.html)

<!-- /form:g9 -->

**Cause.** `macos_mount` in `tools/copal-disk.sh` read the mount point back
from `df` with a regex that strips a fixed run of numeric columns. On this Mac,
`df` prints `iused ifree %iused` after `Capacity`, and the FSKit FAT driver
prints `-` for `%iused`. The regex did not match, `sub()` changed nothing, and
the whole `df` line came back as the "mount point". The `[ -d "$MNT" ]` check in
`copal-prep.sh` then failed. Nothing had been copied to the stick, so nothing
was half-written.

<!-- form:s6 -->

!html(copal-pc-install/form/s6.html)

<!-- /form:s6 -->

**Fix.** Read the mount point from `diskutil info`, which reports it as a
single `Mount Point:` field, spaces included:

```sh
_m=$(diskutil info "/dev/$_p" 2>/dev/null | sed -n 's/^ *Mount Point: *//p')
```

<!-- form:g10 -->

!html(copal-pc-install/form/g10.html)

<!-- /form:g10 -->

Tested against the stick (`copal-disk.sh mount disk4 1` → `/Volumes/COPALBOOT`),
and `make lint` passes. The stick was then rewritten. *Uncommitted at the time
of writing.*

<!-- form:g11 -->

!html(copal-pc-install/form/g11.html)

<!-- /form:g11 -->

### D. Attempt 3 — Secure Boot off: `Mounting boot media: failed`

**Symptom.** GRUB loaded, the kernel loaded, and the boot dropped to the
initramfs emergency shell:

![The PC's console: the Mushkin stick is detected as a SCSI device, then "Mounting boot media: failed" and the emergency shell](media/pc-boot-sd-mod-missing.jpg)

The relevant lines, transcribed:

```
[    2.246700] scsi 0:0:0:0: Direct-Access     MUSHKIN  MKNUFDVP64GB     PMAP PQ: 0 ANSI: 6
[    8.260053] Mounting boot media: failed.
failed.
Launching initramfs emergency recovery shell.

sh: can't access tty; job control turned off
~ #
```

<!-- form:g12 -->

!html(copal-pc-install/form/g12.html)

<!-- /form:g12 -->

**What is missing is one line.** On a working USB boot, the next message after
`scsi 0:0:0:0: Direct-Access` is
`sd 0:0:0:0: [sda] Attached SCSI removable disk`. It never comes. In the six
seconds the initramfs waits, the stick is a SCSI device that no driver has
claimed as a disk. There is no `/dev/sda`, so there is no partition to mount.
Everything before that point works: xHCI, the USB hub, HID, `usb-storage`, and
the SCSI core.

<!-- form:s7 -->

!html(copal-pc-install/form/s7.html)

<!-- /form:s7 -->

<!-- form:b4 -->

!html(copal-pc-install/form/b4.html)

<!-- /form:b4 -->

**Cause.** The initramfs was unpacked on the Mac from the cached netboot
tarball and its module list read:

| Module | In `initramfs-lts`? |
|---|---|
| `xhci-hcd`, `xhci-pci` | yes |
| `usb-storage`, `uas` | yes |
| `scsi_mod`, `scsi_common` | yes |
| `vfat`, `nls_cp437`, `nls_iso8859-1`, `nls_utf8` | yes |
| **`sd_mod`** | **no** |

It holds 347 modules, and `sd_mod.ko` is not one of them. It is not built into
the kernel either: the shipped `config-6.18.35-0-lts` says
`CONFIG_BLK_DEV_SD=m`. The netboot tarball's `apks/x86_64` (96 files) does not
carry a `linux-lts` package from which it could be loaded later.

<!-- form:g13 -->

!html(copal-pc-install/form/g13.html)

<!-- /form:g13 -->

This is a deliberate choice by Alpine, not a broken download. The netboot
initramfs exists to fetch its root over the network, and it never needs to read
a local disk. Copal uses it because it has the same `boot/` layout as the other
payloads (see the handbook's PC section). Until now, nothing has needed it to
read a USB disk. The x86_64 UTM machine never met this, because its disk is
`virtio_blk` (`/dev/vda`), which needs no `sd_mod`.

<!-- form:g14 -->

!html(copal-pc-install/form/g14.html)

<!-- /form:g14 -->

<!-- form:b5 -->

!html(copal-pc-install/form/b5.html)

<!-- /form:b5 -->

**A misreading worth recording.** On reading the diagnosis, the operator took
`sd_mod` to be a GRUB module they could disable. It is not. `sd_mod` is a
Linux kernel driver, and it is absent, not switched on. The fix is to *add*
it. Removing `sd-mod` from the `modules=` list on GRUB's `linux` line changes
nothing, because the initramfs cannot load a module it does not contain.

<!-- form:g15 -->

!html(copal-pc-install/form/g15.html)

<!-- /form:g15 -->

**Confirmation at the emergency shell.** Optional now that the fix is built,
but still worth a photo if the stick is booted again in its old state:

```sh
ls /dev/sd*         # expected: No such file or directory
modprobe sd_mod     # expected: module sd_mod not found in modules.dep
```

<!-- form:g16 -->

!html(copal-pc-install/form/g16.html)

<!-- /form:g16 -->

**The fix that was proposed.** First I proposed fetching
`linux-lts-6.18.35-r0.apk`, extracting `sd_mod.ko` from it, and loading it from
a second cpio archive alongside Alpine's initramfs. That would have worked,
but it needed `modules.dep` editing and a hand-maintained list of the
module's dependencies. It also needed a way to verify an `.apk` on macOS,
where the trust chain runs through a signed `APKINDEX` and not a published
SHA-256.

<!-- form:g17 -->

!html(copal-pc-install/form/g17.html)

<!-- /form:g17 -->

**The fix as built.** A closer look at the netboot initramfs showed that the
gap is wider than `sd_mod`. It has *no* local-disk driver at all: no `sd_mod`,
no `ahci` (SATA) and no `nvme`. It only has `virtio_blk` and `loop`. Alpine
builds a different initramfs for exactly the case Copal is in, a system booted
from its own media, and ships it in `alpine-standard`:

<!-- form:g18 -->

!html(copal-pc-install/form/g18.html)

<!-- /form:g18 -->

| | netboot `initramfs-lts` | standard `initramfs-lts` |
|---|---|---|
| `.ko` files | 347 | 374 |
| `usb-storage`, `vfat` | yes | yes |
| `sd_mod` | **no** | yes |
| `ahci` | **no** | yes |
| `nvme` | **no** | yes |
| `vmlinuz-lts` beside it | `77007123c0591ab4…` | `77007123c0591ab4…`, identical |

The kernels are byte-identical, so the standard initramfs's modules are built
for the kernel already on the stick. Its `modloop-lts` differs from
netboot's (`7c2acf3b…` against `871ef51e…`), and the initramfs carries the key
its modloop is verified against. So the two are taken together, as a pair
that was built together.

<!-- form:g19 -->

!html(copal-pc-install/form/g19.html)

<!-- /form:g19 -->

<!-- form:b6 -->

!html(copal-pc-install/form/b6.html)

<!-- /form:b6 -->

`fetch_disk_initramfs` in `copal-prep.sh` now runs after `fetch_bootloader`
for every `pc` build:

1. It fetches `alpine-standard-<ver>-<arch>.iso.sha256` every run, and the ISO
   only on a cache miss. It verifies the ISO the same way as every other
   payload, and refuses on a mismatch.
2. It extracts `boot/vmlinuz-lts`, `boot/initramfs-lts` and `boot/modloop-lts`
   with `bsdtar`, without mounting anything.
3. It refuses unless `vmlinuz-lts` is byte-identical to netboot's (`cmp`).
4. It refuses unless the initramfs's file list contains `usb-storage.ko`,
   `sd_mod.ko` and `vfat.ko`. This is the guard proposed in V-C, built.
5. It replaces `initramfs-lts` and `modloop-lts` in the payload. The `virt`
   files stay netboot's, because the VM entries are the ones that work.

<!-- form:g20 -->

!html(copal-pc-install/form/g20.html)

<!-- /form:g20 -->

`MODEL=pc ./copal-prep.sh --cache-only` ran it end to end:

```
==> Disk initramfs: initramfs-lts and modloop-lts, from alpine-standard-3.24.1-x86_64.iso
==> Disk initramfs: initramfs-lts has usb-storage, sd_mod and vfat; same kernel as netboot
```

<!-- form:g21 -->

!html(copal-pc-install/form/g21.html)

<!-- /form:g21 -->

The 32-bit `pc32` payload has the same gap: its netboot `initramfs-lts`
contains no `sd_mod`. Alpine publishes `alpine-standard-3.24.1-x86.iso`
(289 MB), and the function is written per architecture, so `pc32` gets the
same fix. It has not been booted on 32-bit hardware.

<!-- form:g22 -->

!html(copal-pc-install/form/g22.html)

<!-- /form:g22 -->

<!-- form:b7 -->

!html(copal-pc-install/form/b7.html)

<!-- /form:b7 -->

**A pre-existing fault found on the way.** `make lint` showed that
`copal-disk.sh`'s own self-test was failing on the Mac:
`SELF-TEST FAILED: card is whole`. The Linux backend's `probe` has a
`case … in disk|loop) …` inside `$( … )`. The bash 3.2 that macOS runs as
`/bin/sh` closes the command substitution at the pattern's `)`. A leading `(`
on each pattern, `(disk|loop)` and `(*)`, is valid POSIX and parses
everywhere. The self-test now passes: 59 checks, macOS backend. The fault was
in the Linux backend only and did not touch any stick written from the Mac.

<!-- form:g23 -->

!html(copal-pc-install/form/g23.html)

<!-- /form:g23 -->

### E. Attempt 4 — the stick boots; stage 1 dies at the commit

**Symptom.** Written with the standard-ISO initramfs, the stick **booted**.
The kernel attached it as a disk, the diskless system came up with hostname
`saskatchewan`, and the installer's TUI started stage 1 ("System"). It ran
through the setup-alpine answers, the admin account, the shared-folder and
power-button steps, and set the lbu medium. Then, at the commit, the TUI
vanished and the shell printed:

![Stage 1 in the TUI, its output ending at "Committing the configuration to the boot partition", and below it "/media/usb/copal-init.sh: exit: line 337: Illegal number:"](media/pc-stage1-exit-illegal-number.jpg)

```
    lbu medium: sda1
== Committing the configuration to the boot partition
/media/usb/copal-init.sh: exit: line 337: Illegal number:
saskatchewan:~#
```

<!-- form:g24 -->

!html(copal-pc-install/form/g24.html)

<!-- /form:g24 -->

**What line 337 is.** It is not stage 1. It is the logging wrapper at the top
of `copal-init.sh`. The wrapper re-runs the script under `tee`, and has the
inner run write its exit status to a `mktemp` file:

```sh
{ sh "$0" "$@" 2>&1; echo $? > "$_rcfile"; } | tee -a "$LOG"
_rc=$(cat "$_rcfile" 2>/dev/null || echo 1)
exit "$_rc"          # line 337
```

<!-- form:g25 -->

!html(copal-pc-install/form/g25.html)

<!-- /form:g25 -->

`Illegal number:` with nothing after it means `$_rc` was empty. The file
existed, because `mktemp` made it, and `cat` succeeded, but nothing was ever
written to it. So `echo $?` never ran. The group running the inner script
ended without finishing, which points to a signal and not to a `die`. A `die`
would have exited non-zero and still written the status. The two lines that
follow `lbu commit -d` in stage 1, an `ls -l` of the apkovl and
"Stage 1 complete.", never appeared.

<!-- form:s8 -->

!html(copal-pc-install/form/s8.html)

<!-- /form:s8 -->

<!-- form:b8 -->

!html(copal-pc-install/form/b8.html)

<!-- /form:b8 -->

**Two faults, then.**

1. *The wrapper.* `exit ""` is a second failure that hides the first. An
   empty status should be reported as one ("the installer ended without
   reporting a status") and exit non-zero, not handed to `exit`. This one is
   certain, and it is a small fix.
2. *Whatever stopped the inner run at `lbu commit`.* Not yet known. Leading
   suspect: the installer runs from `/media/usb`, but `lbu_fix_media` set
   `LBU_MEDIA=sda1`, so `lbu` works on `/media/sda1`. If `lbu` mounts `sda1`
   a second time there, its remount or unmount afterwards acts on the same
   filesystem that `/media/usb` and `$LOG` live on. Under UTM the boot medium
   was mounted as `/media/vda1`, the same name as its device, so the two could
   not disagree. The standard initramfs, new in attempt 4, may be what mounts
   a USB boot medium at `/media/usb`. *Unconfirmed: the log and the mounts are
   needed.*

<!-- form:g26 -->

!html(copal-pc-install/form/g26.html)

<!-- /form:g26 -->

**Two oddities on the same screen, to check.** The shared-folder step reports
`mounted: /mnt/share`, owned by the host, on a physical PC that has no host.
The power-button note talks about UTM's "Request Power Down". Either the
VM-detection gate let a real machine through, or the messages are only
worded for a VM. *Unconfirmed.*

<!-- form:g27 -->

!html(copal-pc-install/form/g27.html)

<!-- /form:g27 -->

**Asked for at the PC, then overtaken.** I asked for the mounts, `lbu.conf`
and a manual `lbu commit`. Instead, the operator asked for the fix outright and
then brought the stick back to the Mac. The diagnosis below comes from
Alpine's own code and that stick.

<!-- form:g28 -->

!html(copal-pc-install/form/g28.html)

<!-- /form:g28 -->

<!-- form:b9 -->

!html(copal-pc-install/form/b9.html)

<!-- /form:b9 -->

**Diagnosis, from Alpine's code and the stick's log.**

1. *The medium name: confirmed.* The initramfs `init` is identical in netboot
   and standard. After `nlplug-findfs` mounts the boot medium,
   `remount_fstab_entry` looks the device up in the initramfs's `/etc/fstab`
   and *moves* the mount to whatever mount point that file gives for it.
   Alpine's `fstab` carries `/dev/usbdisk /media/usb vfat noauto`, and mdev
   points `/dev/usbdisk` at a USB disk's partition. So on any USB boot the
   medium ends up at `/media/usb`, while its device is `sda1`. The stick's
   `copal.log` agrees: `saved to /media/usb/copal-git`. A virtio disk is never
   `usbdisk`, which is why the VM never showed this.

<!-- form:g29 -->

!html(copal-pc-install/form/g29.html)

<!-- /form:g29 -->

   `lbu_fix_media` derived `LBU_MEDIA` from the *device* (`sda1`). `lbu commit`
   (alpine-conf 3.22.0) works on `/media/$LBU_MEDIA`. It calls
   `mount_once_rw /media/sda1`, and that fails because nothing is or can be
   mounted there. The stick has no `*.apkovl.tar.gz` on it: the commit never
   wrote one.
2. *Why the reason was invisible.* `die` took the progress screen down but
   left stdout captured into the screen's Output file, so its
   `error: lbu commit failed` line went into that file. That file lives in
   `/tmp`, in RAM, and is copied into `copal.log` only by a run that finishes.
   The log on the stick ends at setup-alpine's `Disk & Install` heading. Every
   word the stages printed after that is gone.
3. *The empty status: still unexplained.* A `die` exits 1 and the wrapper
   would have read `1`. An empty status file means the inner run did not reach
   `echo $?` at all. Nothing found so far accounts for that. The fixes below
   are written so that, if it happens again, the cause is in `copal.log` and
   not lost.

**Fixes, all in `copal-prep.sh` (the generated `copal-init.sh`):**

| Fault | Fix |
|---|---|
| `LBU_MEDIA=sda1` on a USB boot | `lbu_fix_media` takes the name from where `$BOOT` is mounted under `/media` (`usb`). A Pi (`mmcblk0p1`) and a VM (`vda1`) get the same names as before. `find_boot`'s temporary `/media/copal-boot` keeps the device name, because it is in no fstab |
| `die` invisible under the progress screen | `die` calls `tui_capture_off` before `tui_end`, so the error reaches the terminal and the log |
| The screen's output lost on a failed run | On any non-zero or empty status, the wrapper appends `/tmp/copal.*/copal-tui-out` to `copal.log`, prints its last 25 lines, and removes it |
| `exit: Illegal number:` | An empty or non-numeric status is reported as "ended without reporting a status (killed?)" and exits 1 |
| Shared folder set up on a real PC | `configure_9p_share` returns early when `is_vm` is false. The quiet boot-time retry stays installed. "mounted" is now decided by `mountpoint`, not by `mount`'s exit status |
| UTM wording on real hardware | The power-button note is worded for a physical machine when `is_vm` is false. The setting itself was already right |

`make lint` passes: `copal-init.sh` parses under dash and defines every helper
it calls. The medium-name logic was checked against `/media/usb`,
`/media/vda1`, `/media/mmcblk0p1`, `/media/copal-boot` and `/boot`.

<!-- form:g30 -->

!html(copal-pc-install/form/g30.html)

<!-- /form:g30 -->

### F. Attempt 5 — past stage 1, into the desktop

**Progress.** Written with the attempt 4 fixes, the stick booted and the
installer got past the System phase. The phase that died in attempt 4 is now
behind it. The next photo comes from the Desktop phase, at the browser
choice, which the full-monty level answers with Brave (`v`).

<!-- form:g31 -->

!html(copal-pc-install/form/g31.html)

<!-- /form:g31 -->

**"Error: Unsupported glibc version <empty>" is expected.** It is not a fault:

![The Brave step: Brave's install.sh fails with "Unsupported glibc version <empty>", and Copal falls back to the Flatpak from Flathub](media/pc-brave-glibc-fallback.jpg)

```
== Trying Brave's own installer
   https://dl.brave.com/install.sh: 6781 bytes, sha256 ded2ae4aaa21a4c71a7fc03a4003b7…
Error: Unsupported glibc version <empty>. Only glibc versions >=2.26 are supported.
   As expected on Alpine: apk is not one of the package managers
   that script supports. Falling back to the Flatpak, which works.
== Installing com.brave.Browser (this is the slow part)
```

<!-- form:g32 -->

!html(copal-pc-install/form/g32.html)

<!-- /form:g32 -->

Alpine is built on musl, not glibc, and Brave publishes only glibc builds.
`install_brave` tries Brave's own script first on purpose, in case a later
version learns to handle apk. It saves the script to a file and logs its
size and sha256. It then judges the result by whether a `brave` command
exists, not by the script's exit status. The script found no glibc (the
version it read is empty), printed its error, and the installer moved on to
the Flatpak, which brings its own glibc runtime (~650 MB in all). This is the
route the handbook documents, and it is the same on every Copal machine,
VM included.

<!-- form:s9 -->

!html(copal-pc-install/form/s9.html)

<!-- /form:s9 -->

The only cost is a line that starts with `Error:` in the middle of a healthy
install. Skipping Brave's script when the system has no glibc would remove
it. That is a cosmetic change and is left as an open item.

<!-- form:g33 -->

!html(copal-pc-install/form/g33.html)

<!-- /form:g33 -->

*Pending: whether the Flatpak install completes, and how far the rest of the
run gets.*

### G. Attempt 6 — a machine with five drives and no network

**Setting.** The stick was rewritten and booted on a PC with several hard
drives. The stick came up as `sdf`, so `sda`–`sde` are other disks. *[Correction, 8 December 2026: The heading of Section III-G and Table IV call this a five-drive machine, from sda to sde, while Section II and Section III-H, from the operator's Windows screenshot, give the PC of attempts 1 to 6 seven disks: Disk 0 and six data volumes. The report does not reconcile the two counts.]* The
operator reported a failure and brought the stick back to the Mac.

<!-- form:g34 -->

!html(copal-pc-install/form/g34.html)

<!-- /form:g34 -->

**What the stick says.**

| Evidence | Reading |
|---|---|
| `copal.log`: `udhcpc failed to get a DHCP lease`, `ntpd: bad address 'pool.ntp.org'`, `wget: bad address 'mirrors.alpinelinux.org'`, `Warning! No mirror found` | No network. setup-alpine configured no remote mirror |
| `saskatchewan.apkovl.tar.gz` present; `lbu.conf` has `LBU_MEDIA=usb` | **Stage 1 completed and saved: the attempt 4 fix works** |
| `fstab` in the apkovl: `UUID=0cc9f010-… /media/sdf2 ext4` | Stage 2 formatted the stick's p2 as ext4. `e2fsprogs` came from the boot medium's own repository, with no network needed |
| `copal-auto`: `DONE= 1 2 3`; `copal-timings`: `START 3` with no `END` | Stage 3 began and never finished |
| `boot/grub/grub.cfg.bak` written at 16:25, identical to `grub.cfg` | Stage 3 got past its network check to the backup, the step just before `mkfs.ext4` and `setup-disk` |
| On the Mac, the stick's p2 no longer mounts and has lost its name | Consistent with ext4 on it now |

The progress screen's output is not in `copal.log`. Nothing was written to
the stick after 16:25, so the wrapper's copy-on-failure never ran. The run
was most likely ended by switching the machine off at the failure screen.

<!-- form:g35 -->

!html(copal-pc-install/form/g35.html)

<!-- /form:g35 -->

<!-- form:b10 -->

!html(copal-pc-install/form/b10.html)

<!-- /form:b10 -->

**Fault: the network check passes with no network.** `require_network`
was `apk update`, and that succeeds if *any* repository answers. The boot
medium's `apks/` is one, so on a machine with no cable it reported "ok".
Stage 3 then reformatted p2 and ran `setup-disk`, which installs
`linux-lts` from a mirror that did not exist. Stage 3 is the destructive
stage, so a false "ok" there is the worst place for one.

<!-- form:g36 -->

!html(copal-pc-install/form/g36.html)

<!-- /form:g36 -->

**Fix.** `require_network` takes each `http(s)://` line in
`/etc/apk/repositories`, asks it for `APKINDEX.tar.gz` (`wget --spider`,
15-second timeout), and passes only if one answers and `apk update`
succeeds. With no remote line at all, it says so, and names
`setup-apkrepos -1` as the repair.

<!-- form:s10 -->

!html(copal-pc-install/form/s10.html)

<!-- /form:s10 -->

**The other drives.** Copal derives the disk it writes to from the boot
medium (`BOOTDEV` → `DISKDEV` → `P1`/`P2`), never from a list of disks, so
`sda`–`sde` are outside its reach by construction. But the log could not
*show* that, because nothing recorded which disks were present. `log_disks`
now writes every block device to the log at the start of each automatic
install: name, size, removable flag and model, with the boot medium marked
as the only disk Copal writes to. It reads `/sys` and needs nothing beyond
busybox.

<!-- form:g37 -->

!html(copal-pc-install/form/g37.html)

<!-- /form:g37 -->

**Not proven from the Mac.** That the ext4 UUID on the stick's p2 is
`0cc9f010…`. macOS would not let an unprivileged read of `/dev/rdisk4s2`
check it. The stick's p2 losing its FAT filesystem is the strong evidence.

<!-- form:g38 -->

!html(copal-pc-install/form/g38.html)

<!-- /form:g38 -->

**Next.** Fix the cable, rewrite the stick, and start clean. A resume would
skip stages 1–3, which are marked attempted, and stage 1's missing mirror
would stay missing.

<!-- form:g39 -->

!html(copal-pc-install/form/g39.html)

<!-- /form:g39 -->

### H. Design — root on one of the PC's own disks

**Why.** Until now a Copal PC was the stick: root on its p2, the PC's own disks
never touched. The machine in attempt 6 has seven disks. The operator's
Windows screenshot shows them: Disk 0, 1863 GB, holding Windows (EFI, `C:`
about 160 GB used, Recovery), and six NTFS data volumes that are effectively
empty (119, 1907, 119, 1863, 931 and 3726 GB). They asked for an install that
can use them: the first disk should be the NVMe/M.2, ZFS and Btrfs
(especially mirrored) pushed down, existing volumes mounted at the end,
warnings for a wrong choice, root taking a whole disk, a smaller disk offered
for swap, and boot files that survive a disk swap.

<!-- form:g40 -->

!html(copal-pc-install/form/g40.html)

<!-- /form:g40 -->

<!-- form:b11 -->

!html(copal-pc-install/form/b11.html)

<!-- /form:b11 -->

**Decisions put to the operator** (2026-10-22):

| Question | Answer |
|---|---|
| A disk holding an operating system (Windows on Disk 0) | Treat it like any disk. It is marked "Windows boots from here", and erasing it still needs the typed confirmation |
| Where the boot files live when root is on an internal disk | Copy them to an EFI partition on the root disk, so the PC boots without the stick |
| How the root disk is chosen in full-automatic mode | Asked at the PC; the stick is the default |
| Existing filesystems on the other disks | Data read-write, OS volumes read-only; ZFS and RAID members listed, not mounted |

**As built.** New helpers in `copal-prep.sh`, outside the generated stages
region: `choose_root_target`, `root_candidates`, `disk_survey`,
`prepare_root_disk`, `prepare_swap_disk`, `register_efi_boot` and
`mount_existing_volumes`. Stage 3's playbook
(`playbooks/Stages/03-stage-sys-install.sh`) calls them, and is synced into
`copal-prep.sh` with `make sync-playbooks`.

<!-- form:s11 -->

!html(copal-pc-install/form/s11.html)

<!-- /form:s11 -->

1. **Survey.** Each whole disk in `/sys/block`, except the stick, loop, zram
   and md devices, is classed NVMe, SSD/eMMC, HDD or USB, and probed with
   util-linux `blkid -p`. That reads the device, not a cache, and recognizes
   `zfs_member` and `linux_raid_member`. Its presence is checked by
   `blkid -V`, because busybox's blkid accepts `-p` and silently ignores it,
   which would make a ZFS member read "empty". An EFI partition is mounted
   read-only to see whether Windows Boot Manager is on it.
2. **Order.** Unmarked disks first, NVMe, then SSD, then HDD, then USB, and
   smallest first within each. Disks holding ZFS, RAID, LVM, LUKS, bcache or
   Btrfs are marked `!!` and sorted below them. Disks under 16 GiB are listed
   but cannot be chosen. The stick is the default, `s`.
3. **The question** is read from `/dev/tty`, past `ask()`, so full-automatic
   mode cannot answer it. With no terminal, or no other disks, root stays on
   the stick.
4. **Warnings.** Typing a partition (`sdb1`, `nvme0n1p2`) gets "root takes a
   whole disk here -- choose sdb". Choosing a disk shows its partitions and
   warns, as they apply, that everything on it is destroyed, that it belongs
   to a pool or array, that Windows boots from it, that it is a spinning disk
   while an SSD is free, that it is the largest disk (usually the data disk),
   or that it is USB. The erase needs the disk's name typed back.
5. **Root disk layout.** `wipefs`, then a GPT laid out by `sfdisk`: p1 a 2 GiB
   EFI partition (FAT32, `COPALBOOT`), p2 ext4 (`COPALROOT`) for the rest.
   The stick's p1 holds 457 MB, so 2 GiB leaves room for kernels. GPT, not
   MBR, because one of these disks is 3.7 TB. *[Correction, 8 December 2026: Windows' Disk Management counts in binary units, as the matches in Section III-I show (a 2 TB drive is its 1863 GB): its 3726 GB disk is 3726 GiB, which is 3.64 TiB or about 4.0 TB (3726 × 1.0737 ≈ 4,001 GB), the Crucial P3 4 TB, not 3.7 TB in either unit. The choice of GPT is unaffected.]*
6. **Boot.** The stick's boot partition is copied onto the new p1: GRUB, the
   diskless payload, `answers.txt` and the install's state. `P1`/`P2` are then
   repointed at the new disk, so the rest of stage 3 is the same code as
   before: `setup-disk`, `root=UUID=` in the new p1's `grub.cfg`, the checks.
   `efibootmgr` puts a "Copal Linux" entry first in the boot order. The stick
   is never changed, so it still boots the diskless system if anything fails.
7. **Swap.** The smallest unmarked internal disk left over is offered: one
   swap partition the size of RAM (2–32 GiB), the rest unallocated, with
   `pri=10` so zram is used first.
8. **Existing volumes.** Every other filesystem gets an fstab line under
   `/mnt/disks/<label>`, always `nofail`. NTFS goes through the kernel's
   `ntfs3`, read-write and owned by the admin user, except read-only where
   `Windows/System32` exists, or where it cannot be read (often Windows Fast
   Startup's hibernation). EFI partitions, swap, ZFS, RAID, LVM, LUKS and
   multi-device Btrfs are listed and left alone. Nothing is written to any
   of them.

<!-- form:g41 -->

!html(copal-pc-install/form/g41.html)

<!-- /form:g41 -->

<!-- form:b12 -->

!html(copal-pc-install/form/b12.html)

<!-- /form:b12 -->

**Checked so far.** `make lint`: the generated `copal-init.sh` parses under
dash and defines every helper it calls, and the playbooks are in step. The
partition-to-disk mapping, the swap pick, the "faster disk" hint, the
largest-disk test, label sanitizing and the table layout were run against
sample data. Not yet run on real disks.

<!-- form:g42 -->

!html(copal-pc-install/form/g42.html)

<!-- /form:g42 -->

**Note for the operator.** The firmware's Secure Boot keys are already
cleared (III-B). If Windows on Disk 0 is kept and Copal goes elsewhere, the
"Copal Linux" entry goes first in the boot order, and Windows Boot Manager
stays reachable from the firmware's boot menu.

<!-- form:g43 -->

!html(copal-pc-install/form/g43.html)

<!-- /form:g43 -->

### I. Attempt 7 — a different computer

**Setting.** The stick is rewritten from `d68cf16`, which has the disk
choice (III-H) and the network check that needs a remote mirror (III-G). It
is being booted on a **different computer** from attempts 1–6. That makes
this the first run of the new code on real disks, and also the first time
the stick meets a second, unrelated set of PC hardware: firmware, network
adapter, graphics and disk controllers.

<!-- form:g44 -->

!html(copal-pc-install/form/g44.html)

<!-- /form:g44 -->

**The machine.** An MSI "US Desktop Aegis RS" with a PRO B760-VC WIFI
(MS-7D98) board, and an NVIDIA GeForce RTX 4060 Ti (PCI `10de:2805`, AD106)
driving an LG 34-inch WQHD monitor on DisplayPort. It has seven drives: three
NVMe (Samsung 980 PRO 2 TB, Samsung 980 PRO 1 TB, Crucial P3 4 TB) and four
SATA (WD 2 TB holding Windows, Team 2 TB, two Transcend 128 GB). Their sizes
match the seven disks in the first PC's Disk Management view (III-G). *[Correction, 8 December 2026: The Disk Management view, the operator's Windows screenshot, is described in Section III-H, not III-G.]* Whether
the drives moved between machines is still to be confirmed.

<!-- form:g45 -->

!html(copal-pc-install/form/g45.html)

<!-- /form:g45 -->

**The disk choice worked (III-H, first run on real disks).** Stage 3 offered
the NVMe drives first. Root went on the empty 2 TB Samsung (`nvme0n1`: a
2 GiB `COPALBOOT` EFI partition and ext4 root). The operator took the offered
swap on a 128 GB Transcend: `sdb`, a 32 GiB partition sized to RAM, typed back
as `sdb` to confirm. The other volumes were mounted under `/mnt/disks` with
`nofail`. Windows' `sda3` was read-only because it holds `Windows/System32`.
The five empty NTFS volumes were read-write. The network came up and the full
install finished: "last install: 20m 43s", build `ecec76f0`.

<!-- form:g46 -->

!html(copal-pc-install/form/g46.html)

<!-- /form:g46 -->

<!-- form:b13 -->

!html(copal-pc-install/form/b13.html)

<!-- /form:b13 -->

**Then the desktop would not start.** After every login, Hyprland quit
during startup. Copal's session restarted it every seven seconds: 35 runtime
directories in six minutes. *[Correction, 8 December 2026: At one restart every seven seconds, six minutes hold about 51 restarts (360 ÷ 7 ≈ 51.4); 35 in six minutes is one about every 10.3 seconds (360 ÷ 35). The two figures do not agree, and the report does not say which is approximate.]* On screen, the last thing Hyprland printed was
"Creating the AsyncResourceGatherer", and then `start-hyprland` pointed to a
crash report:

<!-- form:g47 -->

!html(copal-pc-install/form/g47.html)

<!-- /form:g47 -->

![Hyprland's startup on the console, ending at "Creating the AsyncResourceGatherer", then start-hyprland reporting the exit and a crash report, and Copal's "starting the desktop in 5 seconds"](media/pc-hyprland-egl-loop.jpg)

The operator's first guess was NVIDIA. The screen also offered a setting:
"BEFORE SENDING THIS LOG, ENABLE THEM. Use `debug:disable_logs = false`". That
setting only turns on Hyprland's own detailed log. It is not a fix.

<!-- form:g48 -->

!html(copal-pc-install/form/g48.html)

<!-- /form:g48 -->

**Reading the machine over SSH.** Trying to sign Claude Code in on the PC led
to a better route. The sign-in URL on the console was too long to copy
reliably from a photo, but the PC turned out to be on the Mac's subnet
(`192.168.8.235`), and Copal's sshd accepted the Mac's key. Everything below
was read over SSH, with no more photos:

<!-- form:g49 -->

!html(copal-pc-install/form/g49.html)

<!-- /form:g49 -->

1. `nouveau` has claimed the card. `/dev/dri/card0` and `renderD128` exist.
   DP-3 is connected and reports the monitor's EDID. `linux-firmware-nvidia`
   is installed, with `ad106` among its directories. **The driver and firmware
   theory was wrong.**
2. The real log is `$XDG_RUNTIME_DIR/hypr/*/hyprland.log`. It shows Aquamarine
   finding the card, then failing to create a renderer on it:

```
DEBUG from aquamarine ]: CDRMRenderer(drm): Using device /dev/dri/card0
ERR from aquamarine ]: [EGL] Command eglInitialize errored out with EGL_NOT_INITIALIZED (0x12289): DRI2: failed to create screen
ERR from aquamarine ]: [EGL] Command eglInitialize errored out with EGL_NOT_INITIALIZED (0x12289): DRI2: failed to load driver
ERR from aquamarine ]: CDRMRenderer: fail, eglInitialize failed
ERR from aquamarine ]: drm: initMgpu: no renderer
ERR from aquamarine ]: drm: Failed to initialize renderer state for /dev/dri/card0
```

<!-- form:g50 -->

!html(copal-pc-install/form/g50.html)

<!-- /form:g50 -->

   The crash report (`~/.cache/hyprland/hyprlandCrashReport*.txt`) names
   signal 6, which is an abort, in Hyprland v0.54.3.
3. Installed Mesa is 26.1.6, with `mesa-dri-gallium`, `mesa-egl`, `mesa-gles`
   and `mesa-gbm`. The only Vulkan driver installed was `mesa-vulkan-swrast`
   (`lvp_icd.x86_64.json`).

<!-- form:g51 -->

!html(copal-pc-install/form/g51.html)

<!-- /form:g51 -->

<!-- form:b14 -->

!html(copal-pc-install/form/b14.html)

<!-- /form:b14 -->

**Cause.** Since Mesa 25.1, nouveau draws OpenGL on Turing and later GPUs
(RTX 20 series onward) through **zink, on top of NVK**, Mesa's Vulkan driver
for NVIDIA. NVK is packaged separately as `mesa-vulkan-nouveau`. Stage 17
installs the GL drivers and the software Vulkan driver, never a hardware
Vulkan driver. In the VMs it was written for, the software driver was the
only one that worked. So on this card, EGL has nothing to build a screen on,
and Hyprland aborts. The stage was tested only on virtual GPUs, and this is
the first real GPU it has met.

<!-- form:s12 -->

!html(copal-pc-install/form/s12.html)

<!-- /form:s12 -->

**Fix.** Stage 17 now reads each DRM card's PCI vendor. It adds
`linux-firmware-nvidia` and `mesa-vulkan-nouveau` for NVIDIA (`0x10de`),
`mesa-vulkan-intel` for Intel (`0x8086`), and `mesa-vulkan-ati` for AMD
(`0x1002`). On this machine, the remedy is one command at the console:
`doas apk add mesa-vulkan-nouveau`. Copal's session retries within seven
seconds. `doas` asks for the password, so it could not be run over SSH.

<!-- form:g52 -->

!html(copal-pc-install/form/g52.html)

<!-- /form:g52 -->

**Result.** The operator ran the command at the console. On the next retry,
Hyprland stayed up, and its log named the GPU:

```
DEBUG from aquamarine ]: Renderer: zink Vulkan 1.4(NVIDIA GeForce RTX 4060 Ti (NVK AD106) (MESA_NVK))
DEBUG from aquamarine ]: drm: Modesetting DP-3 with 3440x1440@99.98Hz
```

<!-- form:g53 -->

!html(copal-pc-install/form/g53.html)

<!-- /form:g53 -->

That is OpenGL through zink on NVK, on the real card, at the monitor's native
3440×1440 and 100 Hz. The same process was still running on a later check,
with no new runtime directories. **Attempt 7 reached the desktop.**

<!-- form:g54 -->

!html(copal-pc-install/form/g54.html)

<!-- /form:g54 -->

### J. Attempt 8 — the install went onto the stick

**Symptom.** An install meant for the PC's NVMe drive put root, and with it
the boot loader, on the USB stick. The operator could not tell afterwards
whether the wrong disk was typed.

<!-- form:g55 -->

!html(copal-pc-install/form/g55.html)

<!-- /form:g55 -->

**Cause.** Stage 3's disk list had a default, and the default was the stick:
Enter at "Root on which disk?" kept root on the stick. In automatic mode
`ask()` then answered "Type yes to proceed" by itself and stage 3 erased the
stick's p2. Three more paths reached the stick without asking: no util-linux
`blkid`, no other disk seen, no terminal. Nothing on the way said that the
boot loader goes on p1 of the root disk, so a stick root is a stick boot.
`copal.log` from this run has not been read, so which path it took is not
known.

<!-- form:g56 -->

!html(copal-pc-install/form/g56.html)

<!-- /form:g56 -->

<!-- form:b15 -->

!html(copal-pc-install/form/b15.html)

<!-- /form:b15 -->

**Fix.** Enter no longer has a default; the stick takes an explicit `s`. The
list shows the stick's own row, the firmware mode, and where the boot loader
goes, and a confirmed disk is described as its result (boot loader on p1, root
on p2, firmware entry first). A new screen, `removable_root_gate`, stops every
path whose root disk is removable or on USB. It names root and boot-loader
partitions, lists the internal disks seen, and, if it saw none, names Intel
VMD/RST storage mode as the usual reason an NVMe drive is hidden. Going on
takes the disk's name typed at the keyboard; automatic mode cannot answer it,
and with no terminal the stage stops with nothing erased. `ask_person` now
fails at end of input, which a picker with no default needs to avoid looping.

<!-- form:s13 -->

!html(copal-pc-install/form/s13.html)

<!-- /form:s13 -->

**Checked so far.** Against a fake `/sys` with a USB stick and an NVMe drive:
Enter re-asks, `s` reaches the screen, typing the stick's name goes on, `b`
returns to the list, anything else stops, a closed terminal stops, no terminal
stops. The VMs attach VirtIO disks, which are neither removable nor USB, so
the screen never appears there. Not yet run on hardware.

<!-- form:g57 -->

!html(copal-pc-install/form/g57.html)

<!-- /form:g57 -->

## IV. Results so far

<!-- form:map4 -->

!html(copal-pc-install/form/map4.html)

<!-- /form:map4 -->

| Attempt | Stage reached | Result |
|---|---|---|
| 0 | Mac, `make` | No target. Wrong repository checked out. Fixed |
| 1 | PC firmware | Secure Boot violation. Secure Boot turned off |
| 2 | Mac, writing | Mount point not found. `copal-disk.sh` fixed |
| 3 | PC initramfs | Stick detected, never attached as a disk: no `sd_mod`. Initramfs taken from `alpine-standard`. Fixed on the Mac |
| 4 | Stage 1, `lbu commit` | **Booted.** Stage 1 failed at its last step: `LBU_MEDIA=sda1` while the stick was at `/media/usb`. Fixed, with the failure path made visible |
| 5 | Desktop phase, Brave | **Stage 1 fixed: the System phase completed.** Brave's glibc error is expected; the Flatpak fallback ran |
| 6 | Stage 3, `setup-disk` | Five-drive PC, no network. The network check passed on the stick's own repository. Fixed, and a disk list is now logged |
| 7 | Desktop, Hyprland | **Full install completed** on a second PC. The disk choice worked on real disks: root on NVMe, swap on a small SSD, Windows read-only. Hyprland aborts in a loop on an RTX 4060 Ti: no NVK, so no EGL. Stage 17 fixed. After one `apk add`: **desktop on the GPU** (zink on NVK), 3440×1440 at 100 Hz |
| 8 | Stage 3, disk choice | Root and boot loader landed on the stick, not the NVMe. Enter defaulted to the stick. No default now, and a removable-disk screen before anything is erased. Hardware run pending |

<!-- form:s14 -->

!html(copal-pc-install/form/s14.html)

<!-- /form:s14 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-pc-install/form/map5.html)

<!-- /form:map5 -->

<!-- form:s15 -->

!html(copal-pc-install/form/s15.html)

<!-- /form:s15 -->

### A. Three ways past Secure Boot

| Route | Works for the live stick | Works after install | Cost |
|---|---|---|---|
| 1. Turn Secure Boot **off** and leave it off | Yes | Yes | The firmware no longer checks what it boots |
| 2. Turn it off to install, then **back on** | Yes | **No** | The stick stops booting the moment it is re-enabled |
| 3. Enroll the stick's hash ("authorize from file") | Probably not | Probably not | Repeated on every GRUB update |

<!-- form:s16 -->

!html(copal-pc-install/form/s16.html)

<!-- /form:s16 -->

**Route 2 is the one to be careful of.** It assumes the install would replace
the unsigned bootloader with a signed one. It does not. Stage 3 runs
`BOOTLOADER=none setup-disk`, which leaves the GRUB already on the stick's ESP
in place and only rewrites `grub.cfg`. The installed machine boots through the
same unsigned `BOOTX64.EFI` it was installed from.

<!-- form:g58 -->

!html(copal-pc-install/form/g58.html)

<!-- /form:g58 -->

<!-- form:b16 -->

!html(copal-pc-install/form/b16.html)

<!-- /form:b16 -->

**Route 3 is plausible but untested.** Enrolling the hash in `db` may get
GRUB past the firmware. But GRUB 2.04 and later, under Secure Boot, verify the
kernel through shim's `shim_lock` protocol, and Copal ships no shim. The hash
also changes with every GRUB release. The proper route is a unified kernel
image signed with the owner's own keys (`sbctl`), which is a project in its
own right.

<!-- form:g59 -->

!html(copal-pc-install/form/g59.html)

<!-- /form:g59 -->

**Recommendation for this machine:** route 1.

### B. The internal drive does not need formatting

The operator's plan was to move data off the PC so its drive could "be
formatted into Copal Linux." That is not what a Copal PC install does. Stage 3
formats `p2` *of the boot media* and runs `setup-disk` into it. No stage writes
to the PC's internal drive, and the finished system is the stick. *[Correction, 8 December 2026: Section III-H, later in this report, changed this: stage 3 can now put root on one of the PC's own disks, once its name is typed back, and in attempt 7 root went onto an NVMe drive. This section describes the install before that design.]* Backing up
before experimenting with firmware settings is still sensible, but formatting
the drive gains nothing.

<!-- form:s17 -->

!html(copal-pc-install/form/s17.html)

<!-- /form:s17 -->

### C. What UTM could not have caught

Each of attempts 1 and 3 failed on something the emulated x86_64 machine
cannot reproduce. UTM's firmware has Secure Boot off, and its disk is virtio,
not USB mass storage. The VM proves the installer's logic, not its boot path
on real hardware. The guard for fault 4 is now a build-time check that lists
the initramfs and refuses to write a `pc` stick whose ramdisk lacks
`usb-storage`, `sd_mod` and `vfat`. Had it existed, it would have caught this
on the Mac, before any PC was involved.

<!-- form:s18 -->

!html(copal-pc-install/form/s18.html)

<!-- /form:s18 -->

## VI. Open items

<!-- form:map6 -->

!html(copal-pc-install/form/map6.html)

<!-- /form:map6 -->

1. Rewrite the stick and boot it (attempt 5). If stage 1 stops again, the
   progress screen's output is now in `copal.log` on the stick. In particular,
   look there for why the status came back empty (III-E, item 3).
2. Commit the changes: `fetch_disk_initramfs`, the two `copal-disk.sh` fixes,
   the handbook paragraph, and this report.
3. Record the PC's make and model, the exact Secure Boot message from
   attempt 1, and which `grub.cfg` entry was booted.
4. Boot to a login prompt, then run stages 1–3 and record what real hardware
   does differently from UTM: network driver, graphics, `nvme`/`sda` naming.
5. Before this PC runs anything that needs Secure Boot again, use *Restore
   Factory Keys* (III-B).
6. Cosmetic: skip Brave's `install.sh` on a system with no glibc, so a healthy
   install does not print `Error:` (III-F).
7. Optional: a Secure Boot route using sbctl and a signed UKI (V-A). It would
   go into the PK/KEK/`db` that are empty now.
8. Done on the attempt 7 PC: `mesa-vulkan-nouveau` brought the desktop up on
   NVK. Still to do: write a stick with the fixed stage 17 and confirm a fresh
   install needs no manual step. `copal-gpu` will report this renderer as "on
   the GPU": it flags only `llvmpipe`, `softpipe` and `swrast`.
9. `copal-session` restarts a failing compositor forever. After a few quick
   failures, it should stop and print the last `ERR` line from
   `hyprland.log`, instead of scrolling it away every seven seconds.
10. Cosmetic: a volume labeled "New Volume" was mounted as
    `/mnt/disks/New__Volume`. Check how `mount_existing_volumes` cleans up
    labels.

<!-- form:s19 -->

!html(copal-pc-install/form/s19.html)

<!-- /form:s19 -->

## VII. Conclusion, so far

<!-- form:map7 -->

!html(copal-pc-install/form/map7.html)

<!-- /form:map7 -->

The PC path had been tested only on an emulator that shares none of its
hardware. The first real machine found two faults in three attempts, and both
are at the boot boundary. The firmware will not run an unsigned GRUB, and the
initramfs Copal borrowed from Alpine's netboot payload has no driver for any
local disk. The first is a setting, and this machine's firmware is now in
Setup Mode with its factory keys removed, which will matter later. The second
is fixed by taking the one file Alpine builds for this purpose, from the
standard ISO. A check in the build now means a stick like this one cannot be
written again.

<!-- form:s20 -->

!html(copal-pc-install/form/s20.html)

<!-- /form:s20 -->

<!-- form:data -->

## Test Data and Simulations

Each attempt was read from what it left: the screen, photographed; the stick, brought back to the Mac; and, from attempt 7, the machine itself over SSH. The GRUB binary's certificate table was read from the cached BOOTX64.EFI, and the firmware's Key Management page was photographed. The netboot and standard initramfs files were unpacked on the Mac, their .ko files counted and their kernels compared byte for byte. The console's kernel timestamps were transcribed from a photo. Stage 1's failure was read from Alpine's own init and lbu and from the stick's copal.log; attempt 6 from the stick's copal.log, apkovl, copal-auto and copal-timings; attempt 7 from hyprland.log, the crash report and the installed packages. The disk choice and the removable-disk screen were run against sample data and a fake /sys; the disk choice also ran once on real disks, in attempt 7.

| Measurement | Value | Section |
|---|---|---|
| GRUB, BOOTX64.EFI | 847,872 bytes, PE32+, certificate table size 0 | III-B |
| Firmware db | 4 keys in 304 bytes; one hash entry is 28 + 16 + 32 = 76 bytes | III-B |
| Stick detected, then mount failed | 2.246700 s, then 8.260053 s | III-D |
| .ko files in initramfs-lts | netboot 347, standard 374; kernels identical | III-D |
| copal-disk.sh self-test | 59 checks pass, macOS backend | III-D |
| Attempt 7 install | 20m 43s, build ecec76f0 | III-I |
| Hyprland restarts | every seven seconds; 35 runtime directories in six minutes | III-I |
| Desktop after NVK | zink on NVK, DP-3 at 3440x1440@99.98Hz | III-I |

!html(copal-pc-install/form/data.html)

Neither chart is a simulation. Fig. T1 is a replay of the module counts in the table above, and Fig. T2 a replay of the disk sizes in Section III-H. The report's own computed figures are the db's size, 4 × (28 + 16 + 32) = 304 bytes, which matches the firmware's reading exactly, and the time the initramfs waited, 8.260053 − 2.246700 ≈ 6.01 seconds, which the report calls six seconds.

<!-- /form:data -->

