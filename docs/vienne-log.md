# vienne — running log

Raspberry Pi 4 B, 32 GB SD card, root on the card (`mmcblk0p2`, 25.5 GB). Level: full.

## Changes to carry into the installer

| What | Where | State |
|---|---|---|
| Guided install warns at medium/full below 50 GiB of disk; offers server | `copal-prep.sh`, `guided_install` | committed 11 December; not yet run on a Pi |
| Sizing row: more than 25.5 GB, 32 GB not enough | `README.md` | committed 11 December |
| A console level: the fleet member, text only (stages 1 2 3 8 5 6 7 10 12 16 13) | `playbooks/Stages/*.sh`, `levels.list`, `guided_install` | coded 11 December; not yet run on a Pi |
| Stage 12 installs terminal rows only at console, or with no X | `playbooks/Stages/12-stage-apps.sh` | coded; not yet run |
| Stage 12 stops while 2 GB is free (`COPAL_RESERVE_MB`) and names what it left out | `playbooks/Stages/12-stage-apps.sh` | coded; not yet run |
| The network check says "the root filesystem is full" instead of "NO NETWORK" below 64 MB free | `copal-prep.sh`, `require_network` | coded; not yet run |
| Stage 1's network check moved into its playbook (dfc3257 had put it in `copal-prep.sh` only, where the next sync would drop it) | `playbooks/Stages/01-stage-base-config.sh` | coded |
| btrfs with zstd as a stage 3 choice for small cards | stage 3 | still to code |
| The workshop's (14) command-line tools at console | stage 14 | still to code |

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

### Later, 11 December — what was changed for it

Paul, 11 December: "I like all your suggestions. Write [a] lab report about this situation and [the] needs for adaptation."

- A fourth level, **console**, in the guided install (`c`): server's stages plus 7, 10 and 12, no display.
  `seq_for_profile console` gives `1 2 3 8 5 6 7 10 12 16 13` (run on the Mac against the generated functions).
- Stage 12 at console keeps only the catalogue's `t` and `h` rows: 182 of 328 rows, 204 packages
  (the "everything" set, cut down on the Mac against the generated catalogue).
- Lint on the Mac: no new failure. `sh -n copal-prep.sh` fails at line 1067 before and after (macOS `sh`
  reads `exec > >(...)`); 98 `docs/commands` option checks fail before and after (no man pages on the Mac).
- The lab report: `docs/card-space-lab-report.md`.
