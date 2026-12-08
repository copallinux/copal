# Two Machines Called Saskatchewan: Renaming a Copal Machine over SSH

*Paul Richeson · Lab Report — IEEE Format · 27 October 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

Companion: `docs/legacy-bios-lab-report.md`, section III.A (why the hostname
never changed).

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-renaming-a-machine/form/seal.html)

**TL;DR.** A new Copal machine came up named saskatchewan, like the census machine, because its card was written before the hostname fix; one doas command over SSH renamed it columbia, but the Terminal wrapped the long line, so only two of the three files that hold a hostname changed.

**Question.** How is a Copal machine renamed over SSH, without a screen, and what does a rename have to change?

**Summary.** A new Copal machine, a MINIX NEO Z300-0dB with an Intel Core i3-N300 (8 cores), 32 GB and a 467 GB NVMe, came onto the LAN at 192.168.8.224 named saskatchewan, the name of the census machine at 192.168.8.235: its card was written before the hostname fix of 27 October, when answers.txt pinned every install to the first river drawn. On Copal a hostname lives in three files: /etc/hostname, read at boot; /etc/hosts, for the machine's own lookups; and /etc/network/interfaces, whose hostname line udhcpc sends to the router with each lease. One doas command over SSH from the Mac was to rename it columbia in all three and in the running system. The Terminal wrapped the line before /etc/network/interfaces, and the shell took the wrapped path as a command of its own: Permission denied. The running name, /etc/hostname and /etc/hosts read columbia; the third file still read saskatchewan, and a command too short to wrap is given for it, still an open item. Nothing was damaged. The rename survives a reboot, since /etc is on the ext4 root, and touches neither the SSH host key, nor the Mac's known_hosts entry, keyed by the address, nor the login key. The report proposes a command of Copal's own, copal rename NAME (backlog B-11).

!html(copal-renaming-a-machine/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later work carried the renamed machine on. The next day, 28 October, *Lab report: from spare cores to the official net* (treadcore) lists columbia at 192.168.8.224, recording on 8 threads, as the machine the census of a candidate is read on; on 29 October, *Two Copal Machines Join the Fleet* names it with saskatchewan and nasser among the fleet's Copal machines. Its DHCP address did not stay: on 7 November, *The Share and the Wire* maps columbia at 192.168.8.223, so the known_hosts entry of Section V, keyed by 192.168.8.224, names an address columbia no longer holds. No later report says that the /etc/network/interfaces line (open item 1) was changed, and B-11, `copal rename NAME`, is still in Copal's backlog, not built.

<!-- /form:update -->

**Abstract.** A new Copal machine came onto the LAN at 192.168.8.224 named `saskatchewan`,
the name of the census machine at 192.168.8.235. It had been installed from
a card written before the hostname fix of 27 October, when `answers.txt`
pinned every install to the first river drawn. Two machines with one name
confuse anything that goes by name (mDNS, the router's table, a person). It
was renamed `columbia` over SSH, from the Mac, with one `doas` command. A
hostname lives in three files on Copal; the first attempt reached two of
them, because the Terminal wrapped the one long command line and the shell
read the wrapped part as a second command. The rename survives a reboot (the
root is ext4 on the NVMe) and does not touch the machine's SSH host key or
the Mac's login key.

<!-- form:g1 -->

!html(copal-renaming-a-machine/form/g1.html)

<!-- /form:g1 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** Two computers in one house had the same name, saskatchewan, like two children both called Sam: call "Sam!" and you cannot tell which one will come. The new one needed a name of its own, columbia. A computer keeps its name in three places: on its name tag, in its own address book, and on a note it hands to the router, the box that gives every computer its house number. One long instruction was sent from the Mac to change all three. But the window it was typed in folded the long line in two, and the computer read the second half as a new instruction that made no sense. So the name tag and the address book said columbia, and the note to the router still said saskatchewan. A short instruction, too short to fold, is for the last one. (Figs. P1 and P2.)

!html(copal-renaming-a-machine/form/pass1.html)

**For everyone.** Four parties take part: the person at the Mac, a new Copal machine, the census machine whose name it took, and the router, which hands out addresses and keeps a table of names. The new machine was installed from a card written before the hostname fix of 27 October, so it came up named saskatchewan, like the census machine. With no screen on it, one command over SSH from the Mac's Terminal, run as root through doas, was to rename it columbia in the running system and in all three files that hold a hostname. The Terminal wrapped the long line, and the shell read the wrapped part as a second command, which failed: "Permission denied". The running name and two of the files changed; the third, the one that tells the router, did not. Nothing was damaged, and the rename survives a reboot. (Figs. P3 and P4.)

!html(copal-renaming-a-machine/form/pass2.html)

**For the engineer.** Three files hold a Copal hostname: H, /etc/hostname, read by the hostname service at boot; S, /etc/hosts, whose 127.0.0.1 line serves the machine's own lookups; and I, /etc/network/interfaces, whose hostname line udhcpc sends to the router with each lease. A rename is whole when C = R, where R is the set of the three files, H, S and I, and C the set the rename changed. The command handed one string to sh -c under doas: setup-hostname columbia, then hostname columbia, then sed -i on S and I. The paste put a newline before I's path, and sh ends a command at a newline, so the chain ran with its sed on S alone, and then I's path ran as a command: a file that is not executable, so Permission denied. Hence C holds H and S: two of three. The host key, the known_hosts entry, keyed by the address, and the login key do not depend on it. (Figs. P5 and P6.)

!html(copal-renaming-a-machine/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-renaming-a-machine/form/map1.html)

<!-- /form:map1 -->

Give the new machine a name of its own, persistently, without a screen, and
record what a rename has to change.

<!-- form:s1 -->

!html(copal-renaming-a-machine/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-renaming-a-machine/form/map2.html)

<!-- /form:map2 -->

| Item | Detail |
| --- | --- |
| Machine | MINIX NEO Z300-0dB, Intel Core i3-N300 (8 cores), 32 GB, 467 GB NVMe; Copal on Alpine 3.24.3, kernel 6.18.59-lts; root ext4 on `/dev/nvme0n1p2`; 192.168.8.224 by DHCP |
| Reached from | the iMac, `ssh user@192.168.8.224` with Paul's key |
| The other `saskatchewan` | the census machine, 192.168.8.235 |

<!-- form:s2 -->

!html(copal-renaming-a-machine/form/s2.html)

<!-- /form:s2 -->

## III. Where the name lives

<!-- form:map3 -->

!html(copal-renaming-a-machine/form/map3.html)

<!-- /form:map3 -->

Read over SSH before the change:

| File | Line | What reads it |
| --- | --- | --- |
| `/etc/hostname` | `saskatchewan` | the `hostname` service at boot |
| `/etc/hosts` | `127.0.0.1 saskatchewan.lan saskatchewan localhost.localdomain localhost` | name lookups on the machine itself (`sudo`/`doas` pause without it) |
| `/etc/network/interfaces` | `hostname saskatchewan` (under `iface eth0 inet dhcp`) | `udhcpc`, which sends it to the router with each lease |

<!-- form:s3 -->

!html(copal-renaming-a-machine/form/s3.html)

<!-- /form:s3 -->

`copal-prep.sh` writes all three from the card's `answers.txt` through
`setup-alpine`. A rename that changes only the first leaves the machine
answering to its old name in its own lookups and on the router.

<!-- form:s4 -->

!html(copal-renaming-a-machine/form/s4.html)

<!-- /form:s4 -->

## IV. Method and what happened

<!-- form:map4 -->

!html(copal-renaming-a-machine/form/map4.html)

<!-- /form:map4 -->

The command given (one line, from the Mac's Terminal):

```
ssh -t user@192.168.8.224 "doas sh -c 'setup-hostname columbia && hostname columbia && sed -i s/saskatchewan/columbia/g /etc/hosts /etc/network/interfaces'"
```

<!-- form:g2 -->

!html(copal-renaming-a-machine/form/g2.html)

<!-- /form:g2 -->

`setup-hostname` is Alpine's own (writes `/etc/hostname`); `hostname` sets
the running name at once; `sed` fixes the other two files.

<!-- form:s5 -->

!html(copal-renaming-a-machine/form/s5.html)

<!-- /form:s5 -->

<!-- form:b1 -->

!html(copal-renaming-a-machine/form/b1.html)

<!-- /form:b1 -->

**What ran.** Pasted into the Terminal, the line arrived broken before
`/etc/network/interfaces`. Inside the quotes a newline ends a command, so
the shell under `doas` ran `setup-hostname`, `hostname` and the `sed` on
`/etc/hosts`, then took `/etc/network/interfaces` as a command and tried to
execute the file: `sh: /etc/network/interfaces: Permission denied` (it is
`-rw-r--r--`, not executable). Nothing was damaged. A second run, of the
first two commands alone, was harmless. The prompt then read
`doas (user@columbia) password:` and the login banner `user@columbia`.

<!-- form:s6 -->

!html(copal-renaming-a-machine/form/s6.html)

<!-- /form:s6 -->

**Read back over SSH:**

| | After |
| --- | --- |
| running name | `columbia` |
| `/etc/hostname` | `columbia` |
| `/etc/hosts` | `127.0.0.1 columbia.lan columbia localhost.localdomain localhost` |
| `/etc/network/interfaces` | **`hostname saskatchewan`**: not reached |

<!-- form:g3 -->

!html(copal-renaming-a-machine/form/g3.html)

<!-- /form:g3 -->

<!-- form:b2 -->

!html(copal-renaming-a-machine/form/b2.html)

<!-- /form:b2 -->

**The last file**, with a command too short to wrap:

```
ssh -t user@192.168.8.224 "doas sed -i s/saskatchewan/columbia/ /etc/network/interfaces"
```

<!-- form:g4 -->

!html(copal-renaming-a-machine/form/g4.html)

<!-- /form:g4 -->

The router learns the new name at the next lease or reboot.

<!-- form:g5 -->

!html(copal-renaming-a-machine/form/g5.html)

<!-- /form:g5 -->

## V. What survives what

<!-- form:map5 -->

!html(copal-renaming-a-machine/form/map5.html)

<!-- /form:map5 -->

| | Changed by the rename? |
| --- | --- |
| a reboot | no: `/etc` is on the ext4 root (a diskless Copal would also need `lbu commit`) |
| the machine's SSH host key | no: `/etc/ssh/ssh_host_*` do not depend on the name |
| the Mac's `known_hosts` entry | no: it is keyed by the address, 192.168.8.224 |
| the login key in `~/.ssh/authorized_keys` | no |

<!-- form:s7 -->

!html(copal-renaming-a-machine/form/s7.html)

<!-- /form:s7 -->

## VI. Discussion

<!-- form:map6 -->

!html(copal-renaming-a-machine/form/map6.html)

<!-- /form:map6 -->

**The cause was upstream.** The duplicate came from a card written before the
hostname fix (`legacy-bios-lab-report.md` III.A): the old `answers.txt` named
every install `saskatchewan`. Cards written since draw a river on each
machine, so this is the last duplicate of its kind; machines installed from
the old cards should be checked and renamed the same way.

<!-- form:s8 -->

!html(copal-renaming-a-machine/form/s8.html)

<!-- /form:s8 -->

<!-- form:b3 -->

!html(copal-renaming-a-machine/form/b3.html)

<!-- /form:b3 -->

**A command for a person to paste should not depend on staying on one
line.** The long line was correct and still went wrong, because the Terminal
wrapped it and the paste carried the break into the quotes. Two ways to make
it safe: give short commands, one per line, each complete on its own; or give
the machine a command of its own. Copal should have a `copal rename NAME`:
check the name (letters, digits, dashes), change all three files, set the
running name, `lbu commit` when the root is diskless, and print the three
lines back (backlog B-11).

<!-- form:s9 -->

!html(copal-renaming-a-machine/form/s9.html)

<!-- /form:s9 -->

## VII. Open items

<!-- form:map7 -->

!html(copal-renaming-a-machine/form/map7.html)

<!-- /form:map7 -->

1. The `/etc/network/interfaces` line on `columbia` (the command in IV).
2. B-11: `copal rename NAME`.
3. Any other machine installed from a card written before 27 October:
   check its name.

<!-- form:s10 -->

!html(copal-renaming-a-machine/form/s10.html)

<!-- /form:s10 -->

<!-- form:data -->

## Test Data and Simulations

Everything was read over SSH from the Mac, as user, with Paul's key: the three files that hold the name before the change (Section III), and after it the running name, the same three files, the doas prompt and the login banner (Section IV). One machine, one rename, one read-back; nothing was timed. Section V does not measure: it says, from where each thing is kept, whether a reboot, the machine's SSH host key, the Mac's known_hosts entry and the login key are changed by the rename.

| Where the name is | Before | After the long line |
|---|---|---|
| running name | saskatchewan | columbia |
| /etc/hostname | saskatchewan | columbia |
| /etc/hosts | 127.0.0.1 saskatchewan.lan saskatchewan localhost.localdomain localhost | 127.0.0.1 columbia.lan columbia localhost.localdomain localhost |
| /etc/network/interfaces | hostname saskatchewan | hostname saskatchewan: not reached |
| SSH host key, known_hosts entry, login key | not keyed by the name | unchanged (Section V) |

!html(copal-renaming-a-machine/form/data.html)

Fig. T1 is not a simulation: it is a replay of the read-back in the table above, the files holding the new name before the rename (none) and after the long line (two), against the three a rename has to change. The report computes nothing and simulates nothing; its one prediction, that the router learns the new name at the next lease or reboot, was not measured.

<!-- /form:data -->

