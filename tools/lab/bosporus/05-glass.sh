#!/bin/sh
# 05-glass.sh [ab] [seconds] -- record what the SCREEN shows, not what the
# compositor drew, and count the times the typing goes backwards. Needs the
# diagnostic boot (06-diag-boot.sh: iomem=relaxed) and your doas password once.
# Hands off the mouse while it types: the pointer is drawn into the frame.
#
#   05-glass.sh        one recording, of the desktop as it is now
#   05-glass.sh ab     both: as it is now, then the other way (fix taken out,
#                      or put in), then back as it was. The desktop restarts
#                      twice (about 15 s each), so close your windows first.
#
# Each recording:
#   1. a full frame read from the card's VRAM beside grim's picture of the same
#      moment, and how far apart they are (are we reading the right memory?)
#   2. a floating window at 192,260, 640x240, types 20 characters a second
#   3. glass.py reads that region of VRAM as fast as the bus allows
#   4. glass.py finds foot's block cursor in every frame and counts the steps:
#      forward, held, and BACKWARD.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
# shellcheck disable=SC1091  # lab.sh is found by $LAB, at run time
set -u   # not -e: a probe that fails is a result, and the script goes on
. "${LAB:-$HOME/copal-lab}/lab.sh"
lab_tee "$0" "$@"
if [ "$(id -u)" != 0 ]; then
    hypr_env
    exec doas env LAB="$LAB" LAB_TEED="$LAB_TEED" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
        WAYLAND_DISPLAY="$WAYLAND_DISPLAY" sh "$0" "$@"
fi

mode=one secs=20
for a in "$@"; do
    case $a in ab) mode=ab ;; *[!0-9]*|'') ;; *) secs=$a ;; esac
done
owner=${DOAS_USER:-user}
ohome=$(getent passwd "$owner" | cut -d: -f6)

refresh() { unset HYPRLAND_INSTANCE_SIGNATURE HPID; hypr_env; }
cfg_now() {
    if grep -q glfinish "/proc/$HPID/maps" 2>/dev/null; then echo glfinish
    elif tr '\0' '\n' < "/proc/$HPID/environ" | grep -q '^LP_NUM_THREADS=0$'; then echo serial
    else echo stock
    fi
}
as_owner() { su -s /bin/sh "$owner" -c "env HOME='$ohome' LAB='$LAB' LAB_TEED=nested sh $LAB/03-fix.sh $*"; }

restart_desktop() {
    step "Restart the desktop"
    why "the fix is read when Hyprland starts; tty1 logs in again and starts it after 5 s"
    _old=$HPID
    hyprctl dispatch exit >/dev/null 2>&1
    _i=0
    while [ $_i -lt 60 ]; do
        sleep 1; _i=$((_i + 1))
        _new=$(pgrep -x Hyprland | head -1)
        [ -n "$_new" ] && [ "$_new" != "$_old" ] && break
    done
    sleep 8                                  # the bar, the wallpaper, the first frames
    refresh
    note "Hyprland $_old -> $HPID after $_i s; now: $(cfg_now)"
}

record_one() {
    refresh
    [ -n "$HPID" ] || { note "no Hyprland running"; return 1; }
    _cfg=$(cfg_now)
    base=$LOGS/glass-$(date +%Y%m%d-%H%M%S)-$_cfg

    step "Is the card's memory the screen? (configuration: $_cfg)"
    why "a frame read from VRAM should match grim's picture taken a moment later; a big difference means the wrong offset or pitch"
    run "python3 $LAB/glass.py snap $base-vram.png"
    run "grim $base-grim.png"
    if [ ! -s "$base-vram.png" ]; then
        run "grep -o 'iomem=[a-z]*' /proc/cmdline || echo 'iomem= not on this boot: run 06-diag-boot.sh once and reboot'"
        return 1
    fi
    run "python3 $LAB/glass.py compare $base-vram.png $base-grim.png"

    step "Type for $secs s and record the region from VRAM ($_cfg)"
    why "each frame read is what the monitor was shown at that moment; a cursor that moves left is the glass going back in time"
    hyprctl dispatch exec "[float;size 640 240;move 192 260] foot --title copal-lab-glass sh $LAB/typer.sh $((secs + 2))" >/dev/null
    sleep 1.5
    run "python3 $LAB/glass.py record $secs 192 260 640 240 $base.npz"
    sleep 3

    step "Score it ($_cfg)"
    why "erode each frame to the one solid dark block, foot's cursor; compare its position frame to frame"
    run "python3 $LAB/glass.py score $base.npz"
    chown "$owner" "$base"* 2>/dev/null
}

refresh
if [ "$mode" = ab ]; then
    _w=$(hyprctl clients 2>/dev/null | grep -c '^Window')
    if [ "$_w" -gt 0 ]; then
        note "$_w window(s) open: the A/B restarts the desktop twice and would close them. Close them and run it again."
        exit 1
    fi
    first=$(cfg_now)
    record_one || exit 1
    if [ "$first" = glfinish ]; then as_owner revert >/dev/null; else as_owner apply >/dev/null; fi
    restart_desktop
    record_one
    if [ "$first" = glfinish ]; then as_owner apply >/dev/null; else as_owner revert >/dev/null; fi
    restart_desktop
    step "Both"
    run "grep -h 'GLASS ' '$LAB_TEED' | grep -v grep; true"
else
    record_one
fi
