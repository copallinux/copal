# Where a CM4 Boots From: The Card Starts It, the NVMe Runs It, and Only Pulling the Power Wakes a Stuck Drive

*Paul Richeson · Lab Report — IEEE Format · 9 December 2026*

Paul Richeson: producer, animator, writer, coder, implementer, developer,
founder. Claude Code (Claude Opus 5.5): the team pair.
MIT License, Copyright (c) 2026 Paul Richeson. Copal Linux is an aggregation
of Alpine Linux, not a derivative work of it; Alpine and its packages remain
under their own licenses.

<!-- SPDX-License-Identifier: MIT -->

**Companions:** `docs/cm4-nvme-log.md` (this machine's running log, 15:24 to
19:20), `playbooks/Stages/03-stage-sys-install.sh` (where root goes),
`copal-prep.sh` (`write_bootwait_service`, `mount_existing_volumes`).

---

## Abstract: TL;DR, Question, Summary

**Von Glurt Approved** · 9 December 2026

**TL;DR.** pukaki is booted the right way for this step. The SD card starts
it and holds `/boot`. The NVMe holds the running system, and it is the only
disk the install writes to. The "link down" at 19:00 was the NVMe stuck after
a hard stop in stage 14. A reboot cannot wake it; pulling the power did.

**Question.** At stage 18 of its install, is pukaki running from the NVMe or
from the card, what does each one hold, and what happens if the card is taken
out or written again?

**Summary.** The firmware's own record says it loaded from the SD card
(`boot-mode` = 1). The kernel was told to find root by UUID `8572fea6-…`,
which is `nvme0n1p2`, mounted read-write as `/`. `/boot` is the card's first
partition. In the first 928 s of this boot, 422.6 MB were written to
`nvme0n1p2` and 27.6 KB to the card's `/boot` (the install's state files).
Nothing was written to the card's 55.8 GB ext4 partition or to the NVMe's FAT
partition. The machine is a CM4 Rev 1.1 with 8 GB of RAM, Wi-Fi and no eMMC
(revision code `d03141`). Its bootloader EEPROM was built on 26 April 2022
and tries the SD card first (`BOOT_ORDER=0xf25641`: SD, USB, NVMe,
BCM-USB-MSD, network, then start over). The firmware reports no under-voltage
or throttling since this boot (`get_throttled` = 0x0) and 34.5 °C. Its PCIe
link came up at 0.795 s at 5.0 GT/s ×1, and the card appeared at 4.09 s. The run before this one ended in a hard stop: stage 14 started at
18:30:01 and never ended, and at this boot the root filesystem needed journal
recovery (2 orphan inodes). Without the card the CM4 cannot boot: it would try
USB, then the NVMe, whose boot partition is empty, and so on round. A freshly
written card boots the live installer, whatever is on the NVMe.

No video was made for this report. Paul, 9 December: "We are low on compute;
let's go without a movie, just the Markdown report."

**Abstract.** A Raspberry Pi Compute Module 4 on an M.2 carrier was being
installed with Copal, its root filesystem on an NVMe drive and its boot files
on the SD card. This was the first machine to use that layout. During stage
18, the following were read over ssh without root: the firmware's boot record
in the device tree, the kernel command line, the mounts, the per-partition
write counters and the kernel's boot messages. Together they show which disk
starts the machine, which disk it runs from, and where the install writes.
The report also explains the "link down" boot of 19:00 and what removing or
rewriting the card would do, and it sets out the layouts other Raspberry Pis
will need: the card alone, and eMMC.

*Index Terms*: Raspberry Pi Compute Module 4, NVMe, PCIe, boot order, SD
card, Alpine Linux, OpenRC, initramfs.

## I. Introduction

pukaki is a CM4 on a carrier with one M.2 slot, holding a 256 GB Samsung NVMe
drive. Its card was written with `make sd-cm4` at 15:24. Stage 3 put root on
the NVMe and left `/boot` on the card, because the CM4's firmware loads only
from the card (see the log, 15:27 to 16:15, for the boot fix that layout
needed). At 19:00 the machine stopped at the kernel's line
`brcm-pcie fd500000.pcie: link down`. A full power cycle brought it back, and
the install resumed at stage 18. Paul then asked:

> "Can you tell me: is it running from the NVMe or SD? What is it booted
> from? What is the active mount? What happens if I remove the USB card? If I
> want to format again, does the SD card have priority? Tell me about the new
> CM4. I want to make sure we are booted in the right mode at this
> installation step, for example not confused and installing to the root
> filesystem on the SD card. But that will be required for other Raspberry
> Pis: not all CM4s have an NVMe M.2; some have just the SD card, and some
> even have eMMC, which we need to load manually (figure that out later).
> Write the lab report."

The "USB card" is taken to mean the SD card in the carrier's slot: nothing
on pukaki is connected by USB.

## II. Three Passes

### A. For a five-year-old

The computer has a key and a toy box. The SD card is the key: when the power
comes on, the computer looks for the key first, and the key tells it where the
toy box is. The NVMe is the toy box, and everything the computer owns lives
there. Take the key away and the computer cannot start, even with the toy box
full. Tonight the toy box fell fast asleep. Saying "start again" did not wake
it, because a restart does not switch the toy box off. Unplugging the computer
and plugging it back in did.

*Fig. 1. The big picture (context): who does what to pukaki, and which disk
each action touches.*

```mermaid
flowchart LR
  paul(["Paul, at the CM4 and the Mac"])
  subgraph pukaki["pukaki: a CM4 on an M.2 carrier"]
    uc1(["Power on, or pull the power"])
    uc2(["Reboot"])
    uc3(["Run the install, at stage 18 now"])
    uc4(["Take the card out"])
    uc5(["Write a fresh card with make sd-cm4"])
  end
  card[("SD card: starts it, holds /boot")]
  nvme[("NVMe: holds the system, mounted as /")]
  paul --> uc1 & uc2 & uc3 & uc4 & uc5
  uc1 --> card
  uc2 --> card
  uc4 --> card
  uc5 --> card
  uc3 --> nvme
```

### B. For everyone

When the CM4 gets power, a small program in its own memory chip (the
bootloader EEPROM) looks for a disk to start from. This time it chose the SD
card, and the card gave it the firmware, the settings, the Linux kernel and
one line of instructions, `cmdline.txt`. That line names the system's real
home, the NVMe's second partition, by an ID that no other partition has. From
then on the system runs from the NVMe: it reads, writes and installs there.
The card stays plugged in as `/boot`, because the next start needs it, and
the install keeps its notes there (which stages are done, and when each
began). Both disks carry partitions with the same two names, COPALBOOT and
COPALROOT. Nothing finds them by name: everything goes by ID, so the two are
not confused. The card's own large partition is not used at all. A card
written fresh has no line pointing at the NVMe, so it starts the live
installer, and stage 3 asks again where the system should go. Other Raspberry
Pis go the other way at that question. One with only a card keeps the system
on the card. A CM4 with eMMC has no working card slot; its eMMC must be
written over USB from another computer, which Copal does not do yet.

*Fig. 2. The flow (activity): where root goes, for each kind of Raspberry Pi.*

```mermaid
flowchart TD
  A["make sd-cm4 writes the card"] --> B["Power on: the EEPROM bootloader loads from the card"]
  B --> C["The live system runs from the card: cmdline.txt has no root="]
  C --> D["Stages 1 and 2"]
  D --> E{"Stage 3: where does root go?"}
  E -- "a disk besides the card: pukaki's NVMe" --> F["root on nvme0n1p2; /boot stays the card's p1; copal-bootwait waits for the card"]
  E -- "the card only" --> G["root on the card's p2; stage 8 grows it"]
  E -. "a CM4 with eMMC: no card slot" .-> H["the eMMC is written over USB with rpiboot: not yet in Copal"]
  F --> I["Reboot into the installed system; the install resumes"]
  G --> I
```

*Fig. 3. The parts (components): the CM4, its two disks, and what is on each
partition. The numbered arrows are the order of a boot.*

```mermaid
flowchart LR
  subgraph cm4["CM4108000: BCM2711, 8 GB, Wi-Fi, no eMMC"]
    eeprom["SPI EEPROM bootloader, built 2022-04-26<br/>BOOT_ORDER 0xf25641: SD first"]
    sdio["SD interface: the carrier's microSD slot"]
    pcie["PCIe controller fd500000, Gen 2 x1"]
  end
  subgraph card["SD card SN64G, 59.5 GB: mmcblk0"]
    c1["p1 3.7 GB FAT32 COPALBOOT, mounted at /boot<br/>firmware, config.txt, usercfg.txt, vmlinuz-rpi,<br/>initramfs-rpi, cmdline.txt, copal-auto, copal-timings, copal.log"]
    c2["p2 55.8 GB ext4 COPALROOT<br/>not mounted, no writes"]
  end
  subgraph nvme["NVMe SAMSUNG MZALQ256HBJD, 238.5 GB: nvme0n1"]
    n1["p1 2 GB FAT32 COPALBOOT<br/>left empty by stage 3, not mounted"]
    n2["p2 236.5 GB ext4 COPALROOT, mounted at /<br/>the system: 422.6 MB written this boot"]
  end
  sdio --- card
  pcie --- nvme
  eeprom -- "1: loads the firmware and kernel" --> c1
  c1 -- "2: cmdline root=UUID=8572fea6..." --> n2
  n2 -- "3: fstab mounts /boot by UUID 456D-1702" --> c1
```

### C. For the engineer

**Boot source.** The firmware records how it loaded in the device tree, at
`/proc/device-tree/chosen/bootloader/`. With *m* the 32-bit big-endian value
of `boot-mode`, *m* = `0x00000001`, and mode 1 is SD/eMMC in the bootloader's
numbering (2 network, 3 RPIBOOT, 4 USB mass storage, 5 BCM-USB-MSD, 6 NVMe,
7 HTTP) [1]. The order the bootloader tries is the EEPROM's `BOOT_ORDER`,
read one hexadecimal digit at a time from the right:
mode<sub>k</sub> = (`BOOT_ORDER` >> 4*k*) & 0xF, for *k* = 0, 1, 2, …,
where *k* is the attempt number and `0xF` means start over. pukaki's EEPROM
holds `BOOT_ORDER=0xf25641` (read with `gencmd`, Appendix A), so
mode<sub>0</sub> … mode<sub>5</sub> = 1, 4, 6, 5, 2, F: SD, USB mass storage,
NVMe, BCM-USB-MSD, network, then start over. Its own comment reads "Try SD
first (1), followed by, USB PCIe, NVMe PCIe, USB SoC XHCI then network".
`rsts` = `0x1000`, the reset status register at boot, has only
bit 12 set, which fits the pulled plug. After the install's own warm
reboot at 19:28 it read `0x1020`: bit 12 stays, and bit 5 (`0x20`) marks the
reboot. So `0x1000` alone means a power-on start.

**The module.** With *r* the revision code and
field(*r*, *l*, *w*) = (*r* >> *l*) & (2<sup>*w*</sup> − 1), the bits from *l*
up, *w* wide [2]: for *r* = `0xd03141`, revision field(*r*, 0, 4) = 1
(Rev 1.1); type field(*r*, 4, 8) = `0x14` (CM4); processor
field(*r*, 12, 4) = 3 (BCM2711); maker field(*r*, 16, 4) = 0 (Sony UK); memory
code *M* = field(*r*, 20, 3) = 5, so RAM = 256 MB × 2<sup>*M*</sup> =
8192 MB (Linux sees 7808 MB after the GPU's share); new-style flag
field(*r*, 23, 1) = 1. The code does not say whether there is eMMC or Wi-Fi.
`mmcblk0` reports type `SD` with no `mmcblk0boot0` (an eMMC always has boot
partitions), and `wlan0` exists (`e4:5f:01:e2:e1:a9`). So the part is
CM4**1**_08_**000**: wireless, 8 GB, Lite [3].

**The link.** PCIe Gen 2 signals at *R* = 5.0 GT/s and encodes 8 bits in 10,
so one lane carries *B* = *R* × 8/10 × *n* = 5.0 × 0.8 × 1 = 4.0 Gb/s, which
is 500 MB/s each way, for *n* = 1 lane. The drive is DRAM-less, so it borrows
a host memory buffer of 32 MiB of the CM4's RAM. The kernel lets it enter any
power-saving state whose entry plus exit latency is at most
`default_ps_max_latency_us` = 100 000 µs (APST, autonomous power state
transitions), and the PCIe link's power policy (ASPM) is `powersave`.

**Where the writes go.** `/proc/diskstats` counts 512-byte sectors, so the
bytes written are *W* = *s* × 512 B, for *s* sectors. For `nvme0n1p2`, *s* =
825 408 after *t* = 927.7 s of uptime: *W* = 422 608 896 B ≈ 422.6 MB, a mean
of *W*/*t* ≈ 0.456 MB/s. For the card's `/boot`, *s* = 54, so *W* = 27 648 B;
for the card's p2 and the NVMe's p1, *s* = 0. Root is mounted with
`commit=600`, so the journal commits every 600 s at most. Up to ten minutes of
work can be lost to a hard stop, which bears on Section V-E.

**The card's lag, and the wait for it.** The NVMe's partitions appear at
*t*<sub>n</sub> = 1.159 s and the card's at *t*<sub>c</sub> = 4.090 s, so
Δ*t* = *t*<sub>c</sub> − *t*<sub>n</sub> = 2.931 s. Root is mounted before
the card exists. `copal-bootwait` holds the disk check back for
min(Δ*t*′, *T*<sub>max</sub>), where Δ*t*′ is how long the card takes to
appear after the service starts and *T*<sub>max</sub> = 30 s.

*Fig. 4. Time (sequence): this boot, from power-on to the install resuming,
with the kernel's times.*

```mermaid
sequenceDiagram
  participant E as EEPROM bootloader
  participant S as SD card p1
  participant K as Kernel and initramfs
  participant N as NVMe on PCIe
  participant O as OpenRC
  participant I as The install
  Note over E: power on, rsts 0x1000
  E->>S: boot-mode 1, read start4.elf, config.txt, usercfg.txt
  S->>K: vmlinuz-rpi, initramfs-rpi, root=UUID=8572fea6...
  K->>N: bring up the link
  N-->>K: 0.795 s link up, 5.0 GT/s x1
  N-->>K: 1.159 s nvme0n1 p1 p2
  K->>N: 1.579 to 3.067 s mount root read-only, journal recovery, 2 orphan inodes
  Note over S,K: 4.090 s the card appears, mmcblk0 p1 p2
  K->>O: start init
  O->>S: copal-bootwait waits for UUID 456D-1702, then fsck
  O->>N: 5.910 s root remounted read-write
  O->>I: login on tty1, resume, skip attempted stages, stage 18 at 19:05:03
```

*Fig. 5. Time (state): the drive's link, as seen today.*

```mermaid
stateDiagram-v2
  [*] --> Off
  Off --> LinkUp: power on, the link comes up in 0.8 s
  LinkUp --> LinkUp: reboot, at 16.11, 16.14 and 16.15 the drive was found each time
  LinkUp --> Stuck: the drive stops answering during stage 14, cause not proven
  Stuck --> Stuck: reboot or reset, the M.2 slot keeps its power, boot says link down and waits for root
  Stuck --> Off: pull the power
```

## III. Materials

| Item | Detail |
| --- | --- |
| Machine | pukaki, 192.168.8.175, Ethernet `e4:5f:01:e2:e1:a8` |
| Module | Raspberry Pi Compute Module 4 Rev 1.1, revision `d03141`, serial `10000000fe7d072c`: 8 GB, wireless, Lite (CM4108000) |
| Bootloader | SPI EEPROM, release `507b2360eb46af23c05844b289dc5ae4ecfc3cca`, built 26 April 2022 (timestamp 1650968668 = `0x6267c85c`); `BOOT_ORDER=0xf25641` |
| Carrier | one M.2 slot (PCIe Gen 2 ×1), one microSD slot |
| Card | SN64G SDXC, 59.5 GiB, `mmcblk0`, written by `make sd-cm4` at 15:24 |
| NVMe | SAMSUNG MZALQ256HBJD-00BL1, firmware 7L1QFXM7, PCI `144d:a809`, 238.5 GB, `nvme0n1` |
| System | Copal on Alpine 3.24, kernel 6.18.64-0-rpi (installed by `setup-disk` in stage 3) |
| Reached from | the iMac, as `user` over ssh, without root |

## IV. Method

All readings were taken over ssh as `user`. Nothing on pukaki was changed,
except that a 40-line query program, `~/copal-lab/gencmd.c`, was built in the
user's home. Paul ran it once with doas, at 19:25, to read what only root
can ask the firmware; its answers are kept in `~/copal-lab/gencmd-out.txt`.
The sources were:

- `/proc/device-tree/chosen/bootloader/*`: how the firmware loaded.
- `/proc/cpuinfo`, `/sys/block/mmcblk0/device/type`, `/sys/class/net`: the
  module.
- `/proc/cmdline`, `/proc/mounts`, `/etc/fstab`, `/boot/cmdline.txt.bak`:
  what is mounted, and why.
- `/run/udev/data/b*`: each partition's label, type and partition-table
  type, from udev's own probe (`blkid` needs root).
- `/proc/diskstats`, at 19:05 and 19:19: where the writes go.
- `dmesg`, `/var/log/rc.log`: the times of this boot.
- `/boot/copal-auto`, `/boot/copal-timings`, `/boot/copal.log`: the
  install's own record.
- The code: stage 3's layout (`03-stage-sys-install.sh`),
  `mount_existing_volumes`, and the `init` script inside Alpine 3.24.1's
  `initramfs-rpi`.

From the Mac, a watcher reads the drive's kernel messages and the install's
progress every 30 s and writes down each change, so that if the drive drops
again its last words are kept somewhere other than on the drive.

## V. Results

### A. What started the CM4

| Field (`chosen/bootloader`) | Raw | Meaning |
| --- | --- | --- |
| `boot-mode` | `00 00 00 01` | 1: loaded from the SD card |
| `partition` | `00 00 00 00` | the default, the first partition |
| `rsts` | `00 00 10 00` | bit 12 alone: a power-on start (`0x1020` after a warm reboot) |
| `build-timestamp` | `62 67 c8 5c` | 26 April 2022 |
| `tryboot` | `00 00 00 00` | not a trial boot |

Asked of the firmware with `gencmd`, as root, at 19:25:

| Question | Answer |
| --- | --- |
| `bootloader_version` | 2022/04/26 11:24:28, version `507b2360eb46af23c05844b289dc5ae4ecfc3cca` (release), timestamp 1650968668, capabilities `0x7f` |
| `bootloader_config` | `BOOT_ORDER=0xf25641`, `BOOT_UART=0`, `WAKE_ON_GPIO=1`, `POWER_OFF_ON_HALT=0`, `ENABLE_SELF_UPDATE=1`, `DISABLE_HDMI=0` |
| `get_throttled` | `0x0`: no under-voltage, no throttling, no temperature limit, since this boot |
| `measure_temp` | 34.5 °C, while compiling on four cores |

`get_throttled` covers only this boot, so it says nothing about the power
before the 19:00 stop.

### B. The disks, and what each partition is doing

| Partition | Size | Filesystem, label | Mounted | Sectors written in 928 s |
| --- | ---: | --- | --- | ---: |
| `mmcblk0p1` (card) | 3.7 GB | FAT32, COPALBOOT, UUID `456D-1702` | `/boot`, read-write | 54 |
| `mmcblk0p2` (card) | 55.8 GB | ext4, COPALROOT | no | 0 |
| `nvme0n1p1` | 2 GB | FAT32, COPALBOOT | no | 0 |
| `nvme0n1p2` | 236.5 GB | ext4, COPALROOT, UUID `8572fea6-ae5d-4277-9aa8-87bd1db63555` | `/`, read-write | 825 408 |
| `zram0` | 3.8 GB | swap, in RAM | swap | — |

The boot line on the card now reads
`root=UUID=8572fea6-ae5d-4277-9aa8-87bd1db63555 modules=sd-mod,usb-storage,ext4,nvme quiet rootfstype=ext4`.
The line it came with, kept by stage 3 as `cmdline.txt.bak`, reads
`modules=loop,squashfs,sd-mod,usb-storage quiet console=tty1`, which has no
root and is the live system. `/etc/fstab` mounts `/` and `/boot` by UUID,
with `/tmp` and `/var/log` in RAM.

### C. This boot, by the kernel's clock

| Time (s) | Event |
| ---: | --- |
| 0.795 | `brcm-pcie fd500000.pcie: link up, 5.0 GT/s PCIe x1 (SSC)` |
| 0.837 | the drive found, `144d:a809` |
| 0.858 | 32 MiB host memory buffer given to the drive |
| 1.159 | `nvme0n1: p1 p2` |
| 1.185 | the card's controller starts |
| 1.579 | root: "recovery required on readonly filesystem" |
| 3.064 | root: "2 orphan inodes deleted", "recovery complete" |
| 3.067 | root mounted read-only, by UUID |
| 4.090 | `mmcblk0: mmc0:aaaa SN64G 59.5 GiB`, then `p1 p2` |
| about 4 | `copal-bootwait`: "Waiting for the boot card (UUID=456D-1702) ... ok" |
| 5.910 | root remounted read-write |

### D. The install

`DONE= 1 2 3 8 5 6 4 17 7 10 12 14 18` at 19:19. From `copal-timings`
(Unix seconds, shown in Pacific time): stage 12 ran from 17:20:40 to 18:30:01,
stage 14 started at 18:30:01 and has no end, and stage 18 started at 19:05:03.
At 19:19 stage 18 was compiling OpenShot's audio library (`ninja -j 4`), the
only item in the starter set here. One install was running, started from
tty1's login.

### E. The stop before this boot

| Time | What |
| --- | --- |
| 18:30:01 | stage 14 (CAD, 3D printing, EDA, LaTeX) starts |
| before 19:00 | the system stops; how, and whether it was restarted by hand, is not known |
| 19:00 | a start shows the rainbow, then only `brcm-pcie … link down`, with its kernel time |
| 19:04 | the power is pulled and put back: the link comes up, the boot runs to the end |
| 19:04 | the install resumes and lists stage 14 as attempted |

Three records agree that it was a hard stop and not a clean shutdown: stage 14
has no `END` line, root needed journal recovery, and nothing the stages printed
after 16:18 is left in `/boot/copal.log`. The record from before the stop is
lost. Root was on the drive that went silent, and `/var/log` is kept in RAM.

### F. Simulation: each case, from the code and today's boots

| Case | Firmware | Kernel and initramfs | Result | Seen or reasoned |
| --- | --- | --- | --- | --- |
| Card in, drive answering | loads from the card | root found on the NVMe at about 1 s | boots; the install resumes | seen, 19:04 |
| Card in, drive stuck, reboot | loads from the card | link down; `nlplug-findfs` waits for root's UUID and prints nothing | stops after one kernel line | seen, 19:00 |
| Card in, drive stuck, power pulled | loads from the card | link up | boots | seen, 19:04 |
| Card in, card slow, no `copal-bootwait` | loads from the card | root found; `/boot` missing at fsck | the boot runlevel aborts; no network | seen, 16:11 |
| Card out, power on | tries USB, then the NVMe, whose p1 has no firmware, then BCM-USB-MSD and the network, then starts over; its HDMI diagnostics screen is on (`DISABLE_HDMI=0`) | never reached | no boot | reasoned, from `BOOT_ORDER` |
| Card in, a bootable USB stick in too | loads from the card: SD is tried first | as the card says | the card wins | reasoned, from `BOOT_ORDER` |
| Card pulled while running | — | `/boot` disappears | the install's state writes fail and it stops or loses its place; the system runs on until it is restarted | reasoned |
| A fresh card from `make sd-cm4` | loads from the card | no `root=`: the live system | the live installer; stage 3 asks again, and choosing the NVMe erases it only after its name is typed | reasoned, from the code and `cmdline.txt.bak` |

## VI. Discussion: The Questions, Answered

1. **Is it running from the NVMe or the SD card?** From the NVMe. `/` is
   `nvme0n1p2`, read-write, and 422.6 MB of writes went there.
2. **What is it booted from?** The SD card: `boot-mode` = 1. The firmware,
   the kernel and its boot line come from the card's first partition.
3. **What is the active mount?** `/` is `/dev/nvme0n1p2` (ext4), and `/boot`
   is `/dev/mmcblk0p1` (FAT32). `/tmp` and `/var/log` are in RAM. Neither the
   card's ext4 partition nor the NVMe's FAT partition is mounted.
4. **What happens if the card is removed?** While running: `/boot` vanishes
   from under the install, which keeps its notes there, so the install fails
   or loses its place. At the next power-on: no boot. The bootloader goes on
   to USB, then the NVMe, whose first partition holds no firmware, then the
   network, and starts over. Leave the card in.
5. **If you format again, does the SD card have priority?** Yes.
   `BOOT_ORDER=0xf25641` tries the card first, and any card with boot files
   wins over USB and the NVMe. A freshly written card carries no `root=`, so
   it runs the live installer, not the old system on the NVMe. Stage 3 then
   asks where root goes, and erasing the NVMe needs its name typed. The NVMe
   is third in the order. If boot files are ever put on its first partition,
   it would start the CM4 with the card out, and only then.
6. **The new CM4.** A Compute Module 4 Rev 1.1, CM4108000: BCM2711, four
   Cortex-A72 cores, 8 GB, Wi-Fi and Bluetooth, no eMMC (a "Lite"), made by
   Sony UK. Its bootloader EEPROM is from April 2022. It sits on a carrier
   with one M.2 slot wired as PCIe Gen 2 ×1 (500 MB/s each way).
7. **Is it in the right mode for this step?** Yes. It is the installed
   system, not the live one (root is ext4 on the NVMe, not a RAM disk), and
   stage 18 is writing to the NVMe. The card's 55.8 GB ext4 partition, which
   would be root on a card-only Pi, has had no writes and is not mounted.
8. **Other Raspberry Pis.** Stage 3 already handles the card-only case: root
   goes on the card's p2, and stage 8 grows it. Everything here is by UUID, so
   a Pi without an NVMe takes the same code with one disk fewer. A CM4 with
   eMMC is different. Its SD interface is wired to the eMMC, so the carrier's
   card slot does not work [3]. The eMMC is written from another computer:
   with the carrier's boot jumper set (nRPIBOOT), Raspberry Pi's `rpiboot`
   makes the eMMC appear as a USB disk [4]. It could then be written as a
   card is. That is for later.

## VII. Findings and Action Items

| # | Finding | Action |
| --- | --- | --- |
| 1 | Copal installs no `vcgencmd`, and `/dev/vcio` is root's, so the boot order and power history needed a program built for the purpose | **Read at 19:25** with `gencmd` (Appendix A): `BOOT_ORDER=0xf25641`, `throttled=0x0`. To code: a `vcgencmd` on every Pi install |
| 2 | Both disks have a COPALBOOT and a COPALROOT | Harmless today, since all mounts are by UUID and the installer looks up no labels. A trap for anything that ever mounts by label. To decide: different labels on the second disk |
| 3 | Stage 14 was cut off but is listed as attempted | Run stage 14 again by hand after the install. To code: retry a stage with a `START` and no `END` (log, row 8) |
| 4 | A hard stop took the install's transcript (log, row 9) | To code: keep the transcript where a hard stop cannot take it |
| 5 | The drive went silent once in a long, heavy stage; a reboot could not wake it | Keep the watcher's record. If it happens again, test with APST off (`nvme_core.default_ps_max_latency_us=0`); change nothing on one event |
| 6 | `rsts` = `0x1000` was read as a power-on reset | **Checked:** `0x1020` after the install's warm reboot at 19:28 |
| 7 | The card's 55.8 GB p2 does nothing once root is on the NVMe | To decide: leave it, or give it a use (snapshots, a cache) |
| 8 | A CM4 with eMMC needs `rpiboot` | Later: a `make` target for it |
| 9 | After the install's reboot, tty1 looped: no `dtoverlay=vc4-kms-v3d`, so no `/dev/dri`, and Hyprland quit at once | **Fixed and coded, 19:32 to 19:45:** the two lines in `usercfg.txt` (`[pi4]`); stage 17 adds them to older cards; `copal-session` falls back to X without a KMS device. Desktop up on pukaki |

## VIII. What Was Left Out

At Paul's word, there is no video, read-along or YouTube kit. The diagrams are
Mermaid in the Markdown, not animated, and were not rendered here to check
them. There are five, outside in (context, flow, parts, time), not two to a
paragraph.

## References

[1] Raspberry Pi Ltd., "Raspberry Pi bootloader configuration: BOOT_ORDER,"
*Raspberry Pi Documentation*. [Online]. Available:
https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#BOOT_ORDER

[2] Raspberry Pi Ltd., "Raspberry Pi revision codes," *Raspberry Pi
Documentation*. [Online]. Available:
https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#raspberry-pi-revision-codes

[3] Raspberry Pi Ltd., *Raspberry Pi Compute Module 4 Datasheet*. [Online].
Available: https://datasheets.raspberrypi.com/cm4/cm4-datasheet.pdf

[4] Raspberry Pi Ltd., "Compute Module hardware: flash an image to a Compute
Module," *Raspberry Pi Documentation*. [Online]. Available:
https://www.raspberrypi.com/documentation/computers/compute-module.html

[5] Alpine Linux, `mkinitfs`, the `init` script in `boot/initramfs-rpi` of
`alpine-rpi-3.24.1-aarch64.tar.gz`.

[6] The Linux kernel, `drivers/pci/controller/pcie-brcmstb.c` and
`drivers/nvme/host/core.c` (`default_ps_max_latency_us`), version 6.18.

[7] Raspberry Pi Ltd., `vcgencmd`, in *raspberrypi/utils*. [Online].
Available: https://github.com/raspberrypi/utils

[8] P. Richeson, "CM4 with an NVMe drive: running log," `docs/cm4-nvme-log.md`,
Copal Linux, 9 December 2026.

## Appendix A. `gencmd.c`

It asks the firmware one `vcgencmd` question at a time, through the mailbox
property tag `vcgencmd` itself uses (`0x00030080`, GET_GENCMD_RESULT) [7]. Only
read-only questions are meant for it. On pukaki it is at
`~/copal-lab/gencmd.c` (SHA-256 `a319129f…94be0`), built with `gcc -O2 -Wall`.

```c
/* gencmd: ask the VideoCore firmware a vcgencmd question through the mailbox
 * (/dev/vcio), for a Pi with no vcgencmd installed. Read-only questions only:
 *   gencmd bootloader_version bootloader_config get_throttled measure_temp
 * The same property tag vcgencmd uses: GET_GENCMD_RESULT, 0x00030080. */
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define IOCTL_MBOX_PROPERTY _IOWR(100, 0, char *)
#define GET_GENCMD_RESULT 0x00030080
#define MAX_STRING 1024

int main(int argc, char **argv)
{
    int fd = open("/dev/vcio", O_RDONLY);
    if (fd < 0) { perror("/dev/vcio (run with doas)"); return 1; }
    for (int a = 1; a < argc; a++) {
        unsigned p[(MAX_STRING >> 2) + 7];
        int i = 0, len = (int)strlen(argv[a]);
        if (len + 1 >= MAX_STRING) { fprintf(stderr, "too long: %s\n", argv[a]); return 2; }
        p[i++] = 0;                 /* size, set below */
        p[i++] = 0;                 /* process request */
        p[i++] = GET_GENCMD_RESULT; /* tag */
        p[i++] = MAX_STRING;        /* buffer length */
        p[i++] = 0;                 /* request length */
        p[i++] = 0;                 /* error code, filled in */
        memset(p + i, 0, MAX_STRING);
        memcpy(p + i, argv[a], len + 1);
        i += MAX_STRING >> 2;
        p[i++] = 0;                 /* end tag */
        p[0] = i * sizeof *p;
        if (ioctl(fd, IOCTL_MBOX_PROPERTY, p) < 0) { perror("ioctl"); return 1; }
        printf("== %s (error %u)\n%.*s\n", argv[a], p[5], MAX_STRING, (char *)(p + 6));
    }
    close(fd);
    return 0;
}
```

## Appendix B. Booting Without a Disk, and a Menu

Paul, 9 December: "Is there a Raspberry Pi boot loader, or chain loader? Tell
me: if I'm on M.2 booting and remove the disk, can I boot eMMC or SD card?
Simple guide. Add a menu or fallback options if you can."

The guide is in the handbook, under *Raspberry Pi: What Boots It, and How to
Change It*: the boot chain, the fall-through rule, a table of what boots
when a disk is removed, the fallbacks that work today, the two ways to change
`BOOT_ORDER`, and the design for a menu chosen by a GPIO jumper. In short:
the CM4's bootloader skips a device only when it is absent or holds no
firmware. With `0xf25641` the card always wins, so a spare Copal card is the
rescue disk. A CM4 with eMMC boots its eMMC as mode 1, in the card's place.
The jumper menu is designed but not built: it needs testing on pukaki first.
