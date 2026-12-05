~/copal-lab -- the display and disk lab on bosporus (5 December 2026)
=====================================================================

Every script keeps its own log: whatever it prints goes to the screen and,
through tee, to ~/copal-lab/logs/NAME-YYYYmmdd-HHMMSS.log, with
logs/NAME.latest.log pointing at the newest. Claude reads them over ssh.
Each one prints the command it runs before what that command answers, and a
"why:" line saying what it is looking for.

  01-probe.sh              read the display path: card, renderer, Hyprland,
                           the log's counts, the settings, the CPU load.
                           No root, changes nothing.

  02-typing.sh [secs]      the eyes test. A window types 20 characters a
                           second for 30 s; watch it. Then 8 s of Hyprland's
                           overlay, saved as a picture. Then it asks what you
                           saw (0 clean .. 3 unusable).

  03-fix.sh status         what is written, and what the running desktop has.
  03-fix.sh apply          THE FIX: Hyprland waits for each frame to be drawn
                           before the card copies it (glfinish.so).
  03-fix.sh apply serial   the cross-check: llvmpipe without threads.
  03-fix.sh revert         back to stock.
                           A change takes effect at the next desktop start:
                           Super+Shift+E, and it comes back in 5 s.

  05-glass.sh [secs]       a RECORDING of the screen, from inside: reads the
                           card's own memory (what the monitor is shown) while
                           a window types, and counts the backward steps.
                           Root (doas once). Hands off the mouse for 20 s.

  04-disks.sh              the 8 TB drives, read only, as root (doas once):
                           ports, kernel messages, signatures, ZFS labels,
                           SMART.

  06-diag-boot.sh once     the boot entry with iomem=relaxed (for 05-glass),
                           for the next boot only. 'remove' takes it out.

  07-btrfs.sh              twelveQuad is btrfs, not ZFS: how many drives it
                           was made of, which are here, how its data is laid
                           out, and whether it mounts without the others.
                           Root (doas once); mounts nothing; installs
                           btrfs-progs if it is missing.

The order today:
  1.  ~/copal-lab/02-typing.sh          stock: how bad it looks, your rating
  2.  ~/copal-lab/05-glass.sh           stock: the glass, counted (doas)
  3.  ~/copal-lab/03-fix.sh apply
  4.  Super+Shift+E, wait 5 s for the desktop to come back
  5.  ~/copal-lab/03-fix.sh status      expect "glfinish.so IS loaded"
  6.  ~/copal-lab/02-typing.sh          fixed? your rating
  7.  ~/copal-lab/05-glass.sh           fixed? the count (doas)
  8.  ~/copal-lab/04-disks.sh           any time (doas): the 8 TB drives

The source of these scripts is tools/lab/bosporus/ in the copal repository;
docs/bosporus-display-lab-report.md is the report they feed.
