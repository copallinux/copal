#!/bin/sh
# 01-probe.sh -- read the display path from the card to the compositor. No root,
# changes nothing. Run it from anywhere: the desktop's terminal, a tty, or ssh.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
# shellcheck disable=SC1091  # lab.sh is found by $LAB, at run time
set -u   # not -e: a probe that fails is a result, and the script goes on
. "${LAB:-$HOME/copal-lab}/lab.sh"
lab_tee "$0" "$@"
hypr_env

step "A. Which card draws the screen, and does it have a 3D engine?"
why "a card with 3D has a render node (/dev/dri/renderD128); a display-only card has card0 alone, and Mesa then draws on the CPU"
run "lspci -nnk | grep -A2 -E 'VGA|3D|Display'"
run "ls -l /dev/dri/"
if ls /dev/dri/renderD* >/dev/null 2>&1; then
    note "a render node exists: a GPU can render here"
else
    note "no render node: KMS only. Every frame is drawn by Mesa on the CPU and copied to the card"
fi
run "readlink -f /sys/class/drm/card0/device/driver"

step "B. Which renderer is inside the running Hyprland?"
why "llvmpipe names each of its rasterizer threads llvmpipe-N, so counting them in /proc/PID/task/*/comm proves llvmpipe without a log line"
if [ -z "$HPID" ]; then
    note "no Hyprland is running"
else
    run "cat /proc/$HPID/task/*/comm | sed -E 's/-[0-9]+\$/-N/' | sort | uniq -c | sort -rn"
    _n=$(grep -c '^llvmpipe-' /proc/"$HPID"/task/*/comm 2>/dev/null | awk -F: '{ s += $2 } END { print s + 0 }')
    note "$_n llvmpipe rasterizer threads: frames are drawn asynchronously after glFlush returns"
    run "grep -oE '/[^ ]*(libgallium|libGLESv2|libEGL|glfinish)[^ ]*' /proc/$HPID/maps | sort -u"
    run "tr '\\0' '\\n' < /proc/$HPID/environ | grep -E '^(LD_PRELOAD|LP_|GALLIUM|MESA|LIBGL|AQ_)' || echo '(none set)'"
fi

step "C. Does this Hyprland wait for llvmpipe before it hands a frame to the card?"
why "before 0.57.0 (#16343) Hyprland looks for 'llvmpipe' in the KMS driver's name, which here is the card's (mgag200), so it never matches and it only glFlush()es"
run "hyprctl version | head -1"
run "nm -D /usr/bin/Hyprland 2>/dev/null | grep -E ' gl(Flush|Finish)\$'"
note "U glFlush / U glFinish: both come from libGLESv2 through the PLT, so a preloaded glFlush replaces Hyprland's"

step "D. What the compositor log says, counted"
why "aquamarine's messages reach the log even with debug:disable_logs; counting them shows how often each thing happens"
run "ls -l '$HLOG'; wc -l < '$HLOG'"
run "sed -E 's/^\\[[^]]*\\] ?//; s/[0-9]+ms/Nms/g' '$HLOG' | grep -E 'ERR|WARN|CRIT' | sort | uniq -c | sort -rn | head -12"
note "'Failed to update renderer state ... on applyCommit' is aquamarine retrying a GPU renderer it cannot have, once a frame"
note "'Resource busy' is a frame the kernel refused because the previous one had not been shown yet"

step "E. The output and the settings that touch drawing"
run "hyprctl monitors | grep -E 'Monitor|@|currentFormat|directScanoutBlockedBy'"
for _k in debug:damage_tracking misc:vfr cursor:no_hardware_cursors render:cm_enabled \
          decoration:blur:enabled animations:enabled debug:disable_logs; do
    printf '    %-28s %s\n' "$_k" "$(hyprctl getoption "$_k" 2>/dev/null | head -1)"
done

step "F. What else wants the CPU"
why "llvmpipe draws on the same cores as the fleet's jobs; a starved rasterizer finishes later and widens the race"
run "nproc; cat /proc/loadavg"
run "ps -eo pid,ni,pcpu,comm --sort=-pcpu 2>/dev/null | head -8 || top -b -n1 | sed -n '7,14p'"

step "G. The fix in place, if any (03-fix.sh)"
run "sed -n '/copal-lab/,/copal-lab/p' \$HOME/.profile.local 2>/dev/null; sed -n '/copal-lab/,/copal-lab/p' \$HOME/.config/hypr/local.conf 2>/dev/null; true"
