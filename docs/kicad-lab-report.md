# Making Alpine's KiCad Usable: Templates, Drawing Sheets, Demos, Plugins, and a Library Mismatch That Is Not One

*Paul Richeson · Lab Report — IEEE Format · 2 September 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

Companions: `docs/integration-lab-report.md` (the bench on which this gap
was one of five); `docs/copal-handbook.md` (the Electronics paragraph, which
carries this report's fix).

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-kicad/form/seal.html)

**TL;DR.** Alpine's KiCad 10.0.3 arrives with one project template, no drawing sheets, no demos and no plugins; Copal's stage 14 now installs 20 project templates, 36 drawing sheets, the demos and a plugin set, and the library's KICAD9 path names, which looked like a fault, resolve under KiCad 10.

**Question.** What does a stock Alpine KiCad 10 lack, and how can a fresh Copal machine be given it unattended, plugins included, when the only installer for plugins is a dialog?

**Summary.** On a Copal aarch64 guest under UTM, with Alpine 3.24.1, a fresh KiCad 10.0.3 opened with one project template, no drawing sheet anywhere on the filesystem, no demos, no plugins, and a design-block table pointing at a file no package ships. The library package is 9.0.7 and writes its paths with KICAD9 names. Two headless tests settled whether that matters: under strace, the symbol lookup opened the Device library even with a bogus variable, because of a nickname fallback, so a STEP export decided it: the model path as shipped gave a 49 KB file with a clean log, the same as KICAD10, while a bogus variable gave 8 KB and "Could not add 3D model for R1". KiCad 10 defines the KICAD9 names itself; the skew is cosmetic and the tables were left alone. Stage 14 now installs kicad-templates 10.0.6 (20 project templates and 36 drawing sheets, 5.7 MB), the demo package (91 MB), an empty design-block table and seeded global tables, and kicad-addon does the Plugin and Content Manager's work from a script, writing the record the dialog reads. Its first version named package directories with dots, which Python cannot import; KiCad's own loader caught it, and with underscores it found all six plugin classes. Of the index's 124 packages, 100 declare a version for KiCad 10.0.

!html(copal-kicad/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later reports changed one part of this story. On 29 September, *Text Is Data* listed every download the installer makes and found that stage 14 fetched kicad-templates, the newest release of its series, from GitLab with nothing to check it against (its entry S-14); the addendum the same day held S-14's nine sources to a SHA-256 pinned by address in the installer, and a file changed by a byte is now refused. The sum is the one the 10.0.6 tarball gave on 29 September, and, as that report says, it proves the file has not changed since then, not that it was right then.

<!-- /form:update -->

**Abstract.** Alpine 3.24.1 ships KiCad 10.0.3 as a bare set of editors. On a Copal aarch64
guest, a fresh install opens with one project template, no drawing sheets, no
demo projects, a design-block library table that points at a file the library
package does not ship, and no plugins — and the Plugin and Content Manager
that would install plugins is a dialog with no command-line equivalent, so
Copal's unattended workshop stage could not use it. This report records what
was missing, how each gap was located from inside the guest, one apparent
fault that turned out not to be a fault (the library package is a release
behind the program and writes its paths with the previous major version's
variable names, which KiCad 10 resolves anyway), and the fix: a `kicad_configure`
step in stage 14 that installs upstream's template and worksheet release, the
demo package, an empty design-block table, seeded global library tables, and
a `kicad-addon` script that performs the Plugin and Content Manager's install
procedure headlessly and records it where the dialog looks. One defect in
the first version of that script — package directories named with dots, which
Python cannot import — was caught by running KiCad's own plugin loader and is
documented because it is exactly the kind of thing the dialog hides.

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** KiCad is a program for drawing electronic circuits and the boards they are built on. On a new Copal computer it came like a box of pens with no paper: no blank sheets with borders, no example drawings to copy, and no add-on tools. So we looked inside, one drawer at a time, to see exactly what was missing, and taught the computer's setup to put it all in by itself. One thing looked broken: the box of parts was labeled for the older program. Instead of guessing, we made the program try the old labels, and it read them just fine, so they were left alone. And the add-on tools first went into folders with names the program could not open; asking the program itself to open them is what caught it. (Figs. P1 and P2.)

!html(copal-kicad/form/pass1.html)

**For everyone.** Copal is a Linux built on Alpine, and Alpine's KiCad 10 package is the editors and little else. On a Copal test machine, a virtual one on a Mac, each editor was checked from the inside: the schematic and circuit-board editors had their parts libraries; the project manager had one template; the drawing-sheet editor had nothing to open; there were no demos and no plugins; and the design-block list pointed at a file that does not exist. The libraries are a release behind the program and name their folders the old way, so two tests made KiCad itself show whether that mattered: it did not. Plugins are normally installed through a dialog, the Plugin and Content Manager, which no script can drive, so a small program, kicad-addon, now does what the dialog does and records it where the dialog looks. Copal's installer, in its stage 14, does all of it unattended. (Figs. P3 and P4.)

!html(copal-kicad/form/pass2.html)

**For the engineer.** Two tests settled the version skew, both headless under a throwaway XDG_CONFIG_HOME. Under strace, kicad-cli sch erc opened the Device library with the stock KICAD9 table, a KICAD10 copy and even a bogus variable, so a nickname fallback hides the answer; the 3D-model resolver has none. A one-resistor board exported to STEP gave S₁ = S₂ = 49 KB with a clean log and S₃ = 8 KB with "Could not add 3D model for R1", where S₁, S₂ and S₃ are the file's sizes with the model path written with KICAD9, KICAD10 and the bogus name: KiCad 10 defines the KICAD9 names itself. For plugins, the repository id r is the first 16 hex digits of the SHA-256 of u, where u is the repository's URL; a package unpacks into d, its identifier i with every dot replaced by an underscore, because pcbnew.LoadPlugins() hands d to importlib.import_module(), and to Python a dot is a package path. (Figs. P5 and P6.)

!html(copal-kicad/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-kicad/form/map1.html)

<!-- /form:map1 -->

1. Establish, by inspection rather than assumption, what a stock Alpine KiCad
   install lacks relative to an upstream one for each editor: schematic,
   symbol, PCB, footprint, and drawing sheet.
2. Decide whether the version skew between `kicad` (10.0.3) and
   `kicad-library` (9.0.7) breaks library resolution, with a test that cannot
   be argued with.
3. Find a way to install plugins without the GUI, and verify that KiCad then
   sees them as installed and loads them.
4. Fold all of it into stage 14 so a fresh Copal machine gets it unattended,
   and write a guide the machine carries.

<!-- form:s1 -->

!html(copal-kicad/form/s1.html)

<!-- /form:s1 -->

## II. Materials

<!-- form:map2 -->

!html(copal-kicad/form/map2.html)

<!-- /form:map2 -->

| Item | Value |
|---|---|
| Guest | Copal aarch64 under UTM, Alpine 3.24.1, Hyprland, 4 vCPU, 5.9 GB |
| KiCad | `kicad-10.0.3-r0` (community), IPC API built in, wxWidgets 3.2.9 |
| Libraries | `kicad-library-9.0.7-r1`, `kicad-library-3d-9.0.7-r1` (STEP models) |
| Demos | `kicad-demos-10.0.3-r0`, 91 MB, packaged but not a dependency |
| Templates | `kicad-templates` 10.0.6 from GitLab, 2.9 MB tarball, not packaged |
| Plugin index | `repository.kicad.org` → `packages-v1.json`, 124 packages |
| Java | OpenJDK 21 JRE, for Freerouting |
| Tools | `kicad-cli`, `strace`, `grim`, `hyprctl`, Python `pcbnew` and `wx` |

<!-- form:s2 -->

!html(copal-kicad/form/s2.html)

<!-- /form:s2 -->

## III. Method

<!-- form:map3 -->

!html(copal-kicad/form/map3.html)

<!-- /form:map3 -->

**A. Inventory.** List `/usr/share/kicad`, count what each package owns
(`apk info -L`), read the user's `~/.config/kicad/10.0/` after a first run,
and search the whole filesystem for `.kicad_wks` files.

<!-- form:s3 -->

!html(copal-kicad/form/s3.html)

<!-- /form:s3 -->

**B. The variable-name question.** The stock `sym-lib-table` and `fp-lib-table`
write every path as `${KICAD9_SYMBOL_DIR}` and `${KICAD9_FOOTPRINT_DIR}`; all
14,805 footprint files name their model as `${KICAD9_3DMODEL_DIR}/…`. KiCad 10
defines `KICAD10_*`. Whether the old names resolve was tested two ways, both
headless and both under a throwaway `XDG_CONFIG_HOME` so the user's real
configuration was never touched:

1. A minimal schematic carrying one `Device:R` and *no* cached `lib_symbols`,
   run through `kicad-cli sch erc` under `strace -f -e trace=openat`, with
   four global tables: the stock one as-is (KICAD9), a copy rewritten to
   KICAD10, a copy rewritten to a nonsense variable, and an empty table. The
   question is simply which runs open `/usr/share/kicad/symbols/Device.kicad_sym`.
2. A board with one `R_0603_1608Metric`, written by the `pcbnew` Python
   module, exported with `kicad-cli pcb export step --subst-models` three
   times: model path as shipped (KICAD9), rewritten to KICAD10, rewritten to
   nonsense. The size of the STEP file and the presence of "Could not add 3D
   model" in the log tell whether the model was found.

<!-- form:s4 -->

!html(copal-kicad/form/s4.html)

<!-- /form:s4 -->

<!-- form:g1 -->

!html(copal-kicad/form/g1.html)

<!-- /form:g1 -->

<!-- form:b1 -->

!html(copal-kicad/form/b1.html)

<!-- /form:b1 -->

**C. Plugins without the dialog.** Read the official index, fetch a handful of
package zips, and look at their layout. Recover the record format the dialog
writes from `strings /usr/bin/kicad`, and the repository identifier from the
name of KiCad's own cache directory. Write `kicad-addon`, exercise it in an
isolated configuration (install, a library package, remove), then verify the
result by calling `pcbnew.LoadPlugins()` — the same function the PCB editor
calls at startup — with a `wx.App` created on the live display, and by
opening the editors on the desktop and screenshotting them with `grim`.

<!-- form:g2 -->

!html(copal-kicad/form/g2.html)

<!-- /form:g2 -->

**D. Templates.** Read `kicad-templates`' own `CMakeLists.txt` to learn the
install layout, then reproduce it.

<!-- form:g3 -->

!html(copal-kicad/form/g3.html)

<!-- /form:g3 -->

## IV. Results

<!-- form:map4 -->

!html(copal-kicad/form/map4.html)

<!-- /form:map4 -->

<!-- form:s5 -->

!html(copal-kicad/form/s5.html)

<!-- /form:s5 -->

### A. What a stock install has

| Path | Contents | Owner |
|---|---|---|
| `symbols/` | 225 `.kicad_sym` | kicad-library |
| `footprints/` | 15,571 files in `.pretty` directories | kicad-library |
| `3dmodels/` | 7,306 STEP models | kicad-library-3d |
| `template/` | `sym-lib-table`, `fp-lib-table`, `kicad.kicad_pro` — three files | kicad, kicad-library |
| `demos/` | absent unless `kicad-demos` is installed | — |
| `*.kicad_wks` | none anywhere on the filesystem | — |
| `template/design-block-lib-table` | absent, though the user's global table points at it | — |
| `plugins/`, `scripting/plugins/` | the BOM scripts and footprint wizards KiCad bundles | kicad |

<!-- form:s6 -->

!html(copal-kicad/form/s6.html)

<!-- /form:s6 -->

So: **the schematic and PCB editors have their symbol, footprint and 3D
libraries; the project manager has one template; the Drawing Sheet Editor has
nothing to open; Design Blocks start with a dangling reference; there are no
demos and no plugins.** Upstream's design-block library repository, checked
on the same day, contains only category directories with `.gitkeep` files, so
"empty" is also the accurate content for that table.

<!-- form:g4 -->

!html(copal-kicad/form/g4.html)

<!-- /form:g4 -->

### B. The KICAD9 names resolve under KiCad 10

Symbol lookup, from the strace of `kicad-cli sch erc`:

| Global table | `Device.kicad_sym` opened |
|---|---|
| stock, `${KICAD9_SYMBOL_DIR}` | yes |
| rewritten to `${KICAD10_SYMBOL_DIR}` | yes |
| rewritten to `${KICAD_BOGUS_DIR}` | yes |
| empty table | no |

The third row was unexpected: a library whose URI cannot be expanded is still
found by nickname in the stock symbol directory. That is a fallback, and it
means the symbol test alone cannot distinguish "the old name resolves" from
"the old name fails and the fallback rescues it". The 3D-model test can:

<!-- form:s7 -->

!html(copal-kicad/form/s7.html)

<!-- /form:s7 -->

<!-- form:b2 -->

!html(copal-kicad/form/b2.html)

<!-- /form:b2 -->

| Model path in the board | STEP output | Log |
|---|---|---|
| `${KICAD9_3DMODEL_DIR}/…` as shipped | 49 KB | clean |
| `${KICAD10_3DMODEL_DIR}/…` | 49 KB | clean |
| `${KICAD_BOGUS_DIR}/…` | 8 KB | "Could not add 3D model for R1" |

The model resolver has no nickname fallback, so this settles it: **KiCad 10
defines the KICAD9 names itself.** The version skew is cosmetic. Rewriting
the tables would gain nothing and would diverge from what the package
manager will eventually ship.

<!-- form:g5 -->

!html(copal-kicad/form/g5.html)

<!-- /form:g5 -->

### C. What the Plugin and Content Manager actually does

From the index, the zips, and the binary:

- 124 packages; 100 have a stable version declared compatible with 10.0
  (78 plugins, 15 libraries, 17 color themes) *[Correction, 8 December 2026: The parenthesis's three kinds add up to 78 + 15 + 17 = 110, not the 100 packages it breaks down, and not the 124 in the index either. The report does not say which count is right.]*. Every version entry carries
  a download URL, size and SHA-256; a few older ones carry no checksum.
- A package zip has `metadata.json` at the root and one or more of
  `plugins/`, `resources/`, `colors/`, `symbols/`, `footprints/`, `3dmodels/`.
- The install record, `~/.config/kicad/10.0/installed_packages.json`, is
  `{"packages": [...]}`; the field names present in the binary are
  `package`, `current_version`, `install_timestamp`, `pinned`,
  `repository_id`, `repository_name`.
- KiCad's cache directory for the official repository is
  `~/.cache/kicad/10.0/pcm/46f88614eade3439`, which is the first sixteen hex
  digits of SHA-256 of `https://repository.kicad.org/repository.json`. That
  is the `repository_id`.
- **The directory a package unpacks into is its identifier with every dot
  replaced by an underscore.** The first version of `kicad-addon` used the
  identifier verbatim. `pcbnew.LoadPlugins()` then reported
  `ModuleNotFoundError: No module named 'com'` for every package: the loader
  runs `importlib.import_module()` on the directory name, and a dotted name
  is a package path to Python. With underscores, the same call found all six
  plugin classes (Interactive HTML BOM, Freerouting, Fabrication Toolkit,
  Replicate Layout, Board2Pdf, KiBuzzard); the only remaining exception was
  the C++ assertion a plugin raises when it registers outside a running
  KiCad, which is expected in a bare Python process.
- A library package (tested with the 0.4 MB 4ms library) needs 43 rows added
  to the global tables, named `PCM_<file>` and addressed through
  `${KICAD10_3RD_PARTY}`; removal must take them out again. Both work.
- The IPC API server, which plugins written against KiCad 9 and later use
  instead of the SWIG bindings, is off by default in `kicad_common.json`, and
  `kicad-cli version` creates that file if it does not exist, so the toggle
  can be applied before KiCad has ever been opened.

<!-- form:s8 -->

!html(copal-kicad/form/s8.html)

<!-- /form:s8 -->

<!-- form:b3 -->

!html(copal-kicad/form/b3.html)

<!-- /form:b3 -->

Editors opened on the live desktop with the plugin set installed showed no
error dialog; the schematic editor's only banner was the format-upgrade
notice for a test file written in KiCad 8 syntax.

<!-- form:g6 -->

!html(copal-kicad/form/g6.html)

<!-- /form:g6 -->

### D. Templates and sheets

`kicad-templates` 10.0.6 (the newest tag for the installed 10.0 series)
installs, per its CMake, every `Projects/*` directory and every
`Worksheets/**/*.kicad_wks` file *flat* into the stock template directory.
That yields 20 project templates and 36 drawing sheets (ISO 5457 / ISO 7200
A2–A4 in full and compact forms, English, German and Greek, the ASME Y14.35
variant, GOST landscape and portrait, and KiCad's default and logo sheets),
5.7 MB on disk. On this guest, with no root, they were installed to the user
template directory instead, where the project manager lists them under *User
Templates*; stage 14 puts them in `/usr/share/kicad/template/`.

<!-- form:s9 -->

!html(copal-kicad/form/s9.html)

<!-- /form:s9 -->

### E. Mail clients and wxMaxima (asked mid-session)

Thunderbird was already in the catalog. KMail exists in Alpine 3.24
community for aarch64 and x86_64 only, and was added with a `64` gate.
wxMaxima is packaged nowhere in Alpine — main, community and testing, every
branch — but builds from source against Alpine's wxWidgets 3.2.9; see the
build notes in stage 14's maths bundle.

<!-- form:s10 -->

!html(copal-kicad/form/s10.html)

<!-- /form:s10 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-kicad/form/map5.html)

<!-- /form:map5 -->

**Test the thing, not the theory.** Two plausible stories were wrong here.
"KiCad 10 won't resolve KICAD9 paths" is what the file contents suggest and
what a fix-by-sed would have addressed, and it is false. "A plugin directory
named after its identifier will load" is what the index implies, and it is
also false, for a reason (Python's import grammar) that nothing in the PCM
documentation mentions. Both were settled by making the software do the work
and watching — strace for one, the loader itself for the other. The GUI
screenshots were reassuring but, on their own, could not distinguish "loaded"
from "not yet loaded"; the loader call could.

<!-- form:s11 -->

!html(copal-kicad/form/s11.html)

<!-- /form:s11 -->

<!-- form:b4 -->

!html(copal-kicad/form/b4.html)

<!-- /form:b4 -->

**Match the dialog exactly, or the dialog fights you.** Writing the same
record the PCM writes, with the same repository id, means the dialog lists
these packages as installed, offers updates for them, and can remove them.
A private install layout would have worked for loading and then produced
duplicate installs the first time someone opened the dialog.

<!-- form:s12 -->

!html(copal-kicad/form/s12.html)

<!-- /form:s12 -->

**Limits.** The record format is inferred from strings in the binary and one
cache directory name, not from source; it was not confirmed by opening the
PCM dialog on this guest, which needs a mouse. Freerouting's PCM package is
a launcher for a Java program and needs `openjdk21-jre`; the stage installs
it. KiKit's PCM package is a shell around a Python distribution that must be
installed separately, so it is documented in the guide rather than installed.

<!-- form:g7 -->

!html(copal-kicad/form/g7.html)

<!-- /form:g7 -->

## VI. Procedures

<!-- form:map6 -->

!html(copal-kicad/form/map6.html)

<!-- /form:map6 -->

**Reproduce the resolution test** (any KiCad, no root, nothing touched):

```sh
mkdir -p /tmp/k/A/kicad/10.0
cp ~/.config/kicad/10.0/{sym,fp}-lib-table /tmp/k/A/kicad/10.0/
XDG_CONFIG_HOME=/tmp/k/A strace -f -e trace=openat -o /tmp/k/A.trace \
    kicad-cli sch erc -o /tmp/k/A.json some.kicad_sch
grep -c 'Device.kicad_sym' /tmp/k/A.trace
```

<!-- form:s13 -->

!html(copal-kicad/form/s13.html)

<!-- /form:s13 -->

**Install the plugin set by hand**, as the account that runs KiCad:

```sh
kicad-addon api on
kicad-addon defaults
kicad-addon list | head
```

<!-- form:g8 -->

!html(copal-kicad/form/g8.html)

<!-- /form:g8 -->

**Verify the loader sees them**, again as that account, on a desktop:

```sh
python3 -c '
import os, wx; wx.App(False); import pcbnew
h=os.path.expanduser("~")
pcbnew.LoadPlugins("/usr/share/kicad/scripting", h+"/.local/share/kicad/10.0/scripting", h+"/.local/share/kicad/10.0/3rdparty/plugins")
print([c.__module__ for c in pcbnew.ActionPlugin.__subclasses__()])'
```

<!-- form:s14 -->

!html(copal-kicad/form/s14.html)

<!-- /form:s14 -->

## VII. Files touched

<!-- form:map7 -->

!html(copal-kicad/form/map7.html)

<!-- /form:map7 -->

| File | Change |
|---|---|
| `copal-prep.sh` | `kicad_configure`, `write_kicad_addon`, `write_kicad_guide` before `workshop_electronics`; the bundle installs `kicad-demos` and `py3-pip` and calls `kicad_configure`; KMail catalog row; `64` comment list |
| `docs/copal-handbook.md` | Electronics paragraph, workshop row, Mail row, 64-bit list |
| `docs/kicad-lab-report.md` | this report |
| on this guest | `~/.config/kicad/10.0/design-block-lib-table` (emptied; `.bak` kept), `kicad_common.json` (API on), `installed_packages.json`; `~/.local/share/kicad/10.0/3rdparty/` and `template/` |

<!-- form:s15 -->

!html(copal-kicad/form/s15.html)

<!-- /form:s15 -->

<!-- form:data -->

## Test Data and Simulations

Everything was measured on the Copal aarch64 guest under UTM (Alpine 3.24.1, 4 vCPU, 5.9 GB), headless, each run under a throwaway XDG_CONFIG_HOME so the user's own configuration was never touched. The inventory listed /usr/share/kicad, counted what each package owns with apk info -L, read the user's KiCad configuration after a first run, and searched the whole filesystem for drawing sheets. The symbol test ran kicad-cli sch erc under strace on a schematic of one resistor with no cached symbols, four times, once with each global table, and asked whether the Device library was opened. The 3D-model test exported a board of one resistor, written by the pcbnew Python module, to STEP three times, and read the file's size and the log. The plugin set was checked by calling pcbnew.LoadPlugins() with a wx.App on the live display, and by opening the editors and screenshotting them with grim.

| Measurement | Result |
|---|---|
| Symbol libraries, stock | 225 .kicad_sym |
| Footprints, stock | 15,571 files in .pretty directories |
| 3D models, stock | 7,306 STEP models |
| Templates and drawing sheets, stock | one template; no .kicad_wks anywhere |
| From kicad-templates 10.0.6 | 20 project templates, 36 drawing sheets, 5.7 MB |
| STEP export: KICAD9, KICAD10, bogus | 49 KB; 49 KB; 8 KB |
| Plugin index | 124 packages; 100 declare a version for 10.0 |
| Plugin classes the loader found | none with dots (ModuleNotFoundError); all six with underscores |

!html(copal-kicad/form/data.html)

Neither chart is a simulation, and the report states no model to run forward. Fig. T1 is a replay of the measured STEP sizes in Section IV.B's second table, and Fig. T2 a replay of the counts in Sections IV.A and IV.D.

<!-- /form:data -->

