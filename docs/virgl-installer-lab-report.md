# Putting virgl Into the Installer: Which Scripts Change, and How

*Paul Richeson · Lab Report — IEEE Format · 30 November 2026*

<!-- SPDX-License-Identifier: MIT -->
Paul Richeson, copallinux.org: producer, animator, writer, coder, implementer,
developer, founder; Claude Code as the team pair (form and corrections of
8 December 2026 by Claude Opus 5.5). Copyright (c) 2026 Paul Richeson. MIT
licensed, as Copal: see `LICENSE`. Copal Linux is an aggregation of Alpine
Linux, not a derivative work of it; Alpine and its packages remain under
their own licenses.

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on an Apple M1 Mac (the
bench). 30 November 2026. Done by the author with an AI coding assistant
(Claude) in one terminal on the bench. Third of three:
`docs/display-refresh-lab-report.md` found the fault,
`docs/virgl-hyprland-lab-report.md` fixed it by hand, and this report moves
that fix into `copal-prep.sh`, the report's route 2.*

<!-- form:g1 -->

!html(copal-virgl-installer/form/g1.html)

<!-- /form:g1 -->

---

## Abstract: TL;DR, Question, Summary

<!-- form:front -->

!html(copal-virgl-installer/form/seal.html)

**TL;DR.** The hand-built virgl Mesa that took Hyprland from 22.4 to 2.8 ms a frame is now in Copal's installer: a new copal virgl command builds it into /opt/copal/mesa-virgl, stage 17 runs it on any guest whose host offers VIRGL, and a login script chooses it at every login. The build ran end to end from the tool and the login script was checked both ways; a whole stage 17 on a fresh guest and the root build were not yet run.

**Question.** How does the hand fix that put Hyprland on the host's GPU become part of Copal's installer, so that every guest whose host offers virgl gets it with no hand work and every other machine is left as it was?

**Summary.** The previous report built Mesa 26.1.6 with the virgl driver into one user's home and selected it with three lines in ~/.profile, which took Hyprland on the bench, an Alpine 3.24.3 aarch64 guest under UTM on an Apple M1 Mac, from 22.4 ms to 2.8 ms a frame and from 71 out-of-order frames to none. This report moves it into the installer. A new POSIX sh program, tools/copal-virgl, is the copal virgl command (status, build, remove) and the only place that knows the Mesa version, its pinned SHA-512, the build options and the packages; copal-prep.sh installs it and writes a login script; stage 17 builds the prefix on a virgl guest after the Mesa drivers; and make lint fails when the copy embedded in copal-prep.sh drifts from the tool. The prefix moves to /opt/copal/mesa-virgl, shared by every user and the tty1 autologin. Three tests carry the decisions: VIRGL is offered when bit 0 of the virtio-gpu feature string is 1 (the bench's begins 1100); a Mesa has virgl when its libgallium holds virgl_bind_blend_state, because Alpine's holds only one string that begins with virgl and an underscore, and the prefix's hundreds; and the prefix is whole when it has both its driver file and such a library. The login script was run both ways in an empty environment: with the prefix it set the three library paths, without it only QT_QUICK_BACKEND=software. The build, run end to end from a copy of the tool as the user, exited 0 and left a 23 MB prefix whose libgallium is 21,703,488 bytes, the hand build's size; a second build did nothing. It took 39 seconds only because ccache held every object; a fresh guest should expect nine to ten minutes. Lint passes up to shell-lint, which stops on two older warnings. A whole stage 17 on a fresh guest and the root build were not yet run.

!html(copal-virgl-installer/form/films.html)

<!-- /form:front -->

<!-- form:update -->

**Update, 8 December 2026.** Later reports changed parts of this story. On 1 December, *A Late Desktop With No Keyboard* found that the first open run of Section VI.A had done harm: at about 17:00 on 30 November, doas copal --stage 1 --auto re-ran setup-alpine, because --auto answered yes to its question whether to run setup-alpine again, and setup-alpine, which always starts the device manager on mdev and moves to udev only when the answers file names it, left the bench on mdev; after the next boot, Hyprland took no keystrokes, since libinput sees devices only through udev. The installer now writes DEVDOPTS="udev" into answers.txt, and stages 4 and 17 call ensure_udev. That report still found the desktop drawing from the hand build in ~/opt/mesa-virgl and put finishing this installer build first among its optimizations; the commit that added this work to Copal later that day records that stage 17 then built the prefix on the bench, a second run skipped it, and Hyprland drew on the M1. On 5 December, *The Ping-Pong* and *Typing That Runs Backwards on a Server's Console* found the cause of the out-of-order frames that virgl had cured: before 0.57, Hyprland judges a software renderer by the kernel driver's name, so on llvmpipe it commits a frame that is still being drawn. The installer gained copal glfinish for machines that draw in software, such as the server bosporus, whose Matrox has no virgl to offer; for a guest, virgl remains the better fix, and eight times faster.

<!-- /form:update -->

**Abstract.** The hand fix of the previous report built Mesa 26.1.6 with the `virgl` driver
into `~/opt/mesa-virgl` and selected it with three lines in one user's
`~/.profile`. On the bench it took Hyprland from 22.4 ms to 2.8 ms a frame and
from 71 out-of-order frames to none. This report makes it part of the
installer, so every Copal virtual machine whose host offers a GPU gets it with
no hand work. Four files change and one is new: *[Correction, 8 December 2026: the table below names four files in all, not five: copal-prep.sh, in two rows, the stage 17 playbook and the Makefile change, and tools/copal-virgl is new. Three files change and one is new.]*

<!-- form:g2 -->

!html(copal-virgl-installer/form/g2.html)

<!-- /form:g2 -->

| File | Change |
|---|---|
| `tools/copal-virgl` | **new**: the `copal virgl` command (status, build, remove) |
| `copal-prep.sh`, `configure_vm_graphics_env` | the login script now chooses the virgl Mesa when it is built and offered |
| `copal-prep.sh`, `install_frontdoor` | installs `/usr/local/bin/copal-virgl`; `copal virgl` verb and help line |
| `playbooks/Stages/17-stage-hyprland.sh` | builds the prefix on a virgl guest, after the Mesa drivers |
| `Makefile` | `make sync-virgl`; `make lint` fails when the embedded copy drifts |

The prefix moves from `$HOME` to `/opt/copal/mesa-virgl`, so every user and
the tty1 autologin share it. The login script decides at every login, so
taking the host's GPU away in UTM, or removing the prefix, puts the machine
back on llvmpipe with nothing to undo. The build was run end to end from the
new tool (§IV.C), and the login script was run both ways (§IV.B). Not yet run:
a whole stage 17 on a fresh guest, and `doas copal virgl build` as root
(§VI.A).

<!-- form:g3 -->

!html(copal-virgl-installer/form/g3.html)

<!-- /form:g3 -->

<!-- form:passes -->

## Three Passes: for a Five-Year-Old, for Everyone, for the Engineer

**Like you are five.** Some computers live inside another computer. Ours lives inside a Mac, and it was drawing every picture on its screen by hand, slowly, because it did not know how to borrow the Mac's own drawing helper. In the last report, someone taught one little computer to borrow it, by hand, and its pictures became fast. This report writes that lesson into the book of instructions that builds every little computer. Now the builder asks: is the Mac offering its helper? If yes, it makes the special drawing kit and puts it where everyone on that computer can share it. Each time someone logs in, the computer asks again: is the helper offered, and is the kit there? If both answers are yes, it draws with the helper. If not, it draws by hand, as before, and nothing breaks. (Figs. P1 and P2.)

!html(copal-virgl-installer/form/pass1.html)

**For everyone.** Copal builds a machine in numbered stages, all written in one installer script, copal-prep.sh. On a virtual machine under UTM, the Mac can offer its GPU through virgl, but Alpine's Mesa, the graphics library, comes without the virgl driver, so the desktop, Hyprland, drew every frame on the CPU. The previous report built Mesa with virgl by hand into one user's home folder, and a frame's render time fell from 22.4 to 2.8 milliseconds. This report turns that into code. A new command, copal virgl, reports, builds and removes a shared prefix in /opt. Stage 17, the Hyprland stage, calls it on any virtio-gpu guest, and it builds only where VIRGL is offered. A login script then chooses the new Mesa at each login when the offer and the build are both there. make lint checks that the copy inside the installer matches the tool. A Pi or a PC is untouched. (Figs. P3 and P4.)

!html(copal-virgl-installer/form/pass2.html)

**For the engineer.** Three tests decide. The offer is v = f₀, where f is the feature string sysfs prints for the device bound to virtio_gpu, bit 0 first, and f₀, its first character, is VIRTIO_GPU_F_VIRGL; the bench's begins 1100, so v = 1. A Mesa's virgl is proven by its libgallium, not its file names: Alpine's holds one string that begins with virgl and an underscore, the prefix's hundreds, so the tool searches for virgl_bind_blend_state. At each login the script computes G = v × p, where p is 1 when the prefix's virtio_gpu_dri.so is readable, and G = 1 means the host's GPU: it prepends the prefix to LD_LIBRARY_PATH and sets LIBGL_DRIVERS_PATH and GBM_BACKENDS_PATH. The build runs ninja with j = n − 1 jobs, where n is nproc, installs into a DESTDIR and swaps the prefix in with one mv. From the tool it exited 0 with a 23 MB prefix whose libgallium is 21,703,488 bytes, the hand build's size. (Figs. P5 and P6.)

!html(copal-virgl-installer/form/pass3.html)

<!-- /form:passes -->

## I. Objective

<!-- form:map1 -->

!html(copal-virgl-installer/form/map1.html)

<!-- /form:map1 -->

Replace the hand steps of `docs/virgl-hyprland-lab-report.md` §III with code
in the installer, such that:

<!-- form:s1 -->

!html(copal-virgl-installer/form/s1.html)

<!-- /form:s1 -->

1. a guest whose virtio-gpu offers VIRGL gets the virgl Mesa from stage 17
   with no question asked;
2. every other machine is untouched: a Pi, a PC, a guest with no GL display;
3. the switch is decided at login, not at install, and is undone by removing
   either half;
4. the build tools leave with the build;
5. the day Alpine ships virgl itself, Copal's prefix steps aside.

<!-- form:g4 -->

!html(copal-virgl-installer/form/g4.html)

<!-- /form:g4 -->

## II. The hand fix, and what each step becomes

<!-- form:map2 -->

!html(copal-virgl-installer/form/map2.html)

<!-- /form:map2 -->

| Hand step (previous report) | Becomes |
|---|---|
| `doas apk add bison flex` and the headers already present | `apk add --virtual .copal-virgl-build …` in `copal virgl build`, `apk del` after |
| download and sha512 against Alpine's APKBUILD by eye | `MESA_VERSION` and `MESA_SHA512` pinned in the tool, checked by `sha512sum -c` |
| `meson setup … --prefix=$HOME/opt/mesa-virgl` | the same options, `--prefix=/opt/copal/mesa-virgl`, `DESTDIR` staging |
| `ninja install` straight into the prefix | install into a staging tree, then one `mv` swaps the whole prefix in |
| three `export` lines pasted into `~/.profile` | `/etc/profile.d/copal-vm-gfx.sh`, written by `configure_vm_graphics_env` |
| "is it on the GPU?" by reading the Hyprland log | `copal virgl` |

<!-- form:s2 -->

!html(copal-virgl-installer/form/s2.html)

<!-- /form:s2 -->

## III. The changes, file by file

<!-- form:map3 -->

!html(copal-virgl-installer/form/map3.html)

<!-- /form:map3 -->

<!-- form:s3 -->

!html(copal-virgl-installer/form/s3.html)

<!-- /form:s3 -->

### A. `tools/copal-virgl` (new)

A POSIX `sh` program with three verbs. It is the only place that knows the Mesa
version, its checksum, the build options and the package list.

<!-- form:s4 -->

!html(copal-virgl-installer/form/s4.html)

<!-- /form:s4 -->

```
$ copal virgl
host GPU     virtio-gpu offers VIRGL (virtio1)
system Mesa  no virgl (Alpine builds none)
prefix       not built -- doas copal virgl build
this login   on the system Mesa

$ doas copal virgl build
==> Building Mesa 26.1.6 with virgl into /opt/copal/mesa-virgl
    about 10 minutes on four cores; the log is /var/log/copal-virgl-build.log
==> Installed /opt/copal/mesa-virgl (25M)
    Log out and back in: the desktop will draw on the host's GPU.

$ doas copal virgl remove
==> Removed /opt/copal/mesa-virgl; the next login draws with llvmpipe again
```

Three tests carry the decisions. Each was checked against the bench.

**Is the host offering VIRGL?** The virtio-gpu driver binds on the virtio bus,
and sysfs prints the negotiated feature bits as a string, bit 0 first.
`VIRTIO_GPU_F_VIRGL` is bit 0:

<!-- form:g5 -->

!html(copal-virgl-installer/form/g5.html)

<!-- /form:g5 -->

```sh
offered() {
    _d=$(gpu_dev) || return 1        # /sys/bus/virtio/drivers/virtio_gpu/virtio*
    [ "$(cut -c1 "$_d/features" 2>/dev/null)" = 1 ]
}
```

On the bench, `/sys/bus/virtio/devices/virtio1/features` begins `1100…`.

<!-- form:g6 -->

!html(copal-virgl-installer/form/g6.html)

<!-- /form:g6 -->

<!-- form:b1 -->

!html(copal-virgl-installer/form/b1.html)

<!-- /form:b1 -->

**Does the system Mesa already have virgl?** Not by the driver file. Alpine's
`/usr/lib/dri` already holds a `virtio_gpu_dri.so`, because the megadriver
installs a name for every driver it knows. That name is not proof that the
driver was compiled in. The library is the proof. Alpine's
`libgallium-26.1.6.so` holds one string beginning `virgl_` (`virgl_test`), and
the prefix's holds hundreds. So the test is one function name:

<!-- form:g7 -->

!html(copal-virgl-installer/form/g7.html)

<!-- /form:g7 -->

```sh
has_virgl() { grep -aq virgl_bind_blend_state "$1" 2>/dev/null; }
```

When that matches in `/usr/lib/libgallium-*.so`, `build` reports that there is
nothing to build and suggests `remove`. This is objective 5.

<!-- form:g8 -->

!html(copal-virgl-installer/form/g8.html)

<!-- /form:g8 -->

**Is the prefix there and whole?** Both `lib/dri/virtio_gpu_dri.so` and a
`libgallium` that passes `has_virgl`.

<!-- form:g9 -->

!html(copal-virgl-installer/form/g9.html)

<!-- /form:g9 -->

<!-- form:b2 -->

!html(copal-virgl-installer/form/b2.html)

<!-- /form:b2 -->

The build itself, with the reasons kept in the tool's comments:

<!-- form:g10 -->

!html(copal-virgl-installer/form/g10.html)

<!-- /form:g10 -->

```sh
apk add --quiet --virtual .copal-virgl-build $BUILD_DEPS
trap 'apk del --quiet .copal-virgl-build >/dev/null 2>&1; rm -rf "$WORK"' EXIT
wget -q -O "$_tar" "$MESA_URL"
printf '%s  %s\n' "$MESA_SHA512" "$_tar" | sha512sum -c - >/dev/null 2>&1 || die …
meson setup … --prefix="$PREFIX" -Dgallium-drivers=virgl,softpipe -Dllvm=disabled …
nice -n 10 ninja -C "$_src/build" -j "$((nproc - 1))"
DESTDIR="$WORK/dest" ninja -C "$_src/build" install
mv "$PREFIX" "$PREFIX.old"; mv "$WORK/dest$PREFIX" "$PREFIX"; rm -rf "$PREFIX.old"
```

- **A virtual package.** `apk add --virtual` groups the build tools under one
  name, and `apk del` removes only those not otherwise wanted. A compiler that
  stage 7 put in `world` stays.
- **The `trap`** removes the tools and the 530 MB work tree on success,
  failure and Ctrl-C alike.
- **`DESTDIR` then `mv`.** A login during a rebuild sees the old prefix or the
  new one, never a half-written mix.
- **`include/` and `share/` are dropped.** Nothing builds against the prefix.
- **`--if-offered`** makes `build` do nothing, quietly, where VIRGL is not
  offered. This is how stage 17 calls it.
- **`VERSION`.** `build` writes a `VERSION` file. A second `build` of the same
  release does nothing, so re-running stage 17 costs nothing.

<!-- form:g11 -->

!html(copal-virgl-installer/form/g11.html)

<!-- /form:g11 -->

### B. `copal-prep.sh`: `configure_vm_graphics_env`

This function already ran in stage 1 on any virtio-gpu guest. It wrote one
line, `QT_QUICK_BACKEND=software`, the workaround for MuseScore crashing on
llvmpipe.

<!-- form:s5 -->

!html(copal-virgl-installer/form/s5.html)

<!-- /form:s5 -->

Before:

```sh
cat > /etc/profile.d/copal-vm-gfx.sh <<'GFX'
# Written by copal: this guest's GPU is virtio-gpu without virgl, i.e. llvmpipe.
export QT_QUICK_BACKEND=software
GFX
```

After:

```sh
cat > /etc/profile.d/copal-vm-gfx.sh <<'GFX'
_cv=/opt/copal/mesa-virgl/lib
for _cd in /sys/bus/virtio/drivers/virtio_gpu/virtio*; do
    if [ -r "$_cv/dri/virtio_gpu_dri.so" ] && [ "$(cut -c1 "$_cd/features" 2>/dev/null)" = 1 ]; then
        export LD_LIBRARY_PATH="$_cv${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        export LIBGL_DRIVERS_PATH="$_cv/dri" GBM_BACKENDS_PATH="$_cv/gbm"
    fi
    break
done
unset _cv _cd
export QT_QUICK_BACKEND=software
GFX
```

Three choices differ from the hand fix:

- **Decided per login, not per install.** Stage 1 writes this file before the
  prefix exists, and the VIRGL bit is the host's choice of display card, which
  UTM lets the user change between boots. A login with both halves gets the
  GPU. A login missing either gets the system Mesa, exactly as before.
- **`LD_LIBRARY_PATH` is prepended, not replaced.** The hand fix overwrote it.
- **`QT_QUICK_BACKEND=software` stays in both branches.** MuseScore has not
  been tried under virgl (previous report §VI.D). Removing the line is a
  one-line change once it has.

<!-- form:g12 -->

!html(copal-virgl-installer/form/g12.html)

<!-- /form:g12 -->

### C. `copal-prep.sh`: `install_frontdoor`

`install_frontdoor` writes the `copal` command every time `copal-init` runs.
Three edits, in the same pattern as `copal firmware`:

<!-- form:s6 -->

!html(copal-virgl-installer/form/s6.html)

<!-- /form:s6 -->

```sh
# the dispatch
    firmware)     shift; exec sh /usr/local/bin/copal-firmware "$@" ;;
    virgl)        shift; exec sh /usr/local/bin/copal-virgl "$@" ;;
```

<!-- form:g13 -->

!html(copal-virgl-installer/form/g13.html)

<!-- /form:g13 -->

```
# copal --help
  copal virgl           on a virtual machine: whether the host offers its GPU
                        and whether the desktop is drawing on it. 'doas copal
                        virgl build' builds the Mesa that lets it (stage 17
                        does this by itself); 'doas copal virgl remove'
                        undoes it
```

<!-- form:g14 -->

!html(copal-virgl-installer/form/g14.html)

<!-- /form:g14 -->

```sh
# the program itself, after copal-firmware's
    cat > /usr/local/bin/copal-virgl.new <<'COPALVIRGL'
…tools/copal-virgl, verbatim…
COPALVIRGL
    chmod 0755 /usr/local/bin/copal-virgl.new
    mv -f /usr/local/bin/copal-virgl.new /usr/local/bin/copal-virgl
```

<!-- form:g15 -->

!html(copal-virgl-installer/form/g15.html)

<!-- /form:g15 -->

### D. `playbooks/Stages/17-stage-hyprland.sh`

Stage 17's body is its playbook, and `copal-prep.sh` is regenerated from it
(`python3 tools/copal-playbooks.py sync`). The new step follows "Installing the
Mesa drivers", so the system Mesa is in place first:

<!-- form:s7 -->

!html(copal-virgl-installer/form/s7.html)

<!-- /form:s7 -->

```sh
    for _g in /sys/bus/virtio/drivers/virtio_gpu/virtio*; do
        [ -e "$_g" ] && [ -x /usr/local/bin/copal-virgl ] || break
        say "The host's GPU (virgl)"
        configure_vm_graphics_env
        sh /usr/local/bin/copal-virgl build --if-offered \
            || warn "the virgl build failed -- the desktop stays on llvmpipe; 'doas copal virgl build' retries"
        break
    done
```

- **Only on a virtio-gpu guest.** A Pi or a PC never sees the heading.
- **`configure_vm_graphics_env` again.** A guest installed before today has
  stage 1's old one-line file. Re-running stage 17 replaces it.
- **Not fatal.** A failed build (no network, no space) warns and the stage
  carries on, with the desktop on llvmpipe as before.
- **A `for` over the glob, not `ls | grep`.** `shell-lint` (SC2010) rejected
  the form `configure_vm_graphics_env` itself uses.

<!-- form:g16 -->

!html(copal-virgl-installer/form/g16.html)

<!-- /form:g16 -->

<!-- form:b3 -->

!html(copal-virgl-installer/form/b3.html)

<!-- /form:b3 -->

Stage 17 belongs to the full level. A guest on stage 4's X desktop gets the
same benefit from `doas copal virgl build` and a fresh login. It is not added
to stage 4, whose hardware (the Zero, armhf) has no virgl to offer.

<!-- form:g17 -->

!html(copal-virgl-installer/form/g17.html)

<!-- /form:g17 -->

### E. `Makefile`

```make
sync-virgl:     # tools/copal-virgl -> install_frontdoor's COPALVIRGL heredoc, then lint
```

<!-- form:s8 -->

!html(copal-virgl-installer/form/s8.html)

<!-- /form:s8 -->

`make lint` gains a check: it extracts the heredoc, parses it with `sh -n` and
compares it with `tools/copal-virgl` byte for byte. On a difference it fails
with "run: make sync-virgl". The same guard keeps `copal-firmware` in step
with orrery.

<!-- form:g18 -->

!html(copal-virgl-installer/form/g18.html)

<!-- /form:g18 -->

## IV. Results

<!-- form:map4 -->

!html(copal-virgl-installer/form/map4.html)

<!-- /form:map4 -->

<!-- form:s9 -->

!html(copal-virgl-installer/form/s9.html)

<!-- /form:s9 -->

### A. Lint

`make lint` (`make sync-virgl` runs it) passes every step up to `shell-lint`.
That step reports two warnings, both from before this change, at
`copal-prep.sh` lines 1070 (`_e`) and 39212 (`_why`). On a clean checkout they
appear at lines 1070 and 38924; the second moved because this change added
lines above it. The change itself adds none. The first draft of stage 17's test
drew SC2010 and was rewritten (§III.D). Because `shell-lint` stops `make lint`,
the new drift check was run by hand: the embedded copy equals
`tools/copal-virgl`. The 58 embedded scripts parse under busybox `sh`.
`shellcheck` is clean on the tool and on the login script.

<!-- form:s10 -->

!html(copal-virgl-installer/form/s10.html)

<!-- /form:s10 -->

### B. The login script, both ways

The script was extracted from `copal-prep.sh` and sourced in an empty
environment (`env -i`) on the bench, which offers VIRGL:

<!-- form:s11 -->

!html(copal-virgl-installer/form/s11.html)

<!-- /form:s11 -->

| Prefix | Result |
|---|---|
| present (the hand-built one, path substituted) | `LD_LIBRARY_PATH`, `LIBGL_DRIVERS_PATH`, `GBM_BACKENDS_PATH` set to the prefix; `QT_QUICK_BACKEND=software` |
| absent (`/opt/copal/mesa-virgl`, not yet built) | `QT_QUICK_BACKEND=software` only, as the old file |

### C. The build, end to end from the tool

The build was run as the user rather than as root. It used a copy of
`tools/copal-virgl` changed in five lines: *[Correction, 8 December 2026: the list names six changes: PREFIX, WORK and LOG, which tools/copal-virgl sets on three lines; the root check; apk add; and apk del. And in Section III.A's listing apk del stands inside the trap line, so with apk del dropped, the trap did not run exactly as written, as the next paragraph says it did.]*

<!-- form:s12 -->

!html(copal-virgl-installer/form/s12.html)

<!-- /form:s12 -->

- `PREFIX`, `WORK` and `LOG` pointed into the session's scratch directory;
- the root check was dropped;
- `apk add` and `apk del` were dropped, because the packages were already
  installed.

<!-- form:g19 -->

!html(copal-virgl-installer/form/g19.html)

<!-- /form:g19 -->

<!-- form:b4 -->

!html(copal-virgl-installer/form/b4.html)

<!-- /form:b4 -->

Every other line ran as written: the download, the checksum, the unpack,
`meson`, `ninja`, the `DESTDIR` install, the swap and the `trap`.

<!-- form:g20 -->

!html(copal-virgl-installer/form/g20.html)

<!-- /form:g20 -->

| Check | Result |
|---|---|
| exit status | 0 |
| tarball | downloaded, sha512 matched, unpacked |
| installed prefix | `VERSION`, `lib/` only; `lib/dri/virtio_gpu_dri.so` present; 23 MB |
| `libgallium-26.1.6.so` | 21,703,488 bytes, the same size as the hand build's; `virgl_bind_blend_state` present |
| work tree after | gone (the `trap`) |
| `copal virgl` against it | "offers VIRGL", "no virgl (Alpine builds none)", the prefix and its `VERSION`, `renderer virgl (ANGLE (Apple, Apple M1, OpenGL 4.1 Metal - 90.5))` |
| `build` a second time | "Mesa 26.1.6 with virgl is already in …", nothing done |

*[Correction, 8 December 2026: Section III.A's transcript shows the root build reporting the installed prefix as 25M, but this run, the one build made from the tool, measured 23 MB; and the Abstract and Section VI.A say the root build had not yet been run, so 25M is not a size the report measured.]*

**The timing is not representative.** The build took 39 seconds, not nine
minutes, because meson found `/usr/bin/ccache` in front of the compiler. Every
object was already in the cache from the morning's hand build. A fresh guest
has no such cache, so expect the nine to ten minutes of the previous report.

<!-- form:g21 -->

!html(copal-virgl-installer/form/g21.html)

<!-- /form:g21 -->

## V. Discussion

<!-- form:map5 -->

!html(copal-virgl-installer/form/map5.html)

<!-- /form:map5 -->

<!-- form:s13 -->

!html(copal-virgl-installer/form/s13.html)

<!-- /form:s13 -->

### A. Why build on the guest

Shipping a pre-built prefix would save the guest about ten minutes and about
1 GB of temporary space. But it would put binary artifacts into a repository
that has none, and it would need a build per architecture and per Alpine
release. Building on the guest uses Alpine's own packages and Mesa's own
signed release. The sha512 pinned in the tool is the one Alpine's APKBUILD
carries, so the source is the one Alpine audited. The cost is a build that
needs the network, which stage 17 needs anyway.

<!-- form:s14 -->

!html(copal-virgl-installer/form/s14.html)

<!-- /form:s14 -->

### B. Version drift

The prefix is self-contained: its own `libEGL`, `libGL`, `libgbm` and
`libgallium`, all one release. An `apk upgrade` of the system Mesa therefore
does not break it. It does leave the desktop on the older Mesa until
`MESA_VERSION` and `MESA_SHA512` are bumped together, a two-line change, and
`copal -U` plus `doas copal virgl build` rebuild it. Each bump should be
checked against Alpine's `main/mesa/APKBUILD` of the same branch.

<!-- form:s15 -->

!html(copal-virgl-installer/form/s15.html)

<!-- /form:s15 -->

### C. What the prefix does not cover

- **Desktop OpenGL stops at 2.1, and the fallback is softpipe.** The previous
  report's limits are unchanged.
- **The prefix's own fallback is softpipe, not llvmpipe.** It is no longer
  reached in practice: the login script selects the prefix only when VIRGL is
  offered, and llvmpipe stays the fallback everywhere else.
- **The Super Micro is untouched.** Its ASPEED display is not virtio-gpu, so
  every test above answers no.

<!-- form:s16 -->

!html(copal-virgl-installer/form/s16.html)

<!-- /form:s16 -->

### D. When Alpine ships virgl

`copal virgl build` reports "Alpine's Mesa already has virgl; nothing to
build". The login script still prefers an existing prefix, so the clean-up is
`doas copal virgl remove`. A later change could have the login script check
`has_virgl` on the system library too. It is left out because reading a 30 MB
library at every login costs more than it is worth until that day comes.

<!-- form:s17 -->

!html(copal-virgl-installer/form/s17.html)

<!-- /form:s17 -->

## VI. Procedures

<!-- form:map6 -->

!html(copal-virgl-installer/form/map6.html)

<!-- /form:map6 -->

<!-- form:s18 -->

!html(copal-virgl-installer/form/s18.html)

<!-- /form:s18 -->

### A. Open runs

1. **Root build on the bench.** In a real terminal, run
   `doas copal -U --from ~/code/copal`. That replaces only
   `/boot/copal-init.sh`; the `copal` command stays the old one until
   `copal-init` next runs. Tried first, `doas copal virgl build` therefore
   answered `copal: unknown option "virgl"`. So next run
   `doas copal --stage 1 --auto`. Any run of `copal-init` rewrites the front
   door (`install_frontdoor`), and stage 1 also rewrites the login script.
   Then run `doas copal virgl build`, log out, and log in.

   `copal virgl` should then say "this login on the prefix (virgl)". The
   hand-made `~/.profile` lines still point at `~/opt/mesa-virgl`, and they
   win because `~/.profile` runs after `/etc/profile.d`. Remove them with
   `cp ~/.profile.before-virgl ~/.profile`. Then `rm -rf ~/opt/mesa-virgl`.
   Optionally remove `~/src/mesa-26.1.6` (531 MB).
2. **Stage 17 on a rebuilt VM** (`make check` on the Mac). Expect the heading
   "The host's GPU (virgl)", about ten minutes of build, and `copal virgl`
   reporting the prefix after the first login.
3. **A guest without VIRGL.** In UTM, switch the display card to one without
   `-gl`. Stage 17 should print nothing about virgl, and `copal virgl` should
   say "without VIRGL".
4. **The previous report's open tests**, now on the shared prefix: MuseScore
   without `QT_QUICK_BACKEND=software`; `cm_enabled` back on.

<!-- form:s19 -->

!html(copal-virgl-installer/form/s19.html)

<!-- /form:s19 -->

<!-- form:g22 -->

!html(copal-virgl-installer/form/g22.html)

<!-- /form:g22 -->

### B. Bumping Mesa

Read `pkgver` and `sha512sums` from
`https://gitlab.alpinelinux.org/alpine/aports/-/raw/3.24-stable/main/mesa/APKBUILD`.
Set `MESA_VERSION` and `MESA_SHA512` in `tools/copal-virgl`. Then run
`make sync-virgl` and commit. On each guest, `copal -U` then
`doas copal virgl build`.

<!-- form:s20 -->

!html(copal-virgl-installer/form/s20.html)

<!-- /form:s20 -->

<!-- form:data -->

## Test Data and Simulations

Every check ran on the bench, an Alpine 3.24.3 aarch64 guest under UTM on an Apple M1 Mac whose virtio-gpu offers VIRGL, on 30 November 2026. make lint was run, and because shell-lint stops it, the new drift check was run by hand. The login script was extracted from copal-prep.sh and sourced in an empty environment (env -i), once with a prefix present, the hand-built one with its path substituted, and once with none. The build was run end to end as the user, from a copy of tools/copal-virgl that pointed PREFIX, WORK and LOG into the session's scratch directory and dropped the root check, apk add and apk del; then copal virgl read the result, and build was run a second time.

| Check (bench, 30 November) | Result |
|---|---|
| make lint | passes every step up to shell-lint; two older warnings, lines 1070 and 39212 |
| Embedded scripts under busybox sh | 58 parse; shellcheck clean on the tool and the login script |
| Login script, prefix present | LD_LIBRARY_PATH, LIBGL_DRIVERS_PATH, GBM_BACKENDS_PATH set to the prefix; QT_QUICK_BACKEND=software |
| Login script, prefix absent | QT_QUICK_BACKEND=software only, as the old file |
| Build from the tool | exit status 0; sha512 matched; prefix of VERSION and lib/ only, 23 MB |
| libgallium-26.1.6.so | 21,703,488 bytes, the same size as the hand build's; virgl_bind_blend_state present |
| Build time | 39 s, every object in ccache; a fresh guest: nine to ten minutes |
| build a second time | "Mesa 26.1.6 with virgl is already in …", nothing done |

!html(copal-virgl-installer/form/data.html)

Neither chart is a simulation, and the report runs no model forward. Fig. T1 is a replay of the two render times the Abstract quotes from the previous report, 22.4 and 2.8 milliseconds a frame. Fig. T2 is a replay of Section IV.C's measured build time, 39 seconds with every object already in ccache, beside the nine minutes, 540 seconds, that the previous report measured for the hand build and that Section IV.C says a fresh guest should expect.

<!-- /form:data -->

## VII. References

<!-- form:map7 -->

!html(copal-virgl-installer/form/map7.html)

<!-- /form:map7 -->

1. `docs/display-refresh-lab-report.md`: the fault, and the llvmpipe
   measurements.
2. `docs/virgl-hyprland-lab-report.md`: the hand build, the measurements under
   virgl, and the three routes.
3. Alpine aports, `main/mesa/APKBUILD`, branch 3.24-stable: `pkgver=26.1.6`,
   `_gallium_drivers`, `sha512sums`.
4. OASIS, *Virtual I/O Device (VIRTIO) Version 1.2*, §5.7.3, "GPU Device
   Feature bits": `VIRTIO_GPU_F_VIRGL` (0).
5. Alpine Wiki, "Creating an Alpine package": `apk add --virtual` for build
   dependencies.
