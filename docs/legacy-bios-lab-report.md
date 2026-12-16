# Legacy BIOS from a Mac, a Hostname That Never Changed, and a First Login That Says What to Do

*Paul Richeson · Lab Report — IEEE Format · 27 October 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses. The two GRUB files in
`vendor/grub-i386-pc/` are GRUB's, under the GNU GPL version 3 or later (see
`vendor/grub-i386-pc/SOURCE`).

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-legacy-bios/form/seal.html)

**TL;DR.** One Copal stick, written on a Mac with no Linux tool, now boots a legacy BIOS as well as UEFI, because GRUB's BIOS boot code is the same bytes on every MBR card whose partition 1 starts at sector 2048, so dd writes it. Each machine now draws its own hostname, one of 298 rivers, and the first login says what to do.

**Question.** How can a card written on a Mac, with no Linux tool, boot a legacy-BIOS PC, give each machine a name of its own, and tell the person at the first login what to do?

**Summary.** Three changes to how a Copal card is written, each with its cause. The hostname: the picker over 298 river names was uniform, but make answers saved the first river it offered into answers.txt and the card fixed the name at write time, so four machines in a row were called saskatchewan; stage 1 now draws a river on the machine from /dev/urandom, and in a harness 600 draws covered 254 of the 298 names, where chance predicts about 258. Legacy BIOS: for an MBR disk whose partition 1 starts at sector 2048, what grub-install writes is the same bytes on every card, so the boot code was built once on Alpine, kept in the repository (core.img 154,511 bytes, 302 sectors, in a gap of 2,047), and is written by dd; biosboot refuses a disk with no 0x55AA, a short gap or GPT, and the disk layer's self-test passes 61 checks. SeaBIOS in QEMU booted a fresh card as a USB stick to Copal's login prompt. On Paul's legacy PC the first install failed three ways (a UEFI-only disk, a login shell that was not there, a stick macOS would not let go); each was fixed, and the PC installed to sda and started from it. The first login: a starter overlay says the machine is not set up yet and what to run, at every login until the install is done. The same stick now also offers netboot.xyz 3.0.3, a rescue system, and Ubuntu 24.04 and 26.04 network installs for a CUDA machine.

!html(copal-legacy-bios/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later work kept this report's findings and built on them. The same day, three Copal reports took up its threads: *Two Machines Called Saskatchewan* renamed, as columbia, a machine installed from a card written before the hostname fix of Section III.A; *The Console on a Screen That Is Not There* followed the install of Section VIII on an Acer Aspire 5750G, booted by legacy BIOS, whose console was drawn on a VGA port with no screen, so it was reached over SSH; and *Writing a Card from Linux* found a third cause beside the two of Section X, item 9: cp -Rp exits 1 after copying everything, because FAT cannot store the setgid bit. On 27 and 28 October, orrery's *A CUDA Node for the Fleet* installed Ubuntu 24.04.5 on calber's GTX 1080 Ti from a Copal stick's "Install Ubuntu 24.04 LTS Server (network)" entry, and kept Ubuntu's 580-server driver, with CUDA 12.9. On 29 October, *Two Copal Machines Join the Fleet* listed nasser, the name the legacy PC took in Section VIII, among the fleet's Copal machines. On 4 November, *An Old Server, Warm Again* booted a Supermicro X8DT3-LN4F, whose firmware has no UEFI, from a stick make sd-pc wrote with this boot code. On 4 December, *Alpine CUDA Mode* ran CUDA 12.9 under Copal's Alpine on saskatchewan's RTX 4060 Ti, with Ubuntu's glibc in a sandbox, so the card Section VIII sent to Ubuntu 26.04 stayed on Copal; the Pascal cards stay on Ubuntu. And on copal's main branch (5 December), stage 1 keeps the hostname of any machine set up before, whatever the card says; until 1 December it did so only over a card saying random. Copal's backlog still lists the hybrid ISO (B-03) and shellcheck over the changed scripts (B-04) as open.

<!-- /form:update -->

**Abstract.** Three changes to how a Copal card is written, each with its cause:

1. **The hostname.** Four machines in a row were called `saskatchewan`. The
   random picker was uniform and correct; it never ran. `make answers` saved
   the first river it offered into `answers.txt`, every later run offered the
   saved name back, and the name was fixed on the card at write time, so one
   card named every machine installed from it alike. The hostname is now
   `random` unless a name is typed: stage 1 draws a river from `waters.txt` on
   the card, on the machine, with `/dev/urandom`.
2. **Legacy BIOS.** Copal was UEFI-only, for a stated reason: a BIOS boot needs
   boot code written into sector 0 and the sectors before partition 1, and the
   tools that write it are Linux tools, while cards are written on a Mac. But
   for an MBR disk whose partition 1 starts at sector 2048, what `grub-install`
   writes is the same bytes on every card. They are now built once on Alpine
   (`tools/grub-bios-build.sh`), kept in `vendor/grub-i386-pc/`, and written by
   `dd` (`copal-disk.sh biosboot`). One PC card now boots both ways.
3. **The first login.** A fresh card booted to Alpine's stock "Welcome to
   Alpine!". It now carries a starter overlay, `copal-first.apkovl.tar.gz`,
   whose `/etc/issue` says to log in as root and whose login message says to
   look at `answers.txt` and run `copal-init.sh`; after stage 1 the same
   message says how to carry on, at every login until the install is done.

<!-- form:g1 -->

!html(copal-legacy-bios/form/g1.html)

<!-- /form:g1 -->

Tested in QEMU on the Mac: SeaBIOS (a legacy BIOS) boots a freshly written
card as a USB stick through the new boot code to Copal's login prompt, with
the new message. The results are in section IV.

<!-- form:g2 -->

!html(copal-legacy-bios/form/g2.html)

<!-- /form:g2 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** When a computer wakes up, it needs a little program to start it, and it looks for one on the stick. Newer computers look for it as a file, like a book on a shelf. Older ones only read the very first page of the stick and do whatever it says. Copal's sticks had only the book on the shelf, so the old computers found nothing. Now the first page has starting words too, the same words on every stick, so the Mac can copy them on without any new tools, and one stick starts both kinds of computer. There was a second problem: every new computer got the same name, because the name was written on the stick once. Now each computer picks its own river's name when it starts. And the first screen now says what to do next. (Figs. P1 and P2.)

!html(copal-legacy-bios/form/pass1.html)

**For everyone.** A Copal card is a USB stick, written on Paul's Mac, that installs Copal on a PC. A PC's firmware starts it in one of two ways: UEFI opens a file on the stick, while an older legacy BIOS runs the code in the stick's first sector. Copal wrote only the file, because the tools that write the BIOS code run on Linux. But on every card Copal writes, the first partition starts in the same place, so the BIOS code is the same bytes every time: they were built once on saskatchewan, an Alpine machine, and are copied onto each card by the Mac with dd. An emulated legacy BIOS booted a fresh card to the login, and Paul's legacy PC installed from one. The hostname, once fixed on the card, is now drawn from a list of rivers by each machine as it installs, and the first login says what to do. (Figs. P3 and P4.)

!html(copal-legacy-bios/form/pass2.html)

**For the engineer.** Sector 0 holds boot.img's 440 bytes, then the disk's own signature and partition table. boot.img loads core.img from sector 1; core.img's first sector ends in a blocklist, start 2 and length 301; its prefix names partition 1 of whichever disk booted, with no UUID. With partition 1 at sector 2048, the gap is G = 2048 − 1 = 2047 sectors, and core.img needs n = B ÷ 512, rounded up, where B = 154,511 bytes is its size: n = 302 ≤ G, the same bytes on every card. biosboot keeps the disk's bytes 440 to 511, sets partition 1 active, and writes core.img first. The hostname is line i = (r mod N) + 1 of the pool, where N = 298 names and r is 16 random bits, drawn again while r ≥ 65,262, the largest multiple of N in 16 bits. After k draws, E = N(1 − (1 − 1/N)^k) names are expected: 258 at k = 600; 254 were seen. (Figs. P5 and P6.)

!html(copal-legacy-bios/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-legacy-bios/form/map1.html)

<!-- /form:map1 -->

1. Find why the random hostname kept coming out the same, and make it change
   on every install.
2. Boot a Copal USB stick on a PC set to legacy (CSM, MBR) boot, written on the
   Mac as before, with no Linux tool on the Mac.
3. Make the first login, and every login until the install finishes, say what
   to do next.

<!-- form:s1 -->

!html(copal-legacy-bios/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-legacy-bios/form/map2.html)

<!-- /form:map2 -->

| Item | Detail |
| --- | --- |
| Writing machine | Apple M1 Mac, macOS (Darwin 25.6), the repository at `164ebd5` plus this work |
| Alpine machine | `saskatchewan`, a Copal (Alpine 3.24.3) x86_64 PC, used as an ordinary user, nothing installed |
| GRUB | Alpine `grub` and `grub-bios` 2.14-r0, fetched with `apk fetch`, run from the unpacked package |
| Emulator | QEMU (Homebrew) `qemu-system-x86_64`: `-machine pc` with its default SeaBIOS for legacy; `-machine q35` with `edk2-x86_64-code.fd` for UEFI |
| Test images | `build/copal-pc.img` from 10 September (a copy); a fresh `./copal build pc --auto` image |
| Alpine initramfs source | `/usr/share/mkinitfs/initramfs-init` on saskatchewan, read for the overlay rules |

<!-- form:s2 -->

!html(copal-legacy-bios/form/s2.html)

<!-- /form:s2 -->

## III. Techniques

<!-- form:map3 -->

!html(copal-legacy-bios/form/map3.html)

<!-- /form:map3 -->

<!-- form:s3 -->

!html(copal-legacy-bios/form/s3.html)

<!-- /form:s3 -->

### A. Finding why the hostname never changed

The pool and the picker were read first (`copal-prep.sh`, `hostname_pool` and
`random_hostname`): 298 names, `$RANDOM` with the short tail rejected, so the
pick is uniform. That ruled out the picker and pointed at its callers:

<!-- form:s4 -->

!html(copal-legacy-bios/form/s4.html)

<!-- /form:s4 -->

- `copal-prep.sh` takes `CFG_HOSTNAME` from `COPAL_HOSTNAME` in `answers.txt`
  before falling back to `random_hostname`, and `answers.txt` held
  `COPAL_HOSTNAME='saskatchewan'`.
- `tools/copal-answers.sh` offered `${COPAL_HOSTNAME:-$(random_hostname)}`,
  and its own note said why the name stuck: "Once answers.txt exists its own
  hostname is the default, not a new one."
- The name went onto the card as `HOSTNAMEOPTS="-n saskatchewan"` in the
  card's `answers.txt`, which setup-alpine reads on the machine. So even a new
  draw per card would give every machine installed from one card the same
  name.

<!-- form:g3 -->

!html(copal-legacy-bios/form/g3.html)

<!-- /form:g3 -->

**The fix moves the draw to where the install happens.**

<!-- form:g4 -->

!html(copal-legacy-bios/form/g4.html)

<!-- /form:g4 -->

| Where | Before | After |
| --- | --- | --- |
| `make answers` | offers a drawn river, saves it | offers `random`, saves `random` unless a name is typed |
| `copal-prep.sh` | writes the name into the card's `answers.txt` | for `random` (or unset) writes `COPAL_RANDOM_WATER` there, and the 298 names to `waters.txt` |
| stage 1, on the machine | setup-alpine reads the card's file | `setup_answers` draws a river, writes a copy in `/tmp` with it filled in, and setup-alpine reads the copy; the card keeps saying `random` |
| a machine set up before | — | keeps its own hostname when stage 1 is re-run |
| a fleet card | `fleet-NN` | unchanged |

The draw (`draw_water`): 16 bits from `/dev/urandom` with `od`, the tail that
would favor the front of the list drawn again, the line picked with `sed`.
No pool on the card (an older card) gives `copal-XXXX`. Busybox has every
tool it uses.

<!-- form:g5 -->

!html(copal-legacy-bios/form/g5.html)

<!-- /form:g5 -->

**Tested** in a shell harness on the Mac with the real pool: four runs of
`setup_answers` gave `zapata`, `winnebago`, `columbia`, `xingu`; 600 draws
covered 254 of the 298 names (chance predicts about 258); an empty pool and a
missing pool both gave `copal-XXXX`; the card's `answers.txt` still read
`COPAL_RANDOM_WATER` afterwards. The harness also caught a bug before it
shipped: `grep -c . file || echo 0` prints `0` twice on an empty file, since
`grep -c` prints the count *and* fails.

<!-- form:g6 -->

!html(copal-legacy-bios/form/g6.html)

<!-- /form:g6 -->

Paul's own `answers.txt` was changed to `COPAL_HOSTNAME='random'` (it is
gitignored).

<!-- form:g7 -->

!html(copal-legacy-bios/form/g7.html)

<!-- /form:g7 -->

### B. Legacy BIOS boot, written from a Mac

**1. What a BIOS needs.** A BIOS loads sector 0 and runs its first 440 bytes.
GRUB's `boot.img` fits there; it loads `core.img` from the sectors between the
partition table and partition 1 (the "MBR gap"), and `core.img` reads
`grub.cfg` from a filesystem. On an MBR disk, `grub-install` does exactly two
writes: `boot.img` into sector 0 (keeping the partition table), and `core.img`
from sector 1 onward.

<!-- form:s5 -->

!html(copal-legacy-bios/form/s5.html)

<!-- /form:s5 -->

**2. Why those bytes are the same on every card.** Both layouts Copal writes,
`diskutil partitionDisk ... MBRFormat` on the Mac (read with `fdisk` from two
images it wrote) and the `sfdisk` script on Linux (which aligns to 1 MiB by
default), put partition 1 at sector 2048, leaving 2047 free sectors.
`biosboot` checks this on every card rather than trusting it. The bytes were then read out of the files:

<!-- form:g8 -->

!html(copal-legacy-bios/form/g8.html)

<!-- /form:g8 -->

| Field | Where | Value as built | What it means |
| --- | --- | --- | --- |
| kernel sector | `boot.img` 0x5C, 8 bytes | 1 | load `core.img` from sector 1 |
| boot drive | `boot.img` 0x64 | 0xFF | use the drive the BIOS booted from |
| drive check | `boot.img` 0x66, 2 bytes | `EB 05` (a jump) | `grub-bios-setup` writes `90 90` here for a hard disk |
| blocklist | `core.img` bytes 500 to 511 | start 2, length 301, segment 0x0820 | the rest of `core.img` is sectors 2 to 302 |

`grub-mkimage` already ends the first sector of `core.img` with the blocklist
for "embedded at sector 1". So the only patch `grub-bios-setup` would make is
the drive-check NOP, which lets a BIOS that passes a wrong drive number (some
do, for USB) still boot. The prefix is built in as `(,msdos1)/boot/grub`:
partition 1 of whichever disk the BIOS booted, with no UUID and no label, so
one `core.img` serves every card.

<!-- form:g9 -->

!html(copal-legacy-bios/form/g9.html)

<!-- /form:g9 -->

<!-- form:b1 -->

!html(copal-legacy-bios/form/b1.html)

<!-- /form:b1 -->

**3. Building them without installing anything.** On saskatchewan, as an
ordinary user: `apk fetch grub grub-bios` downloads the packages without
installing them, `tar -xzf` unpacks each `.apk` (gzipped tar segments; the
signature segment's complaint is harmless), and `grub-mkimage` runs from the
unpacked tree (`ldd` showed its libraries already present). Every module
`grub.cfg` needs is built into `core.img` (`biosdisk part_msdos fat normal
linux echo test search search_label search_fs_uuid configfile ls minicmd cat
halt reboot`, 152,900 bytes, 299 sectors; with `linux16` and `search_fs_file` added for the network boot entry, 154,511 bytes, 302 sectors), because the card carries no
`i386-pc/` module directory. `tools/grub-bios-build.sh` does all of this and
checks the two facts above, so a GRUB that ever changes them fails at build
time instead of at a black screen.

<!-- form:g10 -->

!html(copal-legacy-bios/form/g10.html)

<!-- /form:g10 -->

**Not taken:** `grub-bios-setup` on a disk image file. GRUB 2.14 guesses the
root device from the directory holding `core.img`, found the Alpine
machine's own NVMe partition, and failed; 2.14 has no option to name it. A
loop device would work but needs root on the census machine. Reading the
format and writing the bytes was smaller, and every byte is checked.

<!-- form:g11 -->

!html(copal-legacy-bios/form/g11.html)

<!-- /form:g11 -->

<!-- form:b2 -->

!html(copal-legacy-bios/form/b2.html)

<!-- /form:b2 -->

**4. Writing them: `copal-disk.sh biosboot DISK DIR`.** A new verb in the disk
layer, with both backends, so the self-test's totality check covers it (61
checks pass). It is host-independent; each backend only names the raw device
(`/dev/rdiskN` on macOS, `/dev/sdX` on Linux). In order, it:

<!-- form:g12 -->

!html(copal-legacy-bios/form/g12.html)

<!-- /form:g12 -->

1. reads sector 0 and refuses a disk with no `0x55AA` signature;
2. reads partition 1's start (offset 454) and refuses if it is not past
   `core.img` (an old 63-sector layout);
3. builds the new sector 0: `boot.img`'s first 440 bytes, then the disk's own
   bytes 440 to 511 (disk signature and partition table), the drive-check NOP,
   and partition 1 marked active (0x80 at 446, the other three cleared);
4. writes `core.img`, padded to whole sectors (a raw device refuses part of
   one), from sector 1, then the new sector 0.

<!-- form:g13 -->

!html(copal-legacy-bios/form/g13.html)

<!-- /form:g13 -->

The active flag is set here, not by the existing `bootflag` verb, because
`bootflag`'s macOS form is `fdisk -e` behind sudo, which rewrites sector 0
itself; and the write is placed after the build's boot-flag step for the same
reason. Some BIOSes will not offer a USB stick with no active partition;
UEFI ignores the flag.

<!-- form:g14 -->

!html(copal-legacy-bios/form/g14.html)

<!-- /form:g14 -->

<!-- form:b3 -->

!html(copal-legacy-bios/form/b3.html)

<!-- /form:b3 -->

Two details came from testing: *[Correction, 8 December 2026: The list below has three items, not two.]*

- The first write to sector 0 of a just-attached image was refused once and
  accepted at once when repeated; macOS's Disk Arbitration was still probing
  the disk. Each write is tried five times, a second apart.
- **On the first real stick, every write to sector 0 was refused.** `make
  sd-pc` printed `could not write the boot sector to /dev/rdisk4`, and `mount`
  showed both partitions back under `/Volumes` (FSKit, macOS's FAT driver
  on this Mac): Disk Arbitration mounts them again within seconds of an
  unmount, and macOS refuses a write to the partition table of a disk with a
  partition mounted. Sectors 1 onward are not refused, so `core.img` was
  written and sector 0 was not. Each try now unmounts the whole disk
  immediately before it writes, and a refusal prints `dd`'s own message.
  Tested on an image with both volumes mounted on purpose: written, p1
  active. (The QEMU image builds had not shown it: an attached image is not
  remounted the same way.)
- An image attached by the user has a device node the user can write, so
  `dd` runs without sudo when the device is writable and through `priv` when
  it is not (a real card). That keeps `./copal build --auto`, which has no
  sudo password, able to write the boot code.

<!-- form:g15 -->

!html(copal-legacy-bios/form/g15.html)

<!-- /form:g15 -->

**5. Testing without the target PC.** QEMU's `-machine pc` firmware is
SeaBIOS, a legacy BIOS, and `-device qemu-xhci -device usb-storage` presents
the image as a USB stick, as on the target. `-snapshot` keeps the image
unchanged. With no display (`-display none`), screens were taken through the
QEMU monitor on a Unix socket (`screendump`, a PPM, converted with `sips`),
and keys sent the same way (`sendkey`).

<!-- form:g16 -->

!html(copal-legacy-bios/form/g16.html)

<!-- /form:g16 -->

A control isolates what is new: the same image under UEFI (`-machine q35`
with EDK2). On the 10 September image both stopped at the same line,
`Mounting boot media: failed`, so that stop was not the BIOS path. It is
fault 4 of `pc-install-lab-report.md` (the netboot initramfs has no
`sd_mod`), fixed after that image was built; a fresh image was built for the
real test (section IV).

<!-- form:g17 -->

!html(copal-legacy-bios/form/g17.html)

<!-- /form:g17 -->

### C. The first login's message

**1. Where the message can live.** A fresh card has no saved configuration
(apkovl), so the machine boots a stock Alpine root and nothing Copal writes
into `/etc` exists yet. Alpine's initramfs unpacks an apkovl from the boot
medium over `/` at boot, so the message travels as one:
`copal-first.apkovl.tar.gz`, written by `copal-prep.sh`, owned by root
(`tar --uid 0 --gid 0`), with no macOS metadata (`COPYFILE_DISABLE=1`).

<!-- form:s6 -->

!html(copal-legacy-bios/form/s6.html)

<!-- /form:s6 -->

| File | Shown | Says |
| --- | --- | --- |
| `etc/issue` | before the login prompt | not set up yet; log in as root, no password until setup |
| `etc/motd` | after login | a one-line Copal banner |
| `etc/profile.d/copal-setup.sh` | after login, every login | before stage 1: look at `answers.txt` (`less /media/usb/answers.txt`), then `sh /media/usb/copal-init.sh`; after stage 1: how to carry on (`doas` for the user); silent while the auto-resume block in `.profile` is doing the same job |
| `etc/.default_boot_services` | — | empty; see below |

The path is not written in: the script finds the medium (`/boot` after stage
3, `/media/*` before) by the `copal-init.sh` on it, so the same message is
right on a stick (`/media/usb`), an SD card and an installed disk.

<!-- form:g18 -->

!html(copal-legacy-bios/form/g18.html)

<!-- /form:g18 -->

<!-- form:b4 -->

!html(copal-legacy-bios/form/b4.html)

<!-- /form:b4 -->

**2. Two rules from Alpine's initramfs source**, read on saskatchewan
(`/usr/share/mkinitfs/initramfs-init`, mkinitfs 3.24):

- Line 972: the default boot services (devfs, dmesg, mdev, hwdrivers,
  modloop, networking and the rest) are added only if there is no overlay
  *or* the overlay contains `etc/.default_boot_services`. An overlay without
  it boots a machine with no device manager and no network. The starter
  carries the empty file; the initramfs deletes it after use.
- Line 941: with more than one overlay on the medium it loads only the first
  it finds (`head -n 1`). So stage 1 deletes the starter before its `lbu
  commit`, or the next boot could load the starter and pass over the saved
  configuration. What the starter put in `/etc` is part of the running system
  by then, so the commit carries the message forward.

<!-- form:g19 -->

!html(copal-legacy-bios/form/g19.html)

<!-- /form:g19 -->

**3. Where it ends.** `copal-init.sh` removes `copal-setup.sh` when the menu's
next suggestion is `v` (every stage done), and `auto_finish` removes it when
an automatic install completes. `apkovl_exists` now ignores the starter, so
every check that asks "has stage 1 run?" still answers correctly.

<!-- form:g20 -->

!html(copal-legacy-bios/form/g20.html)

<!-- /form:g20 -->

## IV. Results

<!-- form:map4 -->

!html(copal-legacy-bios/form/map4.html)

<!-- /form:map4 -->

| Test | Result |
| --- | --- |
| `copal-disk.sh self-test` | 61 checks pass, 16 verbs, both backends |
| `bash -n` on `copal-prep.sh`, `copal-answers.sh`; `sh -n` on `copal-disk.sh` | pass |
| `biosboot` on a copy of the 10 September image | `core.img` read back identical; kernel sector 1, drive check `90 90`; partition table bytes unchanged |
| SeaBIOS, that image as a USB stick | GRUB ran from sector 0 and read the card's `grub.cfg`: "``Booting `Copal Linux (lts -- real hardware)'``"; the kernel and initramfs started; then `Mounting boot media: failed` |
| EDK2 (UEFI), the same image | the same stop at the same line: the old image's fault, not the BIOS path |
| hostname draw harness | a different river each run; 254 of 298 names in 600 draws; fallbacks work; the card's file unchanged |
| fresh `./copal build pc --auto` | built; `fdisk` shows partition 1 active (`*`) at 2048; `core.img` read back identical; `copal-first.apkovl.tar.gz` holds the four files, root-owned; `waters.txt` 298 lines; the card's `answers.txt` reads `COPAL_RANDOM_WATER` |
| SeaBIOS, the fresh image as a USB stick | **boots to the login prompt.** GRUB from sector 0, its menu, the kernel, "Mounting boot media" ok, modloop, mdev, hardware drivers and every default service started (so `.default_boot_services` worked), then the starter's `/etc/issue`: "Copal Linux on Alpine 6.18.35-0-lts (/dev/tty1) / Not set up yet. Log in as root -- there is no password until setup." |
| the message after logging in as root | the banner, then "Copal: this machine is not set up yet. ... Look at them first: `less /media/sda1/answers.txt` ... Then start the install (as root): `sh /media/sda1/copal-init.sh`". QEMU's initramfs mounted the stick as `/media/sda1`; on the PCs of `pc-install-lab-report.md` it was `/media/usb`, which is why the script finds the path rather than naming it. (A first run's monitor socket stopped answering after the key presses; the second, sending every command over one connection, worked.) |

<!-- form:s7 -->

!html(copal-legacy-bios/form/s7.html)

<!-- /form:s7 -->

`shellcheck` was not run: it is not installed on this Mac (`make shell-lint`
needs it).

<!-- form:g21 -->

!html(copal-legacy-bios/form/g21.html)

<!-- /form:g21 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-legacy-bios/form/map5.html)

<!-- /form:map5 -->

**What "legacy" covers so far.** The stick boots under a BIOS. Installing to
the PC's internal disk on a BIOS machine does not yet: stage 3
(`prepare_root_disk`) lays out GPT with an EFI partition and puts GRUB at
`\EFI\BOOT\`, which a BIOS cannot run. The installer already detects the
firmware (`firmware_mode`). On a BIOS machine it should lay the disk out as
MBR (or add the 1 MiB `bios_grub` partition GPT needs) and run `grub-install
--target=i386-pc`, which is easy there because stage 3 runs on Linux. Until
then, a BIOS machine runs Copal from the stick, diskless, which is how the Pi
runs it.

<!-- form:s8 -->

!html(copal-legacy-bios/form/s8.html)

<!-- /form:s8 -->

**A DVD.** A hybrid ISO (El Torito for BIOS and UEFI, and an MBR so the same
file copied to a stick boots) is how Alpine ships its own; `xorriso` builds
one, on the Mac or on Copal. A DVD is read-only, so `lbu commit` cannot save
the configuration to it: it would be an installer or a live disc, saving to a
stick or a disk.

<!-- form:g22 -->

!html(copal-legacy-bios/form/g22.html)

<!-- /form:g22 -->

**The GPL.** `vendor/grub-i386-pc/` is the first GRUB code kept in the
repository; the UEFI GRUB is still taken from Alpine's ISO at build time.
`SOURCE` names the Alpine packages and their corresponding source. If the
project would rather keep no GPL binaries, the alternative is to run
`tools/grub-bios-build.sh` on a Copal machine or the VM at build time.

<!-- form:g23 -->

!html(copal-legacy-bios/form/g23.html)

<!-- /form:g23 -->

**Why not syslinux.** Alpine's own ISO boots BIOS through isolinux. Copal
already reads one `grub.cfg` for UEFI; a second boot loader with a second
configuration is two menus to keep in step. GRUB for both keeps one.

<!-- form:g24 -->

!html(copal-legacy-bios/form/g24.html)

<!-- /form:g24 -->

## VI. Verifying a written stick, and adding the boot code to one

<!-- form:map6 -->

!html(copal-legacy-bios/form/map6.html)

<!-- /form:map6 -->

A stick written before this change, or one whose sector-0 write was refused
(section III.B.4), needs only the boot code, not a rewrite. From the
repository, with the stick in (find its `diskN` with `diskutil list external
physical`; on 27 October it was `disk4`, "MKNUFDVP64GB", partitions
`COPALBOOT` and `COPALROOT`):

<!-- form:s9 -->

!html(copal-legacy-bios/form/s9.html)

<!-- /form:s9 -->

```
sh tools/copal-disk.sh biosboot disk4 vendor/grub-i386-pc
```

It asks for the sudo password unless sudo is cached, and prints nothing when
it succeeds. Then three checks, each read without changing anything. Raw
reads of a real disk need sudo (`fdisk /dev/disk4` alone answers
"Permission denied"); an image file does not.

<!-- form:g25 -->

!html(copal-legacy-bios/form/g25.html)

<!-- /form:g25 -->

<!-- form:b5 -->

!html(copal-legacy-bios/form/b5.html)

<!-- /form:b5 -->

| Check | Command | Expect | What it proves |
| --- | --- | --- | --- |
| partition 1 active, at 2048 | `sudo fdisk /dev/disk4 \| sed -n 6p` | `*1: 0B ... [      2048 - ...] Win95 FAT-32` | the `*` is set only by `biosboot` (or `bootflag`); 2048 leaves room for GRUB |
| GRUB's boot code in sector 0 | `sudo dd if=/dev/rdisk4 bs=512 count=1 2>/dev/null \| od -An -tx1 -j 92 -N 12` | `01 00 00 00 00 00 00 00 ff fa 90 90` | `01`: load the core from sector 1; `ff`: use the BIOS's drive; `90 90`: the drive-check patch |
| GRUB's core after it | `sudo dd if=/dev/rdisk4 bs=512 skip=1 count=302 2>/dev/null \| head -c 154511 \| cmp - vendor/grub-i386-pc/core.img && echo core ok` (the sizes of the current `core.img`; `biosboot-check` works them out itself) | `core ok` | sectors 1 to 302 hold exactly the built `core.img` |

A sector 0 with no GRUB code reads all zeros in the second check (a fresh
`diskutil` MBR) or other bytes (another boot loader). Then `diskutil eject
disk4` before unplugging it.

<!-- form:g26 -->

!html(copal-legacy-bios/form/g26.html)

<!-- /form:g26 -->

Confirmed on Paul's stick, 27 October: `biosboot` silent, then `*1: 0B ...
[      2048 -    7812504] Win95 FAT-32`. *[Correction, 8 December 2026: Section IX's map gives partition 1 as 4 GiB, which is 8,388,608 sectors of 512 bytes. This line gives it at most 7,812,504 sectors, 4,000,002,048 bytes: 4.0 GB, or 3.73 GiB.]*

<!-- form:g27 -->

!html(copal-legacy-bios/form/g27.html)

<!-- /form:g27 -->

## VII. MBR and GPT

<!-- form:map7 -->

!html(copal-legacy-bios/form/map7.html)

<!-- /form:map7 -->

**The boot code is for MBR disks only, and `biosboot` refuses a GPT disk by
name.** On GPT, sector 0 is only a protective MBR, one entry of type `0xEE`
covering the disk, and sectors 1 to 33 hold the GPT header and partition
table: exactly where `core.img` goes. Writing it there would destroy the
partition table. `biosboot` reads the first entry's type and stops:
"is a GPT disk; this boot code is for MBR disks only". Tested on a GPT image
made by `diskutil partitionDisk ... GPT`: refused, exit 2, nothing written.
(Before this check, the start-sector check already refused it, as "partition
1 starts at sector 1", but did not say why.)

<!-- form:s10 -->

!html(copal-legacy-bios/form/s10.html)

<!-- /form:s10 -->

BIOS boot from GPT is possible, and is what Linux installers do: a 1 MiB
"BIOS boot partition" (type `21686148-6E49-6F68-744E-656564454649`) holds
`core.img`, and `grub-install` writes its blocklist to point there. The
images in `vendor/grub-i386-pc/` always load from sector 2, so they cannot.

<!-- form:g28 -->

!html(copal-legacy-bios/form/g28.html)

<!-- /form:g28 -->

<!-- form:b6 -->

!html(copal-legacy-bios/form/b6.html)

<!-- /form:b6 -->

| Disk | UEFI | Legacy BIOS |
| --- | --- | --- |
| Copal card or stick (MBR, written by `copal-prep.sh`) | yes | yes, with `biosboot` |
| GPT disk | yes | no: needs a `bios_grub` partition and `grub-install` on Linux |
| a PC's own disk after stage 3 (GPT today) | yes | not yet (open item 1) |

So every card Copal writes boots both ways. When stage 3 learns to install
for a BIOS machine (section V), it will run on Linux and can use
`grub-install --target=i386-pc` directly: MBR for a BIOS-only machine, or GPT
with a `bios_grub` partition.

<!-- form:g29 -->

!html(copal-legacy-bios/form/g29.html)

<!-- /form:g29 -->

## VIII. The first test on the legacy PC, and stage 3 for a BIOS machine

<!-- form:map8 -->

!html(copal-legacy-bios/form/map8.html)

<!-- /form:map8 -->

**What happened (27 October, Paul's legacy PC, the stick from section VI).**
The stick booted under the BIOS, the hostname was drawn (`frome`, one of the
298), stage 1 ran, and the install was pointed at the PC's own disk (`sda`).
Stage 3 rebooted, and the PC said "No bootable device -- insert boot disk and
press any key". It then fell back to the stick, which booted, and every login
(root and `user`) ended in `login: can't execute '/bin/bash': No such file or
directory`, back at the prompt, which still said "Not set up yet".

<!-- form:s11 -->

!html(copal-legacy-bios/form/s11.html)

<!-- /form:s11 -->

**Three causes.**

1. **Stage 3 wrote a UEFI-only disk.** `prepare_root_disk` laid out GPT with
   an EFI partition and GRUB at `\EFI\BOOT\`; a BIOS runs sector 0, which
   held nothing. This was open item 1 of this report, met on the first try.
2. **A diskless boot after stage 1 cannot log in.** Stage 1 switches root and
   the user to `/bin/bash`, which exists only as a package installed into RAM.
   A diskless boot reinstalls the saved package list from the boot medium,
   and bash was not among what it could reach (the apk cache is on the
   stick's p2, which the initramfs does not mount), so `/etc/passwd` named a
   shell that was not there. The UEFI path never boots diskless after stage
   1 (stage 3 reboots into the installed disk, which has bash), which is why
   it has not been seen. Not changed here, so as not to change the UEFI path;
   open item 5.
3. **`/etc/issue` was never put back.** The starter's "Not set up yet" was
   committed by stage 1 with the rest of `/etc`.

<!-- form:g30 -->

!html(copal-legacy-bios/form/g30.html)

<!-- /form:g30 -->

<!-- form:b7 -->

!html(copal-legacy-bios/form/b7.html)

<!-- /form:b7 -->

**The fixes, each only on a machine booted in legacy BIOS** (`firmware_mode`
reads `/sys/firmware/efi`); a UEFI machine takes exactly the path it took
before:

<!-- form:g31 -->

!html(copal-legacy-bios/form/g31.html)

<!-- /form:g31 -->

| Where | UEFI (unchanged) | Legacy BIOS (new) |
| --- | --- | --- |
| `prepare_root_disk` | GPT: 2 GiB EFI, the rest ext4 | MBR: 2 GiB FAT32 (`0x0C`), active, at 2048; the rest ext4 (`0x83`) |
| stage 3, after `grub.cfg` | nothing more | `copal-disk.sh biosboot` writes the card's GRUB boot code to the new disk; dies, leaving the stick bootable, if it cannot |
| the card | — | carries the boot code as files (`boot/grub/bios/`) and `tools/copal-disk.sh` |

The same `core.img` serves the installed disk: its prefix is
`(,msdos1)/boot/grub` on whichever disk the BIOS started, and stage 3 copies
the stick's p1 onto the new p1 and rewrites `boot/grub/grub.cfg` there, so
the BIOS-booted GRUB reads the installed system's menu.

<!-- form:g32 -->

!html(copal-legacy-bios/form/g32.html)

<!-- /form:g32 -->

On Linux, `biosboot` writes sector 0 with the disk's partitions mounted
(Linux allows it, and stage 3 has the new disk mounted at `/mnt`), so the
unmount before each try is macOS's alone (`macos_biosboot_quiesce`).

<!-- form:g33 -->

!html(copal-legacy-bios/form/g33.html)

<!-- /form:g33 -->

Stage 1 now writes a plain `/etc/issue` ("Copal Linux on Alpine \r (\l)")
before its commit when the starter's is still there.

<!-- form:g34 -->

!html(copal-legacy-bios/form/g34.html)

<!-- /form:g34 -->

<!-- form:b8 -->

!html(copal-legacy-bios/form/b8.html)

<!-- /form:b8 -->

**Tested on saskatchewan, under busybox `sh`** (what runs on the target):
`sfdisk` with the BIOS script on a 3 GiB image gave `t.img1 * 2048 ... c W95
FAT32 (LBA)` and `t.img2 ... 83 Linux`; `shared_biosboot` with the Linux
backend wrote it, `od` read `01 00 00 00 00 00 00 00 ff fa 90 90`, `core.img`
compared equal, and the partition table was unchanged. Not yet tested: a
whole stage 3 on a BIOS machine, which is the next test on the PC.

<!-- form:g35 -->

!html(copal-legacy-bios/form/g35.html)

<!-- /form:g35 -->

**To recover the PC as it is now.** The stick cannot log in (cause 2) and
the disk will not start (cause 1). Rewrite the stick from this commit (`make
sd-pc`) and run the install again, choosing `sda` as before; stage 3 wipes
and lays out `sda` again, MBR this time.

<!-- form:g36 -->

!html(copal-legacy-bios/form/g36.html)

<!-- /form:g36 -->

### The rewrite that came out UEFI only

The stick rewritten for the second try did not boot the legacy PC. `make
sd-pc` had ended in `Unmount of disk4 failed: at least one volume could not be
unmounted` and `make: *** [sd-pc] Error 1`, and its boot-flag step took 45
seconds where it had taken 2. Something on the Mac held a file open on the new
volumes (Spotlight indexing them, or a Finder window). A plain `diskutil
unmountDisk` gives up then, so each of `biosboot`'s five writes to sector 0 was
refused, and the build went on with one warning that scrolled past: a stick
that boots UEFI only.

<!-- form:s12 -->

!html(copal-legacy-bios/form/s12.html)

<!-- /form:s12 -->

Reproduced on an image, with both volumes mounted and `tail -f` holding a file
on the boot partition open: `diskutil unmountDisk` refused ("Dissenter parent
... /bin/zsh"), and the check below said "sector 0 does not hold GRUB's BIOS
boot code".

<!-- form:g37 -->

!html(copal-legacy-bios/form/g37.html)

<!-- /form:g37 -->

<!-- form:b9 -->

!html(copal-legacy-bios/form/b9.html)

<!-- /form:b9 -->

Three changes, each tested on that image: *[Correction, 8 December 2026: The table below has four rows of changes, not three: the forced unmount in biosboot, the new biosboot-check verb, the build's verify step, and eject's forced unmount.]*

| Change | Result |
| --- | --- |
| `biosboot` on macOS unmounts with `diskutil unmountDisk force` before each write (the build owns the disk then) | written with the file still held open |
| a new verb, `copal-disk.sh biosboot-check DISK DIR`: the boot sector's bytes 92 to 103, partition 1 active, `core.img` in sectors 1 on; says which is missing, exit 0 only if all are there | rc 1 before the write, 0 after |
| the build's verify step runs the check, writes again if it fails, and prints a boxed "THIS CARD BOOTS UEFI ONLY" with the commands if it still fails | — |
| `eject` on macOS falls back to a forced unmount after the flush | "Disk /dev/disk4 ejected" with the file still open |

To check any stick by hand, from the repository (sudo on a real card):

```
sh tools/copal-disk.sh biosboot-check disk4 vendor/grub-i386-pc && echo ok
```

### The installed disk boots

With a new stick, the legacy PC installed to `sda` and, after stage 3's
reboot with the stick out, **started from `sda`**: GRUB from the disk's sector
0, the installed kernel, OpenRC, the hostname, networking. The BIOS path is
whole.

<!-- form:s13 -->

!html(copal-legacy-bios/form/s13.html)

<!-- /form:s13 -->

One error on the way: `fsck.ext4: Unable to resolve 'UUID=1a4cef2b-...'` and
`mount: mounting UUID=1a4cef2b-... on /media/sdb2 failed`, "Some local
filesystem failed to mount". `/media/sdb2` is the stick's p2, the apk cache
of stage 2, by the device name the stick had when stage 2 wrote the line.
Stage 3 removes that line by the name the stick has in its own boot
(`P2MNT`), and USB device names are not stable across boots, so a line
written as `sdb2` survives a stage 3 that sees `sda2`. The boot carries on;
only the cache mount fails.

<!-- form:g38 -->

!html(copal-legacy-bios/form/g38.html)

<!-- /form:g38 -->

The fix is by place, not by name: stage 3 now drops every line of the new
`/etc/fstab` that mounts something under `/media/` automatically (the
installed system mounts nothing from the stick), keeping `noauto` lines such
as Alpine's `/dev/usbdisk /media/usb`. Checked on a sample fstab: the cache
line dropped and said so; root, `/boot`, the `noauto` line, a comment and
`tmpfs` kept. This applies to UEFI installs too, where it changes nothing
when the name matched, which it always had.

<!-- form:g39 -->

!html(copal-legacy-bios/form/g39.html)

<!-- /form:g39 -->

On the PC as installed: `sed -i '\|/media/sdb2|d' /etc/fstab` as root, then
reboot.

<!-- form:g40 -->

!html(copal-legacy-bios/form/g40.html)

<!-- /form:g40 -->

### One stick for many computers, and a menu that reaches both

Booted again after the install, the stick misbehaved: it still carried the
first computer's saved configuration (its hostname, the fstab line for its
cache, root's shell), so on the next computer it booted as the last one.
Paul's requirement: the same stick installs the next computer, both menus
reach both systems, and the install says plainly what to do with the boot
order and the stick.

<!-- form:s14 -->

!html(copal-legacy-bios/form/s14.html)

<!-- /form:s14 -->

<!-- form:b10 -->

!html(copal-legacy-bios/form/b10.html)

<!-- /form:b10 -->

| Change | Where |
| --- | --- |
| **The stick's menu** has "Copal installed on this computer's disk": `search --file /copal-installed`, then that disk's own `grub.cfg`; if none, a line says so and the menu returns | `copal-prep.sh`, PC `grub.cfg` |
| **The installed disk's menu** has "Copal live, from a USB stick (if one is in)": `search --file /copal-stick`, then the stick's menu | stage 3's `grub.cfg` |
| **The markers:** every stick carries `/copal-stick`; stage 3 removes it from the disk's copy of p1 and writes `/copal-installed` (hostname, disk, date) there | `copal-prep.sh`, stage 3 |
| **The stick is reset** after an install to a disk: the saved configuration, `copal-auto`, `copal-profile`, `copal-timings` and `copal.log` go (all copied to the disk first), and the starter comes back from a spare (`boot/copal-starter.tar.gz`, a name the initramfs does not load). The git identity and repository list stay, being the person's; the hostname is drawn again on the next computer | stage 3 |
| **A box at the end of stage 3:** remove the stick when the screen goes dark; if the computer still starts from the stick or finds no disk, put the disk first in the boot order, in UEFI or BIOS words to match the machine | stage 3 |

Not reset when root went onto the stick itself: then the stick is the
computer.

<!-- form:g41 -->

!html(copal-legacy-bios/form/g41.html)

<!-- /form:g41 -->

**Tested in QEMU under SeaBIOS** with a fresh stick image and a second disk
standing for an installed one (`/copal-installed`, and a `grub.cfg` with one
entry, "THIS IS THE INSTALLED DISK MENU"): the stick's menu listed the new
entry second; choosing it showed the other disk's menu, with "ESC to return
to previous menu". The UEFI GRUB the cards carry has `search`,
`search_fs_file` and `configfile` (read from the binary). Not yet tested: the
reset itself, which runs at the end of a real stage 3.

<!-- form:g42 -->

!html(copal-legacy-bios/form/g42.html)

<!-- /form:g42 -->

### Fallbacks from the boot menu: network boot and a rescue system

Paul asked for fallback options in the boot menus: a way to format and
manage disks, installers for other systems, ideally over the network, and a
local copy for when there is no stick. The first two, built here:

<!-- form:s15 -->

!html(copal-legacy-bios/form/s15.html)

<!-- /form:s15 -->

**1. Network boot, netboot.xyz 3.0.3** (Apache-2.0), on every PC stick and
copied to every installed disk. One entry, "Network boot: netboot.xyz
(Alpine, BSD, Clonezilla, GParted ...)", starts iPXE, which takes an address
by DHCP and downloads netboot.xyz's menu: Linux and BSD network installs,
live CDs (Clonezilla, GParted, SystemRescue), utilities, an iPXE shell.

<!-- form:g43 -->

!html(copal-legacy-bios/form/g43.html)

<!-- /form:g43 -->

| Firmware | How GRUB starts it | What that needed |
| --- | --- | --- |
| legacy BIOS | `linux16 /boot/netboot/netboot.xyz.lkrn` | `linux16` (and `search_fs_file`) built into `vendor/grub-i386-pc/core.img`, rebuilt by `tools/grub-bios-build.sh`: 154,511 bytes, 302 sectors |
| UEFI | `insmod chain; chainloader /boot/netboot/netboot.xyz.efi` | Alpine's UEFI GRUB has no `chainloader` built in but loads modules from `$prefix/x86_64-efi/`; `tools/grub-efi-mods-build.sh` takes `chain.mod` and its six dependencies from the same GRUB (Alpine `grub-efi` 2.14-r0; the image's own strings name grub-2.14) into `vendor/grub-x86_64-efi/`, and the card carries them in `boot/grub/x86_64-efi/`. The UEFI boot loader itself is unchanged |

The two files are downloaded at build time, cached, and checked against the
sums the release publishes (pinned in `copal-prep.sh`); on a mismatch or no
network the card is written without the entry, and the build says so.

<!-- form:g44 -->

!html(copal-legacy-bios/form/g44.html)

<!-- /form:g44 -->

<!-- form:b11 -->

!html(copal-legacy-bios/form/b11.html)

<!-- /form:b11 -->

**2. A rescue system on the installed disk.** Stage 3 already copies the
stick's boot partition, live system included, onto the disk's. The disk's
menu now has "Copal rescue, from this disk (live, no saved settings)": that
live system with `apkovl=none`. In Alpine's initramfs (`prepare_apkovl`) a
value that is not `device:path` is taken as the overlay's path, and a path
that does not exist means no overlay, so the rescue boots a clean Alpine in
RAM, with root and no password at the console, whatever state the
installed system is in.

<!-- form:g45 -->

!html(copal-legacy-bios/form/g45.html)

<!-- /form:g45 -->

**The build's verifier caught the first card.** It reads every kernel named
in `grub.cfg` and checks it is on the card; `linux16 /boot/...` matched its
pattern for `linux` and read as a kernel called "16", and the card was
refused, correctly. The pattern now requires a space after the command and
takes `linux`, `linux16` and `chainloader` (with `sed -E`: macOS's `sed` has
no `\|` in basic expressions, and this check runs on the Mac).

<!-- form:g46 -->

!html(copal-legacy-bios/form/g46.html)

<!-- /form:g46 -->

**Tested in QEMU:**

| Test | Result |
| --- | --- |
| SeaBIOS, the stick's netboot entry, QEMU's user network | the netboot.xyz 3.0.3 menu, "next-server: 10.0.2.2", signature checks enabled |
| EDK2 (UEFI), the stick's default entry | Copal's login prompt with the first-login message; `efivarfs` mounted: the UEFI path as before |
| SeaBIOS, the stick's live system with `apkovl=none` | "Welcome to Alpine Linux 3.24": the starter overlay ignored, as the rescue entry needs |
| EDK2, the netboot entry | the stick's menu with the entry third; chosen, GRUB loaded `chain.mod` from the card and the netboot.xyz 3.0.3 menu came up ("Utilities (UEFI)", signature checks enabled) |
| SeaBIOS, `apkovl=none`, logged in as root | Alpine's own MOTD ("You can setup the system with the command: setup-alpine") and a root prompt with no password |
| the build's verifier | `grub.cfg -> /boot/netboot/netboot.xyz.efi`, `.lkrn`, both kernels ok; legacy BIOS read back ok |

### The install that nobody could log in to

With the new stick the legacy PC installed and rebooted under its new name
(`nasser`), on the network (192.168.8.121), and every login, `root` and
`user`, ended in `login: can't execute '/bin/bash': No such file or
directory`. SSH from the Mac was refused (no key installed yet), so the
machine was out of reach entirely. This was B-02 of the backlog, met again:
stage 1 wrote `/bin/bash` into `/etc/passwd` for both accounts, and the
system that booted did not have it.

<!-- form:s16 -->

!html(copal-legacy-bios/form/s16.html)

<!-- /form:s16 -->

<!-- form:b12 -->

!html(copal-legacy-bios/form/b12.html)

<!-- /form:b12 -->

**The fix makes the lockout impossible rather than unlikely.**

<!-- form:g47 -->

!html(copal-legacy-bios/form/g47.html)

<!-- /form:g47 -->

| Before | After |
| --- | --- |
| `/etc/passwd` names `/bin/bash` for root and the user | both keep `/bin/sh` (busybox, part of the base system); a machine set up before is put back |
| a missing bash: no login at all | an interactive login runs a block in `~/.profile`: `exec /bin/bash -l` if `/bin/bash` is there, so it is still bash; without it, a working sh prompt |
| — | stage 3 checks that every login shell `/etc/passwd` names on the new root exists there, and sets `/bin/sh` for any that does not |

Tested under busybox `sh` on saskatchewan: an interactive login with bash
installed ran `~/.profile` once and ended in bash 5.3.9; a non-interactive
`sh -lc` (as `ssh host command` runs) stayed in sh; with bash missing, the
login stayed in sh and worked.

<!-- form:g48 -->

!html(copal-legacy-bios/form/g48.html)

<!-- /form:g48 -->

**To recover the PC as installed:** boot "Copal rescue, from this disk" (on
the stick's menu, through "Copal installed on this computer's disk"), log in
as root with no password, then `mount /dev/sda2 /mnt`, `sed -i
's#:/bin/bash$#:/bin/sh#' /mnt/etc/passwd`, `umount /mnt`, `reboot`.

<!-- form:g49 -->

!html(copal-legacy-bios/form/g49.html)

<!-- /form:g49 -->

### Ubuntu from the boot menu, for a CUDA machine

Paul's GTX 1080 / 1080 Ti machines are to run CUDA, which needs NVIDIA's own
driver; that driver's user space is built for glibc, and Copal is Alpine
(musl), so the CUDA machine runs Ubuntu and joins the fleet over SSH. The
workflow: install Ubuntu from the Copal stick's menu, connect back over SSH,
and set it up from there.

<!-- form:s17 -->

!html(copal-legacy-bios/form/s17.html)

<!-- /form:s17 -->

**Which Ubuntu.** NVIDIA's CUDA repository, read on 27 October 2026:

| Repository | Drivers | CUDA toolkits |
| --- | --- | --- |
| `ubuntu2604` | none listed | 13-3, 13-4 |
| `ubuntu2404` | `cuda-drivers-550` to **`580`**, `nvidia-driver-530` to `580` | 12-5 to **12-9**, 13-0 to 13-4 |

The 580 series is the last driver for Maxwell, Pascal and Volta, and CUDA 12
the last toolkit for them; CUDA 13 does not target Pascal. So a GTX 1080 or
1080 Ti that is to run CUDA wants **Ubuntu 24.04 LTS, driver 580, CUDA
12.9**. Ubuntu 26.04 suits newer cards (the 4060 Ti of treadcore's plan).

<!-- form:g50 -->

!html(copal-legacy-bios/form/g50.html)

<!-- /form:g50 -->

<!-- form:b13 -->

!html(copal-legacy-bios/form/b13.html)

<!-- /form:b13 -->

**The entries.** Every PC stick carries Ubuntu's own netboot kernel and
initrd for both releases (`boot/ubuntu/<ver>/`, about 220 MB together), and
the menu lists "Install Ubuntu 26.04 LTS Server (network)" and "Install
Ubuntu 24.04 LTS Server (network): for NVIDIA Pascal + CUDA 12". Each boots
with the command line from Ubuntu's own `pxelinux.cfg`: `root=/dev/ram0
ramdisk_size=1500000 ip=dhcp iso-url=https://releases.ubuntu.com/<point>/ubuntu-<point>-live-server-amd64.iso`;
the installer downloads the ISO into RAM (4 GB or more needed; the 5750G
has 7.8 GB) and runs Ubuntu's installer, which offers Server, minimized
Server and an OpenSSH server. The entries live in `boot/grub/ubuntu.cfg`,
read by the stick's menu and, after stage 3 copies it, by an installed
disk's. Ubuntu publishes no sums for the netboot files, so they are pinned
at first use (27 October 2026, over HTTPS); a mismatch leaves that release
out of the menu, with a warning.

<!-- form:g51 -->

!html(copal-legacy-bios/form/g51.html)

<!-- /form:g51 -->

**No browser downloads are needed.** NVIDIA's driver and CUDA come from
NVIDIA's apt repository with no login; and the CUDA installer is over 4 GB,
more than a FAT32 boot partition can hold as one file, so carrying it on the
stick would not work anyway.

<!-- form:g52 -->

!html(copal-legacy-bios/form/g52.html)

<!-- /form:g52 -->

**Tested in QEMU under SeaBIOS** (6 GB, QEMU's user network): the menu
listed both entries after the network boot; the 26.04 entry booted Ubuntu's
kernel 7.0.0-30, took 10.0.2.15 by DHCP, and began "Trying to download and
mount https://releases.ubuntu.com/26.04.1/ubuntu-26.04.1-live-server-amd64.iso",
4% and about eight minutes to go when the test was stopped.

<!-- form:g53 -->

!html(copal-legacy-bios/form/g53.html)

<!-- /form:g53 -->

<!-- form:b14 -->

!html(copal-legacy-bios/form/b14.html)

<!-- /form:b14 -->

**The links**, for an iPXE server, netboot.xyz's iPXE shell, or a browser:

| | Ubuntu 26.04 LTS | Ubuntu 24.04 LTS (GTX 1080 / 1080 Ti + CUDA) |
| --- | --- | --- |
| Release page | <https://releases.ubuntu.com/26.04/> | <https://releases.ubuntu.com/24.04/> |
| Netboot files | <https://releases.ubuntu.com/26.04/netboot/amd64/> | <https://releases.ubuntu.com/24.04/netboot/amd64/> |
| Kernel | <https://releases.ubuntu.com/26.04/netboot/amd64/linux> | <https://releases.ubuntu.com/24.04/netboot/amd64/linux> |
| Initrd | <https://releases.ubuntu.com/26.04/netboot/amd64/initrd> | <https://releases.ubuntu.com/24.04/netboot/amd64/initrd> |
| UEFI network boot loader | <https://releases.ubuntu.com/26.04/netboot/amd64/bootx64.efi> | in the netboot folder above |
| Live server ISO (what netboot fetches) | <https://releases.ubuntu.com/26.04.1/ubuntu-26.04.1-live-server-amd64.iso> | <https://releases.ubuntu.com/24.04.5/ubuntu-24.04.5-live-server-amd64.iso> |
| Live desktop ISO | <https://releases.ubuntu.com/26.04/ubuntu-26.04.1-desktop-amd64.iso> | on the release page (file name not checked) |
| Checksums (ISOs only) | <https://releases.ubuntu.com/26.04/SHA256SUMS> | <https://releases.ubuntu.com/24.04/SHA256SUMS> |
| NVIDIA CUDA apt repository | <https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2604/x86_64/> (CUDA 13 only) | <https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2404/x86_64/> (driver 580, CUDA 12.9) |

netboot.xyz: <https://netboot.xyz>, releases at
<https://github.com/netbootxyz/netboot.xyz/releases> (3.0.3 on the stick);
Ubuntu is under "Linux Network Installs".

<!-- form:g54 -->

!html(copal-legacy-bios/form/g54.html)

<!-- /form:g54 -->

An iPXE script, the command line of Ubuntu's own `pxelinux.cfg` (for 26.04,
`26.04` in both paths and `26.04.1/ubuntu-26.04.1-live-server-amd64.iso`):

<!-- form:g55 -->

!html(copal-legacy-bios/form/g55.html)

<!-- /form:g55 -->

```
#!ipxe
dhcp
kernel https://releases.ubuntu.com/24.04/netboot/amd64/linux root=/dev/ram0 ramdisk_size=1500000 ip=dhcp iso-url=https://releases.ubuntu.com/24.04.5/ubuntu-24.04.5-live-server-amd64.iso ---
initrd https://releases.ubuntu.com/24.04/netboot/amd64/initrd
boot
```

**Then, over SSH** (next): tick "Install OpenSSH server" in Ubuntu's
installer; from the Mac, `ssh-copy-id` to it; on 24.04, NVIDIA's `cuda-keyring`,
`cuda-drivers-580` and `cuda-toolkit-12-9`, `nouveau` blacklisted, and
`nvidia-smi` and a CUDA sample as the check.

<!-- form:g56 -->

!html(copal-legacy-bios/form/g56.html)

<!-- /form:g56 -->

## IX. One stick, two firmwares: the layout

<!-- form:map9 -->

!html(copal-legacy-bios/form/map9.html)

<!-- /form:map9 -->

<!-- form:s18 -->

!html(copal-legacy-bios/form/s18.html)

<!-- /form:s18 -->

### A. The concept

A UEFI firmware and a legacy BIOS look for different things on a disk, and
neither looks where the other does. UEFI reads a **file**: it opens the FAT
partition and runs `\EFI\BOOT\BOOTX64.EFI`. A BIOS reads **sectors**: it loads
sector 0 and runs whatever code is in its first 440 bytes. So one stick can
carry both boot loaders side by side. The UEFI GRUB lives as a file inside
partition 1; the BIOS GRUB lives in the space no partition uses, sector 0 and
the 1 MiB gap before partition 1. Both GRUBs then read the same `grub.cfg`, so
from the menu on, the two boots are one.

<!-- form:s19 -->

!html(copal-legacy-bios/form/s19.html)

<!-- /form:s19 -->

```
 byte/sector map of a Copal PC stick (MBR, 512-byte sectors)

 sector 0  (the MBR, 512 bytes)
 +----------------------------------+------+------------------------+------+
 | GRUB boot.img                    | disk | partition table        | 55AA |
 | bytes 0-439                      | sig. | 4 x 16 bytes, 446-509  |      |
 |  0x5C kernel sector = 1          | 440- |  p1: 0x80 active,      | 510- |
 |  0x64 boot drive    = 0xFF       | 445  |      FAT32, at 2048    | 511  |
 |  0x66 drive check   = 90 90      |      |  p2: Linux/ext4        |      |
 +----------------------------------+------+------------------------+------+
   written by biosboot                kept   kept (only the active     kept
                                             byte is set)

 sectors 1 - 2047  (the "MBR gap": belongs to no partition)
 +-----------------------------------------+------------------------------+
 | GRUB core.img, sectors 1-302            | unused, 303-2047             |
 |  first sector ends in a blocklist:      |                              |
 |  "the rest of me is sectors 2-302"      |                              |
 |  prefix (,msdos1)/boot/grub             |                              |
 +-----------------------------------------+------------------------------+
   written by biosboot

 sector 2048 onward: partition 1, FAT32 "COPALBOOT", 4 GiB, active
 +--------------------------------------------------------------------------+
 | EFI/BOOT/BOOTX64.EFI     the UEFI GRUB (a file)                          |
 | boot/grub/grub.cfg       THE menu, read by both GRUBs                    |
 | boot/vmlinuz-lts, initramfs-lts, modloop-lts    the kernel and drivers   |
 | boot/grub/bios/          boot.img + core.img again, for stage 3          |
 | answers.txt, waters.txt, copal-init.sh, copal-first.apkovl.tar.gz, ...   |
 +--------------------------------------------------------------------------+
   copied as files by copal-prep.sh

 then partition 2, "COPALROOT": ext4 after stage 2 (the apk cache)
```

<!-- form:g57 -->

!html(copal-legacy-bios/form/g57.html)

<!-- /form:g57 -->

```mermaid
flowchart TD
    PWR[power on] --> FW{firmware}
    FW -- UEFI --> U1["open the FAT partition<br/>run \EFI\BOOT\BOOTX64.EFI"]
    FW -- legacy BIOS --> B1["load sector 0<br/>run boot.img, 440 bytes"]
    B1 --> B2["boot.img loads core.img<br/>from sector 1"]
    B2 --> B3["core.img loads the rest of itself<br/>sectors 2 to 302, by its blocklist"]
    B3 --> G["GRUB reads (,msdos1)/boot/grub/grub.cfg"]
    U1 --> G
    G --> K["menu, then vmlinuz-lts + initramfs-lts"]
    K --> A[Alpine diskless, then Copal]
```

<!-- form:g58 -->

!html(copal-legacy-bios/form/g58.html)

<!-- /form:g58 -->

### B. Why it works

1. **The two paths never touch.** UEFI never runs sector 0, and a BIOS never
   reads a file. Writing the BIOS code changes nothing the UEFI path reads,
   which is why a UEFI machine boots the stick as before.
2. **The partition table survives.** `biosboot` writes `boot.img`'s first 440
   bytes only, then copies the disk's own bytes 440 to 511 (disk signature,
   partition table, `55AA`) back unchanged, setting one byte: partition 1's
   active flag.
3. **The gap is free by convention.** Both `diskutil` and `sfdisk` start
   partition 1 at sector 2048 (1 MiB, for alignment), leaving 2047 sectors no
   partition owns. `core.img` needs 302 of them. `biosboot` checks the start on
   every disk and refuses if it is smaller.
4. **The bytes are position-fixed.** `boot.img` loads from sector 1, and
   `core.img`'s blocklist says sectors 2 to 302, whatever the disk; its
   prefix names partition 1 of the boot disk, not a UUID. So the same two
   files are right for every Copal stick and every disk stage 3 makes, and
   writing them needs only `dd`.
5. **GPT has no such gap.** On GPT, sectors 1 to 33 hold the partition table
   itself, so this layout is MBR only (section VII); `biosboot` refuses a GPT
   disk by name.

<!-- form:s20 -->

!html(copal-legacy-bios/form/s20.html)

<!-- /form:s20 -->

## X. Lessons: macOS and removable disks

<!-- form:map10 -->

!html(copal-legacy-bios/form/map10.html)

<!-- /form:map10 -->

**1. Unmounting is not a state, it is a moment.** Disk Arbitration mounts
every volume it recognizes, and keeps doing so: a volume unmounted a second
ago is mounted again when the disk is touched. On this Mac (macOS 26, Darwin
25.6) a FAT volume is mounted through FSKit (`mount` shows `msdos, ... fskit`), with the same
behavior. Any step that needs the disk unmounted has to unmount immediately
before it acts, and every time it retries.

<!-- form:s21 -->

!html(copal-legacy-bios/form/s21.html)

<!-- /form:s21 -->

**2. Something else may be holding the volume.** Spotlight indexes a new
volume as soon as it appears, and a Finder window holds it open. `diskutil
unmountDisk` then fails and names the holder: "Dissenter parent PPID ...". On
a disk the build has just partitioned and owns, `diskutil unmountDisk force`
is the right call. On a disk somebody might be using, it is not.

<!-- form:g59 -->

!html(copal-legacy-bios/form/g59.html)

<!-- /form:g59 -->

**3. macOS protects sector 0 of a disk with a mounted volume.** A write to the
partition table area is refused while any partition is mounted; a write to
sectors 1 onward is not. So a half-done result is possible: `core.img`
written and `boot.img` not. Linux has no such rule, and stage 3 relies on
that.

<!-- form:g60 -->

!html(copal-legacy-bios/form/g60.html)

<!-- /form:g60 -->

**4. `/dev/rdiskN`, not `/dev/diskN`, for raw writes.** The `r` device is
unbuffered and takes whole sectors only: a write of part of a sector is
refused, so `core.img` is padded to 512-byte sectors first.

<!-- form:g61 -->

!html(copal-legacy-bios/form/g61.html)

<!-- /form:g61 -->

<!-- form:b15 -->

!html(copal-legacy-bios/form/b15.html)

<!-- /form:b15 -->

**5. Who may write the device.** A real stick's node is `root:operator`, mode
`crw-r-----`: reads and writes need sudo, and even `fdisk /dev/disk4` answers
"Permission denied" without it. An image attached with `hdiutil` belongs to the
user who attached it, which is why the unattended image builds could write it
with no password, and why they did not show problem 2.

<!-- form:g62 -->

!html(copal-legacy-bios/form/g62.html)

<!-- /form:g62 -->

**6. Eject is unmount, then let go, and it can fail at the first half.**
`diskutil eject` fails if a volume cannot be unmounted. After `sync` the data
is on the stick, so a forced unmount then an eject is safe; before `sync` it
is not, and a stick pulled early can hold files that look copied and are
truncated.

<!-- form:g63 -->

!html(copal-legacy-bios/form/g63.html)

<!-- /form:g63 -->

**7. A warning is not a check.** The refused write printed one warning in a
hundred lines and the build said it was done. What the user needed was a
read-back: the build now reads the boot code back (`biosboot-check`), writes
it again if it is not there, and if it still is not, ends with a box that
cannot be scrolled past.

<!-- form:g64 -->

!html(copal-legacy-bios/form/g64.html)

<!-- /form:g64 -->

<!-- form:b16 -->

!html(copal-legacy-bios/form/b16.html)

<!-- /form:b16 -->

**8. A stick can wear out in the middle of the work.** The third rewrite of
the day stopped at the partition step: `Error creating partition map: A
writable disk is required (-69772)`. `diskutil info` said `Media Read-Only:
Yes` and listed no partitions, and Linux gave read-only errors too. The stick
(MKNUFDVP64GB, 64 GB, old) had been written three times that day, plus the
boot code. Flash drives lock themselves read-only when their spare blocks run
out, on purpose, so what is on them can still be read; it does not come back,
and no `sudo` helps. The build now asks first: `copal-disk.sh probe` reports
`read_only` (macOS `Media Read-Only`, Linux `lsblk` `RO`), and `copal-prep.sh`
refuses a read-only stick by name before it touches it, saying to look for a
write-protect switch and otherwise to use another stick. Checked with an image
attached read-only (`read_only=Yes`) and writable (`No`), and in the
self-test with a fixture of the worn stick (66 checks).

<!-- form:g65 -->

!html(copal-legacy-bios/form/g65.html)

<!-- /form:g65 -->

**9. Writing a card from Linux, the first time (saskatchewan).** Two things
the Mac had never shown. *The FAT partition was root's:* the disk layer
mounted it as root, FAT keeps no owners, and the build (run as the person)
was refused when it copied the payload, twice leaving a stick partitioned
and empty. It is now mounted with `uid=`/`gid=` of the person, tried first,
with a plain mount if the filesystem refuses (on Alpine with mdev, `lsblk` shows
a non-root user no FSTYPE to decide by). *The password, about ten times:*
OpenDoas remembers a password (`persist`, which Copal sets for `:wheel`)
per parent process, not per terminal, and every disk step was a new `sh`.
The build now runs each step through `doas` from its own process, the same
for the whole build, so one password covers them; who is building and
where their mounts go are handed in (`COPAL_OWNER`, `COPAL_MOUNT_ROOT`).
The Mac is unchanged: `sudo` remembers per terminal there.

<!-- form:g66 -->

!html(copal-legacy-bios/form/g66.html)

<!-- /form:g66 -->

## XI. Practice: what this work did, and should keep doing

<!-- form:map11 -->

!html(copal-legacy-bios/form/map11.html)

<!-- /form:map11 -->

These are the IEEE habits the work followed, and the places it fell short of
them.

<!-- form:s22 -->

!html(copal-legacy-bios/form/s22.html)

<!-- /form:s22 -->

| Practice | Where it showed | Where it fell short |
| --- | --- | --- |
| **State the objective and the conditions first** | section I; the materials table names every machine, version and image | — |
| **Find the cause before the fix** | the hostname: the picker was read and ruled out before its callers were blamed (III.A) | — |
| **Use a control** | the old image failed the same way under UEFI as under BIOS, which showed its failure was not the BIOS path (III.B.5) | — |
| **Test in the conditions of use** | QEMU with `usb-storage` on xHCI, as the PC sees a stick; busybox `sh` on Alpine, as stage 3 runs | images are not remounted or indexed like a real stick, so problem X.2 reached Paul's PC first |
| **Reproduce a field failure before fixing it** | the UEFI-only stick was reproduced on an image with a file held open, then fixed and re-run there (VIII) | — |
| **Verify after write; read back, do not trust the exit status** | `biosboot-check`, now in the build | added only after a stick failed; the first version trusted `dd` |
| **Fail loudly** | `biosboot` refuses GPT, a small gap and a missing `55AA`, by name | the build first carried on after a refused write with one warning |
| **Change one thing at a time; keep what works** | every BIOS change is gated on `firmware_mode`, so UEFI machines take the old path ("the old way worked") | — |
| **Record results as measured, failures included** | "No bootable device", the bash login loop and the UEFI-only stick are in this report with their causes | the login message was committed as "not captured yet" before it was |
| **Name what is not tested** | section IV and the backlog say a whole BIOS install is untested | — |
| **Rule out the hardware** | the dead stick was recognized from `Media Read-Only: Yes` and Linux agreeing, not chased as a software fault (X.8) | — |

## XII. Trying it on the target PC

<!-- form:map12 -->

!html(copal-legacy-bios/form/map12.html)

<!-- /form:map12 -->

1. `git pull`, then write the stick as before (`make sd-pc` or `./copal build
   pc`). The build log says "Writing GRUB's legacy-BIOS boot code".
2. In the PC's firmware setup: enable CSM / Legacy boot (sometimes "Launch
   CSM", "Legacy Support" or "Boot Mode: Legacy"). Secure Boot has to be off
   for CSM on most boards.
3. In the boot menu, choose the stick's entry *without* "UEFI:" in front of
   it. Many menus list one stick twice, once per mode; the plain one is the
   BIOS boot.
4. Expect the GRUB menu ("Copal Linux (lts -- real hardware)"), then the
   login prompt with the Copal message. Log in as root.

<!-- form:s23 -->

!html(copal-legacy-bios/form/s23.html)

<!-- /form:s23 -->

If it stops before the GRUB menu, a photo of the screen says where: a blinking
cursor means sector 0 ran but `core.img` did not load; "GRUB" and an error
means `core.img` ran but could not read partition 1.

<!-- form:g67 -->

!html(copal-legacy-bios/form/g67.html)

<!-- /form:g67 -->

## XIII. Open items

<!-- form:map13 -->

!html(copal-legacy-bios/form/map13.html)

<!-- /form:map13 -->

1. Stage 3 on a BIOS machine: done (section VIII); a whole install on the
   PC still to confirm. *[Correction, 8 December 2026: Section VIII, under "The installed disk boots", reports a whole install: the legacy PC installed to sda and started from it with the stick out, with one fstab error, since fixed.]*
2. A hybrid ISO for DVD and stick (`xorriso`).
3. `shellcheck` over the changed scripts on a machine that has it.
4. The first test on Paul's target PC. *[Correction, 8 December 2026: Section VIII, "The first test on the legacy PC", reports this test on 27 October: the stick booted under the PC's BIOS, and with a new stick the PC installed to sda and started from it.]*
5. A diskless boot after stage 1 names `/bin/bash` as the login shell
   without being able to install it (section VIII, cause 2): set bash only
   once the root is persistent, or make the initramfs reach the apk cache.

<!-- form:s24 -->

!html(copal-legacy-bios/form/s24.html)

<!-- /form:s24 -->

<!-- form:data -->

## Test Data and Simulations

What was measured, and how. The hostname draw ran in a shell harness on the Mac with the real pool of 298 names: four runs of setup_answers, then 600 draws, then an empty pool and a missing one. The GRUB files' fields were read out of the files, and tools/grub-bios-build.sh checks them at every build. The disk layer's self-test ran on the Mac; biosboot ran on a copy of the 10 September image and on a fresh image from copal build pc --auto, read back with fdisk, od and cmp. The images were booted in QEMU on the Mac, its pc machine with SeaBIOS for legacy and its q35 machine with EDK2 for UEFI, each as a USB stick on xHCI, with screens taken through the monitor socket. The MBR layout and the Linux biosboot were run under busybox sh on saskatchewan. Then Paul's legacy PC was tried on 27 October with each stick written for it.

| Test | Result |
|---|---|
| copal-disk.sh self-test | 61 checks pass, 16 verbs, both backends (66 with the worn stick's fixture, Section X) |
| Hostname draw harness | 254 of 298 names in 600 draws (chance predicts about 258); fallbacks work |
| core.img | 152,900 bytes, 299 sectors; with linux16 and search_fs_file, 154,511 bytes, 302 sectors |
| SeaBIOS, the 10 September image | GRUB ran from sector 0; then Mounting boot media: failed |
| EDK2 (UEFI), the same image (the control) | the same stop at the same line: the old image's fault |
| SeaBIOS, a fresh image as a USB stick | boots to the login prompt, with the starter's message |
| Paul's stick, 27 October | biosboot silent; partition 1 active at 2048 |
| Paul's legacy PC, with a new stick | installed to sda and started from it, the stick out |

!html(copal-legacy-bios/form/data.html)

Fig. T1 is a simulation: the expected number of distinct names after k uniform draws from N = 298, E(k) = N(1 − (1 − 1/N)^k), computed for k from 0 to 600 in steps of 50. At k = 600 it gives 258.3, the report's "about 258"; the harness's measured 254 is drawn as one point beside it. Fig. T2 is a replay of the sector counts in Sections III.B and IX: one sector for boot.img, 299 for core.img as first built and 302 with linux16 and search_fs_file, against the gap of 2,047 sectors before partition 1.

<!-- /form:data -->

