# A 32 GB Card Cannot Hold the Full Monty: Where the Space Went, a Text-Only Fleet Member, and What Else Fits a Small Card

*Paul Richeson · Lab Report — IEEE Format · 11 December 2026*

Paul Richeson: producer, animator, writer, coder, implementer, developer,
founder. Claude Code (Claude Opus 5.5): the team pair.
MIT License, Copyright (c) 2026 Paul Richeson. Copal Linux is an aggregation
of Alpine Linux, not a derivative work of it; Alpine and its packages remain
under their own licenses.

<!-- SPDX-License-Identifier: MIT -->

**Companions:** `docs/vienne-log.md` (this machine's running log),
`playbooks/Stages/12-stage-apps.sh` (the catalogue, its terminal filter and
its floor), `copal-prep.sh` (`guided_install`, `seq_for_profile`,
`require_network`), `playbooks/Stages/levels.list`, commits `2fd8e88` and
`cddee25`.

---

## Abstract: TL;DR, Question, Summary

**Von Glurt Approved** · 11 December 2026

**TL;DR.** The full monty does not fit a 32 GB card. vienne's 25.5 GiB root
filled in stage 12, nearly four hours into the run, and the screen then blamed the
network. Copal now warns before a level that will not fit, and it adds a
fourth level, **console**: the fleet's text-only member, which by our size
model needs about a third of the space.

**Question.** How much room does each install level need, why did a 32 GB
card run out, and what should Copal change so that a small card still
finishes with a working machine?

**Summary.** vienne is a Raspberry Pi 4 B on a 32.0 GB card (32,010,928,128
bytes), written by `make sd-pi3`. The full level ran stages 1, 2, 3, 8, 5, 6,
4, 17, 7 and 10. It filled the root in stage 12 after 146 catalogue packages
and 66 minutes of package time. The first failure was `maxima@testing` at
line 2561 of `copal.log`. After it, 120 packages were skipped as "the
filesystem is full", 15 `mkdir`/`cp` calls failed with "No space left on
device", and the next network check showed **NO NETWORK** about a disk that
was full. `df` read `/dev/mmcblk0p2 25.5G 25.5G 0 100% /`. Stage 8 had
nothing to grow: p2 already reached the end of the card.

We built a size model from Alpine's own index (v3.24 and edge/testing,
aarch64) and the packages the log shows were installed. What apk installed on
vienne comes to **13.12 GiB**. The apk cache, which stage 3 leaves switched on,
holds another **5.18 GiB** of downloaded packages. That leaves about **7.2
GiB** of the 25.5 GiB that apk does not account for. The model puts full
(stages 1 to 10 and all of stage 12) at 15.74 GiB installed plus 6.08 GiB of
cache, before stages 14, 18 and 9. It puts console at **8.25 GiB** installed
plus 2.58 GiB of cache.

Three changes are coded and pushed:
- The guided install warns below 50 GiB of disk at medium and full.
- Stage 12 stops while 2 GiB is still free.
- The network check says when the disk, not the network, is the problem.

The **console** level is also coded and pushed: stages 1, 2, 3, 8, 5, 6, 7,
10, 12, 16 and 13, with stage 12 limited to the catalogue's 182 terminal rows.

None of it has run on a Pi yet.

No video was made for this report: Paul asked for the report alone.

**Abstract.** A Copal full-automatic install on a Raspberry Pi 4 B with a 32
GB SD card ran out of space on its root filesystem halfway through stage 12,
the application catalogue. This report reads the card's install log and the
photographs of its screen, and builds a size model of each install level from
the Alpine package index. Using both, it accounts for where the space went:
packages, the apk cache, and everything apk does not track. It then describes
the changes made in response: a size warning in the guided install, a floor
under the catalogue, a corrected network diagnosis, and a new text-only level
for fleet members. It also weighs the further adaptations the case raises: a
smaller boot partition, no apk cache on an installed root, a smaller ext4
reserve, a compressed root filesystem, SquashFS and overlays, and the
Raspberry Pi 3's USB boot.

## I. Introduction

Copal installs in levels. A level is a list of stages chosen by one letter at
the first boot. Until today there were three:
- **server**: no display.
- **medium**: the X desktop and the catalogue.
- **full**, "the full monty": medium, plus Hyprland with the Linux Antiquity
  theme (stage 17) and Brave.

The README said a full run grows to 15–25 GB. vienne shows that figure was
low.

vienne was also one of the rare installs where the system lives on the SD
card itself. Most of the fleet now puts root on an NVMe or a large image, so
the card's size had not been tested against the full level until now.

Paul, 11 December: "We see the root of 25GB is 100% full. It occurred early
in the install process. I need a warning when I choose full monty, that it
won't fit, if it won't. [If] unsure, look at what the minimum install free
space should be; [a] warning at least." And: "Perhaps the easiest way to do
this [is] to have a Copal Fleet Member. A fleet member is a console member, a
TTY member: a headless computer for computing, CPU, and PHP and Rust and Go
and all TUI and CLI programs."

The run itself shows the fill was not early in the install. It came in stage
12, the eleventh of sixteen stages, nearly four hours in: stage 12 began
2 h 48 min after stage 2 and ran at least 66 minutes more. It only
looked early on the screen: the catalogue is where the package count climbs
fastest, and every stage after it failed at once.

## II. Three Passes

### A. For a five-year-old

The computer has a toy box, and the toy box is the card. We asked for every
toy in the shop, and the box filled up before the last ones were in. Then the
computer got confused and said "the shop is shut", when really the box was
full. Now, before it starts, the computer looks at the box and says "these
toys won't fit, do you want the smaller set?" The smaller set is all the toys
that live in words, with no pictures: a computer for thinking, not for
watching.

*Fig. 1. The big picture (use cases): who asks for what, and what the card
has to hold.*

```mermaid
flowchart LR
  paul(["Paul, at the Pi"])
  subgraph copal["Copal's first boot: the guided install"]
    u1(["Pick a level: s, c, m or f"])
    u2(["Be warned: this level will not fit"])
    u3(["Let it run, unattended, for hours"])
    u4(["Read what went wrong, afterwards"])
  end
  card[("The SD card: 32.0 GB<br/>p1 boot 3.7 GiB · p2 root 25.5 GiB")]
  paul --> u1 --> u2 --> u3 --> u4
  u3 --> card
  u4 --> card
```

*Fig. 2. Where vienne's 25.5 GiB went, from the size model (Section V-C).
The last slice is everything apk does not track; it is inferred, not
measured.*

```mermaid
pie showData
  title vienne's root at 100%, in GiB
  "Packages apk installed" : 13.12
  "apk's cache of downloads" : 5.18
  "Not apk's: npm, builds, Flatpak, docs, checkouts (inferred)" : 7.2
```

### B. For everyone

**What happened.** The full level installs a desktop, a second desktop, a
programmer's toolchain for some thirty languages, and a catalogue of more
than three hundred programs. That is more than a 32 GB card holds.

**Where the space went.** Three things share the root, and only one of them
is the programs you see:
1. **The installed packages**, 13.1 GiB.
2. **The apk cache**: a second copy of every package downloaded, kept by the
   package manager. A setting left over from the RAM-disk stage of the
   install leaves it on.
3. **Everything apk does not install.** Claude Code from npm, the Brave
   browser from Flathub, programs compiled from source, their checkouts,
   manuals, and fonts.

**How it failed.** When the card filled, every write failed together. The
install then checked the network, could not save what the mirror sent, and
reported "NO NETWORK", which sent the reader to the cable.

**What changed.** The guided install now looks at the disk before it starts
and warns if medium or full will not fit. The catalogue now stops with 2 GiB
still free, names what it left out, and leaves room for the stages after it.
A full disk is now reported as a full disk.

**The console level.** For the smaller card there is a new level, console.
It has no desktop at all. It boots to the text console and installs the
programmer's tools and the catalogue's terminal programs. It joins the fleet
if the card names one, so the fleet console can reach it over SSH. That is
the fleet member Paul described.

*Fig. 3. The flow (activity): choosing a level, now with the size check and
the console level.*

```mermaid
flowchart TD
  A["First boot: the card has not been set up"] --> B{"Level: s, c, m or f?"}
  B -- "s" --> S["server: 1 2 3 8 5 6 16 13"]
  B -- "c" --> C["console: 1 2 3 8 5 6 7 10 12 16 13<br/>stage 12: terminal rows only"]
  B -- "m or f" --> D{"disk_gib under 50?"}
  D -- "no" --> M["medium or full, as chosen"]
  D -- "yes" --> W["Warning: the disk size, the 25.5 GiB result,<br/>c for console, s for server, Enter to carry on"]
  W -- "c" --> C
  W -- "s" --> S
  W -- "Enter" --> M
  S & C & M --> R["auto_run: the stages, resuming across the stage 3 reboot"]
```

*Fig. 4. The parts (components): the card, its two partitions, and what
fills the root.*

```mermaid
flowchart LR
  subgraph card["SD card, 32,010,928,128 bytes (29.8 GiB)"]
    p1["p1 FAT32 COPALBOOT, 4.0 GB<br/>/boot: 173.9 MB used<br/>BOOT_SIZE=4G by default"]
    subgraph p2["p2 ext4 COPALROOT, 25.5 GiB as /"]
      i["/usr, /lib, /etc: packages apk installed"]
      k["/var/cache/apk: a copy of every download<br/>(/etc/apk/cache points here)"]
      n["/home, /opt, /var/lib/flatpak, ~/code:<br/>what apk does not track"]
      r["ext4's reserve for root: 5% by default"]
    end
  end
```

### C. For the engineer

**The fill condition.** Let *R* be the root filesystem's usable size, *P*
the set of packages a level installs, closed over their dependencies. For
each package *i* in *P*, let *I<sub>i</sub>* be its installed size and
*S<sub>i</sub>* its download size (APKINDEX fields `I:` and `S:`). Let *c* be
1 when the apk cache is on and 0 when it is off, *N* the bytes written
outside apk, and *f* the free space the install needs to keep. A level fits
when

  *U* = Σ<sub>*i*∈*P*</sub> (*I<sub>i</sub>* + *c*·*S<sub>i</sub>*) + *N* ≤ *R* − *f*.

For vienne, *R* = 25.5 GiB as `df` reports it. Over the packages the log
shows installed, Σ*I* = 13.12 GiB and Σ*S* = 5.18 GiB, and *c* = 1 (stage 3
repoints `/etc/apk/cache` to `/var/cache/apk`; nothing ever cleans it). With
*U* = *R* at the moment of failure, *N* ≈ 25.5 − 18.30 = **7.2 GiB**. That
figure is inferred. It has to be measured on the card (Section VII, item 1).

**The level check.** `guided_install` reads *G* = `disk_gib "$DISKDEV"`,
which is the disk's 512-byte sector count divided by 2 097 152, rounded
down. For vienne, *G* = ⌊62 521 344 / 2 097 152⌋ = 29. It warns when *G* <
*G*<sub>min</sub> = 50 at medium or full. The threshold lets a 64 GB card
(about 59.5 GiB) pass and catches a 32 GB card.

**The catalogue's floor.** Before each package, stage 12 reads *F* =
`free_mb` (the `Available` column of `df -m /`). Once *F* < *f*, with *f* =
`COPAL_RESERVE_MB` = 2048, it installs nothing more and names what it left
out. *f* is what stages 14, 18, 16 and 13, the logs and apk's own index need
after it. `require_network` now checks *F* first. Below 64 MB it reports a
full disk and returns, instead of waiting for a cable.

**The ext4 reserve.** ext4 keeps *m*·*R* for root, with *m* = 5% by default
(`tune2fs -m`): 1.27 GiB on vienne. The installer runs as root, so it used
that reserve too, and `Available` read 0. At *m* = 1% the reserve is 0.26
GiB, which frees 1.0 GiB on this card.

**A compressed root.** On btrfs with `compress=zstd`, the space used is about
*U*/*ρ*, where *ρ* is the compression ratio of the files written. We have not
measured *ρ* for a Copal root. This report makes no claim for it until it is
measured.

*Fig. 5. Over time (sequence): the full disk, read as no network, and now
read as a full disk.*

```mermaid
sequenceDiagram
  participant S12 as stage_apps (12)
  participant T as try_add
  participant A as apk
  participant FS as ext4 root
  participant N as require_network
  S12->>T: maxima@testing
  T->>A: apk add maxima@testing
  A->>FS: write
  FS-->>A: ENOSPC
  A-->>T: "No space left on device"
  T-->>S12: skipped -- the filesystem is full (x120)
  S12->>N: next stage, or copal-fonts
  N->>A: fetch the index (net_probe)
  A->>FS: write the index
  FS-->>A: ENOSPC
  A-->>N: the mirror "does not answer"
  Note over N: before cddee25: NO NETWORK, wait for the cable
  Note over N: after: free_mb < 64, so "the root filesystem is full", return 1
```

*Fig. 6. The states of free space during stage 12, after `cddee25`.*

```mermaid
stateDiagram-v2
  [*] --> Room: F >= 2048 MB
  Room --> Room: install the next catalogue package
  Room --> Floor: F < COPAL_RESERVE_MB
  Floor --> Floor: skip, add the name to "left out"
  Floor --> Done: the list is finished; warn, name them
  Room --> Done: the list is finished
  Done --> [*]
  Room --> Full: one package larger than the floor
  Full --> Done: try_add skips it; F < 64 MB, so the next network check says full
```

## III. Materials

| Item | Detail |
| --- | --- |
| Machine | vienne: Raspberry Pi 4 Model B |
| Card | 32.0 GB SD, 32,010,928,128 bytes. p1 FAT32 COPALBOOT, 4,000,002,048 bytes. p2 ext4 COPALROOT, 28,009,562,112 bytes, 25.5 GiB as a filesystem |
| Image | `make sd-pi3`: build `03800be9`, 2026-12-11T03:45:58Z, target `pi3`, `aarch64`, Alpine 3.24.1, git `dfc3257`, not dirty |
| Level | `full` (`copal-profile` on the card) |
| Evidence | Two photographs of the screen (IMG_4066: the end of stage 12 and the NO NETWORK screen; IMG_4067: the login banner and `df -h`). The card's `copal.log` (2,976 lines), `copal-auto`, `copal-timings` and `copal-build`, read on the Mac |
| Package index | Alpine `APKINDEX.tar.gz`, aarch64, `v3.24/main`, `v3.24/community` and `edge/testing`, fetched 11 December 2026 |
| Model | `size_model.py` (Appendix A): Python 3, standard library only |

## IV. Method

1. The photographs were read for the failure and the disk usage.
2. The card was put in the Mac. Its boot partition, which holds the install's
   log and state, was read there. The ext4 root cannot be read on macOS, so
   nothing in it was measured.
3. The stage times come from `copal-timings` (START and END epochs). The
   package outcomes come from `copal.log`: a requested package is a line
   `   NAME (Ns)`, and a failure is the `!! skipped NAME -- REASON` line after
   it.
4. The size model reads the three APKINDEX files, the log's installed
   packages per stage, and the catalogue table from `copal-prep.sh`. For each
   package set, it resolves the dependency closure through the index's `D:`
   and `p:` fields, and adds up `I:` and `S:`. The console set is:
   - the early stages as logged;
   - stage 7 as logged, less what console leaves out (Geany, Chromium, the
     terminal emulators, Tilda, Guake);
   - stage 10 less `feh` and `gpicview`;
   - the catalogue's `t` and `h` rows that pass the aarch64 gate, less stage
     12's standing exclusions.
5. The level sequences and the terminal filter were run on the Mac against
   the functions generated into `copal-prep.sh`. The generated
   `copal-init.sh` was parsed with `dash -n`.

## V. Results

### A. The run

| Stage | What | Time | Outcome |
| --- | --- | ---: | --- |
| 1 | base configuration | — | done (its START is before the clock was set) |
| 2 | ext4 and the apk cache | 57 s | done |
| 3 | root onto p2, reboot | 2 min 9 s, with the reboot | done |
| 8 | grow p2 | 0 s | "Nothing to do -- /dev/mmcblk0p2 already reaches the end of the card." |
| 5, 6 | zram; the SSH key | 5 s; 2 s | done |
| 4 | X.Org and i3 | 12 min 6 s | done |
| 17 | Hyprland and Antiquity | 10 min 22 s | done |
| 7 | the development environment | 2 h 8 min 41 s | done. The slowest: `ghc` 180 s, `chromium` 158 s, `dotnet9-sdk` 113 s, `cool-retro-term` 94 s, `zig` 75 s |
| 10 | peripherals and media | 13 min 39 s | done |
| 12 | the catalogue, "everything" | 146 packages, 66 min of package time, then full | 120 skipped "the filesystem is full"; the first was `maxima@testing` (log line 2561, after `octave`) |
| after | the network check | — | NO NETWORK, "the mirror dl-cdn.alpinelinux.org does not answer" (IMG_4066) |

At the next login (IMG_4067): `/dev/mmcblk0p2 25.5G 25.5G 0 100% /` and
`/dev/mmcblk0p1 3.7G 173.9M 3.5G 5% /boot`. The banner's slowest packages
were wesnoth 244 s, widelands 223 s, kmail 216 s (+125 pulled in), retroarch
195 s, and ghc 180 s.

### B. The levels, as the installer now runs them

Generated `seq_for_profile`, run on the Mac:

| Level | Stages, in order |
| --- | --- |
| server | 1 2 3 8 5 6 16 13 |
| **console** | 1 2 3 8 5 6 7 10 12 16 13 |
| medium | 1 2 3 8 5 6 4 7 10 12 14 18 9 16 13 |
| full | 1 2 3 8 5 6 4 17 7 10 12 14 18 9 16 13 |

The catalogue for aarch64 has 328 rows:
- 146 are graphical (mode `x`);
- 74 are terminal programs (`t`);
- 108 are command-line tools (`h`).

Console's "everything" comes to 204 packages, from the 182 `t` and `h` rows.
Its minimal set comes to five: `links lynx bombadillo 7zip unzip`.

### C. Simulation: the size model

*Table 1. Dependency closures against Alpine's aarch64 index. Installed is
what lands in `/usr` and the rest; the cache is the downloads apk keeps while
`/etc/apk/cache` exists. Neither column includes what apk does not install.*

| Set | Asked for | With dependencies | Installed (GiB) | apk cache (GiB) |
|---|---:|---:|---:|---:|
| vienne as run (stages 1–10, 12 until full) | 414 | 1,603 | 13.12 | 5.18 |
| full: stages 1–10 and all of stage 12 (not 14, 18, 9) | 533 | 1,959 | 15.74 | 6.08 |
| **console: 1–3, 5–8, 10, 12 terminal rows** | 341 | 1,182 | **8.25** | 2.58 |
| stage 7 as run, alone | 154 | 776 | 6.46 | 1.99 |
| stage 7 at console, alone | 144 | 583 | 5.82 | 1.73 |
| stage 12 everything (full), alone | 342 | 1,654 | 14.27 | 5.57 |
| stage 12 terminal rows, alone | 203 | 862 | 6.98 | 2.21 |

Over console's other stages, the terminal rows add 2.02 GiB installed and
0.70 GiB of cache. The largest are `fpc` 349 MiB, `openjdk11-jre-headless`
151 MiB, `python3-dev` 125 MiB, `hugo` 90 MiB and `maxima` 66 MiB. The
largest packages in the full set are `ghc` 1,069 MiB, `widelands` 637 MiB,
`vscodium` 563 MiB, `wesnoth` 549 MiB, `fpc` 349 MiB, `libretro-database` 323
MiB and `chromium` 305 MiB.

*Fig. 7. Installed size and cache by set, in GiB (Table 1).*

```mermaid
xychart-beta
  title "apk's share of the root, by level (GiB)"
  x-axis ["vienne as run", "full, 1-10 + 12", "console"]
  y-axis "GiB" 0 --> 26
  bar [18.30, 21.82, 10.83]
  line [25.5, 25.5, 25.5]
```

The bars are installed plus cache. The line is vienne's 25.5 GiB root. Full
is over the line before *N* is added, and before stages 14, 18 and 9 run.
Console is under it with 14.7 GiB to spare for *N*.

## VI. Discussion: The Questions, Answered

1. **A warning when full will not fit.** Done (`2fd8e88`, extended in
   `cddee25`).
   - It shows at medium and full when the disk is under 50 GiB, because
     medium is nearly as large: full adds only stage 17 and Brave.
   - It names the disk's size and vienne's result, then offers console or
     server. Enter carries on.
   - It is a warning, not a refusal, as Paul asked.
2. **The minimum for each level.** For full, more than 25.5 GiB of root, by
   measurement. Table 1 puts stages 1–10 and 12 at 21.8 GiB of apk alone, and
   *N* and stages 14, 18 and 9 come on top. A 64 GB card is the floor we
   recommend. For console, about 10.8 GiB of apk with the cache, or 8.3
   without it, plus its *N*. Console skips Brave, Chromium and Antiquity,
   which are three of the things in vienne's 7.2 GiB, so its *N* should be
   smaller. On a 32 GB card that leaves at least 7 GiB to spare, by the
   model. It needs a run to confirm.
3. **Expanding the disk.** Already done: stage 8 found p2 at the end of the
   card. The space a 32 GB card can still give is:
   - the boot partition: 3.5 GiB of it is empty;
   - the apk cache: about 5.2 GiB;
   - the ext4 reserve: about 1.0 GiB.

   Item 4 takes each in turn.
4. **The adaptations a small card needs**, in order of what they free:
   - **No apk cache on an installed root.** Alpine keeps a local cache for
     diskless and data-disk installs, where the packages must be fetched
     again at every boot [1], [2]. An installed root needs none. Stage 3 now
     only repoints the link that stage 2 made. Removing it would free about
     5.2 GiB on vienne. This has to be measured on the card before it is
     changed (Section VII, item 1).
   - **A smaller boot partition.** `BOOT_SIZE` defaults to `4G`, and the
     comment beside it says about 110 MB is used. vienne's `/boot` holds
     173.9 MB. `BOOT_SIZE=1G make sd-pi3` gives the root about 2.7 GiB more,
     and it needs no change to the code.
   - **A 1% ext4 reserve** (`tune2fs -m 1`) [6]: about 1.0 GiB on this card.
   - **Compression.** btrfs with `compress=zstd` compresses every file as it
     is written, transparently to apk. It is copy-on-write, so snapshots cost
     nothing until files change [4]. It fits as a choice in stage 3, which
     formats p2. Its ratio on a Copal root is not measured.
   - **SquashFS** is read-only and compressed [7]. Alpine's own boot media
     use it for `modloop`. Under an overlay [8], it suits large read-only
     data, such as TeX Live or the emulators' and games' data. It does not
     suit the system itself, because apk writes into `/usr`.
5. **The Raspberry Pi 3's other tricks.** Copal already does several of the
   usual ones:
   - zram swap, with `vm.swappiness=100` [5];
   - `/tmp` in RAM at 20% of memory, and `/var/log` in RAM at 32 MB;
   - `noatime` and `commit=600` on the root (vienne's fstab, log lines 476
     to 487).

   The ones left:
   - USB boot. A Pi 3 B+ can boot from a USB drive as it is shipped. A Pi
     3 B needs its one-time USB boot bit set first [3]. A USB SSD is faster
     than a card, and does not wear out the same way.
   - `gpu_mem=16` at the console level, since it has no desktop. That gives
     the GPU's memory back to Linux.
   - A read-only root, which stage 15 already describes.
6. **A fleet member: a TTY, text-only mode.** Done as the console level.
   - It has no display server. It boots to the TTY, where tmux and SSH are
     the terminals.
   - It installs the toolchains: C, Rust and `rust-analyzer`, Go and
     `gopls`, PHP with Composer and Xdebug, Python, and Claude Code with its
     Rust plugin.
   - It installs every terminal program and command-line tool in the
     catalogue.
   - It runs stage 16, so a card written for a fleet joins it.
   - Stage 14's command-line tools (ngspice, the TeX and maths tools, the
     trackers) are not in it yet. Stage 14 has no terminal-only path.
7. **`make sd-pi3`.** Yes. vienne's card was written by it (`COPAL_BUILD_TARGET="pi3"`, `aarch64`), and it booted a Pi 4 B. The next card from it carries `cddee25`.

## VII. Findings and Action Items

| # | Finding | Action |
| --- | --- | --- |
| 1 | 7.2 GiB of vienne's root is not apk's, and the 5.18 GiB cache is a model, not a measurement | **To measure** on vienne, one command: `doas du -xsh /var/cache/apk /usr /home /root /opt /var/lib/flatpak /usr/local` |
| 2 | Full and medium do not fit a 32 GB card | **Coded** (`2fd8e88`, `cddee25`): a warning below 50 GiB that offers console or server |
| 3 | The catalogue filled the disk, and every stage after it failed | **Coded** (`cddee25`): stage 12 stops while 2 GiB is free (`COPAL_RESERVE_MB`) and names what it left out |
| 4 | A full disk was reported as NO NETWORK | **Coded** (`cddee25`): `require_network` says the root is full below 64 MB free |
| 5 | No text-only level | **Coded** (`cddee25`): console, the fleet member |
| 6 | Stage 12 asked "the terminal programs anyway?" on a machine with no X, then installed the graphical ones too. Unattended, the question took the answer meant for the next one and skipped the stage | **Fixed** (`cddee25`): with no X, only the terminal rows install, and the question is answered yes in auto mode |
| 7 | The apk cache stays on after stage 3, and nothing cleans it | **To decide** once item 1 has been measured: remove the cache link in stage 3, or `apk cache clean` at the end |
| 8 | `BOOT_SIZE=4G` leaves 3.5 GiB of a 32 GB card empty | **Now**: `BOOT_SIZE=1G make sd-pi3` for a 32 GB card. To decide: a smaller default for small cards |
| 9 | ext4 keeps 5% for root | **To code**: `tune2fs -m 1` in stage 3 on a card |
| 10 | No compressed root | **To code**: btrfs with zstd as a stage 3 choice; measure *ρ* first |
| 11 | Stage 14 has no terminal-only path | **To code**: its command-line bundles at console |
| 12 | `dfc3257` wrote stage 1's network check into `copal-prep.sh` only, so the next `make sync-playbooks` would have dropped it | **Fixed** (`cddee25`): the check is now in the playbook |
| 13 | `make lint` stops at its first line on macOS, because `sh -n` cannot read `exec > >(...)`. This was already so before these changes | **To fix**: lint that line with `bash -n` |
| 14 | No `gpu_mem` setting at console, which has no desktop | **To code**: `gpu_mem=16` in `usercfg.txt` at console |

## VIII. What Was Left Out

- **Nothing on the ext4 root was measured.** macOS cannot read ext4, so the
  cache and *N* come from the model.
- **Nothing was run on a Pi.** That includes the console level and the floor.
- **The model ignores dependency choices.** It takes the first provider when
  several packages provide one name. It does not model stages 14, 18 and 9,
  or anything outside apk.
- **The diagrams are not animated.** They are Mermaid in the Markdown, were
  not rendered here to check them, and there is one per paragraph of each
  pass, not two.
- **There is no video and no read-along.**

## References

[1] Alpine Linux, "Local APK cache," *Alpine Linux Wiki*. [Online].
Available: https://wiki.alpinelinux.org/wiki/Local_APK_cache

[2] Alpine Linux, "Diskless Mode," *Alpine Linux Wiki*. [Online].
Available: https://wiki.alpinelinux.org/wiki/Diskless_Mode

[3] Raspberry Pi Ltd., "Raspberry Pi boot modes: USB mass storage boot,"
*Raspberry Pi Documentation*. [Online]. Available:
https://www.raspberrypi.com/documentation/computers/raspberry-pi.html

[4] Btrfs developers, "Compression," *BTRFS documentation*. [Online].
Available: https://btrfs.readthedocs.io/en/latest/Compression.html

[5] The Linux kernel developers, "zram: Compressed RAM-based block devices,"
*The Linux Kernel documentation*. [Online]. Available:
https://docs.kernel.org/admin-guide/blockdev/zram.html

[6] T. Ts'o, "tune2fs(8)," *Linux manual page*. [Online]. Available:
https://man7.org/linux/man-pages/man8/tune2fs.8.html

[7] The Linux kernel developers, "Squashfs 4.0 filesystem," *The Linux
Kernel documentation*. [Online]. Available:
https://docs.kernel.org/filesystems/squashfs.html

[8] The Linux kernel developers, "Overlay filesystem," *The Linux Kernel
documentation*. [Online]. Available:
https://docs.kernel.org/filesystems/overlayfs.html

[9] Alpine Linux, "Apk spec: APKINDEX format," *Alpine Linux Wiki*.
[Online]. Available: https://wiki.alpinelinux.org/wiki/Apk_spec

## Appendix A. The Size Model

`tools/card-space-model.py` (in the repository), run as:

```sh
python3 tools/card-space-model.py DIR
```

`DIR` holds `apkidx/<repo>/APKINDEX` for `v3.24_main`, `v3.24_community` and
`edge_testing` (aarch64), `model/vienne-copal.log` (the card's `copal.log`),
and `model/catalogue.txt` (the body of `catalogue()` from `copal-prep.sh`).
Its output is Table 1.
