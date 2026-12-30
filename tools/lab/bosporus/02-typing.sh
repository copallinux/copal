#!/bin/sh
# 02-typing.sh [seconds] [--no-overlay] -- the eyes test. Opens a window that
# types 20 characters a second, counts what the compositor does meanwhile, then
# asks you what you saw. Run it in the desktop (it can also be started over ssh,
# but the questions are for whoever is at the screen).
#
# Phase 1, the eyes (30 s): watch the typing window. The fault looks like the
#   line running backwards: the cursor jumps back a word and forward again,
#   words vanish and return, a patch stays old until the mouse passes over it.
# Phase 2, the numbers (8 s): Hyprland's own overlay (FPS, frame and render
#   time) is switched on, grim keeps a picture of it in logs/, and it is
#   switched off again.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
# shellcheck disable=SC1091  # lab.sh is found by $LAB, at run time
# shellcheck disable=SC2154  # ask_tty (lab.sh) sets rating and seen by name
set -u   # not -e: a probe that fails is a result, and the script goes on
. "${LAB:-$HOME/copal-lab}/lab.sh"
lab_tee "$0" "$@"
hypr_env

secs=30 overlay=1
for a in "$@"; do
    case $a in
        --no-overlay) overlay=0 ;;
        *[!0-9]*|'') ;;
        *) secs=$a ;;
    esac
done
[ -n "$HPID" ] || { echo "no Hyprland is running"; exit 1; }
hz=$(getconf CLK_TCK 2>/dev/null || echo 100)

# Which configuration is this run? Read it off the running compositor, not
# from the files, because a file changed since login has not taken effect.
if grep -q glfinish "/proc/$HPID/maps" 2>/dev/null; then cfg=glfinish
elif tr '\0' '\n' < "/proc/$HPID/environ" | grep -q '^LP_NUM_THREADS=0$'; then cfg=serial
else cfg=stock
fi

step "Phase 1: watch the typing window for $secs s (configuration: $cfg)"
why "the same 20 characters a second as the bench, so a backward jump is the fault and not your typing"
load0=$(cut -d' ' -f1 /proc/loadavg) jobs0=$(pgrep -c census-bin 2>/dev/null || echo 0)
t0=$(date +%s) k0=$(hypr_ticks)
b0=$(hlog_count 'Resource busy') p0=$(hlog_count 'Cannot commit when a page-flip') f0=$(hlog_count 'on applyCommit')
run "hyprctl dispatch exec \"foot --title copal-lab-typer sh $LAB/typer.sh $secs\""
printf '    typing until %s ...\n' "$(date -d "@$((t0 + secs))" +%H:%M:%S 2>/dev/null || echo "+$secs s")"
sleep $((secs + 1))
t1=$(date +%s) k1=$(hypr_ticks)
b1=$(hlog_count 'Resource busy') p1=$(hlog_count 'Cannot commit when a page-flip') f1=$(hlog_count 'on applyCommit')
cpu=$(awk -v a="$k0" -v b="$k1" -v hz="$hz" -v s=$((t1 - t0)) 'BEGIN { printf "%.0f", (b - a) / hz / s * 100 }')
commits=$((f1 - f0))
note "Hyprland CPU ${cpu}% of one core over $((t1 - t0)) s"
note "machine load ${load0} -> $(cut -d' ' -f1 /proc/loadavg) on $(nproc) threads; fleet census jobs running: $jobs0"
note "frames committed: $commits (about $((commits / (t1 - t0))) a second; aquamarine logs one renderer retry per commit)"
note "refused commits: $((b1 - b0)) 'Resource busy', $((p1 - p0)) 'page-flip awaiting'"

if [ "$overlay" = 1 ]; then
    step "Phase 2: Hyprland's overlay, 8 s, and a picture of it"
    why "the overlay prints FPS, frame time and render time; grim keeps them for the report"
    trap 'hyprctl keyword debug:overlay false >/dev/null 2>&1' EXIT INT TERM
    hyprctl dispatch exec "foot --title copal-lab-typer sh $LAB/typer.sh 9" >/dev/null
    sleep 1
    run "hyprctl keyword debug:overlay true"
    sleep 6
    png=$LOGS/02-typing-$(date +%Y%m%d-%H%M%S)-$cfg-overlay.png
    run "grim -g '0,0 420x260' '$png' && ls -l '$png'"
    run "hyprctl keyword debug:overlay false"
    trap - EXIT INT TERM
    sleep 2
fi

step "What did you see?"
printf '    0 clean, every character in order\n'
printf '    1 a jump back now and then\n'
printf '    2 frequent ping-pong, the line flickers between two states\n'
printf '    3 unusable\n'
ask_tty rating 'your rating (0-3):' '0|1|2|3'
ask_tty seen 'anything else (one line, Enter to skip):' ''
printf '\nRESULT cfg=%s secs=%s cpu=%s%% commits=%s busy=%s load=%s jobs=%s rating=%s seen="%s"\n' \
    "$cfg" "$((t1 - t0))" "$cpu" "$commits" "$((b1 - b0 + p1 - p0))" "$load0" "$jobs0" "$rating" "$seen"
