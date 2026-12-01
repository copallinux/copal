# Putting virgl Into the Installer: Which Scripts Change, and How

*Lab Report — IEEE Format*

<!-- SPDX-License-Identifier: MIT -->
Copyright (c) 2026 Paul Richeson. MIT licensed — see `LICENSE`. Copal Linux is
an aggregation of Alpine Linux, not a derivative work of it; Alpine and its
packages remain under their own licences.

*Copal Linux, Alpine 3.24.3 aarch64 guest under UTM on an Apple M1 Mac (the
bench). 30 November 2026. Done by the author with an AI coding assistant
(Claude) in one terminal on the bench. Third of three:
`docs/display-refresh-lab-report.md` found the fault,
`docs/virgl-hyprland-lab-report.md` fixed it by hand, and this report moves
that fix into `copal-prep.sh`, the report's route 2.*

---

## Abstract

The hand fix of the previous report built Mesa 26.1.6 with the `virgl` driver
into `~/opt/mesa-virgl` and selected it with three lines in one user's
`~/.profile`. On the bench it took Hyprland from 22.4 ms to 2.8 ms a frame and
from 71 out-of-order frames to none. This report makes it part of the
installer, so every Copal virtual machine whose host offers a GPU gets it with
no hand work. Four files change and one is new:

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

## I. Objective

Replace the hand steps of `docs/virgl-hyprland-lab-report.md` §III with code
in the installer, such that:

1. a guest whose virtio-gpu offers VIRGL gets the virgl Mesa from stage 17
   with no question asked;
2. every other machine is untouched: a Pi, a PC, a guest with no GL display;
3. the switch is decided at login, not at install, and is undone by removing
   either half;
4. the build tools leave with the build;
5. the day Alpine ships virgl itself, Copal's prefix steps aside.

## II. The hand fix, and what each step becomes

| Hand step (previous report) | Becomes |
|---|---|
| `doas apk add bison flex` and the headers already present | `apk add --virtual .copal-virgl-build …` in `copal virgl build`, `apk del` after |
| download and sha512 against Alpine's APKBUILD by eye | `MESA_VERSION` and `MESA_SHA512` pinned in the tool, checked by `sha512sum -c` |
| `meson setup … --prefix=$HOME/opt/mesa-virgl` | the same options, `--prefix=/opt/copal/mesa-virgl`, `DESTDIR` staging |
| `ninja install` straight into the prefix | install into a staging tree, then one `mv` swaps the whole prefix in |
| three `export` lines pasted into `~/.profile` | `/etc/profile.d/copal-vm-gfx.sh`, written by `configure_vm_graphics_env` |
| "is it on the GPU?" by reading the Hyprland log | `copal virgl` |

## III. The changes, file by file

### A. `tools/copal-virgl` (new)

A POSIX `sh` program with three verbs. It is the only place that knows the Mesa
version, its checksum, the build options and the package list.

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

```sh
offered() {
    _d=$(gpu_dev) || return 1        # /sys/bus/virtio/drivers/virtio_gpu/virtio*
    [ "$(cut -c1 "$_d/features" 2>/dev/null)" = 1 ]
}
```

On the bench, `/sys/bus/virtio/devices/virtio1/features` begins `1100…`.

**Does the system Mesa already have virgl?** Not by the driver file. Alpine's
`/usr/lib/dri` already holds a `virtio_gpu_dri.so`, because the megadriver
installs a name for every driver it knows. That name is not proof that the
driver was compiled in. The library is the proof. Alpine's
`libgallium-26.1.6.so` holds one string beginning `virgl_` (`virgl_test`), and
the prefix's holds hundreds. So the test is one function name:

```sh
has_virgl() { grep -aq virgl_bind_blend_state "$1" 2>/dev/null; }
```

When that matches in `/usr/lib/libgallium-*.so`, `build` reports that there is
nothing to build and suggests `remove`. This is objective 5.

**Is the prefix there and whole?** Both `lib/dri/virtio_gpu_dri.so` and a
`libgallium` that passes `has_virgl`.

The build itself, with the reasons kept in the tool's comments:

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

### B. `copal-prep.sh`: `configure_vm_graphics_env`

This function already ran in stage 1 on any virtio-gpu guest. It wrote one
line, `QT_QUICK_BACKEND=software`, the workaround for MuseScore crashing on
llvmpipe.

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

### C. `copal-prep.sh`: `install_frontdoor`

`install_frontdoor` writes the `copal` command every time `copal-init` runs.
Three edits, in the same pattern as `copal firmware`:

```sh
# the dispatch
    firmware)     shift; exec sh /usr/local/bin/copal-firmware "$@" ;;
    virgl)        shift; exec sh /usr/local/bin/copal-virgl "$@" ;;
```

```
# copal --help
  copal virgl           on a virtual machine: whether the host offers its GPU
                        and whether the desktop is drawing on it. 'doas copal
                        virgl build' builds the Mesa that lets it (stage 17
                        does this by itself); 'doas copal virgl remove'
                        undoes it
```

```sh
# the program itself, after copal-firmware's
    cat > /usr/local/bin/copal-virgl.new <<'COPALVIRGL'
…tools/copal-virgl, verbatim…
COPALVIRGL
    chmod 0755 /usr/local/bin/copal-virgl.new
    mv -f /usr/local/bin/copal-virgl.new /usr/local/bin/copal-virgl
```

### D. `playbooks/Stages/17-stage-hyprland.sh`

Stage 17's body is its playbook, and `copal-prep.sh` is regenerated from it
(`python3 tools/copal-playbooks.py sync`). The new step follows "Installing the
Mesa drivers", so the system Mesa is in place first:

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

Stage 17 belongs to the full level. A guest on stage 4's X desktop gets the
same benefit from `doas copal virgl build` and a fresh login. It is not added
to stage 4, whose hardware (the Zero, armhf) has no virgl to offer.

### E. `Makefile`

```make
sync-virgl:     # tools/copal-virgl -> install_frontdoor's COPALVIRGL heredoc, then lint
```

`make lint` gains a check: it extracts the heredoc, parses it with `sh -n` and
compares it with `tools/copal-virgl` byte for byte. On a difference it fails
with "run: make sync-virgl". The same guard keeps `copal-firmware` in step
with orrery.

## IV. Results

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

### B. The login script, both ways

The script was extracted from `copal-prep.sh` and sourced in an empty
environment (`env -i`) on the bench, which offers VIRGL:

| Prefix | Result |
|---|---|
| present (the hand-built one, path substituted) | `LD_LIBRARY_PATH`, `LIBGL_DRIVERS_PATH`, `GBM_BACKENDS_PATH` set to the prefix; `QT_QUICK_BACKEND=software` |
| absent (`/opt/copal/mesa-virgl`, not yet built) | `QT_QUICK_BACKEND=software` only, as the old file |

### C. The build, end to end from the tool

The build was run as the user rather than as root. It used a copy of
`tools/copal-virgl` changed in five lines:

- `PREFIX`, `WORK` and `LOG` pointed into the session's scratch directory;
- the root check was dropped;
- `apk add` and `apk del` were dropped, because the packages were already
  installed.

Every other line ran as written: the download, the checksum, the unpack,
`meson`, `ninja`, the `DESTDIR` install, the swap and the `trap`.

| Check | Result |
|---|---|
| exit status | 0 |
| tarball | downloaded, sha512 matched, unpacked |
| installed prefix | `VERSION`, `lib/` only; `lib/dri/virtio_gpu_dri.so` present; 23 MB |
| `libgallium-26.1.6.so` | 21,703,488 bytes, the same size as the hand build's; `virgl_bind_blend_state` present |
| work tree after | gone (the `trap`) |
| `copal virgl` against it | "offers VIRGL", "no virgl (Alpine builds none)", the prefix and its `VERSION`, `renderer virgl (ANGLE (Apple, Apple M1, OpenGL 4.1 Metal - 90.5))` |
| `build` a second time | "Mesa 26.1.6 with virgl is already in …", nothing done |

**The timing is not representative.** The build took 39 seconds, not nine
minutes, because meson found `/usr/bin/ccache` in front of the compiler. Every
object was already in the cache from the morning's hand build. A fresh guest
has no such cache, so expect the nine to ten minutes of the previous report.

## V. Discussion

### A. Why build on the guest

Shipping a pre-built prefix would save the guest about ten minutes and about
1 GB of temporary space. But it would put binary artefacts into a repository
that has none, and it would need a build per architecture and per Alpine
release. Building on the guest uses Alpine's own packages and Mesa's own
signed release. The sha512 pinned in the tool is the one Alpine's APKBUILD
carries, so the source is the one Alpine audited. The cost is a build that
needs the network, which stage 17 needs anyway.

### B. Version drift

The prefix is self-contained: its own `libEGL`, `libGL`, `libgbm` and
`libgallium`, all one release. An `apk upgrade` of the system Mesa therefore
does not break it. It does leave the desktop on the older Mesa until
`MESA_VERSION` and `MESA_SHA512` are bumped together, a two-line change, and
`copal -U` plus `doas copal virgl build` rebuild it. Each bump should be
checked against Alpine's `main/mesa/APKBUILD` of the same branch.

### C. What the prefix does not cover

- **Desktop OpenGL stops at 2.1, and the fallback is softpipe.** The previous
  report's limits are unchanged.
- **The prefix's own fallback is softpipe, not llvmpipe.** It is no longer
  reached in practice: the login script selects the prefix only when VIRGL is
  offered, and llvmpipe stays the fallback everywhere else.
- **The Super Micro is untouched.** Its ASPEED display is not virtio-gpu, so
  every test above answers no.

### D. When Alpine ships virgl

`copal virgl build` reports "Alpine's Mesa already has virgl; nothing to
build". The login script still prefers an existing prefix, so the clean-up is
`doas copal virgl remove`. A later change could have the login script check
`has_virgl` on the system library too. It is left out because reading a 30 MB
library at every login costs more than it is worth until that day comes.

## VI. Procedures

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

### B. Bumping Mesa

Read `pkgver` and `sha512sums` from
`https://gitlab.alpinelinux.org/alpine/aports/-/raw/3.24-stable/main/mesa/APKBUILD`.
Set `MESA_VERSION` and `MESA_SHA512` in `tools/copal-virgl`. Then run
`make sync-virgl` and commit. On each guest, `copal -U` then
`doas copal virgl build`.

## VII. References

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
