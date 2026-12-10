# onega: running log

*Started 9 December 2026 (Paul: "Document correct behavior. Add it to orrery
fleet."). Newest entries at the bottom. Times are Pacific.*

onega: an HP Laptop 14-cf0xxx (board 8544, BIOS F.31), Intel Core i3-7100U,
ADATA SX6000NP 512 GB NVMe, Realtek r8169 Ethernet (10ec:8168), Intel 3168
Wi-Fi (8086:24fb). Copal on Alpine 3.24, kernel 6.18.67-lts, root on
`nvme0n1p2`. Address 192.168.8.100; the Mac reaches it as `user@onega`.

---

## Morning · No Ethernet, then the wrong boot

Written up in commit `43ef2d0`. In short: stage 3 rebooted by itself with the
USB stick still in, the firmware started the stick first, the stick's GRUB
started the live system, and that live system loaded onega's saved settings,
which wanted udev, whose package was out of reach on the stick. No udev, no
driver for the r8169, no `eth0`. Fixed by taking the stick out; the stick's
menu now starts the installed disk by itself when it finds one, and the
installer stops with an explanation if it is ever running live after stage 3.

## 15:51 · The install finishes

`/boot/copal-auto` is gone, so the automatic install is done. From
`/boot/copal-timings`, seconds per stage: 1: 14, 2: 41, 8: 0, 5: 1, 6: 0,
4: 190, 17: 98, 10: 271, 12: 2161, 14: 782, 18: 530, 9: 17, 16: 0, 13: 0.

**Stages 3 and 7 never recorded an end.** Stage 3 is expected (it reboots
partway). Stage 7 is not: it was the stage running when a second install
started inside the first (its `su - user -c npm` read the resume block in
`~/.profile`, which asked for the doas password and started over; fixed in
the installer that afternoon). So `~/code` is empty and Claude Code may be
missing. **To do:** run stage 7 again, as `user`:

```
doas copal --stage 7 --auto
```

After the install, `copal-store` builds the queued programs in the
background (darktable, focuswriter, pencil2d, ardour9, k3b and more, logged
in `/var/log/copal-store`). That is expected, and the load of 4 that it
causes is too.

## 16:37 to 16:39 · Joining the fleet, first try

In orrery's Machines view Paul typed `onega user@onega` under "Add a
machine: NAME USER@ADDRESS", pressed Add, then Join, and typed `onega` in the
confirmation.

What orrery recorded (`treadcore/build/queue/grove/machines.json`):

- 16:37:21, **probed.** Alpine Linux v3.24; the i3-7100U, microcode 0xf6;
  the NVMe; both network cards; Rust (`cargo 1.96.1`) present; **no treadcore
  checkout**; no power-off rule yet.
- 16:38:38, **staged `copal-node`**: its files copied to `~/orrery-recipes/`
  and `cd ~/orrery-recipes && doas sh copal-node.sh` typed into a Sessions
  tile (tmux `orrery`, window 1).
- 16:38:56, **staged `auto-update`**: `doas sh fleet-auto-update.sh`, window 2.
- **No "joined" entry,** and onega is not in the queue's `config.json` nor
  in `~/.copal/fleets/grove/nodes`.

On onega at 16:39 both Sessions tiles were stopped at
`doas (user@onega) password:`. Neither recipe had run.

**Why Join did not take:** `machines.py join` refuses a machine whose probe
shows no Rust or no treadcore checkout ("apply copal-node first, then
probe"). The checkout is what `copal-node.sh` makes, and it had not run.

## The correct order: a fresh Copal machine into the fleet

What should happen, step by step, in orrery's Machines view:

1. **Add**: type `NAME user@address` (here `onega user@onega`), press Add.
   The machine is listed, in green: new, not in the fleet.
2. **Probe**: reads it over ssh as `user`. The recipe list shows
   `copal-node` as "not applied" (amber) and `auto-update` likewise.
3. **Apply `copal-node`**: it asks first, then types its command into a
   Sessions tile. **Go to that tile and type the doas password.** Wait for
   it to finish (it installs the build tools, clones and builds treadcore).
4. **Apply `auto-update`** the same way, password in its own tile.
5. **Probe again**: `copal-node` now reads "applied", with Rust and the
   treadcore checkout.
6. **Join**: type the machine's name to confirm. orrery adds it to the
   queue as a CPU lane (a GPU lane too if it has NVIDIA and CUDA), copies its
   power-off and reboot commands, and adds it to the fleet's `nodes` list.
   The Machines view then says "in the fleet", and the planner sends it work.

Join before step 5 does nothing but refuse.

## 16:41 · All five recipes staged, all waiting

Paul applied every recipe on the Machines page. On onega, orrery's tmux
session `orrery` had a window for each, and **each was stopped at
`doas (user@onega) password:`**:

| window | recipe | command |
|---:|---|---|
| 1 | copal-node | `doas sh copal-node.sh` |
| 2 | auto-update | `doas sh fleet-auto-update.sh` |
| 3 | sensors | `doas sh fleet-sensors.sh` |
| 4 | power-off | `doas sh fleet-poweroff-setup.sh` |
| 5 | listener | `doas sh fleet-listener.sh` |

doas remembers a password per terminal, so each tile asks for its own.
**One at a time, `copal-node` first:** several recipes install packages,
and two `apk` runs at once fail on apk's lock ("Unable to lock database"),
as can one beside `copal-store`'s background builds. Each recipe checks
before it acts, so one that failed that way is simply run again.

## 16:43 · Passwords typed: every recipe applied

Paul typed the password in each tile. By 16:43 the tiles had closed, and
orrery's probe (`machines.py ... probe onega`, run from the Mac) read:

| recipe | state |
|---|---|
| copal-node | applied: treadcore checkout at `2dcff0b` in `~/code/treadcore`, Rust 1.96.1 |
| auto-update | applied |
| microcode | applied |
| sensors | applied |
| poweroff | applied: `doas -n /sbin/poweroff`, reboot `doas -n /sbin/reboot` |
| listener | applied |
| php-node | not applied (optional: a PHP lane for Parliament Chess) |
| update | ready to run (an errand, not a setup step) |

Not joined yet: Join is now possible. No package-lock failure was seen; if
one happened, the probe would show that recipe "not applied".
