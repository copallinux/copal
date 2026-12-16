# kariba: Stage 3 Stopped While Formatting the NVMe

*10 December 2026. A CM4 with the Samsung MZALQ256HBJD NVMe, card built from
`4749213` (`COPAL_BUILD_ID 8e600351`), level `full`. The hostname drawn was
**kariba**. The card's log, timings, build stamp, `cmdline.txt` and file times
are kept in `build/logs/kariba-2026-12-10/` (not in git).*

Paul: "Maybe I installed it wrong. Look at the Copal logs on the inserted SD
card. I'm about to format it, but first I want to know what I did wrong ...
Something strange happened. I may have been deleting copal-auto and trying to
resume after [a] failed network."

## What the card shows

The Pi writes FAT times in UTC; they are given here in Pacific time.

| Time | Evidence | What it means |
| --- | --- | --- |
| 09:51 | the card written on the Mac | |
| 09:53 | `udhcpc: lease of 192.168.8.168 obtained`; NTP set the clock (+200 days); the mirror answered | **The network worked** |
| 09:53:56 to 09:54:27 | `copal-timings`: stages 1 and 2 ended | |
| 09:54:28 | `START 3`; `nvme0n1` chosen and its name typed to erase it. The transcript ends here | Stage 3's `require_network` had already passed: it runs before the disk question |
| (none) | no `cmdline.txt.bak`; `cmdline.txt` unchanged since June; no `copal-installed`; nothing written to the card for 65 minutes | Stage 3 never reached "Backing up the boot partition's configuration", the step right after partitioning and formatting the NVMe |
| 10:59:51 | a new start: "stage 3 is marked done, but / is still in RAM" | Copal refused, correctly, to go on into RAM |
| 11:00:42 | `copal-auto` deleted; the menu; stage 4 refused (needs 3); `v` | |
| 11:01:16 | `Stopped (exit 127)` right after the wxMaxima line of Verify | **A Copal bug**, below |

**Found:** stage 3 stopped inside `prepare_root_disk` (`wipefs`, `sfdisk`,
`mkfs.vfat`, `mkfs.ext4` on the NVMe). That part makes no network request, and
`setup-disk`, the first part that does, comes after the backup that was never
written. It is the fourth stop of this drive model on a CM4 (pukaki in stage
14; yamdrok/jinsha in stage 3's `sync`), and the first since its power saving
(APST, ASPM) is turned off at run time before partitioning. So power saving was
not the whole cause. Stopped or only slow is again not known: the kernel's
messages were not captured, and the transcript stops at the erase question
(row 2 of docs/yamdrok-log.md).

**Paul did nothing wrong.** Switching the power off after an hour with nothing
moving was reasonable. Deleting `copal-auto` only turned the resume off. The
right next step was the one the screen gave, `copal --stage 3`, and the exit
127 was Copal's.

## Coded

1. **The transcript reaches the card as the install goes** (yamdrok row 2).
   What the stages print goes into `copal.log` at every step the screen
   announces, and before the screen gives the terminal back, which is also
   just before stage 3 turns the computer off. The Output pane's trim now works
   in place. Its `mv` had left the stages writing into a deleted file: in a test
   of 1,200 lines, the old code put 98 in the log, and the new code puts in all
   1,200, none twice.
2. **Verify no longer stops the menu** (exit 127). Under `set -e`,
   `_cl=$(command -v claude)` ended the script on any machine before stage 7.
   busybox's `command -v` returns 127 for a missing command.
3. **No network stops the install and says what to fix.** Paul: "If we don't
   have [a] network, we need to prompt the user to fix that. The install really
   requires [a] network. So after DHCP, perhaps a retry, and check [the] network
   cable." `require_network` finds the first missing link (a port, a cable link,
   a DHCP address, a router, DNS, the clock, the mirror). It repairs what it can
   once: it brings the port up, asks DHCP again (`ifdown`/`ifup`), adds a
   mirror, or sets the clock. If the network still does not answer, a panel
   says what to check, even in the full automatic install. It checks again
   every 10 seconds, asks DHCP as soon as the cable comes up, and carries on by
   itself. `s` goes on without the network. Stage 1 now runs this check right
   after setup-alpine's DHCP. It was tested on a Mac with a simulated network
   (cable out then in; network fine; no terminal; `s`; no second prompt after
   `s`), not yet on a Pi.

## Next

- Watch the partitioning and formatting the way the `sync` is watched (row 6):
  what is left to write, and "DO NOT UNPLUG YET" with the kernel's disk messages
  when nothing moves.
- If it stops again: `dmesg | grep -i -e nvme -e voltage` on another console
  before the power is pulled, and a photo.
- Or put root on the card for this CM4 (`s` at the disk question) until the
  drive is understood.
