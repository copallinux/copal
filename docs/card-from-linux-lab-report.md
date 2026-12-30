# Writing a Card from Linux: Three Causes, a Wrong Test, and a Build That Keeps Its Own Log

*Paul Richeson · Lab Report — IEEE Format · 27 October 2026 · a whole card at run 6*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

Companions: `docs/legacy-bios-lab-report.md` (Section X, item 9: the first
two causes, in brief); `docs/pc-install-lab-report.md` (the stick
`make sd-pc` writes, on its first real PC); orrery's
`docs/cuda-node-lab-report.md` (the 1080 Ti machine that run 6's card
installed Ubuntu 24.04 on).

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-card-from-linux/form/seal.html)

**TL;DR.** Run on Linux for the first time, make sd-pc stopped with the stick half written and asked for the password about ten times a run. Five causes were found and fixed, the setgid folders that cp -Rp cannot copy onto FAT only once the build kept its own log; run 6 wrote a whole card in 56 s and asked for the password once.

**Question.** Why could make sd-pc not write a Copal card from Linux as it does from the Mac, and what did it take to find out?

**Summary.** make sd-pc had only ever been run on the Mac. On saskatchewan, Copal on Alpine 3.24.3, run as an ordinary user through doas onto a 28.6 GB SanDisk stick, it stopped three times with the stick partitioned but incomplete, and every run asked for the password about ten times. Runs 1 and 2 left the stick empty: the disk layer mounted the FAT partition as root, FAT stores no owners, and the build, copying as the person, was refused; it now mounts with the person's uid and gid. The passwords: OpenDoas remembers one per parent process, and every disk step was a new process; the steps now go through doas from the build's own process. Run 3 copied all 399 MB and ended about 10 s later, unexplained. Claude named the right cause, cp -Rp, then withdrew it after a test made in /tmp, whose folders carry no setgid bit. Once the build kept its own log, run 4's STOPPED line named it: every folder under ~/code carries the setgid bit, which FAT cannot store, so cp -Rp exits 1 after a complete copy and set -e ends the build; Linux now copies with cp -R. Run 5's log named two more: GNU tar spells bsdtar's --uid 0 --gid 0 as --owner=0 --group=0, and a checksum sent through doas dropped a good Ubuntu 26.04 download; only device verbs go through doas now. Command substitutions were new parents too, so the verbs that return output now run in the build's own process. Run 6 wrote the first whole Copal card from Linux in 56 s, with no STOPPED line, asking for the password once, and the card booted the 1080 Ti machine and installed Ubuntu 24.04 over the network.

!html(copal-card-from-linux/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later work used the card this report made. On 28 October, orrery's *A CUDA Node for the Fleet* records calber, the 1080 Ti machine, installed with Ubuntu 24.04.5 LTS by "Install Ubuntu 24.04 LTS Server (network)" from a Copal stick written on saskatchewan: the boot Section VII asked for. It draws this report's lesson from the other side: there, a step that printed nothing for five minutes was downloading at 7.7 MB a second. On 4 November, orrery's *An Old Server, Warm Again* booted Copal on a Supermicro X8DT3-LN4F, whose firmware is legacy BIOS only, from a stick make sd-pc wrote with GRUB's boot code in sector 0; it does not say on which machine the stick was written. No later report counts the passwords of another write from Linux.

<!-- /form:update -->

**Abstract.** `make sd-pc` had only ever been run on the Mac. Run on saskatchewan (Copal on
Alpine, as an ordinary user, through `doas`), it stopped three times with a
stick partitioned but incomplete, and asked for the password about ten
times. Three causes, all fixed: the stick's FAT partition was mounted by
root, so the build could not write to it; OpenDoas remembers a password per
parent process, while every disk step was a new process; and `cp -Rp`
exits 1 on Linux after copying everything, because the source folders carry
the setgid bit (inherited from `~/code`), which FAT cannot store. The third
was first named correctly, then wrongly "disproved" by a test that left out
the one property that mattered, and found for certain only once the build
kept its own log, which it now does for every run, naming the line of any
failed command that ends it. *[Correction, 8 December 2026: The abstract counts the first three runs. The body numbers five causes: after the third (Section V), a fourth and a fifth, GNU tar's owner options and a checksum sent through doas, which the log named in run 5 (Section VI-A); the build stopped in runs 4 and 5 as well, and run 6 wrote a whole card (Section VI-C).]*

<!-- form:g1 -->

!html(copal-card-from-linux/form/g1.html)

<!-- /form:g1 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** A Mac knew how to fill a little memory stick with everything a new computer needs to start Copal. This time a different computer, one running Linux, tried to fill the stick, and it kept getting stuck. First, the stick's drawer was locked so that only the boss could put things in, and the helper doing the copying was not the boss. Then the computer kept asking for the secret word, again and again, about ten times. Then it copied everything, stopped, and said nothing about why. Someone guessed the right reason, but tried the guess in the wrong place, and decided it was wrong. So the computer was taught to keep a diary of everything it did. The diary showed exactly where it stopped. After a few more fixes, it filled a whole stick and asked for the secret word just once. (Figs. P1 and P2.)

!html(copal-card-from-linux/form/pass1.html)

**For everyone.** Copal's stick build, make sd-pc, writes a USB stick that installs Copal on a PC. It had only ever run on a Mac. Paul ran it on saskatchewan, a Linux machine, as an ordinary user who gets root through doas, while the Mac watched over SSH. In order, the build partitions the stick, mounts its FAT partition, copies the payload, writes its own files, and checks them. Runs 1 and 2 stopped at the copy, because the partition had been mounted as root. Run 3 copied everything, then stopped without a word. Every run asked for the password about ten times. Claude named the cause, the copy command, then wrongly withdrew it after a test in the wrong folder. So the build began to keep its own log, and on the next run its STOPPED line named the command. Run 5's log named two more causes; run 6 wrote a whole card. (Figs. P3 and P4.)

!html(copal-card-from-linux/form/pass2.html)

**For the engineer.** FAT stores no owners, so the partition doas mounted with no options was root's, and the build, as uid 1000, was refused; it now mounts with the person's uid and gid as options. OpenDoas files a remembered password under k = (p, s, c, t₀, u), where p is the parent's PID, s its session, c its terminal, t₀ its start time and u the user, and asks again unless a record with that k is younger than T = 300 s. A build is asked P = n times, where n is the number of distinct keys among its doas calls: one per sh, one per command substitution; from the build's own process, n = 1. A folder of mode 2755 carries the setgid bit, 2000 in octal; FAT stores no mode, so cp -p exits e = 1 after copying every file, and set -e ends the build when e ≠ 0 at the top level, which the ERR trap names. (Figs. P5 and P6.)

!html(copal-card-from-linux/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-card-from-linux/form/map1.html)

<!-- /form:map1 -->

Write a Copal PC stick from a Linux machine, as the Mac does, and record
where Linux differs.

<!-- form:s1 -->

!html(copal-card-from-linux/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-card-from-linux/form/map2.html)

<!-- /form:map2 -->

| Item | Detail |
| --- | --- |
| Host | saskatchewan: Copal on Alpine 3.24.3, x86_64, user `user` in `wheel`; `doas` with `permit persist :wheel`; GNU coreutils `cp` |
| Stick | SanDisk Ultra USB 3.0, 28.6 GB (`sde`) |
| Checkout | `~/code/copal`, at `f87d68e`, then `cb1a363`, `8016993`, `36dece9` as the fixes landed |
| Watching | the Mac, over SSH: `pgrep`, `/proc/mounts`, `df`, the cache folder, every 10 s |

<!-- form:s2 -->

!html(copal-card-from-linux/form/s2.html)

<!-- /form:s2 -->

## III. The runs

<!-- form:map3 -->

!html(copal-card-from-linux/form/map3.html)

<!-- /form:map3 -->

| Run | Time | What was seen | Cause |
| --- | --- | --- | --- |
| 1 | about 15:40 | the stick partitioned, `sde1` mounted at `~/.copal/mnt/sde1`, **empty**; no `copal-prep` running | 1 |
| 2 | 15:44:39 to 15:46:09 | the same, again | 1 |
| 3 | 15:50:17 to 15:52:17, at `36dece9` | the payload copied in full (`EFI`, `apks`, `boot`, 399 MB, mounted `uid=1000`); then nothing the build writes itself: no `answers.txt`, `copal-init.sh`, `tools/`, netboot.xyz or Ubuntu; ended about 10 s after the copy. Paul saw "Partition contains vfat signature" | **unexplained** |

<!-- form:s3 -->

!html(copal-card-from-linux/form/s3.html)

<!-- /form:s3 -->

And in every run, the password about ten times: cause 2.

<!-- form:g2 -->

!html(copal-card-from-linux/form/g2.html)

<!-- /form:g2 -->

## IV. Causes found

<!-- form:map4 -->

!html(copal-card-from-linux/form/map4.html)

<!-- /form:map4 -->

**1. The FAT partition belonged to root.** `linux_mount` in
`tools/copal-disk.sh` ran `doas mount /dev/sde1 ...` with no options. FAT
stores no owners, so the mounted tree belongs to whoever mounted it:
`drwxr-xr-x root root`, `vfat rw,...,fmask=0022,dmask=0022`, and
`touch` as `user` answered "Permission denied". The build copies the
payload as the person running it, so it was refused before the first file.
On macOS, `diskutil` mounts a card as the person who plugged it in, which is
why this never showed there.

<!-- form:s4 -->

!html(copal-card-from-linux/form/s4.html)

<!-- /form:s4 -->

*Fix* (`cb1a363`, `8016993`): mount with `uid=` and `gid=` of the person,
and if the filesystem refuses those options (not FAT), mount plainly. The
type is not asked for first, because `lsblk` reports no `FSTYPE` to a
non-root user on Alpine, which has no udev. *Checked* in run 3: mounted
`uid=1000,gid=1000`, writable, and the payload copied.

<!-- form:g3 -->

!html(copal-card-from-linux/form/g3.html)

<!-- /form:g3 -->

<!-- form:b1 -->

!html(copal-card-from-linux/form/b1.html)

<!-- /form:b1 -->

**2. The password, about ten times.** Copal sets `permit persist :wheel`,
but OpenDoas keeps a successful password per *parent process* (its
timestamp is keyed by the parent's PID and session), not per terminal. The
build runs `sh tools/copal-disk.sh VERB` for each disk step, a new process
each time, so each `doas` inside it asked again.

<!-- form:s5 -->

!html(copal-card-from-linux/form/s5.html)

<!-- /form:s5 -->

*Fix* (`36dece9`): on Linux, `copal-prep.sh` runs each disk step through
`doas` from its own process, the same for the whole build, so `persist`
covers them all. Inside, the disk layer runs as root, so the person's
`uid:gid` and mount folder are handed in (`COPAL_OWNER`,
`COPAL_MOUNT_ROOT`), or the stick would be root's and under `/root`.
macOS is unchanged: `sudo` remembers per terminal there. *Not yet seen in
a run.*

<!-- form:g4 -->

!html(copal-card-from-linux/form/g4.html)

<!-- /form:g4 -->

## V. The third stop: setgid folders and `cp -Rp`

<!-- form:map5 -->

!html(copal-card-from-linux/form/map5.html)

<!-- /form:map5 -->

After a full copy the build reaches, in order: removing macOS metadata
(`dot_clean` if present, then `rm -rf` and `find -delete`, each with `||
true`), the step gate "Write the answer file...", which waits for Enter on
`/dev/tty`, then `cat > "$MNT/answers.txt"`. `answers.txt` was never
written, so it stopped in those few lines.

<!-- form:s6 -->

!html(copal-card-from-linux/form/s6.html)

<!-- /form:s6 -->

**A right cause, a wrong test.** Claude first said that `cp -Rp`, the
payload copy, fails on Linux because FAT cannot hold what `-p` keeps, and
that its error ended the build. Then a test seemed to disprove it: `cp -Rp`
of a file in a new folder onto the mounted stick exited 0, as did a folder
of mode `700`; and a copy that had finished all 399 MB seemed unlikely to
have failed. The claim was withdrawn and the cause called unexplained. The
test was wrong, not the claim: it was made in `/tmp`, whose folders carry
no setgid bit.

<!-- form:g5 -->

!html(copal-card-from-linux/form/g5.html)

<!-- /form:g5 -->

<!-- form:b2 -->

!html(copal-card-from-linux/form/b2.html)

<!-- /form:b2 -->

**Found, with the log** (section VI), on the fourth run:

```
cp: preserving permissions for '.../COPALBOOT/./boot/dtbs-virt': Operation not permitted
cp: preserving permissions for '.../COPALBOOT/./boot/dtbs-lts': Operation not permitted
cp: preserving permissions for '.../COPALBOOT/./boot': Operation not permitted
cp: preserving permissions for '.../COPALBOOT/./EFI/BOOT': Operation not permitted
cp: preserving permissions for '.../COPALBOOT/./EFI': Operation not permitted
cp: preserving permissions for '.../COPALBOOT/.': Operation not permitted
copal-prep.sh: STOPPED at line 2067 (exit 1): ( cd "$SRC" && cp -Rp . "$MNT/" )
```

<!-- form:g6 -->

!html(copal-card-from-linux/form/g6.html)

<!-- /form:g6 -->

Only folders, every one of them. On saskatchewan every folder under
`~/code` is `drwxr-sr-x`: the setgid bit, inherited from `~/code` itself,
and so carried by every folder of the cached payload. `cp -p` copies every
file and only afterwards sets each folder's mode, setgid included, which
FAT cannot store: `Operation not permitted`, exit 1, and `set -e` ended the
build after a complete copy. That is the evidence of all three runs. *[Correction, 8 December 2026: Section III's table gives runs 1 and 2 to cause 1: the partition mounted by root and left empty, nothing copied. Of its three runs, only run 3 copied the payload in full and then stopped, as this cause does.]* The
Mac's folders have no setgid, which is why it never showed there.

<!-- form:s7 -->

!html(copal-card-from-linux/form/s7.html)

<!-- /form:s7 -->

*Reproduced* on the stick: a folder of mode `2755` copied with `cp -Rp`:
the same message, exit 1; with `cp -R`: exit 0.

<!-- form:g7 -->

!html(copal-card-from-linux/form/g7.html)

<!-- /form:g7 -->

*Fix:* on Linux the payload is copied with `cp -R`; macOS keeps `cp -Rp`.
Modes and times mean nothing on a FAT boot partition.

<!-- form:g8 -->

!html(copal-card-from-linux/form/g8.html)

<!-- /form:g8 -->

<!-- form:b3 -->

!html(copal-card-from-linux/form/b3.html)

<!-- /form:b3 -->

**"Partition contains vfat signature."** That warning is `sfdisk`'s or
`fdisk`'s, from the partitioning step much earlier, when the new partition
starts where the previous attempt's FAT was. On its own it is harmless (the
partition is formatted next). Whether it was a question waiting for an
answer, and whether a keystroke meant for a later gate was taken by it, is
not known.

<!-- form:g9 -->

!html(copal-card-from-linux/form/g9.html)

<!-- /form:g9 -->

**Why it took a log to find:** the build's output was on Paul's terminal
and the stop was `set -e`'s, which prints nothing; and the test made in its
place had left out the condition that mattered. The log's `STOPPED` line
named the command on the first run that had it.

<!-- form:g10 -->

!html(copal-card-from-linux/form/g10.html)

<!-- /form:g10 -->

## VI. The build keeps its own log (`copal-prep.sh`, `Makefile`)

<!-- form:map6 -->

!html(copal-card-from-linux/form/map6.html)

<!-- /form:map6 -->

| Change | What it gives |
| --- | --- |
| every run copies all it prints to `build/copal-prep-STAMP.log`; `build/copal-prep-last.log` points to the newest | the output survives the terminal, and can be read over SSH |
| the exit trap prints `Log: <path>   (make lastlog)` | the path is the last thing on screen |
| an `ERR` trap (with `set -E`): `copal-prep.sh: STOPPED at line N (exit X): <command>`, at the top level only (`BASH_SUBSHELL = 0`), since inside `$(...)` a failing command does not end the build | a `set -e` stop names itself |
| `make lastlog [N=40]` | the newest log's path and its last N lines |

<!-- form:s8 -->

!html(copal-card-from-linux/form/s8.html)

<!-- /form:s8 -->

The step gates read `/dev/tty`, not standard input, so they are not
affected by the copy. A caller that already logs sets `COPAL_PREP_LOG`.

<!-- form:g11 -->

!html(copal-card-from-linux/form/g11.html)

<!-- /form:g11 -->

<!-- form:b4 -->

!html(copal-card-from-linux/form/b4.html)

<!-- /form:b4 -->

*Checked* on the Mac: a full `./copal build pc --auto` wrote
`build/copal-prep-20261027-155522.log`, `copal-prep-last.log` pointed to
it, its last line was the `Log:` line, `make lastlog N=6` showed it, and it
had no `STOPPED` line (a complete build must have none). The trap, in a test
script: silent for failures that do not stop the build (`$(false ||
true)`, `if false`, `false && true`, a failing `grep` inside `$(...)`), and
for `cp /nonexistent` inside a function, `STOPPED at line 4 (exit 1)`, the
right line.

<!-- form:g12 -->

!html(copal-card-from-linux/form/g12.html)

<!-- /form:g12 -->

## VI-A. Run 5: two more, found by the log

With `cp -R` the payload copied and the build reached the files it writes
itself, then stopped, by name:

```
tar: unrecognized option '--uid'
error: could not write copal-first.apkovl.tar.gz
```

<!-- form:g13 -->

!html(copal-card-from-linux/form/g13.html)

<!-- /form:g13 -->

**4. `--uid 0 --gid 0` is bsdtar's.** The starter overlay was packed with
macOS's tar syntax; GNU tar spells it `--owner=0 --group=0`. Now chosen by
`tar --version`: GNU gets `--owner=0 --group=0 --numeric-owner`, others
`--uid 0 --gid 0`. Checked: both archives list `etc/motd` owned by root
(`root` from bsdtar, `0/0` from GNU tar 1.35).

<!-- form:s9 -->

!html(copal-card-from-linux/form/s9.html)

<!-- /form:s9 -->

<!-- form:b5 -->

!html(copal-card-from-linux/form/b5.html)

<!-- /form:b5 -->

**5. A good download dropped by its check.** "Ubuntu 26.04 netboot did not
download or did not match its pinned sums", while 24.04 matched. Downloaded
again on saskatchewan by hand, both 26.04 files matched the pins exactly
(and `Last-Modified` was 26 August), so the files were right and the check
was wrong. Since `36dece9` every disk-layer verb had gone through `doas`,
the checksum one included; a `doas` prompt in the middle of the downloads,
unanswered or past `persist`'s window, made the check fail with its output
discarded. Now only the verbs that touch a device go through `doas`
(unmount, mount, partition, type, bootflag, biosboot and its check, eject,
image attach and detach); a checksum, a listing or a probe runs as the
person.

<!-- form:s10 -->

!html(copal-card-from-linux/form/s10.html)

<!-- /form:s10 -->

A scan of the host-side build for other macOS-only commands (`sed -i ''`,
`stat -f`, `diskutil`, `hdiutil`, `date -j`, `xattr`, ...) found only
`bsdtar` for reading ISOs, which saskatchewan has (the Extract step passed).

<!-- form:g14 -->

!html(copal-card-from-linux/form/g14.html)

<!-- /form:g14 -->

## VI-B. More passwords than ever: `$(...)` is a new parent

After `36dece9` Paul typed the password more often, not less. Alpine's
`doas` (OpenDoas 6.8.2) does support `persist`, and its strings show the key
it remembers a password by: `/run/doas/%d-%d-%d-%llu-%d`, the parent's
PID, session, tty, start time and user. `36dece9` ran every verb through
`doas` from `copal-prep.sh`, but several were called as `VAR=$(disk ...)`
(`mount`, twice; `image-attach`; the boot-code read-back), and a command
substitution is a subshell: a new parent each time, so a new prompt each
time, and more verbs than before went through `doas`. Two changes:

<!-- form:s11 -->

!html(copal-card-from-linux/form/s11.html)

<!-- /form:s11 -->

<!-- form:b6 -->

!html(copal-card-from-linux/form/b6.html)

<!-- /form:b6 -->

- **Only device verbs through `doas`** (`a480dbc`, VI-A).
- **`disk_to VAR VERB ...`**: the verb runs in the build's own process and
  its output comes back through a temporary file, so the four that need
  root and return output share the build's PID with the rest. Checked on
  the Mac: an image build attached, mounted, wrote and read back the boot
  code through it.

<!-- form:s12 -->

!html(copal-card-from-linux/form/s12.html)

<!-- /form:s12 -->

What one run should now ask for: one password, again only if more than
`persist`'s five minutes pass between device verbs.

<!-- form:g15 -->

!html(copal-card-from-linux/form/g15.html)

<!-- /form:g15 -->

## VI-C. Run 6: a whole card

At `cc2bee3`, 16:46, 56 s: the first complete Copal card written from
Linux. From its log (`build/copal-prep-20261027-164608.log` on
saskatchewan): netboot.xyz 3.0.3, Ubuntu 26.04 and 24.04 netboot, each "sums
checked"; the starter overlay written; the verifier's `grub.cfg ->` lines
for both kernels and both netboot.xyz files; `ok legacy BIOS: sector 0, p1
active, core.img`; "It is safe to remove /dev/sde"; no `STOPPED`, no
`MISSING`, no error. **It asked for the password once** (Paul): `persist` held across the whole build once every `doas` came from the build's own process. The card booted the 1080 Ti machine and installed Ubuntu 24.04 over the network (orrery's `docs/cuda-node-lab-report.md`).

<!-- form:s13 -->

!html(copal-card-from-linux/form/s13.html)

<!-- /form:s13 -->

## VII. Next

<!-- form:map7 -->

!html(copal-card-from-linux/form/map7.html)

<!-- /form:map7 -->

Boot the card (the 1080 Ti machine, "Install Ubuntu 24.04 LTS Server"), and
confirm the password count of a Linux write. *[Correction, 8 December 2026: Section VI-C reports both done: run 6 asked for the password once, and its card booted the 1080 Ti machine and installed Ubuntu 24.04 over the network.]*

<!-- form:s14 -->

!html(copal-card-from-linux/form/s14.html)

<!-- /form:s14 -->

## VIII. Discussion

<!-- form:map8 -->

!html(copal-card-from-linux/form/map8.html)

<!-- /form:map8 -->

Every one of these is a difference between macOS and Linux that the Mac
could not show: who owns a mounted FAT partition, how the privilege tool
remembers a password, and what the person can see afterwards. The first two
were found by reading the machine's state over SSH; the third needed the
output that had been lost, which is why the build now keeps it. Two lessons
from the third: a cause said aloud should be tested before it is called
found; and a test that disproves a cause must reproduce the conditions of
the failure, here the source folders' setgid bit, or it disproves nothing.
A test made in `/tmp` was not a test of `~/code`.

<!-- form:s15 -->

!html(copal-card-from-linux/form/s15.html)

<!-- /form:s15 -->

<!-- form:data -->

## Test Data and Simulations

Everything was run on saskatchewan, Copal on Alpine 3.24.3, as the user user in wheel, onto one SanDisk Ultra USB 3.0 stick of 28.6 GB, sde, at the commits named as the fixes landed. For runs 1 to 3 the Mac watched over SSH every 10 s: pgrep, /proc/mounts, df and the cache folder. From run 4 the build kept its own log, and each stop was read from its STOPPED line. The causes were then reproduced on the mounted stick: a folder of mode 2755 copied with cp -Rp and with cp -R, both tars' archives listed, the Ubuntu 26.04 files downloaded again by hand and checked against the pins. On the Mac, a full ./copal build pc --auto checked the log, and a test script checked the ERR trap.

| Run | Time | What was seen | Cause |
|---|---|---|---|
| 1 | about 15:40 | the stick partitioned, sde1 mounted at ~/.copal/mnt/sde1, empty | 1 |
| 2 | 15:44:39 to 15:46:09 | the same, again | 1 |
| 3 | 15:50:17 to 15:52:17, at 36dece9 | the payload copied in full (399 MB, mounted uid=1000); ended about 10 s after the copy | unexplained, then 3 |
| 4 | not given | the log's STOPPED line: line 2067, exit 1, at the payload copy with cp -Rp | 3 |
| 5 | not given | tar: unrecognized option '--uid'; Ubuntu 26.04 netboot did not download or did not match its pinned sums | 4 and 5 |
| 6 | 16:46, 56 s, at cc2bee3 | a whole card: no STOPPED, no MISSING, no error; the password asked once | none |

!html(copal-card-from-linux/form/data.html)

Neither chart is a simulation: both are a replay of the measured numbers in the runs table above (Section III) and Section VI-C, the passwords as the report gives them and the megabytes as run 3 left them. The report states no model to run forward; the one rule it gives, that doas asks again when the parent process changes or more than persist's five minutes pass between device verbs, is drawn in Figs. P5 and P6, not simulated.

<!-- /form:data -->

