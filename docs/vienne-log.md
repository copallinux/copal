# vienne — running log

Raspberry Pi 4 B, 32 GB SD card, root on the card (`mmcblk0p2`, 25.5 GB). Level: full.

## Changes to carry into the installer

| What | Where | State |
|---|---|---|
| Guided install warns at medium/full below 50 GiB of disk; offers server | `copal-prep.sh`, `guided_install` | committed 11 December; not yet run on a Pi |
| Sizing row: more than 25.5 GB, 32 GB not enough | `README.md` | committed 11 December |

## 11 December 2026 — the card's root filled in stage 12

Read from the card's `copal.log` and `copal-auto` on the Mac.

- Stages done: 1 2 3 8 5 6 4 17 7 10, then 12 (`DONE= 1 2 3 8 5 6 4 17 7 10 12`).
- Stage 8 had nothing to grow: p2 already reached the end of the card.
- Stage 7 took 2 h 9 min; stage 4 12 min; stage 17 10 min; stage 10 14 min.
- The root filled in stage 12's "everything", after octave (`copal.log` line 2561:
  `skipped maxima@testing -- the filesystem is full`); about 150 programs after it were skipped.
- `df -h` at the next login: `/dev/mmcblk0p2 25.5G 25.5G 0 100% /`.
- The "NO NETWORK" screen that followed is taken to be the full disk, not the network: not yet confirmed.

Paul (11 December): "We see the root of 25GB is 100% full. It occurred early in the install process. I need a warning when I choose full monty, that it won't fit."
