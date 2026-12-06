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

  08-vramcap.sh bench      how fast the card's memory reads here, each way
                           (uncached; write-combining with SSE4.1 streaming
                           loads), then with 1 to 8 reader threads, and the
                           frame rates that makes. doas once.
  08-vramcap.sh [SECS] [-r X,Y,W,H] [-s STEP] [-j N] [-R]
                           the WHOLE screen (or a region) from VRAM, 20 s,
                           Ctrl-C stops; changed frames only, two ways at
                           once: raw frames, times and info in /tmp, and a
                           live lossless encode (logs/vramcap-STAMP.mkv,
                           ENCODER_THREADS=4 cores), then an MP4 to watch.
  08-vramcap.sh treadcore [SECS]
                           starts treadcore (Europe, autopilot, full screen)
                           and records it (90 s): a screen where everything
                           moves. Needs ~/code/treadcore built (make build).
  08-vramcap.sh team [SECS] [-- GAME FLAGS]
                           six treadcore windows, networked as make quad
                           does (a LAN lobby over loopback), all on team 0
                           (--team-sizes 6,5,5), each on autopilot, tiled
                           3x2, the whole screen recorded (120 s). SCALE=0.5
                           halves every window's own panels (the monitor's
                           scale, put back after); MODE=1280x1024 for a
                           larger mode; CLIENTS (up to 16, every seat),
                           TEAM_SIZES (16 windows: 8,4,4), READERS (the
                           recorder's threads, 1), LP_THREADS (llvmpipe's
                           threads a window, 2 above six windows). The
                           cores in use every 10 s: logs/team-STAMP-cores.txt.
  08-vramcap.sh team-test [SECS]
                           the same windows, no recording, as you: the
                           cores they use and a screenshot in
                           logs/team-STAMP.png.
  cores.sh [SECS] [EVERY]  the cores each kind of process uses, from /proc.
                           These need the iomem=relaxed boot; vramcap.c
                           is the reader, in C, built on first use.
                           (Also kept, with the fix and fakescreen, in
                           ~/code/legacy-debug-utils on the Mac.)
  08-vramcap.sh slides BASE
                           a recording as a slideshow: a PNG a frame, an
                           ffconcat list with each frame's real duration,
                           and an MP4 from it. As you; no doas.
  08-vramcap.sh encoders BASE
                           the same frames through nine encoders (lossless
                           and lossy, ones that code the change and ones that
                           code each frame whole): size and speed of each.
                           The tools, and why: docs/screen-capture-tools.md.

  figures.py STOCK FIX DIR  (on the Mac) the post-mortem's two figures from a
                           05-glass.sh ab pair of recordings.
  animate.py OUT.gif [--slow 4] LABEL=RUN.npz ...
                           (on the Mac) the recordings as an animated GIF,
                           stacked, each on its own clock.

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
