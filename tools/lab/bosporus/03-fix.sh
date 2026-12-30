#!/bin/sh
# 03-fix.sh status | apply [finish|serial] | revert
#
#   status          what is written, and what the RUNNING desktop actually has
#   apply finish    (the fix) build glfinish.so and preload it into Hyprland
#                   at the console login, so each frame is finished before the
#                   card copies it. Hyprland 0.57's own behaviour on llvmpipe.
#   apply serial    (the cross-check) LP_NUM_THREADS=0: llvmpipe draws inside
#                   glFlush itself, no threads. Same cure by another road;
#                   slower on big redraws.
#   revert          take both out.
#
# Every change is a marked block in a file of yours, ~/.profile.local and
# ~/.config/hypr/local.conf, with a copy of each file kept first. Nothing takes
# effect until the desktop restarts: Super+Shift+E, and the console logs in
# and starts it again in 5 s.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
# shellcheck disable=SC1091  # lab.sh is found by $LAB, at run time
# shellcheck disable=SC2088  # the tilde is text for a person to read
set -u   # not -e: a probe that fails is a result, and the script goes on
. "${LAB:-$HOME/copal-lab}/lab.sh"
lab_tee "$0" "$@"
hypr_env

PROFILE=$HOME/.profile.local
HCONF=$HOME/.config/hypr/local.conf
SO=$LAB/glfinish.so
BEGIN='# >>> copal-lab display fix >>>'
END='# <<< copal-lab display fix <<<'

strip() {   # strip FILE -- remove our block, keep the rest byte for byte
    [ -f "$1" ] || return 0
    awk -v b="$BEGIN" -v e="$END" '$0 == b { skip = 1 } !skip { print } $0 == e { skip = 0 }' "$1" > "$1.lab-tmp" \
        && cat "$1.lab-tmp" > "$1" && rm -f "$1.lab-tmp"
}
backup() {  # backup FILE -- once, the file as it was before this lab touched it
    [ -f "$1" ] && [ ! -f "$1.before-copal-lab" ] && cp -p "$1" "$1.before-copal-lab" \
        && note "kept $1.before-copal-lab"
    return 0
}

status() {
    step "Written (takes effect at the next desktop start)"
    run "sed -n '/copal-lab display fix >>>/,/copal-lab display fix <<</p' '$PROFILE' 2>/dev/null; true"
    run "sed -n '/copal-lab display fix >>>/,/copal-lab display fix <<</p' '$HCONF' 2>/dev/null; true"
    run "ls -l '$SO' 2>/dev/null || echo '(glfinish.so not built)'"
    step "Running (the desktop as it is now)"
    if [ -z "$HPID" ]; then note "no Hyprland running"; return 0; fi
    run "ps -o pid,etime,args -p $HPID"
    if grep -q glfinish "/proc/$HPID/maps"; then
        note "glfinish.so IS loaded in Hyprland: frames are finished before commit"
    else
        note "glfinish.so is not loaded in Hyprland"
    fi
    if tr '\0' '\n' < "/proc/$HPID/environ" | grep -q '^LP_NUM_THREADS=0$'; then
        note "LP_NUM_THREADS=0: llvmpipe draws without threads"
    fi
    _n=$(cat /proc/"$HPID"/task/*/comm 2>/dev/null | grep -c '^llvmpipe-')
    note "$_n llvmpipe threads in Hyprland"
}

apply_finish() {
    step "Build glfinish.so"
    why "a glFlush that calls the real glFinish; preloaded, Hyprland's PLT call lands here"
    command -v cc >/dev/null || { note "no C compiler: doas apk add build-base, or use 'apply serial'"; exit 1; }
    run "cc -shared -fPIC -O2 -Wall -o '$SO' '$LAB/glfinish.c'"
    [ -f "$SO" ] || { note "build failed"; exit 1; }
    run "nm -D '$SO' | grep -E 'glFlush|glFinish|dlsym'"
    note "T glFlush is ours; the real glFinish is found through dlsym at the first call"

    step "Preload it into the desktop, at the console login only"
    why "~/.profile reads ~/.profile.local before it starts the desktop on tty1; ssh and other ttys are left alone"
    backup "$PROFILE"; strip "$PROFILE"
    cat >> "$PROFILE" <<EOF
$BEGIN
# Hyprland 0.54 hands llvmpipe frames to the card before they are drawn (the
# ping-pong). glfinish.so makes its glFlush wait. Undo: ~/copal-lab/03-fix.sh revert
if [ "\$(tty 2>/dev/null)" = /dev/tty1 ] && [ -r "$SO" ]; then
    LD_PRELOAD="$SO"; export LD_PRELOAD
fi
$END
EOF
    run "sh -n '$PROFILE' && echo 'syntax ok'"

    step "Keep it out of the programs the desktop starts"
    why "Hyprland applies env = at startup, after its own libraries are loaded, so this empties LD_PRELOAD for its children only"
    backup "$HCONF"; strip "$HCONF"
    printf '%s\n%s\n%s\n' "$BEGIN" "env = LD_PRELOAD," "$END" >> "$HCONF"
    run "tail -3 '$HCONF'"
}

apply_serial() {
    step "LP_NUM_THREADS=0 for Hyprland and the desktop"
    why "with no rasterizer threads, llvmpipe draws inside glFlush, so the frame is complete when Hyprland commits it"
    backup "$HCONF"; strip "$HCONF"
    printf '%s\n%s\n%s\n' "$BEGIN" "env = LP_NUM_THREADS,0" "$END" >> "$HCONF"
    run "tail -3 '$HCONF'"
}

case ${1:-status} in
    status) status ;;
    apply)
        strip "$PROFILE"; strip "$HCONF"
        case ${2:-finish} in
            finish) apply_finish ;;
            serial) apply_serial ;;
            *) echo "apply finish | apply serial"; exit 2 ;;
        esac
        step "Now restart the desktop"
        note "Super+Shift+E. The console logs in again and starts the desktop in 5 s."
        note "Then: ~/copal-lab/03-fix.sh status, and ~/copal-lab/02-typing.sh"
        ;;
    revert)
        step "Take the fix out"
        strip "$PROFILE"; strip "$HCONF"
        note "blocks removed; the next desktop start is stock. Copies of the originals stay as *.before-copal-lab"
        status ;;
    *) echo "usage: $0 status | apply [finish|serial] | revert"; exit 2 ;;
esac
