# Writing a Command Reference Against the Machine: Screen Automation, Log Feedback and Human Review in the Copal Terminal Guide

*Paul Richeson · Lab Report — IEEE Format · 23–24 September 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

Companions: `docs/terminal-guide-plan.md` (the plan, and each batch's
record); `docs/integration-lab-report.md` (the bench's earlier lesson: an
installed package is not yet a usable program).

*Copal Linux, Hyprland 0.54 desktop, Alpine 3.24 aarch64 guest under UTM on a
Mac: the "bench". 23–24 September 2026. The work was done by the author with
an AI coding assistant (Claude) in one terminal on the bench, in reviewed
batches; this report records the method as well as the results, so the
method can be used again.*

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-terminal-guide/form/seal.html)

**TL;DR.** 179 entries of Copal's Terminal Guide were written in two days, every option checked against the installed program's own man page or help; writing against the machine found and fixed eleven defects in the installer and caught about thirty statements in the drafts that were wrong for this machine.

**Question.** How can a reference to every terminal command a Copal machine installs be written so that each statement is true of the installed program, not of the program somewhere else?

**Summary.** The Terminal Guide is one hyperlinked page describing every terminal command a Copal machine installs, 290 in its inventory, in a fixed template: purpose, why Copal carries it, use, examples, options and notes. On the bench, a Copal guest with the Hyprland 0.54 desktop on Alpine 3.24 aarch64 under UTM, 179 entries were written in two days, in 10 batches of about twenty, each committed after the author's review; Security's 11 were left as facts, by choice. The facts (package, version, dependencies, installing stage, man page) are generated from the machine; the written notes sit beside them, one file per command, and a checker refuses any option the installed man page or help does not document. The site carries 192 man pages, 8 of them made from project READMEs. Pictures were taken by window geometry on a workspace of their own, and logs, screenshots and the author's review closed the loop. Writing against the machine found eleven defects in the installer, from Tesseract with no language data to a corrupted man-page index, all fixed, and five in the tools; about thirty statements in the drafts, about one in six, were true elsewhere and false here. A table of optionals, 57 rows, now brings each program's plugins, codecs and data: 143 packages, 0.7 GiB on the bench.

!html(copal-terminal-guide/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later the same day, 24 September, batches 11 to 15 wrote most of what Section V lists as remaining: Devtools; Terminals, Radio, Instruments, Learn and Control; the store's shelf; and Copal's own commands, the everyday ones and the plumbing. After batch 15, 274 of 288 commands had notes; Security's 11 stayed facts only, by choice, with lldb, pwndbg and cl65 left. On the way, stage 12 put the account in plugdev for radio dongles, the store gained an access command for the groups programs need, XMRig and OnionShare left Copal, and check stopped running Copal's own commands, reading their options from their source instead: see the plan, docs/terminal-guide-plan.md, Phase 4, batches 11 to 15. That afternoon, *The Desktop Is the Site* (24 September 2026) made each entry the card a program's window shows, through guide-cards.json, which the guide's generator now writes.

<!-- /form:update -->

**Abstract.** The Terminal Guide is one hyperlinked page describing every terminal command
a Copal machine installs — 290 of them — in a fixed template: a purpose, why
Copal carries it, its use, working examples, the options that matter, and
the notes people need. This report describes the process that produced 179 of
those entries in two days, and the property that made it trustworthy: every
statement was checked against the installed program on a running Copal
machine, not written from memory. Facts (package, version, dependencies,
installing stage, man page) were generated from the machine; the written
layer was drafted in batches of about twenty, and a checker refused any
option the installed man page or `--help` did not document. Screen automation
on the desktop captured pictures for the documentation and for review, and
the feedback cycle ran through log files, screenshots and the author's
review of each batch before it was committed. Writing against the machine
found and fixed eleven defects in the installer itself — programs installed
but unusable, from Tesseract with no language data to a corrupted man-page
index — and caught about thirty statements in the drafts that were wrong for
this version of the program. Section VI gives the procedure as a checklist.

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** Copal is a kind of computer system, and its Terminal Guide is a big book that says what each of its typed commands does. You could write a book like that from memory, but memory is often wrong: a command can work one way on another computer and a different way here. So every page was written on a real Copal computer, and a helper program read each command's own instructions and said no to anything the command did not say about itself. When a program turned out to be broken, it was fixed first, and then written about. Pictures were taken in a quiet corner of the screen, away from the person working. After each small pile of pages, the person read them and said yes. Writing this way found eleven broken things, and every one was fixed. (Figs. P1 and P2.)

!html(copal-terminal-guide/form/pass1.html)

**For everyone.** The Terminal Guide is one web page with an entry for every terminal command a Copal machine installs, 290 of them, each in the same template: its purpose, why Copal carries it, its use, examples, options and notes. It has two layers. The facts, from package and version to man page, are read from the machine by a generator. The words are written in batches of about twenty by the author's AI assistant, on a Copal machine called the bench: survey each program, probe what is special about Copal, write, check, run the safe examples, record the batch, and stop for the author's review before committing. The checker refuses any option the installed program does not document. Pictures come from windows opened on a workspace of their own. In two days, 179 entries were written, eleven installer defects were found and fixed, and about thirty wrong statements were caught in the drafts. (Figs. P3 and P4.)

!html(copal-terminal-guide/form/pass2.html)

**For the engineer.** tools/copal-command-ref.py has five verbs: inventory, collect (apk and mandoc into docs/commands/facts.json), man-html, render (docs/commands.html) and check. For an entry e of a command c, let n be the number of options in e's Options section that c's own documentation does not list: its man page, its subcommand pages (apk-add(8) for apk add) and its help, read from stdout and stderr, followed to --help-extra or --fullhelp where --help points there, with color codes and OSC 8 links stripped and the documented shorthand forms accepted. check passes e only if n = 0. Coverage is k = 179 ÷ 290 ≈ 0.62, where k is the share of the inventory's commands with written entries. The drafts' error rate is r ≈ 30 ÷ 179 ≈ 0.17, where r is the number of wrong statements per entry written. A picture is grim -g of the window's own rectangle, X, Y, W and H, read from hyprctl clients -j. (Figs. P5 and P6.)

!html(copal-terminal-guide/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-terminal-guide/form/map1.html)

<!-- /form:map1 -->

1. A working process for filling a documentation template — one file per
   command, the same sections every time — for a few hundred programs, at a
   rate of a batch of about twenty per review cycle.
2. Entries that are *correct for Copal*: its Alpine packages, BusyBox,
   musl, OpenRC, its installer's choices, its desktop — not the answers
   found online for other systems.
3. Every defect the writing uncovers fixed in the installer, so a clean
   install carries the fix, and the documentation never describes a
   workaround where a fix was possible.
4. Integration pictures and samples taken by automation on the real desktop,
   without disturbing the person using it.
5. A record of the method, this report, so the rest of the catalog and the
   next project can use it.

<!-- form:s1 -->

!html(copal-terminal-guide/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-terminal-guide/form/map2.html)

<!-- /form:map2 -->

- **The bench**: a Copal full-monty install, aarch64, 128 GiB disk, 2779
  packages, running the Hyprland desktop; the author's terminal on
  workspace 2.
- **The repository**: `copal-prep.sh` (the installer, 34 000 lines), the
  stage playbooks (`playbooks/Stages/`), `tools/copal-store` (Copal Apps),
  `docs/` (the site, published by GitHub Pages).
- **The generator**: `tools/copal-command-ref.py`, with `inventory`,
  `collect` (facts from apk and mandoc), `man-html` (the man pages as site
  pages), `render` (the page) and `check` (the notes against the machine).
- **The template**: `docs/commands/<Section>/<cmd>.md` — a header of
  `command`, `purpose`, `why`, `see`, then `## Use`, `## Examples`,
  `## Options`, `## Notes`.
- **Screen tools**: `grim` (screenshots by region), `hyprctl` (windows,
  workspaces, the pointer), `foot` (a terminal per sample), headless
  Firefox (`--screenshot`) for the site's own pages, ImageMagick.
- **The assistant**, working only in the author's terminal: no background
  agents, one batch at a time, committing only when told.

<!-- form:s2 -->

!html(copal-terminal-guide/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-terminal-guide/form/map3.html)

<!-- /form:map3 -->

<!-- form:s3 -->

!html(copal-terminal-guide/form/s3.html)

<!-- /form:s3 -->

### A. Two layers: generated facts and written notes

Nothing that can be read from the machine is written by hand. `make
commands-facts`, run on the bench, walks the inventory (the core list, the
catalog, the store, Copal's own programs), asks apk for each command's
package, version, origin and dependencies in batched queries, finds the
stage that installs it, and reads the man page's NAME and SYNOPSIS. The
result is `docs/commands/facts.json`, committed, so the page can be rendered
anywhere. The written layer — purpose, why, use, examples, options, notes —
sits beside it in one small Markdown file per command.

<!-- form:s4 -->

!html(copal-terminal-guide/form/s4.html)

<!-- /form:s4 -->

### B. The batch loop

Each batch was about twenty commands from one or two sections:

1. **Survey.** Facts, catalog rows and anything Copal writes for the
   program (`grep` of the installer); its `--help` and man page captured to
   scratch.
2. **Probe the specifics.** Small experiments on the bench before a claim
   was written: does `logread` work here (no — syslogd writes a file), may a
   user run `dmesg` (no — `dmesg_restrict`), does `-fsanitize=address` link
   (no — no runtime), does the game start (ZAngband did not).
3. **Write** the entries, one file each.
4. **Check.** `make commands` renders the page and runs `check`, which
   refuses a note whose options are not in the installed man page or
   `--help` (section C).
5. **Run the examples** that are safe as a user, in a scratch folder.
6. **Record** the batch in `docs/terminal-guide-plan.md`, stop, and hand
   it to the author: the list, what was found, what was fixed, what was not
   tested.
7. **Review and commit.** The author reads the files; "fine, commit and
   push" ends the cycle.

<!-- form:s5 -->

!html(copal-terminal-guide/form/s5.html)

<!-- /form:s5 -->

### C. The checker as a colleague

`check` began as a lint for missing sections and grew, batch by batch, into
the reviewer that caught most errors. It reads, for each command, the man
page (and its subcommand pages: `apk-add(8)` for `apk add`) and the program's
own help, and every flag in an entry's Options section must appear there.
The help is read the way each program actually gives it:

<!-- form:s6 -->

!html(copal-terminal-guide/form/s6.html)

<!-- /form:s6 -->

- both output streams (ssh, resize2fs and orrery print usage on stderr);
- `--help-extra`, `--show-options` and `--fullhelp` where `--help` points to
  them (tesseract, GHC, Nim), and `-h` where `--help` starts the program
  (ZAngband);
- with color codes and OSC 8 links stripped (coreutils 9.11 wraps each
  option in a link, which hid `sha224sum -b`);
- accepting the documented shorthand forms: apk's `--no-X`, clang's
  `-W<warning>`, `--[no-]name`, `-[no-]name`, and glued values such as
  dot's `-ooutfile`;
- following a man page that is only `.so` to the page it names (pdflatex).

<!-- form:g1 -->

!html(copal-terminal-guide/form/g1.html)

<!-- /form:g1 -->

<!-- form:b1 -->

!html(copal-terminal-guide/form/b1.html)

<!-- /form:b1 -->

Every widening of the checker was a response to a correct option it had
refused; none was made to let a wrong one through.

<!-- form:g2 -->

!html(copal-terminal-guide/form/g2.html)

<!-- /form:g2 -->

### D. Screen automation, safely

Pictures were taken three ways:

- **The site's own pages** in headless Firefox (`--screenshot`), then
  cropped: nothing of the desktop can appear in them.
- **Program samples** in `foot`, one window per command with its own
  app-id, opened on an empty workspace with `hyprctl dispatch exec
  "[workspace N silent] ..."`; the window's position is read from
  `hyprctl clients -j` and only that rectangle is captured with
  `grim -g`, after confirming the workspace is showing; then the window is
  closed.
- **The real menus**, opened for a moment and captured, then closed;
  anything beyond the menu cropped away before a picture is kept.

<!-- form:s7 -->

!html(copal-terminal-guide/form/s7.html)

<!-- /form:s7 -->

<!-- form:b2 -->

!html(copal-terminal-guide/form/b2.html)

<!-- /form:b2 -->

The first attempt used the existing gallery probe on workspace 2, where the
author's own terminal lives, and its full-screen captures included that
terminal. They were deleted before anything was committed, and the rules
above — own workspace, capture by window geometry, check the workspace
before the shutter, look at every picture before keeping it — came from
that. The author's instruction afterwards was simpler still: launch test
windows on workspace 3, and close them.

<!-- form:g3 -->

!html(copal-terminal-guide/form/g3.html)

<!-- /form:g3 -->

### E. The feedback cycle: logs, pictures, review

Three signals closed the loop. **Logs**: build logs (`copal-store`'s
per-build log and its summary), `/var/log/messages`, and each command's own
error output — `tesseract`'s "Failed loading language 'eng'" is what found
its missing data. **Pictures**: every capture was looked at before it was
kept, and a picture was how the terminal leak in D was noticed and how the
menu backgrounds were judged. **Review**: the author read each batch; the
most valuable review comments were the ones that changed direction
("man pages from the READMEs", "add the optionals", "this report").

<!-- form:s8 -->

!html(copal-terminal-guide/form/s8.html)

<!-- /form:s8 -->

## IV. Results

<!-- form:map4 -->

!html(copal-terminal-guide/form/map4.html)

<!-- /form:map4 -->

<!-- form:s9 -->

!html(copal-terminal-guide/form/s9.html)

<!-- /form:s9 -->

### A. The guide

| | |
|---|---|
| Commands in the inventory | 290 |
| Entries written and checked | 179 (Security's 11 left as facts, by choice) |
| Man pages on the site | 192, of which 8 made from project READMEs |
| Review batches, each committed after review | 10, in 15 commits (`1d243a4` … `0628fdc`) |
| Time per batch of ~20 | roughly an hour, most of it probing |

*[Correction, 8 December 2026: The commit times give less: batch 1 was committed at 08:23 and batch 10 at 11:12 on 24 September, so batches 2 to 10 took 169 minutes, about 19 minutes each from commit to commit.]*

*[Correction, 8 December 2026: The repository's history from batch 1's commit to batch 10's holds 14 commits, not 15: the ten batches, the home page's link to the guide, the Bluetooth stage, the menus and the optionals. With phase 3's commit, which wrote five of the 179 entries, there are 15.]*

Every entry passes `check` on the bench: its options are in the installed
program's own documentation, its examples were run where running them is
safe, and each claim about Copal was traced to the installer or tried on
the machine.

<!-- form:s10 -->

!html(copal-terminal-guide/form/s10.html)

<!-- /form:s10 -->

### B. Defects found by writing, fixed in the installer

| Found while writing | What was wrong | Fix |
|---|---|---|
| `man` / `apropos` | `mandoc.db` corrupt: `makewhatis` raced mandoc-apropos's own background trigger | take the trigger's lock (`install_manuals`, Copal Apps) |
| `bluetoothctl` | headphones paired but PipeWire could not play to them | stage 10 installs `pipewire-spa-bluez` |
| `tesseract` | installed with no language data: it read nothing | the row brings `tesseract-ocr-data-eng` |
| `zangband` | died at start for anyone outside group `users` | stage 12 adds the account |
| `robots`, `snake`, `atc` | scores shown, then lost: wrong path in the package | stage 12 links `/var/lib/bsdgames` |
| `tshark`, `termshark` | could not capture: `dumpcap` is group `wireshark` only | stage 12 adds the account |
| `abcde` | no encoder installed, so it ripped and stopped | the row brings `vorbis-tools` and `flac` |
| Super+A menu | hover made the list run away; the panel vanished against a light terminal | calm edge scrolling; the theme's opaque menu ground |
| the Menu's Install | a program installed from the menu got no man page, no plugins | `copal-install` calls the store's `manpages` and `optionals` |
| every program | plugins, codecs and format loaders never installed | the optionals table (section D) |
| the `~/code` programs | no man pages at all | `copal-build` makes one from each README |

<!-- form:s11 -->

!html(copal-terminal-guide/form/s11.html)

<!-- /form:s11 -->

Five tool defects were fixed on the way: `ip` linked to the socket page
ip(7), `cargo` credited to the bench's personal rustup, pdflatex's man page
empty on the site, the checker blind to stderr and to OSC 8 links.

<!-- form:g4 -->

!html(copal-terminal-guide/form/g4.html)

<!-- /form:g4 -->

### C. What the drafts got wrong, and what caught it

About thirty statements in the drafts were wrong for this machine and were
corrected before review. They fall into four kinds:

<!-- form:s12 -->

!html(copal-terminal-guide/form/s12.html)

<!-- /form:s12 -->

- **Options from another version** (caught by `check`): robots and snake
  options from other BSD games; Syncthing 1's flags in Syncthing 2; croc's
  old way of receiving; `7z -mhe=on` as a separate switch.
- **Keys and file locations from memory** (caught by reading the program's
  own help or strings): aerc's reply keys, openmpt123's seek keys, Brogue's
  save folder, cdw's quit key, atc's command syntax.
- **Absences that were not** (caught by trying): plain `lua` exists (it is
  5.1); w3m's image support is installed; sc-im exports XLSX.
- **Things that do not exist here** (caught by `command -v`): `vimtutor`,
  `ms_print`, `cowsay`, a web page `links` could render.

<!-- form:g5 -->

!html(copal-terminal-guide/form/g5.html)

<!-- /form:g5 -->

<!-- form:b3 -->

!html(copal-terminal-guide/form/b3.html)

<!-- /form:b3 -->

Where a key or path could not be confirmed from the program itself —
tty-solitaire ships no documentation — it was left out rather than guessed.

<!-- form:g6 -->

!html(copal-terminal-guide/form/g6.html)

<!-- /form:g6 -->

### D. The optionals

Alpine has no "recommends". A table in `tools/copal-store` now names each
program's plugins, codecs, helpers and data (57 rows), with rows keyed on
shared libraries so whole groups gain formats at once: gdk-pixbuf's loaders
(WebP, AVIF, HEIF, JPEG XL, camera RAW) for every GTK viewer, Qt's image
plugins, ImageMagick's and libheif's modules, and GStreamer's good, bad,
ugly and libav plugins. Server modules, `-systemd` files, language library
ecosystems, Vim plugins and giant data sets are left out on purpose. On the
bench it adds 143 packages, 0.7 GiB. The build summary gained a "with" line:
what each source build found and compiled in — OpenShot's shows FFmpeg,
ALSA, Qt6 and ZeroMQ — the answer to "which formats and codecs does this
build have".

<!-- form:s13 -->

!html(copal-terminal-guide/form/s13.html)

<!-- /form:s13 -->

### E. Pictures

![The Super+A menu before and after: the GTK window color, which matched a
light terminal behind it, and the theme's opaque menu ground](img/terminal-guide-lab/super-a-before-after.png)

*Fig. 1. Super+A (copal-gui), before and after: the panel on the GTK window
color, then on the theme's menu ground. Captured on the bench, cropped to
the menu.*

![The home page's two menu simulations, the Mint-style one and the keyboard
menu, both on their dark panels](img/terminal-guide-lab/menu-simulations.jpg)

*Fig. 2. The home page's simulations of both menus after the change,
captured with headless Firefox: Super+A (left), Super+Z (right).*

<!-- form:s14 -->

!html(copal-terminal-guide/form/s14.html)

<!-- /form:s14 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-terminal-guide/form/map5.html)

<!-- /form:map5 -->

**The machine is the specification.** The largest single finding is that
an entry written from general knowledge is wrong often enough to matter —
about one in six drafts had something that was true elsewhere and false
here. The remedy was not more care but a different source: the installed
help, a probe, a run. The checker made that systematic for options; the
probes did it for behavior.

<!-- form:s15 -->

!html(copal-terminal-guide/form/s15.html)

<!-- /form:s15 -->

**Documentation finds bugs.** Writing "what it is for, with an example that
works" is an integration test with a human reason attached. Eleven of the
installer's defects surfaced this way, several of them silent for weeks:
a program that installs, appears in the menu, and does nothing. The rule
held throughout: fix it in the installer, then describe the fixed program;
document a workaround only where no fix is Copal's to make (wofi's
scrolling, which Copal cannot change from outside).

<!-- form:g7 -->

!html(copal-terminal-guide/form/g7.html)

<!-- /form:g7 -->

**Small, reviewed batches.** A batch of about twenty was small enough to
review in one sitting and large enough to find a section's shared problems
(the group-permission pattern appeared in three games and two capture
tools). Stopping for review after every batch cost minutes and bought the
author's corrections at the point they were cheapest.

<!-- form:g8 -->

!html(copal-terminal-guide/form/g8.html)

<!-- /form:g8 -->

<!-- form:b4 -->

!html(copal-terminal-guide/form/b4.html)

<!-- /form:b4 -->

**Automation on a desktop someone is using.** The screen is shared with a
person. Three incidents shaped the rules in III-D. Full-screen captures
included the author's terminal; they were deleted and capture moved to
window geometry on a separate workspace. A test command passed a list of
names inside a quoted `sh -c` string, where each new line became a command
of its own, and opened AbiWord beside the author's terminal; it was closed,
the cause found without running anything, and the lesson kept. And
`pkill -f PATTERN` twice matched the shell running it. Each was reported
the moment it was noticed.

<!-- form:g9 -->

!html(copal-terminal-guide/form/g9.html)

<!-- /form:g9 -->

**Working in one terminal.** The author asked for no background agents and
for commits only on instruction; both held for the whole session. Two
kinds of interruption shaped the working rhythm. A paste through the
guest–host clipboard arrived garbled, and the right response was to ask,
not to guess. Several long responses were cut off partway by an automated
safety check; nothing half-written was kept, and writing one entry per
step, with a check after each few, avoided further interruptions. When
the author rejected a command that had already partly run, its effects
were found and undone before anything else.

<!-- form:g10 -->

!html(copal-terminal-guide/form/g10.html)

<!-- /form:g10 -->

**What remains.** The rest of the catalog (Devtools, Terminals, Radio,
Instruments, Learn, Control) and the store's shelf; the program pictures
for terminal commands, of which 31 of 126 were captured before the sweep
was paused; and a clean install from the current installer, which is the
test every fix in IV-B still owes.

<!-- form:g11 -->

!html(copal-terminal-guide/form/g11.html)

<!-- /form:g11 -->

## VI. Procedures

<!-- form:map6 -->

!html(copal-terminal-guide/form/map6.html)

<!-- /form:map6 -->

To write a batch:

1. `make commands-facts` on a Copal machine when packages have changed.
2. For each command: read its catalog row and `grep` the installer for
   it; capture `--help` (both streams) and `man`; try the claims that are
   specific to Copal (permissions, paths, services, what is installed).
3. Write `docs/commands/<Section>/<cmd>.md` in the template, one at a time.
   Options only as the program documents them; keys only as the program's
   own help lists them; nothing from memory that could not be confirmed.
4. `make commands` after every few; `make lint` before stopping.
5. Run the safe examples in a scratch folder.
6. If a program does not work as installed: fix the installer (catalog
   row, stage, Copal Apps), sync (`make sync-playbooks`, `make
   sync-store`), then document the fixed program and date the fix in the
   note.
7. Record the batch in `docs/terminal-guide-plan.md`; stop for review;
   commit and push on the author's word.

<!-- form:s16 -->

!html(copal-terminal-guide/form/s16.html)

<!-- /form:s16 -->

<!-- form:b5 -->

!html(copal-terminal-guide/form/b5.html)

<!-- /form:b5 -->

To take a picture on the desktop:

1. Open the window on its own workspace (3):
   `hyprctl dispatch exec "[workspace 3 silent] CMD"`.
2. Read its geometry from `hyprctl clients -j`; switch to the workspace and
   confirm it is showing (`hyprctl activeworkspace`) before capturing.
3. `grim -g "X,Y WxH"` that rectangle only; never the whole screen.
4. Close the window by its class or PID — never `pkill -f` with a pattern
   that appears in your own command.
5. Look at the picture before keeping it; crop anything that is not the
   subject.

<!-- form:s17 -->

!html(copal-terminal-guide/form/s17.html)

<!-- /form:s17 -->

## VII. Files touched

<!-- form:map7 -->

!html(copal-terminal-guide/form/map7.html)

<!-- /form:map7 -->

- `docs/commands/*/*.md` — the entries (179); `docs/commands/facts.json`,
  `docs/commands.html`, `docs/man/*.html` — generated.
- `tools/copal-command-ref.py` — the collector, renderer and checker.
- `tools/copal-readme-man` — man pages from READMEs; `copal-build`'s
  `write_man`, in `copal-prep.sh`.
- `tools/copal-store` — `optionals_table`, `optionals_for`, `manpages`, the
  summary's "with" line.
- `tools/copal-gui`, `docs/menu-sim.*`, `docs/textmenu-sim.js` — the menus.
- `playbooks/Stages/04`, `07`, `10`, `12`, `18` and `copal-prep.sh` — the
  installer fixes of IV-B.
- `docs/terminal-guide-plan.md` — the plan and each batch's record.

<!-- form:s18 -->

!html(copal-terminal-guide/form/s18.html)

<!-- /form:s18 -->

<!-- form:data -->

## Test Data and Simulations

The report counts what the two days produced, from the repository and the bench: the commands in the inventory, the entries written and passing check, the man pages on the site, and the review batches. It lists every installer defect found while writing, eleven, each with its fix; the five tool defects fixed on the way; and the statements in the drafts that were wrong for this machine, about thirty, in four kinds, each with what caught it. The optionals were measured on the bench as packages added and disk used, and the program pictures as those captured of those planned.

| Measure | Value |
|---|---|
| Commands in the inventory | 290 |
| Entries written and checked | 179 (Security's 11 left as facts, by choice) |
| Man pages on the site | 192, of which 8 made from project READMEs |
| Review batches, each committed after review | 10 |
| Defects found by writing: installer, tools | 11, 5 |
| Statements in the drafts wrong for this machine | about 30, in four kinds |
| Optionals table | 57 rows; 143 packages, 0.7 GiB on the bench |
| Program pictures for terminal commands | 31 of 126 captured |

!html(copal-terminal-guide/form/data.html)

The chart is not a simulation. Fig. T1 is a replay of the counts in Sections IV.B and IV.C, the eleven rows of the defects table, the five tool defects and the about thirty wrong statements, drawn as 30. The report runs no model forward; its one ratio, about one in six, is about thirty wrong statements over 179 entries, 30 ÷ 179 ≈ 0.17.

<!-- /form:data -->

## References

[1] Copal Linux, "The Terminal Guide: plan," `docs/terminal-guide-plan.md`, 2026.

[2] Copal Linux, "Installing Extra Packages and Libraries During Integration
Testing," `docs/integration-lab-report.md`, 2026.

[3] Alpine Linux, "apk-tools 3 documentation," man pages `apk(8)` and
`apk-add(8)`.

[4] mandoc, "makewhatis(8) and the mandoc.db format," man pages on the bench.

[5] Hyprland, "hyprctl," `hyprctl --help`, version 0.54.3.
