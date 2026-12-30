#!/bin/sh
# cores.sh [SECS] [EVERY] -- the cores each kind of process uses, every EVERY
# seconds (5) for SECS (10): from /proc, the CPU time (utime + stime) of every
# process; the machine's busy hardware threads from /proc/stat. A line an
# interval; no root needed (root sees the same).
#
#   time  busy/N  treadcore (how many)  vramcap  Hyprland  ffmpeg  census-bin  other  load
#
# One core is one hardware thread kept busy for the interval. vramcap's
# readers count in full: a load from PCI stalls the core that issued it.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson.
set -u   # not -e: a probe that fails is a result, and the script goes on
secs=${1:-10} every=${2:-5}
hz=$(getconf CLK_TCK 2>/dev/null || echo 100)
n=$(nproc)
# pid comm ticks, a line a process (spaces in a name become _).
snap() {
    cat /proc/[0-9]*/stat 2>/dev/null | awk '{ s = $0; c = s; sub(/^[^(]*\(/, "", c); sub(/\) [A-Za-z] .*$/, "", c); gsub(/ /, "_", c)
        sub(/^.*\) /, "", s); split(s, f, " "); print $1, c, f[12] + f[13] }'
}
printf '%7s %9s %9s %3s %8s %8s %7s %10s %7s %6s\n' time busy treadcore n vramcap Hyprland ffmpeg census-bin other load
a=$(snap) sa=$(head -1 /proc/stat) t=0
while [ "$t" -lt "$secs" ]; do
    sleep "$every"
    t=$((t + every))
    b=$(snap) sb=$(head -1 /proc/stat)
    { echo "$a" | sed 's/^/A /'; echo "$b" | sed 's/^/B /'; } | awk -v hz="$hz" -v dt="$every" -v t="$t" -v sa="$sa" -v sb="$sb" \
        -v n="$n" -v load="$(cut -d' ' -f1 /proc/loadavg)" '
        $1 == "A" { prev[$2] = $4; next }
        ($2 in prev) {
            d = ($4 - prev[$2]) / hz / dt; k = $3
            if (k != "treadcore" && k != "vramcap" && k != "Hyprland" && k != "ffmpeg" && k != "census-bin") k = "other"
            c[k] += d
            if (k == "treadcore") nt++
        }
        END {
            split(sa, x, " "); split(sb, y, " ")
            b1 = x[2] + x[3] + x[4] + x[7] + x[8] + x[9]; t1 = b1 + x[5] + x[6]
            b2 = y[2] + y[3] + y[4] + y[7] + y[8] + y[9]; t2 = b2 + y[5] + y[6]
            printf "%5d s %5.1f/%-3d %9.1f %3d %8.1f %8.1f %7.1f %10.1f %7.1f %6s\n", t, (b2 - b1) / (t2 - t1) * n, n,
                c["treadcore"], nt, c["vramcap"], c["Hyprland"], c["ffmpeg"], c["census-bin"], c["other"], load
        }'
    a=$b sa=$sb
done
