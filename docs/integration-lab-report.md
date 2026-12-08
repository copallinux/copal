# Installing Extra Packages and Libraries During Integration Testing: What a Full Copal Guest Was Missing, and How Each Gap Was Closed

*Paul Richeson · Lab Report — IEEE Format · 2 September 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

Companions: `docs/kicad-lab-report.md` (the KiCad gap);
`docs/app-integration-plan.md` (the per-program verdicts);
`docs/app-probe-guide.md` (the method); `docs/app-gallery.md` (the pictures).

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-integration/form/seal.html)

**TL;DR.** On a Copal guest with all 304 catalog entries installed, the package manager called every program complete, but launching them found five gaps, each now closed in the installer; the launch probe's first sweep marked 90 programs ok, 5 stopped at a wizard and 10 opened no window.

**Question.** The package is installed, but is the program usable: what was a fully installed Copal guest missing, and how was each gap closed?

**Summary.** A Copal guest on an aarch64 VM under UTM, with all 304 catalog entries installed, was used as an integration bench: each program was launched and watched through the compositor, not read from a package list. Five gaps were found and closed in the installer: KiCad's templates, demos and plugins; the shared folder, which an fstab line written by the Alpine image had kept copal from mounting, now an autofs map at /mnt/share; wxMaxima, packaged on no Alpine port, built from source in 4 min 27 s on four cores; a sound card the virt kernel cannot drive, fixed on the host by asking UTM for virtio-sound-pci; and ytq, a queue in front of yt-dlp. The launch probe's first sweep, over the 109 graphical entries outside Games and four programs from other stages, marked 90 ok, 5 WIZARD and 10 NO WINDOW, with 5 not probed; 13 of 16 games opened. Seeds for mail, Firefox, qBittorrent, Zim and Kate, and QT_QUICK_BACKEND=software, took away wizards and two crashes. Wine 11 ran an ARM64 Notepad++ in a bubblewrap box, Endless Sky and streamripper were built from source, and an evening sweep took the 208-row gallery list through the probe in fifty minutes. The lesson: the package manager's answer and the program's answer differ, and only the second counts.

!html(copal-integration/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later reports changed parts of this story. On 14 September, *Grabbing Every YouTube Link from the Clipboard* took ytq further, as Section IV.D's note says. On 29 September, *Text Is Data* reviewed every download the installer makes: streamripper's pinned SHA-256 and Notepad++'s checksums file are checked, while wxMaxima's sum, fetched from beside the release when there is one, proves the transfer but not the file; it also found that tools/copal-app-sweep.sh built the line it evaluated with the checkout's path already in it, and fixed it. On 22 October, *Copal on a Real PC* saw the shared-folder step report "mounted: /mnt/share" on a physical PC with no host; the cause is unconfirmed there. On 30 November, *Giving Hyprland the Host's GPU on Alpine* moved the guest's desktop from llvmpipe, on the CPU, to the host's GPU through virgl, and noted that QT_QUICK_BACKEND=software, this report's fix for MuseScore and welle.io, has not been tested there; *Putting virgl Into the Installer*, the same day, keeps it until MuseScore has been tried under virgl.

<!-- /form:update -->

**Abstract.** A Copal guest with the whole application catalog installed (304 entries, on
an aarch64 VM under UTM) was used as the integration bench for the question
"the package is installed — is the program usable?". Five gaps were found by
launching things rather than by reading package lists, and each was closed in
the installer so that a clean install reproduces the fix: KiCad's templates,
demos and plugins (a separate report, `kicad-lab-report.md`); the host's
shared folder, which an earlier fstab line had silently prevented copal from
mounting at all; wxMaxima, which Alpine does not package on any port and
which builds from source in under five minutes; a sound card the guest kernel
cannot drive, which is a host setting and not a package; and a yt-dlp queue
built on the cookie handling copal already had. A launch probe was written so
the remaining programs can be tested one at a time, and a plan for doing so
is in `app-integration-plan.md`. The recurring lesson is stated in section V:
the package manager's answer and the program's answer differ, and only the
second one counts.

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** Think of a big toy box whose list says every toy is inside. We did not trust the list: we took out each toy, one at a time, and played with it to see if it really worked. Most did. Some were missing a piece: a drawing kit without its pages, a shared drawer nobody had opened, a game that could not find its speaker, and a math toy nobody had made for this kind of computer, so we made it ourselves. Some toys asked a lot of questions before you could play, so we answered them ahead of time. Every fix was written into the instructions that pack the box, so the next box comes out right. The list says a toy is there; only playing with it says it works. (Figs. P1 and P2.)

!html(copal-integration/form/pass1.html)

**For everyone.** The bench was a Copal guest, an Alpine Linux virtual machine under UTM on an Apple Silicon Mac, with the whole catalog installed: 304 entries. An agent with an ordinary user's shell and no root launched each program on the live desktop and watched it through the compositor: hyprctl said which windows were the program's, grim took a picture, and the program's errors were kept. Anything missing was traced to its source, a package, a release tarball or a host setting, before anything was installed, and the fix was written into copal-prep.sh, the installer; a fix that needed root was applied by the owner and checked again. Five gaps came out: KiCad's data, the shared folder, wxMaxima, the sound card and a queue for yt-dlp. A probe script then swept the catalog one program at a time, marking each launch ok, WIZARD or NO WINDOW. A package list would have called every one of them fine. (Figs. P3 and P4.)

!html(copal-integration/form/pass2.html)

**For the engineer.** The probe, tools/copal-app-probe.sh, gives a program the windows of the process tree it started or, failing that, those new while its launcher lives, N = W₁ − W₀, where W₀ is the compositor's window list before the launch and W₁ after it; Wine's windows belong to the wineserver. The verdict is NO WINDOW if N is empty after the wait, WIZARD if a title holds a word wizards use, else ok; two probes at once would share N, so never run two. The first sweep sums to n = 90 + 5 + 10 + 5 = 110. The wxMaxima build kept p = C ÷ T = 11 min ÷ 4 min 27 s ≈ 2.5 cores busy of four, where C is CPU time and T wall-clock time. A device needs a driver whose alias matches it: the virt kernel's virtio_snd matches virtio device id 25 only, not PCI vendor 8086 device 2668, so the host must offer virtio-sound-pci. (Figs. P5 and P6.)

!html(copal-integration/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-integration/form/map1.html)

<!-- /form:map1 -->

1. Treat a fully installed guest as an integration bench: for each program,
   does it start, does it start *into itself* rather than into a wizard or an
   error, and what does it need that the package did not bring?
2. Close every gap found in the installer, not on the bench, so a later clean
   install carries the fix.
3. Leave behind a repeatable way to do this for the rest of the catalog.

<!-- form:s1 -->

!html(copal-integration/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-integration/form/map2.html)

<!-- /form:map2 -->

| Item | Value |
|---|---|
| Guest | Copal aarch64 under UTM on Apple Silicon; Alpine 3.24.1, kernel 6.18.48-0-virt, Hyprland |
| Catalog | 304 entries present; 240 desktop files; one Flatpak (Brave) |
| Agent access | an unprivileged shell inside the guest with the live Wayland display; no root |
| Instruments | `hyprctl` and `grim` for windows and screenshots, `strace`, `apk`, the Alpine package index at pkgs.alpinelinux.org, Flathub's API, GitHub and GitLab release APIs |
| Helper written | `tools/copal-app-probe.sh` — launch, wait for a window, screenshot, read stderr, close, one summary line |

<!-- form:s2 -->

!html(copal-integration/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-integration/form/map3.html)

<!-- /form:map3 -->

Each candidate was launched on the live desktop and watched through the
compositor rather than through a human: `hyprctl clients` says which windows
belong to the process tree that was started, `grim` records what was on
screen, and the program's own stderr is kept. Where a program needed a
resource the guest did not have, the resource was traced to its source (a
package, a release tarball, a host setting) before anything was installed.
Where a fix needed root, it was written into `copal-prep.sh` and, when
possible, applied by hand on the bench by the owner and re-checked.

<!-- form:s3 -->

!html(copal-integration/form/s3.html)

<!-- /form:s3 -->

The probe in `tools/copal-app-probe.sh` mechanizes the launch step. It marks a
run `ok`, `WIZARD` (a window whose title contains the words wizards use), or
`NO WINDOW`, counts error-like lines on stderr, and appends one line per run
to `~/copal-apps/log.txt`.

<!-- form:s4 -->

!html(copal-integration/form/s4.html)

<!-- /form:s4 -->

## IV. Results

<!-- form:map4 -->

!html(copal-integration/form/map4.html)

<!-- /form:map4 -->

<!-- form:s5 -->

!html(copal-integration/form/s5.html)

<!-- /form:s5 -->

### A. The shared folder was never where copal said it was

`configure_9p_share` checked for any `share` line in fstab before adding its
own, and this guest already had one — `share /share 9p …`, written by the
Alpine image, not by copal — so copal's step reported "already has the share"
and did nothing. `/mnt/share` did not exist and `~/Shared` pointed at it.

<!-- form:g1 -->

!html(copal-integration/form/g1.html)

<!-- /form:g1 -->

<!-- form:b1 -->

!html(copal-integration/form/b1.html)

<!-- /form:b1 -->

The step was rewritten around autofs: a direct map at `/mnt/share` with
9p2000.L options and a 300 s idle timeout, the foreign line commented out,
and the old mount point kept as a symlink. The owner applied it by hand on
the bench with root, and it works: the autofs mount holds `/mnt/share`, the
9p session appears on first access, `/share` resolves to the same place. The
package split matters on Alpine — `autofs` carries the daemon and `autofs-openrc`
the service script — and the kernel module is `autofs4` in the virt kernel.

<!-- form:s6 -->

!html(copal-integration/form/s6.html)

<!-- /form:s6 -->

### B. wxMaxima: not packaged, buildable

Alpine carries Maxima (edge/testing) and gnuplot but no wxMaxima on any
branch or port, checked against the package index and the guest's apk.
Flathub has it for the two 64-bit ports behind a GNOME runtime. The release
tarball is a plain CMake project on wxWidgets, and Alpine's `wxwidgets-dev`
is in community for every port.

<!-- form:g2 -->

!html(copal-integration/form/g2.html)

<!-- /form:g2 -->

<!-- form:b2 -->

!html(copal-integration/form/b2.html)

<!-- /form:b2 -->

Without root, the dev package was fetched with `apk fetch`, unpacked under
the home directory, its `wx-config` re-pointed at that prefix, and its library
symlinks aimed at the real `/usr/lib`. CMake found wxWidgets, noticed by
itself that the webview and qa components were unusable, and built 26.08.0
in 4 min 27 s of wall clock (11 min CPU) on four cores: a 9.4 MB binary, 16 MB
installed with fifty locales. The installer's `build_wxmaxima` does the same
with the real dev package, verifies the release's published SHA-256, and
installs to `/usr/local`.

<!-- form:s7 -->

!html(copal-integration/form/s7.html)

<!-- /form:s7 -->

### C. VICE could not open a sound device — and no package would help

VICE started with `ALSA lib … cannot find card '0'`. The guest had no
`/dev/snd` and no entry in `/proc/asound`. The host *was* offering a card:
PCI 00:03.0, class 0403, vendor 8086 device 2668, the Intel HD Audio
controller that copal's UTM template requests as `intel-hda` — with no driver
bound. Alpine's virt kernel ships one sound driver, `virtio_snd`, whose alias
matches virtio device id 25 and nothing else.

<!-- form:g3 -->

!html(copal-integration/form/g3.html)

<!-- /form:g3 -->

<!-- form:b3 -->

!html(copal-integration/form/b3.html)

<!-- /form:b3 -->

So the fix is host-side: UTM's sound hardware must be `virtio-sound-pci`, a
name confirmed in UTM's own source. The template in `utm/utm-vm.sh` now asks
for it, and stage 10's audio step recognizes the situation — a class-0403
device with no driver on a kernel that has only virtio sound — and prints the
UTM instruction. Until the VM is restarted with the new card, `x64sc
-sounddev dummy` starts VICE without one; that was verified.

<!-- form:s8 -->

!html(copal-integration/form/s8.html)

<!-- /form:s8 -->

### D. A queue in front of yt-dlp

*Later work on `ytq` (filenames, transcripts, the status display, and the
notes each download keeps for a citable reference) is recorded in
`ytq-clipboard-lab-report.md`.*

<!-- form:g4 -->

!html(copal-integration/form/g4.html)

<!-- /form:g4 -->

`ytq` was written against what copal already knew about Brave's Flatpak
profile path and the keyring problem (`yt-brave`). It watches the clipboard
while its window is focused, checks each URL with a simulated run for an
MP4 at the best available height, downloads one at a time with merged audio,
and on a login, age-gate or bot-check failure opens Brave on the URL and
retries once with Brave's cookies. Verified with a 1 MB public clip: checked
in 1.5 s, downloaded and merged in 1.7 s, and the curses window drew and
quit cleanly under a pseudo-terminal.

<!-- form:s9 -->

!html(copal-integration/form/s9.html)

<!-- /form:s9 -->

### E. The launch sweep

`tools/copal-app-probe.sh` was run over the 109 graphical catalog entries
outside the Games section, one at a time, plus the programs other stages
install (KiCad, KMail, Brave, VICE). The per-program verdicts and notes are
in `app-integration-plan.md`; the tally on this bench:

<!-- form:g5 -->

!html(copal-integration/form/g5.html)

<!-- /form:g5 -->

| Verdict | Count | What it turned out to mean |
|---|---|---|
| ok | 90 | a window of its own, no first-run dialog |
| WIZARD | 5 | Claws Mail, Firefox, Kate, Audacity, and one false match (feh's window title contained a file name) |
| NO WINDOW | 10 | four re-launch detached or need a file argument (Lapce, Mousepad, VLC, mpv, feh, nsxiv — the probe now catches the detached ones); three GPU terminals that cannot get an EGL screen on this software-GL guest (kitty, WezTerm, Zutty); two Qt Quick programs that crash in the renderer (MuseScore, welle.io); one upstream breakage (Cura imports `imp`, removed in Python 3.12) |
| not probed | 5 | applets and root tools with no window by design (nm-applet, blueman-applet, xscreensaver, gparted, scrot) |

*[Correction, 8 December 2026: The tally's four rows add up to 90 + 5 + 10 + 5 = 110, but the sentence above the table gives 109 graphical entries plus four programs other stages install (KiCad, KMail, Brave, VICE): 113, or 109 if the four were among the entries. The report does not say which.]*

*[Correction, 8 December 2026: The NO WINDOW row says four programs re-launch detached or need a file argument, but its parenthesis names six: Lapce, Mousepad, VLC, mpv, feh and nsxiv. Its four groups add up to its count, 4 + 3 + 2 + 1 = 10, while the programs it names come to 6 + 3 + 2 + 1 = 12; and feh is also the WIZARD row's false match.]*

The games, in a second pass on workspace 2 (16 graphical entries): 13 opened;
GZDoom showed a fatal-error box for want of game data and OpenMW's engine
binary exited without a window, both catalog rows now corrected (Freedoom
installed with the two Doom engines, the OpenMW launcher named instead of
the engine); LBreakout2 and Pingus crash on the EGL path like the GPU
terminals. Xwayland's font path, found through xboard, is a change on the
antiquity-desktop branch (stage 17), where the Hyprland session is written.

<!-- form:g6 -->

!html(copal-integration/form/g6.html)

<!-- /form:g6 -->

<!-- form:b4 -->

!html(copal-integration/form/b4.html)

<!-- /form:b4 -->

**Resolved in the installer:** mail accounts for Thunderbird and Claws Mail
seeded from four optional questions in `make answers` (Claws verified here
with a dummy address: opens on the account, no wizard); Firefox's welcome tab
and default-browser nag off through a policies file; qBittorrent's legal
notice accepted and its tray behavior off; Zim given a default notebook;
Kate's welcome view off; `QT_QUICK_BACKEND=software` exported on virtio-gpu
guests, which makes MuseScore and welle.io start; the i3 bar given a tray for
the applets and for qBittorrent; the mGBA row corrected to the Qt front end;
scrot reclassified as a command-line tool. Each seed is written only where
the file is absent.

<!-- form:s10 -->

!html(copal-integration/form/s10.html)

<!-- /form:s10 -->

**Left alone, on purpose:** Audacity's welcome dialog (its preference could
not be found; its "New Plugins" dialog is a one-time scan), KMail (Akonadi
has no declarative seed), KOReader's quickstart page, Cura's printer wizard,
device dialogs in the SDR programs, and every audio complaint, which waits on
the sound card.

<!-- form:g7 -->

!html(copal-integration/form/g7.html)

<!-- /form:g7 -->

**Claude Code.** `claude doctor` on this guest reported one warning: the
copy copal installed as root into `/usr/local` could not update itself. The
install now goes into a per-user npm prefix (`~/.npm-global`, on PATH from
`/etc/profile.d`), runs `claude doctor` at the end of the step, and the
verify entry reports its result; applied here, the doctor is clean.

<!-- form:g8 -->

!html(copal-integration/form/g8.html)

<!-- /form:g8 -->

**A caveat about the probe.** Two probes must never run at once: the
detached-window fallback attributes any new window to the program under test,
and three verdicts (Krusader, welle.io, FS-UAE) were polluted that way before
the rule was learned.

<!-- form:g9 -->

!html(copal-integration/form/g9.html)

<!-- /form:g9 -->

### F. Windows programs, in boxes

Alpine 3.24 packages Wine 11 for aarch64, x86_64 and x86 and no x86
emulator on any port (no Box64, Hangover or FEX). So the honest statement
per port is: x86_64 runs the classic 32-bit and 64-bit catalog, because the
package's file list shows the `i386-windows` WoW64 half; aarch64 runs only
programs built for ARM64 Windows. That was tested here, on the aarch64 bench,
with Wine 11.0 unpacked under the home directory and run from the relocated
tree (Wine finds its own files relative to its binary):

<!-- form:g10 -->

!html(copal-integration/form/g10.html)

<!-- /form:g10 -->

- `wine cmd /c echo` ran; `winecfg` opened its window. The probe missed it
  at first because the process that owns a Wine window belongs to the
  wineserver's tree, not the launcher's; the probe now accepts a window the
  compositor did not have before the launch while the launcher is alive.
- Notepad++'s ARM64 *installer* failed with `err:wow:load_64bit_module …
  c0000135`: NSIS installer stubs are x86 whatever they carry. Its portable
  ARM64 zip, verified against the project's published `checksums.sha256`
  (a CRLF file, which the first parser missed), unpacked into the prefix
  and ran: "new 1 - Notepad++".

<!-- form:g11 -->

!html(copal-integration/form/g11.html)

<!-- /form:g11 -->

<!-- form:b5 -->

!html(copal-integration/form/b5.html)

<!-- /form:b5 -->

`winebox` is the launcher the workshop's new bundle installs: one Wine
prefix per program, an `env` file of quoted KEY='VALUE' lines (quoted
because the file is sourced and a Wine override list has semicolons in it),
and bubblewrap around every run. Verified from inside a box: HOME is the
box's own, the real home and `~/.ssh` are absent, `/tmp` is private, and
the network is off unless the env file says otherwise. A first version hid
Alpine's real `/bin` behind a symlink to `/usr/bin`; on Alpine `/bin`,
`/sbin` and `/lib` are real directories and are now bound as they are. Its
catalog is the honest version of ninite.com: vendor downloads, published
checksums, silent switches, and the right build for the port. Ninite's own
installers are online .NET programs that do not run under Wine.

<!-- form:s11 -->

!html(copal-integration/form/s11.html)

<!-- /form:s11 -->

### G. Two more programs built from source

**Endless Sky** 0.11.2: a 350 MB source release, CMake, all dependencies
packaged. Three Alpine quirks: the game turns on link-time optimization for
Release builds and GCC's LTO cannot inline the fortified `vsnprintf`, so the
one CMake line is patched off; the LTO link had first filled the 64 MB
`/tmp`, so TMPDIR points at the build directory; the test suite wants Catch2,
so tests are off. Two minutes on four cores without LTO, a 6.3 MB binary,
title screen rendered on the bench.

<!-- form:s12 -->

!html(copal-integration/form/s12.html)

<!-- /form:s12 -->

<!-- form:b6 -->

!html(copal-integration/form/b6.html)

<!-- /form:b6 -->

**streamripper** 1.64.6: packaged nowhere, 2008-era C. Its `config.guess`
predates aarch64 (automake's copies replace it), its bundled libmad has the
same problem (the system libmad is used), it declares libc functions K&R
style (`-std=gnu89`) and uses glibc's `__uint32_t` (defined away). Builds and
prints its usage. Both builds are offered at the end of stage 12, the
streamripper tarball pinned by SHA-256 since SourceForge publishes none.

<!-- form:g12 -->

!html(copal-integration/form/g12.html)

<!-- /form:g12 -->

### The evening sweep: the whole catalog, with a sound card

After the VM restart that gave the guest a virtio sound card, the 208-row
gallery list (`tools/copal-app-sweeplist.py`) went through the probe end to
end in fifty minutes, 72 rows with a typed or drawn first action
(`tools/copal-act`). The pictures are `docs/app-gallery.md`; the method is
`docs/app-probe-guide.md`, written after the sweep's own clean-up closed
the terminal running it (a close-by-window-class order; the probe now
protects its own ancestors).

<!-- form:s13 -->

!html(copal-integration/form/s13.html)

<!-- /form:s13 -->

<!-- form:g13 -->

!html(copal-integration/form/g13.html)

<!-- /form:g13 -->

| Finding | Where it went |
|---|---|
| A sound card but no sound server: Hydrogen refused by JACK then PulseAudio, gqrx's "Audio Error", wireplumber installed without pipewire | stage 10 installs PipeWire (pulse, jack, alsa faces) and `copal-audio-start` brings it up per session |
| MilkyTracker aborts on the missing ALSA sequencer once a card exists | stage 10 loads `snd-seq` and lists it in `/etc/modules` |
| Hangman: "unable to open dictionary file /usr/share/dict/words" | `words-en` on the Hangman row; stage 12 links `words` to `american-english` |
| Minuet dies in the Qt Quick renderer, like MuseScore | `QT_QUICK_BACKEND=software` opens it; the same stage 1 export covers it |
| Endless Sky launched from its build directory: "Unable to find the resource directories" | `--resources SRCDIR` in the launcher |
| UR FINKEL (Paul's Plus/4 game) needs cc65 to `make run` | `cc65` joins the Devtools rows; verified with the apk unpacked user-side, the menu up in xplus4 |
| Inkscape's synthetic stroke never reaches its canvas, X11 or Wayland | no first action for Inkscape; the document window is the picture |

## V. Discussion

<!-- form:map5 -->

!html(copal-integration/form/map5.html)

<!-- /form:map5 -->

**"Installed" is the package manager's word.** Every finding here came from a
program that apk considered complete. The library package was a release
behind, the templates were in a repository the distribution had never
packaged, the share was present under a different name, the sound card was
present without a driver. A package list would have reported all of these as
fine.

<!-- form:s14 -->

!html(copal-integration/form/s14.html)

<!-- /form:s14 -->

**Look at the source before installing the fix.** wxMaxima could have been
"installed" as a 600 MB Flatpak runtime; five minutes of compilation was the
better answer, and only reading the package index for every branch and port
made that a decision rather than a guess. The sound card could have prompted
a search for an HDA driver package that does not exist for this kernel;
reading `/sys/bus/pci` and the kernel's module tree said in one look that the
answer was on the host.

<!-- form:s15 -->

!html(copal-integration/form/s15.html)

<!-- /form:s15 -->

<!-- form:b7 -->

!html(copal-integration/form/b7.html)

<!-- /form:b7 -->

**Fixes go in the installer, with the reason beside them.** Each function
added carries a comment saying what was observed and why the fix takes the
form it does, because the next person to read "why autofs and not fstab" will
be reading it a year from now with no bench in front of them.

<!-- form:g14 -->

!html(copal-integration/form/g14.html)

<!-- /form:g14 -->

**Limits.** Root was not available to the agent on the bench, so the
system-side halves (`/usr/share/kicad/template`, autofs, wxMaxima into
`/usr/local`) were exercised either in a sandbox under the home directory or
by the owner's hand, and are what the clean-install test must confirm. The
`v` entry in the copal menu prints an "extras" checklist for that test.

<!-- form:g15 -->

!html(copal-integration/form/g15.html)

<!-- /form:g15 -->

## VI. Procedures

<!-- form:map6 -->

!html(copal-integration/form/map6.html)

<!-- /form:map6 -->

**Run the launch probe on one program:**

```sh
tools/copal-app-probe.sh NAME [COMMAND ARGS...]     # closes it afterwards
tools/copal-app-probe.sh --keep NAME                 # leaves it open for you
tail -3 ~/copal-apps/log.txt
```

The full method — workspaces, the first-action script, the gallery sweep,
and the rule about never closing windows by class — is in
`docs/app-probe-guide.md`.

<!-- form:s16 -->

!html(copal-integration/form/s16.html)

<!-- /form:s16 -->

**Check the extras after a clean install:** copal's menu, entry `v`.

**Ask the guest whether a sound card is drivable:**

```sh
cat /proc/asound/cards
grep -l '^0x0403' /sys/bus/pci/devices/*/class
ls /lib/modules/$(uname -r)/kernel/sound
```

<!-- form:s17 -->

!html(copal-integration/form/s17.html)

<!-- /form:s17 -->

## VII. Pictures: before and after

<!-- form:map7 -->

!html(copal-integration/form/map7.html)

<!-- /form:map7 -->

Half-size screenshots from the bench, taken by `tools/copal-app-probe.sh
--doc docs/img/apps` on workspace 2 so that only the program under test is in
frame. "Before" is the sweep's first launch on this bench; "after" is the same
program with the installer's fix in place — the seed applied to the real
home, the Qt setting in the environment, or, for the mail client, a
throwaway home seeded with a dummy address the way stage 12 seeds a real one.

<!-- form:g16 -->

!html(copal-integration/form/g16.html)

<!-- /form:g16 -->

| Program | Before | After | What changed |
|---|---|---|---|
| Claws Mail | ![](img/apps/before-claws-mail.png) | ![](img/apps/after-claws-mail.png) | `accountrc` + `folderlist.xml` from the mail answers: opens on the account, no Setup Wizard |
| Kate | ![](img/apps/before-kate.png) | ![](img/apps/after-kate.png) | `Show welcome view for new window=false` in katerc: an empty document instead of the welcome view |
| Zim | ![](img/apps/before-zim.png) | ![](img/apps/after-zim.png) | a default notebook in `~/Notebooks/Notes`: "Home - Notes" instead of "Add Notebook" |
| qBittorrent | ![](img/apps/before-qbittorrent.png) | ![](img/apps/after-qbittorrent.png) | legal notice accepted and tray behavior off in `qBittorrent.conf` |
| MuseScore | *no window: SIGSEGV in the QML renderer* | ![](img/apps/after-mscore.png) | `QT_QUICK_BACKEND=software`: starts, showing its own first-run theme chooser |
| welle.io | *no window: SIGSEGV* | ![](img/apps/after-welle-io.png) | the same setting |
| Lapce | *no window attributed: it re-launches itself detached* | ![](img/apps/after-lapce.png) | the probe's detached-window detection; the program was fine |
| Notepad++ under Wine | *installer: STATUS_DLL_NOT_FOUND (x86 stub)* | ![](img/apps/after-notepad++.png) | the portable ARM64 build, checksum verified, in a Wine prefix |
| Notepad++ in a winebox | | ![](img/apps/after-winebox-notepad++.png) | the same, started by `winebox run` inside bubblewrap |
| winecfg | | ![](img/apps/after-winecfg.png) | Wine 11.0 from the relocated tree |
| Endless Sky | *not packaged* | ![](img/apps/after-endless-sky.png) | built from source, title screen |
| GZDoom | *a 'Fatal error' box: no IWAD* | ![](img/apps/after-gzdoom.png) | Freedoom installed beside it (tested with DOOMWADDIR at Freedoom's WADs) |
| Audacity | ![](img/apps/before-audacity.png) | *unchanged* | its welcome dialog has no discoverable preference; left as is |
| Firefox ESR | ![](img/apps/before-firefox-esr.png) | *root needed here* | `policies.json` in the distribution directory; the clean install verifies it |

<!-- form:s18 -->

!html(copal-integration/form/s18.html)

<!-- /form:s18 -->

## VIII. Files touched

<!-- form:map8 -->

!html(copal-integration/form/map8.html)

<!-- /form:map8 -->

| File | Change |
|---|---|
| `copal-prep.sh` | `configure_9p_share` (autofs), `build_wxmaxima`, `install_ytq` (+ `ytq clip`), the audio-card check in stage 10, KMail row, the verify checklist, `seed_app_configs`, `workshop_windows` + `winebox`, `build_endless_sky`, `build_streamripper`; KiCad work per the other report |
| `utm/utm-vm.sh` | sound card `virtio-sound-pci`; share text |
| `tools/copal-app-probe.sh`, `tools/copal-app-plan.py` | new |
| `docs/app-integration-plan.md` | new, generated from the probe log |
| `docs/img/apps/` | before/after screenshots, half size |
| `docs/copal-handbook.md` | electronics, math, mail, workshop rows; the sound server, the 6502 |
| `tools/copal-act`, `tools/copal-app-sweeplist.py`, `tools/copal-app-sweep.sh`, `tools/copal-app-gallery.py` | new: the first-action script, the sweep, the gallery page |
| `docs/app-gallery.md`, `docs/img/gallery/` | 192 pictures, one per program that opened a window |
| `docs/app-probe-guide.md` | new: the launch-and-picture method |

<!-- form:s19 -->

!html(copal-integration/form/s19.html)

<!-- /form:s19 -->

<!-- form:data -->

## Test Data and Simulations

Each launch was measured by the probe, tools/copal-app-probe.sh, one program at a time on the live desktop: the windows hyprctl reported for the program, a grim screenshot, the error-like lines on its stderr, and one verdict line appended to ~/copal-apps/log.txt. The first sweep covered the 109 graphical catalog entries outside the Games section and the programs other stages install (KiCad, KMail, Brave, VICE); a second pass on workspace 2 covered 16 games; and after the VM restart that gave the guest a virtio sound card, an evening sweep took the 208-row gallery list end to end. The builds were timed by the wall clock on the bench's four cores, and ytq on a 1 MB public clip.

| Measurement | Result | Section |
|---|---|---|
| The catalog on the bench | 304 entries; 240 desktop files; one Flatpak (Brave) | II |
| First launch sweep | 90 ok, 5 WIZARD, 10 NO WINDOW, 5 not probed | IV.E |
| Games, second pass | 16 graphical entries: 13 opened | IV.E |
| Evening sweep, gallery list | 208 rows in fifty minutes; 72 with a first action | IV, the evening sweep |
| Gallery pictures | 192, one per program that opened a window | VIII |
| wxMaxima 26.08.0, from source | 4 min 27 s of wall clock, 11 min CPU, four cores; a 9.4 MB binary, 16 MB installed | IV.B |
| Endless Sky 0.11.2, from source | two minutes on four cores without LTO; a 6.3 MB binary | IV.G |
| ytq, a 1 MB public clip | checked in 1.5 s; downloaded and merged in 1.7 s | IV.D |

!html(copal-integration/form/data.html)

Neither chart is a simulation. Fig. T1 is a replay of the first sweep's tally in Section IV.E and in the table above, and Fig. T2 a replay of the build times in Sections IV.B and IV.G, with 4 min 27 s drawn as 4.45 minutes. The one figure worked from the report's own numbers is the build's parallelism, p = C ÷ T = 11 min ÷ 4 min 27 s ≈ 2.5 cores busy of four, where C is CPU time and T wall-clock time.

<!-- /form:data -->

