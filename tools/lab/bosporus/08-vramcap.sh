#!/bin/sh
# 08-vramcap.sh -- the screen from the card's own memory, read by vramcap (C).
# Needs the iomem=relaxed boot (06-diag-boot.sh once, then reboot). Asks for
# your doas password once. Run it over ssh, so its own window is not recorded.
#
#   08-vramcap.sh bench              how fast each way of reading the Matrox's
#                                    VRAM is here, with 1 to 8 threads
#   08-vramcap.sh [SECS] [OPTS]      record the whole screen (20 s; Ctrl-C ends it)
#   08-vramcap.sh treadcore [SECS] [OPTS] [-- GAME FLAGS]
#                                    start treadcore on autopilot, full screen,
#                                    and record it (90 s). GAME FLAGS are the
#                                    game's (--map europe if none), e.g.
#                                    -- --map world --team-sizes 10,3,3 --speed 2
#                                    TREADCORE_ZOOM=1.0 starts the camera further
#                                    out (the game's default is 0.7)
#   08-vramcap.sh team [SECS] [OPTS] [-- GAME FLAGS]
#                                    six treadcore windows on this machine,
#                                    networked as make quad does (a LAN lobby
#                                    over loopback, a host elected), all six on
#                                    team 0 (--team-sizes 6,5,5: the host seats
#                                    the network players first), each on the
#                                    autopilot, tiled 3 x 2; the whole screen
#                                    recorded (120 s). CLIENTS=n, TEAM_SIZES=a,b,c,
#                                    MODE=1280x1024 and SCALE=0.5 for the match
#                                    (put back after): SCALE below 1 is pixel
#                                    halving, each app's own panels drawn smaller.
#                                    Leaves the cores to the game: the recorder
#                                    reads with READERS=1 thread (not 8: 16 %
#                                    fewer frames, 7 cores back), and with more
#                                    than 6 windows each draws on LP_THREADS=2
#                                    llvmpipe threads, not one per CPU. The cores
#                                    used, every 10 s: logs/team-STAMP-cores.txt.
#                                    CLIENTS=16 fills every seat, no bots: teams
#                                    of 8, 4 and 4 (TEAM_SIZES=16 for one team,
#                                    the swarm and the map against it)
#   08-vramcap.sh team-test [SECS]   the same windows and lobby, as you, with no
#                                    recording: a screenshot (grim) and closed
#   08-vramcap.sh slides BASE        a recording as a slideshow: one PNG a frame,
#                                    an ffconcat list with each frame's real
#                                    duration, and an MP4 made from it
#   08-vramcap.sh encoders BASE      the same frames through each encoder that
#                                    might suit a screen: size and speed of each
#
# A recording, changed frames only (vramcap -c), all in logs/:
#   vramcap-STAMP.mkv    every frame through a pipe, encoded live: lossless
#                        H.264 RGB (the very pixels the card held: decoded,
#                        they hash the same as the raw frames), stamped with
#                        the wall clock as each frame arrives; 15 times smaller
#                        than the frames themselves
#   vramcap-STAMP.times  each frame's time, by vramcap's own clock
#   vramcap-STAMP.info   the size, the rates, the game, the cores
#   vramcap-STAMP.mp4    to watch
# RAW=1 keeps the frames themselves as well (vramcap-STAMP.raw, 3 MB a frame at
# 1024x768, 1 GB a minute of a busy screen), for glass.py; slides and
# encoders decode the .mkv when there is no .raw.
# OPTS go to vramcap record: -r X,Y,W,H  -s STEP  -j THREADS  -R (real-time).
# ENCODER_THREADS (4) sets how many cores the live encode may use.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
# shellcheck disable=SC1090,SC1091  # lab.sh and a recording's .info are found at run time
# shellcheck disable=SC2154  # the .info sets w, rows, step, frames, fps and the rest
# shellcheck disable=SC1007,SC2209  # "a= b=" empties both; team=test is the word
# shellcheck disable=SC2012  # ls is what a person reads here
set -u   # not -e: a probe that fails is a result, and the script goes on
. "${LAB:-$HOME/copal-lab}/lab.sh"
lab_tee "$0" "$@"
if [ "$(id -u)" != 0 ]; then
    if [ ! -x "$LAB/vramcap" ] || [ "$LAB/vramcap.c" -nt "$LAB/vramcap" ]; then
        step "Build vramcap"
        why "a C loop of streaming loads, on as many threads as help: as fast as the bus allows"
        run "cc -O2 -msse4.1 -pthread -Wall -o $LAB/vramcap $LAB/vramcap.c && ls -l $LAB/vramcap"
        [ -x "$LAB/vramcap" ] || exit 1
    fi
    case "${1:-}" in
        slides|encoders|team-test) ;;      # no card: they run as you, below
        *) exec doas env LAB="$LAB" LAB_TEED="$LAB_TEED" XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/xdg-runtime-$(id -u)}" \
               ENCODER_THREADS="${ENCODER_THREADS:-4}" TREADCORE_ZOOM="${TREADCORE_ZOOM:-}" \
               CLIENTS="${CLIENTS:-}" TEAM_SIZES="${TEAM_SIZES:-}" MODE="${MODE:-}" SCALE="${SCALE:-}" LP_THREADS="${LP_THREADS:-}" READERS="${READERS:-}" RAW="${RAW:-}" sh "$0" "$@" ;;
    esac
fi
owner=${DOAS_USER:-$(id -un)}
ohome=$(getent passwd "$owner" | cut -d: -f6)
et=${ENCODER_THREADS:-4}

# BASE as printed: logs/vramcap-STAMP now, /tmp/vramcap-STAMP before 5 December
# 18:30; a bare stamp, or a path ending .mkv or .info, finds the same.
base_of() {
    b=${1%.info}; b=${b%.mkv}; b=${b%.raw}
    for c in "$b" "$LOGS/$(basename "$b")" "$LOGS/vramcap-$b" "/tmp/$(basename "$b")"; do
        [ -s "$c.info" ] && { echo "$c"; return; }
    done
    echo "$b"
}
# The lossless video of a BASE: beside it, or in logs/ for one whose files are in /tmp.
mkv_of() { if [ -s "$1.mkv" ]; then echo "$1.mkv"; else echo "$LOGS/$(basename "$1").mkv"; fi; }
slides() {
    base=$(base_of "$1")
    [ -s "$base.info" ] || { echo "no $base.info: give the BASE a recording printed, logs/vramcap-STAMP"; exit 1; }
    . "$base.info"
    dir=$base-slides
    step "One PNG a frame"
    why "the raw frames as pictures; skipped rows repeated to restore the height"
    mkdir -p "$dir"
    if [ -s "$base.raw" ]; then src="-f rawvideo -pixel_format bgr0 -video_size ${w}x${rows} -i $base.raw"; else src="-i $(mkv_of "$base") -fps_mode passthrough"; fi
    run "ffmpeg -hide_banner -loglevel error $src -vf scale=${w}:$((rows * step)):flags=neighbor -start_number 1 $dir/%06d.png && ls $dir | wc -l"
    step "The slideshow: each picture for as long as it was on the screen"
    why "ffconcat gives every picture its own duration, from the next frame's time in .times; a held frame lasts until the screen changed. framerate 1000 gives each picture a millisecond clock (the default, 25, rounds every time to 40 ms); no B-frames, or the MP4 says it is shorter than it is"
    awk -v total="$seconds" 'BEGIN { print "ffconcat version 1.0" }
        { t[NR] = $1 / 1000 }
        END { for (i = 1; i <= NR; i++) {
                  d = (i < NR ? t[i + 1] : total) - t[i]; if (d < 0.001) d = 0.001
                  printf "file %06d.png\noption framerate 1000\nduration %.3f\n", i, d }
              if (NR) printf "file %06d.png\noption framerate 1000\n", NR }' "$base.times" > "$dir/slides.ffconcat"
    run "head -8 $dir/slides.ffconcat"
    run "ffmpeg -hide_banner -loglevel error -f concat -safe 0 -i $dir/slides.ffconcat -fps_mode vfr -c:v libx264 -preset veryfast -crf 18 -bf 0 -pix_fmt yuv420p -threads $et -y $base-slides.mp4 && ls -l $base-slides.mp4"
    note "pictures: $dir/   list: $dir/slides.ffconcat   video: $base-slides.mp4"
}

encoders() {
    base=$(base_of "$1")
    [ -s "$base.info" ] || { echo "no $base.info: give the BASE a recording printed, logs/vramcap-STAMP"; exit 1; }
    . "$base.info"
    dir=$base-enc
    mkdir -p "$dir"
    frames_raw=$base.raw
    if [ ! -s "$frames_raw" ]; then
        frames_raw=$dir/frames.raw
        run "ffmpeg -hide_banner -loglevel error -i $(mkv_of "$base") -fps_mode passthrough -f rawvideo -pix_fmt bgr0 -y $frames_raw"
    fi
    raw=$(stat -c %s "$frames_raw")
    step "The same $frames frames through each encoder, $et threads"
    why "a screen is mostly still: an encoder that codes only what changed between frames (H.264, AV1, VP9, QuickTime RLE) should beat one that codes every frame whole (FFV1, Ut Video)"
    printf '    %-38s %9s %8s %9s\n' encoder MB "x raw" "frames/s"
    in="-f rawvideo -pixel_format bgr0 -video_size ${w}x${rows} -framerate $fps -i $frames_raw"
    while IFS='|' read -r name ext args; do
        [ -n "$name" ] || continue
        t0=$(date +%s%N)
        # shellcheck disable=SC2086
        if ffmpeg -nostdin -hide_banner -loglevel error $in $args -threads "$et" -y "$dir/$name.$ext" 2>"$dir/$name.err"; then
            t1=$(date +%s%N)
            sz=$(stat -c %s "$dir/$name.$ext")
            awk -v n="$name" -v s="$sz" -v r="$raw" -v f="$frames" -v ns=$((t1 - t0)) \
                'BEGIN { printf "    %-38s %9.2f %8.0f %9.1f\n", n, s / 1e6, r / s, f / (ns / 1e9) }'
        else
            printf '    %-38s failed: %s\n' "$name" "$(head -1 "$dir/$name.err")"
        fi
    done <<'EOF'
x264rgb lossless ultrafast|mkv|-c:v libx264rgb -preset ultrafast -qp 0
x264rgb lossless veryfast|mkv|-c:v libx264rgb -preset veryfast -qp 0
qtrle lossless (changed lines)|mov|-c:v qtrle
ffv1 lossless (every frame whole)|mkv|-c:v ffv1 -level 3 -slices 16 -g 1
utvideo lossless (every frame whole)|mkv|-c:v utvideo
x264 crf 18 4:2:0 (to watch)|mp4|-c:v libx264 -preset veryfast -crf 18 -bf 0 -pix_fmt yuv420p
x264 crf 18 stillimage|mp4|-c:v libx264 -preset veryfast -tune stillimage -crf 18 -bf 0 -pix_fmt yuv420p
svt-av1 screen content (scm=1)|mkv|-c:v libsvtav1 -preset 10 -crf 30 -svtav1-params scm=1 -pix_fmt yuv420p
vp9 screen content realtime|webm|-c:v libvpx-vp9 -deadline realtime -cpu-used 8 -tune-content screen -row-mt 1 -crf 32 -b:v 0 -pix_fmt yuv420p
EOF
    [ "$frames_raw" = "$dir/frames.raw" ] && rm -f "$frames_raw"
    note "raw: $((raw / 1000000)) MB, $frames frames of ${w}x${rows}; the encodes are in $dir/"
}

if [ "${1:-}" = slides ]; then
    slides "${2:?08-vramcap.sh slides logs/vramcap-STAMP}"
    exit 0
fi
if [ "${1:-}" = encoders ]; then
    encoders "${2:?08-vramcap.sh encoders logs/vramcap-STAMP}"
    exit 0
fi

if [ "${1:-}" = bench ]; then
    step "How fast can the card's memory be read?"
    why "every read crosses PCI to the BMC: an uncached load fetches 4 bytes a transaction, a streaming load from the write-combining mapping up to 64; more threads keep more reads in flight, if the bridge lets them"
    run "$LAB/vramcap bench"
    exit 0
fi

game=0 team=0
if [ "${1:-}" = treadcore ]; then
    game=1
    shift
    secs=${1:-90}
elif [ "${1:-}" = team ] || [ "${1:-}" = team-test ]; then
    [ "$1" = team-test ] && team=test || team=1
    game=1
    shift
    secs=${1:-120}
else
    secs=${1:-20}
fi
[ $# -gt 0 ] && shift
# What is left: vramcap's options, then after -- the game's flags.
vopts= gflags= side=v
for a in "$@"; do
    if [ "$side" = v ] && [ "$a" = -- ]; then side=g; continue; fi
    if [ "$side" = v ]; then vopts="$vopts $a"; else gflags="$gflags $a"; fi
done
# shellcheck disable=SC2086
set -- $vopts
# team: the recorder reads with READERS threads (1) unless -j says otherwise,
# so the cores go to the windows.
if [ "$team" = 1 ]; then
    case " $* " in *" -j "*) ;; *) set -- "$@" -j "${READERS:-1}" ;; esac
fi
gflags=${gflags# }
[ -n "$gflags" ] || gflags="--map europe"
stamp=$(date +%Y%m%d-%H%M%S)
out=$LOGS/vramcap-$stamp
mkv=$LOGS/vramcap-$stamp.mkv
mp4=$LOGS/vramcap-$stamp.mp4

# ---- several windows, one team, networked (treadcore's make quad, scripts/quad.sh) ----
# N windows (CLIENTS, 6) meet in a LAN lobby over loopback, elect a host among
# themselves and play one match. The host seats the network players first, so
# --team-sizes N,a,b puts every window on team 0, the bots on the other two.
# Each window is on the autopilot, and each autopilot leads its team as a
# bots' leader does (goal.rs): six commanders of one side. Tiled COLS x ROWS,
# floated and placed by hyprctl, as quad.sh does under Hyprland.
# The desktop as it was before the match: the monitor's rule and Hyprland's
# effects. Hyprland takes a monitor rule on the next frame it draws, so the
# pointer moves (a frame) until it has.
screen_back() {
    for kv in ${fx_back:-}; do hyprctl keyword "${kv%%=*}" "${kv#*=}" >/dev/null; done
    fx_back=
    [ -n "${back_rule:-}" ] || return 0
    hyprctl keyword monitor "$back_rule" >/dev/null
    _k=0
    while [ $_k -lt 30 ]; do
        hyprctl dispatch movecursor $((300 + _k * 7)) 300 >/dev/null
        sleep 0.3
        read -r mname sw sh mhz msc rl rt rr rb <<EOF
$(mon)
EOF
        if awk -v a="$msc" -v b="$back_scale" 'BEGIN { exit !(a - b < 0.01 && b - a < 0.01) }' && [ "${sw}x${sh}" = "$back_mode" ]; then
            break
        fi
        _k=$((_k + 1))
    done
    hyprctl dispatch movecursor 4000 4000 >/dev/null
    back_rule=
}
# Every window of a team match, by its identity file (pids can be missed).
team_down() { pkill -f "identity /tmp/treadcore-team-" 2>/dev/null; }

team_up() {
    n=${CLIENTS:-6}
    left=$((16 - n))
    # Bots fill the seats the windows leave, on two teams of their own; with
    # no seats left, the windows are three teams: half, a quarter, a quarter.
    if [ "$left" -le 0 ]; then dflt=$((n / 2)),$((n / 4)),$((n - n / 2 - n / 4)); else dflt=$n,$(( (left + 1) / 2 )),$(( left / 2 )); fi
    sizes=${TEAM_SIZES:-$dflt}
    # llvmpipe draws each window on as many threads as the machine has (24 on
    # bosporus); many windows want few each.
    lp=${LP_THREADS:-}
    [ -z "$lp" ] && [ "$n" -gt 6 ] && lp=2
    tc=$ohome/code/treadcore/target/release/treadcore
    [ -x "$tc" ] || { echo "no $tc: build it first (cd ~/code/treadcore && make build)"; exit 1; }
    hypr_env
    # The focused monitor: its name, mode, and the room a bar reserves.
    mon() { hyprctl monitors -j | python3 -c 'import json,sys
m=[m for m in json.load(sys.stdin) if m.get("focused")][0]
r=(m.get("reserved") or [0, 0, 0, 0]) + [0, 0, 0, 0]
print(m["name"], m["width"], m["height"], "%.0f" % m["refreshRate"], "%g" % m.get("scale", 1), *r[:4])'; }
    read -r mname sw sh mhz msc rl rt rr rb <<EOF
$(mon)
EOF
    back_rule=
    # MODE: another mode the monitor offers. SCALE: Hyprland's scale for the
    # monitor; below 1 the desktop is laid out on more room than the screen
    # has (0.5: 2048x1536 on a 1024x768 screen) and drawn smaller, so an app
    # that takes the compositor's fractional scale (winit, so treadcore)
    # draws its text and panels at that fraction: pixel halving.
    if { [ -n "${MODE:-}" ] && [ "$MODE" != "${sw}x${sh}" ]; } || { [ -n "${SCALE:-}" ] && [ "$SCALE" != "$msc" ]; }; then
        step "The screen for the match: ${MODE:-${sw}x${sh}} at scale ${SCALE:-$msc}"
        why "put back after the match: $mname ${sw}x${sh}@$mhz scale $msc"
        back_rule="$mname,${sw}x${sh}@$mhz,0x0,$msc" back_scale=$msc back_mode=${sw}x${sh}
        run "hyprctl keyword monitor $mname,${MODE:-${sw}x${sh}@$mhz},0x0,${SCALE:-$msc}"
        # Hyprland applies a monitor rule on the next frame it draws
        # (Renderer.cpp), and a still desktop draws none: move the pointer,
        # which draws one, until the mode and scale have arrived.
        want=${SCALE:-$msc} k=0
        while :; do
            hyprctl dispatch movecursor $((200 + k * 7)) 200 >/dev/null
            sleep 0.3
            read -r mname sw sh mhz msc rl rt rr rb <<EOF
$(mon)
EOF
            if awk -v a="$msc" -v b="$want" 'BEGIN { exit !(a - b < 0.01 && b - a < 0.01) }' \
               && { [ -z "${MODE:-}" ] || [ "${MODE%%@*}" = "${sw}x${sh}" ]; }; then
                break
            fi
            k=$((k + 1))
            [ $k -ge 30 ] && { note "Hyprland did not take it in 9 s"; break; }
        done
        note "now ${sw}x${sh} at scale $msc"
    fi
    # Hyprland places windows in logical pixels: the mode divided by the scale.
    lw=$(awk -v a="$sw" -v s="$msc" 'BEGIN { printf "%d", a / s + 0.5 }')
    lh=$(awk -v a="$sh" -v s="$msc" 'BEGIN { printf "%d", a / s + 0.5 }')
    export VRAMCAP_GEOM="${sw}x${sh}"
    cols=1; while [ $((cols * cols)) -lt "$n" ]; do cols=$((cols + 1)); done
    rows=$(( (n + cols - 1) / cols ))
    # The grid fills what the bar leaves; the bar is recorded, the windows under it are not hidden.
    gx=$rl gy=$rt
    cw=$(( (lw - rl - rr) / cols )) ch=$(( (lh - rt - rb) / rows ))
    gid=team-$stamp seed=$(date +%s)
    # Hyprland's own effects off for the match (it composites on the CPU as
    # well); screen_back puts them back.
    fx_back=
    for o in animations:enabled decoration:blur:enabled decoration:shadow:enabled; do
        v=$(hyprctl getoption "$o" 2>/dev/null | sed -n 's/^int: //p')
        if [ -n "$v" ] && [ "$v" != 0 ]; then
            hyprctl keyword "$o" 0 >/dev/null && fx_back="$fx_back $o=$v"
        fi
    done
    [ -n "$fx_back" ] && note "off for the match:$fx_back"
    pre=$(sed -n 's/^PRELOAD=//p' "$ohome/code/treadcore/build/config.env" 2>/dev/null)
    # Who is on which team: the host seats the windows first, in team order.
    teams=$(echo "$sizes" | awk -F, -v n="$n" '{ for (t = 1; t <= NF; t++) { w = $t + 0 < n ? $t + 0 : n; n -= w; b = $t - w
        printf "%steam %d %s", (t > 1 ? ", " : ""), t - 1, (w ? w " window" (w > 1 ? "s" : "") : "") (w && b ? " + " : "") (b ? b " bot" (b > 1 ? "s" : "") : "") } }')
    wteams=$(echo "$sizes" | awk -F, -v n="$n" '{ for (t = 1; t <= NF && n > 0; t++) { k++; n -= $t } print k + 0 }')
    if [ "$wteams" = 1 ]; then onwhat="one team"; else onwhat="$wteams teams"; fi
    step "$n windows, $onwhat, networked: --team-sizes $sizes $gflags"
    why "a LAN lobby over loopback elects a host; the host seats the windows first, in team order: $teams; ${cols}x${rows} on the ${sw}x${sh} screen (${lw}x${lh} logical at scale $msc), ${cw}x${ch} each"
    for i in $(seq 1 "$n"); do
        c=$(( (i - 1) % cols )) r=$(( (i - 1) / cols ))
        args="--lan --name screen$i --game $gid --want $n --players 16 --team-sizes $sizes --seed $seed --peer 127.0.0.1:47296"
        args="$args --identity /tmp/treadcore-team-$i.id --window $((gx + c * cw)),$((gy + r * ch)),$cw,$ch --autopilot --mute --seconds $((secs + 90)) $gflags"
        # Each window opens floating in its own cell (never tiled into a sliver),
        # at nice 10: Hyprland, at 0, composites first and hands each window
        # its buffers back in time; a window that waits too long for one panics
        # (Bevy: "Couldn't get swap chain texture").
        hyprctl dispatch exec "[float; size $cw $ch; move $((gx + c * cw)) $((gy + r * ch))] env ${pre:+LD_PRELOAD=$pre }${lp:+LP_NUM_THREADS=$lp }${TREADCORE_ZOOM:+TREADCORE_ZOOM=$TREADCORE_ZOOM }RUST_LOG=info nice -n 10 $tc $args >$LOGS/team-$stamp-screen$i.log 2>&1" >/dev/null
        echo "    screen$i -> logs/team-$stamp-screen$i.log"
        # The first alone, so it holds the port the rest seed from (quad.sh);
        # then the rest close behind: each lobby looks for the others for 8 s
        # from its own start, and one that starts later than that plays alone
        # (1 s apart, 16 windows made three matches).
        if [ "$i" = 1 ]; then sleep 1.5; else sleep 0.3; fi
    done
    tpids=
    for i in $(seq 1 "$n"); do
        p= k=0
        while [ -z "$p" ] && [ $k -lt 60 ]; do
            for q in $(pgrep -x treadcore); do
                tr '\0' ' ' < "/proc/$q/cmdline" 2>/dev/null | grep -q "treadcore-team-$i.id" && p=$q
            done
            k=$((k + 1))
            [ -z "$p" ] && sleep 0.5
        done
        [ -n "$p" ] || echo "    screen$i did not start: see logs/team-$stamp-screen$i.log"
        tpids="$tpids $p"
    done
    trap 'team_down; screen_back' EXIT INT TERM
    i=0
    for p in $tpids; do
        c=$((i % cols)) r=$((i / cols))
        i=$((i + 1))
        k=0
        until hyprctl clients -j 2>/dev/null | python3 -c "import json,sys; sys.exit(0 if any(c['pid']==$p for c in json.load(sys.stdin)) else 1)"; do
            k=$((k + 1))
            [ $k -gt 120 ] && break
            sleep 0.5
        done
        hyprctl dispatch setfloating "pid:$p" >/dev/null
        hyprctl dispatch resizewindowpixel "exact $cw $ch,pid:$p" >/dev/null
        hyprctl dispatch movewindowpixel "exact $((gx + c * cw)) $((gy + r * ch)),pid:$p" >/dev/null
    done
    note "$n windows placed; waiting for the lobby to seat them"
    k=0
    while :; do
        got=$(cat "$LOGS"/team-"$stamp"-screen*.log 2>/dev/null | grep -acE 'hosting for [0-9]+ peer|welcomed as player [0-9]+')
        [ "${got:-0}" -ge "$n" ] && break
        k=$((k + 1))
        [ $k -gt 120 ] && { echo "    the lobby did not seat them all in 60 s (${got:-0} of $n)"; break; }
        sleep 0.5
    done
    for i in $(seq 1 "$n"); do
        printf '    screen%s: %s\n' "$i" "$(grep -ahoE 'hosting for [0-9]+ peer\(s\)|welcomed as player [0-9]+' "$LOGS/team-$stamp-screen$i.log" | sed 's/\x1b\[[0-9;]*m//g' | head -1)"
    done
    run "hyprctl dispatch movecursor 4000 4000"
    sleep 4      # the world arrives, the match begins
    # The cores each kind of process uses, every 10 s, while the match runs.
    sh "$LAB/cores.sh" "$secs" 10 > "$LOGS/team-$stamp-cores.txt" 2>/dev/null &
    cpid=$!
}
cores_report() {
    [ -n "${cpid:-}" ] || return 0
    kill "$cpid" 2>/dev/null
    cpid=
    step "The cores, every 10 s (logs/team-$stamp-cores.txt)"
    why "one core is a hardware thread kept busy; the recorder's readers count in full, a load from PCI stalls its core"
    sed 's/^/    /' "$LOGS/team-$stamp-cores.txt"
}

if [ "$team" = test ]; then
    team_up
    sleep "${secs:-20}"
    cores_report
    # grim draws the logical desktop; times the scale, it is the screen's own pixels.
    WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-1} grim -s "$msc" "$LOGS/team-$stamp.png" && note "screenshot: logs/team-$stamp.png"
    team_down && note "the windows closed"
    screen_back
    trap - EXIT INT TERM
    exit 0
fi

if [ "$team" = 1 ]; then
    team_up
elif [ "$game" = 1 ]; then
    hypr_env
    tc=$ohome/code/treadcore/target/release/treadcore
    [ -x "$tc" ] || { echo "no $tc: build it first (cd ~/code/treadcore && make build)"; exit 1; }
    step "treadcore on autopilot, $secs s: $gflags"
    why "a busy screen: the map scrolls under the tank and shots fly -- the hardest case for the reader and the encoder"
    # Hyprland starts it, so it runs as you, on your desktop, not as root.
    # The match runs a little longer than the recording, so it is still on
    # when the recording ends.
    zoom=${TREADCORE_ZOOM:+env TREADCORE_ZOOM=$TREADCORE_ZOOM }
    # A game left open from before is not this one: this one is the newest
    # treadcore process, and it is closed when the recording ends (the game
    # keeps its window open after its match).
    before=$(pgrep -f "$tc --solo" | tr '\n' ' ')
    wins() { hyprctl clients 2>/dev/null | grep -c 'class: org.treadcore.treadcore'; }
    nwin=$(wins)
    run "hyprctl dispatch exec '$zoom$tc --solo --autopilot --seconds $((secs + 30)) --mute $gflags'"
    gpid= k=0
    while [ -z "$gpid" ] || [ "$(wins)" -le "$nwin" ]; do
        k=$((k + 1))
        [ $k -gt 120 ] && { echo "    treadcore opened no window in 60 s"; exit 1; }
        sleep 0.5
        for p in $(pgrep -f "$tc --solo"); do
            case " $before " in *" $p "*) ;; *) gpid=$p ;; esac
        done
    done
    trap 'kill "$gpid" 2>/dev/null' EXIT INT TERM
    run "hyprctl dispatch focuswindow pid:$gpid"
    run "hyprctl dispatch fullscreen 0"
    # The pointer is drawn into the picture: out of the way, in the corner.
    run "hyprctl dispatch movecursor 4000 4000"
    sleep 3      # the lobby, then the match
fi

# The size of each frame on the pipe: the plane, or -r's region rounded to
# whole 64-byte lines, every -s'th row -- as vramcap reads it.
geom=${VRAMCAP_GEOM:-$(cat /sys/class/drm/card*-*/modes 2>/dev/null | head -1)}
pw=${geom%x*} ph=${geom#*x} pst=1 prev=
for a in "$@"; do
    case $prev in
        -r) pw=$(echo "$a" | cut -d, -f3) ph=$(echo "$a" | cut -d, -f4) ;;
        -s) pst=$a ;;
    esac
    prev=$a
done
geom=$(( (pw + 15) / 16 * 16 ))x$(( (ph + pst - 1) / pst ))
# The frames themselves only when asked (RAW=1): the .mkv holds the same
# pixels at a fifteenth of the size. A busy screen changes about 3 times a
# second, and each change is the whole screen.
if [ -n "${RAW:-}" ] && [ "$RAW" != 0 ]; then
    need=$(( secs * 3 * pw * ph * 4 / 1048576 ))
    room=$(df -m "$LOGS" | awk 'NR == 2 { print $4 }')
    if [ "${room:-0}" -lt $((need + 1024)) ]; then
        set -- "$@" -N
        note "no .raw after all: $LOGS has $room MB free, the frames would want about $need MB"
    else
        note "the frames as well: $out.raw, about $need MB"
    fi
else
    set -- "$@" -N
fi
step "Record $secs s from VRAM: a live lossless encode"
why "changed frames only, through a pipe into lossless H.264 RGB stamped to the millisecond as the frames arrive (-framerate 1000 is its clock, not a rate), on $et cores; each frame's time and the run's facts beside it"
echo "$ vramcap record -t $secs -c -o $out -p $* | ffmpeg ... $mkv"
"$LAB/vramcap" record -t "$secs" -c -o "$out" -p "$@" 2>"$out.err" |
    nice -n 5 ffmpeg -hide_banner -loglevel error -use_wallclock_as_timestamps 1 \
        -f rawvideo -framerate 1000 -pixel_format bgr0 -video_size "$geom" -i pipe:0 \
        -fps_mode passthrough -c:v libx264rgb -preset ultrafast -qp 0 -threads "$et" -y "$mkv" 2>&1 | sed 's/^/    /'
sed 's/^/    /' "$out.err"
cores_report
[ -s "$out.info" ] || exit 1
if [ "$team" = 1 ]; then
    printf 'game="%s"\nzoom=%s\nscreens=%s\ngridcols=%s\ngridrows=%s\ngrid="%s %s %s %s"\nscale=%s\nlp_threads=%s\n' "--lan --autopilot --team-sizes $sizes $gflags" \
        "${TREADCORE_ZOOM:-0.7}" "$n" "$cols" "$rows" "$gx" "$gy" "$cw" "$ch" "$msc" "${lp:-all}" >> "$out.info"
    [ -s "$LOGS/team-$stamp-cores.txt" ] && awk 'NR > 1 { b += $3 + 0; t += $4; v += $6; h += $7; f += $8; c += $9; o += $10; k++ }
        END { if (k) printf "cores_busy=%.1f\ncores_treadcore=%.1f\ncores_vramcap=%.1f\ncores_hyprland=%.1f\ncores_ffmpeg=%.1f\ncores_census=%.1f\ncores_other=%.1f\n", b/k, t/k, v/k, h/k, f/k, c/k, o/k }' \
        "$LOGS/team-$stamp-cores.txt" >> "$out.info"
    team_down && note "the $n windows closed"
    screen_back && note "the screen as it was: ${back_mode:-unchanged}, Hyprland's effects back"
elif [ "$game" = 1 ]; then
    printf 'game="%s"\nzoom=%s\n' "--solo --autopilot $gflags" "${TREADCORE_ZOOM:-0.7}" >> "$out.info"
    kill "$gpid" 2>/dev/null && note "the game closed (pid $gpid)"
fi
. "$out.info"
note "read $read frames ($read_fps a second, $threads thread(s), $mbps MB/s), wrote $frames that changed"
ls -l "$mkv" | sed 's/^/    /'

step "An MP4 to watch"
why "the lossless stream re-encoded small, its frame times kept (no B-frames: with them an MP4 of a variable frame rate reports itself short)"
run "ffmpeg -hide_banner -loglevel error -i $mkv -fps_mode passthrough -c:v libx264 -preset veryfast -crf 18 -bf 0 -pix_fmt yuv420p -threads $et -y $mp4 && ls -l $mp4"
chown "$owner" "$out".* "$mkv" "$mp4" 2>/dev/null
note "watch: $mp4   (lossless: $mkv)"
if [ -s "$out.raw" ]; then note "frames: $out.raw; times and facts: $out.times .info; slideshow: 08-vramcap.sh slides $out"; else note "times and facts: $out.times .info; slideshow: 08-vramcap.sh slides $out"; fi
