# The Menu That Took Five Seconds: a Lab Report

*Paul Richeson · Lab Report — IEEE Format · 2 September 2026*

Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`.

Companions: `docs/visual-debugging-lab-report.md` (the same guest, its
renderer and its bar); `docs/upstream-policy.md` (which of these fixes belong
upstream).

*Copal Linux, Antiquity desktop (Hyprland 0.54.3, wofi 1.5.3), Alpine 3.24
aarch64 guest under UTM on a Mac. 2 September 2026.*

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-menu/form/seal.html)

**TL;DR.** The menu was slow because its list was rebuilt on every press, 4.27 s on the guest, and three more faults hid behind that one: wofi's --lines option froze the picker past about a hundred rows, wofi's custom keys never close it, and Shut down hung in Xwayland. All four are fixed in copal-prep.sh stage 17, and the menu now opens from a cache in about 0.2 s.

**Question.** Why did Super+Space take several seconds to show a one-pane menu whose arrow keys did nothing, and what made it fast and gave it back its two panes?

**Summary.** On the Antiquity desktop of a Copal guest (Alpine 3.24 aarch64 under UTM, Hyprland 0.54.3, wofi 1.5.3), Super+Space took several seconds to show a menu, and the menu had one pane, not two: Left and Right did nothing. The pieces were timed apart, wofi was filmed and probed, the row count and sizing flags were bisected, and wofi's source was read. Four faults were found. The old script built the list from scratch on every press, 4.27 s, forking twice per catalog row over a 327-row catalog walked about eight times; the new build takes 0.46 s and runs in the background when the cache is stale. With --lines and more than about a hundred rows, wofi 1.5.3 shows a stretched, empty frame that ignores every key: stuck at 150 and 499 rows, responsive at 60; a fixed pixel height cures it. wofi's custom keys only set an exit code and never close the picker, so a Hyprland submap now switches the panes: Left and Right send USR1 and USR2 to wofi, seen as statuses 138 and 140. And Shut down ran i3-nagbar through Xwayland, which hung; copal-halt now asks with wofi on Wayland. From the cache, Super+Space puts wofi on screen in 0.15 to 0.20 s.

!html(copal-menu/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later reports changed this story's setting, not its findings. On 24 September, *The Desktop Is the Site* rebuilt copal-menu, on Super+Space and Super+Z, as a part of copallinux.org's desktop, menu-keys.js, keeping its behavior rule for rule, beside a second menu, copal-gui, on Super+A. On 30 November, *Giving Hyprland the Host's GPU on Alpine* moved the guest's desktop from llvmpipe, on the CPU, to the host's GPU through virgl; this report's timings were taken on llvmpipe, and no later report times the menu again.

<!-- /form:update -->

**Abstract.** Super+Space on the Antiquity desktop took several seconds to show a menu, and
when the menu came it had one pane rather than the two it was written to have:
Left and Right did nothing. Three separate faults were found, none of them the
one first suspected. The list was rebuilt from scratch on every press, at 4.3 s
on this guest; wofi's `--lines` option leaves the picker as a stretched, deaf
frame once the list passes about a hundred rows; and wofi 1.5's user-bound keys
never close the picker at all, so an arrow key cannot switch panes from inside
wofi. A fourth fault surfaced on the way: *Shut down* from the menu started an
i3 nag bar through Xwayland and hung. All four are fixed in `copal-prep.sh`
stage 17. The menu now opens in about 0.2 s from a cached list, the arrows work
by way of a Hyprland submap, and the session entries stand at the top level of
the right pane.

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** When you press two keys, a list of all the computer's programs should pop up, like a menu in a restaurant. Ours took a long time, because every time, it wrote the whole list again from the start. Now it keeps a copy of the list, and the menu pops up almost at once. Behind that first problem, three more were hiding. When the list was long, the menu froze and would not listen to any key. The arrow keys were meant to turn the menu's page, but the menu could not hear them, so now the desktop hears the arrows for it and turns the page. And the button that turns the computer off asked its question in a window that never showed up. Every fix was needed; no one fix was enough. (Figs. P1 and P2.)

!html(copal-menu/form/pass1.html)

**For everyone.** Super+Space runs copal-menu, a script that makes a list of the installed programs and hands it to wofi, the picker that draws a search box and the rows. Four faults hid behind one another. The script built the list from scratch on every press, 4.27 seconds on this guest; now it keeps the list in a cache file, shows it at once, and rebuilds it in the background when anything it was built from has changed, or once a day. Given the --lines option and more than about a hundred rows, wofi froze as a stretched, empty frame that ignored every key; a fixed height in pixels avoids it. wofi's own extra keys never close it, so the arrows could not switch panes; now Hyprland, the compositor, catches Left and Right while the menu is up and tells copal-menu which pane to show. And Shut down picked an X11 nag bar that never appeared; copal-halt now asks with wofi. (Figs. P3 and P4.)

!html(copal-menu/form/pass2.html)

**For the engineer.** copal-menu reads one cached list per session type, in ~/.cache/copal. The old build forked twice per catalog row, echo piped to tr, and walked the catalog about eight times: F ≈ 2 × R × k, where F is the number of forks, R the catalog's rows, 327, and k the walks, about 8, so F ≈ 5,232; the build took 4.27 s. The new build walks it once, 0.46 s, and an open costs the script 0.004 s. The cache is stale when T > C or N − C > 1 day, where C is the cache's modification time, T the newest among its sources and N now. wofi stores c = 10 + i for custom key i and does not exit, so the submap sends it USR1 or USR2, and the shell reports s = 128 + n, with s the status and n the signal's number: 138 and 140 switch panes; 143 is TERM. (Figs. P5 and P6.)

!html(copal-menu/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-menu/form/map1.html)

<!-- /form:map1 -->

Make the menu open fast (caching the list was allowed; a slightly stale list
was explicitly acceptable), and restore the design: a searchable, flat list of
applications on the left; on the right the applications by category, the
settings, and the session — log out, shut down — with Left and Right moving
between the two.

<!-- form:s1 -->

!html(copal-menu/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-menu/form/map2.html)

<!-- /form:map2 -->

| | |
|---|---|
| Guest | Alpine 3.24 aarch64, Hyprland 0.54.3, waybar, wofi 1.5.3, foot, llvmpipe (see `visual-debugging-lab-report.md`) |
| Display | 1280×800, scale 1 |
| Menu | `copal-menu` as written by stage 17 into `/usr/local/bin` (heredoc identical to `origin/antiquity-desktop`) |
| Instruments | `grim` for screenshots, `hyprctl layers` for wofi's PID and geometry, Hyprland's event socket (`.socket2.sock`) for submap and layer events, `wtype` 0.4 (unpacked from the apk, not installed) to inject keys, `magick` to measure whether a region had been painted |

<!-- form:s2 -->

!html(copal-menu/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-menu/form/map3.html)

<!-- /form:map3 -->

1. Time the pieces separately: the list build (the script with its picker
   removed), wofi alone with a one-line list, wofi alone with the real 499-row
   applications list.
2. Film wofi with the real list — a screenshot every half second — and probe
   it with a key at fixed delays, reading the exit status.
3. Bisect the row count and the sizing flags until the stall was pinned to one
   option.
4. Read wofi 1.5.3's `wofi.c` and `wofi.5` for what `key_custom_n` does.
5. Try every candidate key from inside the search box; then try the compositor
   side.
6. Drive the finished menu with signals, with an event listener on Hyprland's
   socket, and screenshot each pane.

<!-- form:s3 -->

!html(copal-menu/form/s3.html)

<!-- /form:s3 -->

## IV. Results

<!-- form:map4 -->

!html(copal-menu/form/map4.html)

<!-- /form:map4 -->

<!-- form:s4 -->

!html(copal-menu/form/s4.html)

<!-- /form:s4 -->

### A. Where the time went

| Step | Time |
|---|---|
| Building the list, old script | 4.27 s |
| wofi appearing, one-line list | 0.16 s |
| wofi painting the 499-row list (from a healthy start) | 0.9 s |
| Building the list, new script | 0.46 s |
| Opening from the cache, script part | 0.004 s |
| Super+Space to wofi on screen, new menu | 0.15–0.20 s |

The old build forked twice per catalog row (`echo | tr`) and walked the
327-row catalog about eight times: some five thousand forks. The new build
walks it once in shell built-ins into a table that carries the installed
answer, and every later question is one `awk`.

<!-- form:s5 -->

!html(copal-menu/form/s5.html)

<!-- /form:s5 -->

### B. wofi's `--lines` stall

With `--lines N` and more than roughly a hundred rows, wofi 1.5.3 shows a
stretched, empty frame — the search box drawn at twice its height, no rows —
and never recovers. Return, Escape and the custom keys are all ignored; only
`SIGTERM` ends it. The old menu ran `--lines 15` over 500 rows, so after its
four-second build it presented exactly this.

<!-- form:s6 -->

!html(copal-menu/form/s6.html)

<!-- /form:s6 -->

<!-- form:b1 -->

!html(copal-menu/form/b1.html)

<!-- /form:b1 -->

| Rows | `--lines 18` | no `--lines` | `--height 70%` | `--height 540` (px) |
|---|---|---|---|---|
| 60 | responsive | | | |
| 150 | **stuck** | | | |
| 499 | **stuck** | responsive | responsive | responsive |

`--lines 15` and `--height 560 --lines 18` were also stuck; `--normal-window`
was not. The fix is a fixed pixel height and no `--lines`.

<!-- form:g1 -->

!html(copal-menu/form/g1.html)

<!-- /form:g1 -->

### C. wofi's custom keys do not exit

`wofi.5`, on `key_custom_n`: *"This will not cause wofi to exit, it will only
set its exit code for when it does."* `wofi.c` confirms it — `do_custom_key()`
stores `custom_key_num + 10` and returns. From the search box, every candidate
tried (Left, Right, Ctrl/Alt/Shift-arrows, Tab, Shift-Tab, Ctrl-Tab, F2,
Page_Down, Ctrl-l) produced no exit; Down then Right produced status 11 only
because the arrow, once focus is in the list, activated the row. So the old
menu's `--define key_custom_0=Left` could never have switched panes; the "two
panes" existed on paper, and the first row of each pane (`System menu >`,
`All applications <`) was the only way across.

<!-- form:s7 -->

!html(copal-menu/form/s7.html)

<!-- /form:s7 -->

### D. The compositor answers the arrows

Hyprland's submaps intercept only the keys bound in them and pass the rest
through. `copal-menu` enters `submap = menu` while its picker is up, in which
Left and Right run `pkill -USR1 -x wofi` and `pkill -USR2 -x wofi`; the shell
reports the picker's death as 138 and 140, which the walker reads as a pane
switch. Escape in the submap kills the picker and resets the submap, so a menu
that dies cannot keep the arrows.

<!-- form:s8 -->

!html(copal-menu/form/s8.html)

<!-- /form:s8 -->

Driven with the signals directly, every step behaved (`sh -x` trace):

| Signal sent | Status seen | Result |
|---|---|---|
| `USR2` on the applications pane | 140 | system pane opened |
| `USR1` on the system pane | 138 | applications pane opened |
| `TERM` | 143 | menu exited, `submap reset` sent |

<!-- form:g2 -->

!html(copal-menu/form/g2.html)

<!-- /form:g2 -->

Hyprland's event socket showed `submap>>menu` 0.3 s before `openlayer>>wofi`
and `submap>>` (reset) after the last picker closed. *[Correction, 8 December 2026: Section IV.A's table gives 0.15–0.20 s from Super+Space to wofi on screen for the new menu, but here submap>>menu came 0.3 s before openlayer>>wofi. copal-menu, started by the key, enters the submap, so that open took at least 0.3 s from the key to wofi's layer, more than 0.20 s. The report does not say whether the two figures come from the same kind of run.]*

<!-- form:g3 -->

!html(copal-menu/form/g3.html)

<!-- /form:g3 -->

<!-- form:b2 -->

!html(copal-menu/form/b2.html)

<!-- /form:b2 -->

**A caveat on the instrument.** `wtype` cannot test this path. Every key it
sends arrives from a new virtual keyboard with a fresh keymap, and Hyprland
answers each with `activelayout>>hl-virtual-keyboard-wtype` followed at once by
`submap>>` — the submap is reset before the key lands. That is why the
scripted walkthroughs kept "losing" the submap while the signal test did not.
A physical keyboard does not change keymaps mid-session, and under the
author's own keyboard Left and Right switch panes as intended.

<!-- form:g4 -->

!html(copal-menu/form/g4.html)

<!-- /form:g4 -->

### E. Shut down did nothing

`copal-halt` asks before it acts. It chose its asker by `DISPLAY`, which
Hyprland sets for Xwayland, so on the Antiquity desktop it ran `i3-nagbar`,
which came up through Xwayland unable to find an output and stayed there:

```
[libi3] ../i3-nagbar/main.c Failed to received window geometry.
[libi3] ../i3-nagbar/main.c Could not position on focused output ...
```

<!-- form:s9 -->

!html(copal-menu/form/s9.html)

<!-- /form:s9 -->

Meanwhile `sudo shutdown now` at a terminal was logged and did nothing, because
`shutdown` is not a command on Alpine — busybox provides `poweroff`, `halt` and
`reboot` only. Nothing needs installing: `doas poweroff`, or `copal-halt`.

<!-- form:g5 -->

!html(copal-menu/form/g5.html)

<!-- /form:g5 -->

### F. What the panes look like now

| Applications (Super+Space) | System (Super+Z, or Right) |
|---|---|
| ![the applications pane](img/menu-apps.png) | ![the system pane](img/menu-system.png) |

<!-- form:s10 -->

!html(copal-menu/form/s10.html)

<!-- /form:s10 -->

The search box names the pane and the way to the other. Headings are rows
(`── Session ──`) that do nothing when chosen; typing filters straight past
them.

<!-- form:g6 -->

!html(copal-menu/form/g6.html)

<!-- /form:g6 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-menu/form/map5.html)

<!-- /form:map5 -->

The report is really about the order in which the faults hid one another. The
four-second build was the visible complaint, but fixing it alone would have
exposed the `--lines` stall on every open rather than after a wait; fixing that
would have shown a working single pane whose arrows still did nothing; and the
first person to reach *Shut down* on the right pane would have found it dead.
Each fix was necessary and none was sufficient.

<!-- form:s11 -->

!html(copal-menu/form/s11.html)

<!-- /form:s11 -->

<!-- form:b3 -->

!html(copal-menu/form/b3.html)

<!-- /form:b3 -->

**Caching.** The list lives in `~/.cache/copal/menu-<session>.csv`, one per
session type because the terminal and the session entries differ between
Hyprland and i3. It is stale when anything it was built from is newer than it —
a `stat` each on the PATH directories, the `.desktop` directories, the
catalog, the projects file, the guides and the script — or once a day. A
stale cache is shown at once and rebuilt in the background at `nice 10`, under
a `mkdir` lock, into a temp file moved into place; the walker re-reads the file
on every pane change, so a rebuild that finishes while the menu is open is
already visible on the next arrow. `copal-install` rebuilds both lists for the
user who asked (`DOAS_USER`) after every install, so the promise on its last
line still holds.

<!-- form:g7 -->

!html(copal-menu/form/g7.html)

<!-- /form:g7 -->

**Why a submap and not fuzzel.** `fuzzel` 1.14 is in Alpine, draws with pixman
rather than GTK, and its `custom-N` bindings exit at once with 10+N. It would
also need installing on every machine, a second theme file for `copal-theme`,
and `cursor-left=none` to free the arrows. The submap is fifteen lines of
config against a picker that is already installed and themed. Should wofi
ever grow a key that exits, the walker already accepts 10–29 as a switch.

<!-- form:g8 -->

!html(copal-menu/form/g8.html)

<!-- /form:g8 -->

<!-- form:b4 -->

!html(copal-menu/form/b4.html)

<!-- /form:b4 -->

**The cost, unchanged.** Left and Right do not move the cursor in the search
box. Typing, Backspace and Ctrl-W still edit it.

<!-- form:g9 -->

!html(copal-menu/form/g9.html)

<!-- /form:g9 -->

**Verified since.** The arrows, under the author's own keyboard: Left and
Right switch panes as described in §D.

<!-- form:g10 -->

!html(copal-menu/form/g10.html)

<!-- /form:g10 -->

**Safe to unplug.** On a Raspberry Pi with no power button, the only sign that
a halt had finished was the console going quiet after the kernel's
`reboot: Power down` line. Stage 4 now installs `copal-unplug`, an OpenRC
service in the shutdown runlevel ordered after `mount-ro`, which prints a
plain notice on the console once the filesystems are read-only. Alpine's
inittab runs `openrc shutdown` for reboots as well as halts without saying
which, so the notice covers both. It is installed only when the device tree
names a Pi; a PC or a VM cuts its own power before anyone could read it.

<!-- form:g11 -->

!html(copal-menu/form/g11.html)

<!-- /form:g11 -->

**Open.** Whether the `hyprland/submap` module's `menu` label while the menu
is open is wanted or should be hidden.

<!-- form:g12 -->

!html(copal-menu/form/g12.html)

<!-- /form:g12 -->

## VI. Where the fixes are

<!-- form:map6 -->

!html(copal-menu/form/map6.html)

<!-- /form:map6 -->

| Place | Change |
|---|---|
| `copal-prep.sh`, `copal-menu` heredoc | rewritten: cache, fork-free build, headings, session at top level, submap enter/leave, `--height` |
| `copal-prep.sh`, `hyprland.conf` heredoc | `submap = menu` block after the Super+Z binding |
| `copal-prep.sh`, `copal-halt` heredoc | asks with wofi on Wayland, logs out with `hyprctl`, detaches under `WAYLAND_DISPLAY` too |
| `copal-prep.sh`, `copal-install` heredoc | `copal-menu --rebuild-all` as `DOAS_USER` after a successful install |
| `copal-prep.sh`, stage 4 after `copal-halt` | `/etc/init.d/copal-unplug` in the shutdown runlevel, on a Raspberry Pi only |
| On this guest, live | `~/.local/bin/copal-menu` and `~/.local/bin/copal-halt` shadow `/usr/local/bin` until stage 17 re-runs; the submap block is in `~/.config/hypr/hyprland.conf` |

<!-- form:s12 -->

!html(copal-menu/form/s12.html)

<!-- /form:s12 -->

<!-- form:data -->

## Test Data and Simulations

Each piece of an open was timed separately on the guest (Alpine 3.24 aarch64 under UTM, llvmpipe, 1280×800): the list build with its picker removed, wofi alone with a one-line list, and wofi with the real 499-row list. wofi was filmed with grim, a screenshot every half second, and probed with a key at fixed delays, reading its exit status; the row count and the sizing flags were bisected until the stall was pinned to --lines. Every candidate key was tried from the search box. The finished menu was driven with signals under an sh -x trace, with a listener on Hyprland's event socket, and each pane was screenshotted; magick measured whether a region had been painted.

| Step | Time |
|---|---|
| Building the list, old script | 4.27 s |
| wofi appearing, one-line list | 0.16 s |
| wofi painting the 499-row list (from a healthy start) | 0.9 s |
| Building the list, new script | 0.46 s |
| Opening from the cache, script part | 0.004 s |
| Super+Space to wofi on screen, new menu | 0.15–0.20 s |

!html(copal-menu/form/data.html)

Neither chart is a simulation. Fig. T1 is a replay of the measured times in the table above, Section IV.A's table, and Fig. T2 a replay of the row counts tried with --lines 18 in Section IV.B's table, with the report's own threshold of roughly a hundred rows in its note. The one computed figure is the old build's fork count: with R = 327 catalog rows and k = 8 walks, F ≈ 2 × R × k gives 5,232, the report's "some five thousand forks".

<!-- /form:data -->

