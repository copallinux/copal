# lab.sh -- sourced by every script in ~/copal-lab. POSIX sh (ash, dash, bash).
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
#
# What it gives the scripts:
#   lab_tee "$0" "$@"   run the calling script again with stdout and stderr
#                       through tee into ~/copal-lab/logs/NAME-STAMP.log, and
#                       point logs/NAME.latest.log at it. Prompts still read
#                       the terminal, so a script can ask and log the answer.
#   step / why / run    print the command before its output, indented, so a
#                       log reads as a lab notebook: intention, command, result.
#   hypr_env            find the running Hyprland from anywhere (its own
#                       terminal, a tty, or ssh): HPID, HLOG and hyprctl's
#                       HYPRLAND_INSTANCE_SIGNATURE.

# shellcheck shell=sh
# shellcheck disable=SC2010,SC2012  # the names are Hyprland's own, and the newest is wanted
# shellcheck disable=SC2125  # the ? is the answer of nobody, not a glob
LAB=${LAB:-$HOME/copal-lab}
LOGS=$LAB/logs

lab_tee() {
    [ -n "${LAB_TEED:-}" ] && return 0
    mkdir -p "$LOGS"
    _self=$1; shift
    _name=$(basename "$_self" .sh)
    _log=$LOGS/$_name-$(date +%Y%m%d-%H%M%S).log
    LAB_TEED=$_log; export LAB_TEED
    {
        printf '### %s %s\n' "$_name" "$*"
        printf '### %s on %s as %s, tty %s\n' "$(date '+%Y-%m-%d %H:%M:%S %Z')" \
            "$(hostname)" "$(id -un)" "$(tty -s 2>/dev/null && tty || echo none)"
        sh "$_self" "$@"
        printf '### exit %s\n' "$?"
    } 2>&1 | tee "$_log"
    ln -sf "${_log##*/}" "$LOGS/$_name.latest.log"
    printf '\n(log kept in %s)\n' "$_log"
    exit 0
}

step() { printf '\n=== %s\n' "$*"; }
why()  { printf '    why: %s\n' "$*"; }
# run 'command line' -- show it, run it under sh -c, indent what it prints.
run()  { printf '$ %s\n' "$1"; sh -c "$1" 2>&1 | sed 's/^/    /'; }
note() { printf '    -> %s\n' "$*"; }

hypr_env() {
    : "${XDG_RUNTIME_DIR:=/tmp/xdg-runtime-$(id -u)}"
    export XDG_RUNTIME_DIR
    if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] \
       || [ ! -d "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE" ]; then
        HYPRLAND_INSTANCE_SIGNATURE=$(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -1)
    fi
    export HYPRLAND_INSTANCE_SIGNATURE
    if [ -z "${WAYLAND_DISPLAY:-}" ]; then
        WAYLAND_DISPLAY=$(cd "$XDG_RUNTIME_DIR" 2>/dev/null && ls -d wayland-* 2>/dev/null | grep -v '\.lock$' | head -1)
        export WAYLAND_DISPLAY
    fi
    HLOG=$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log
    HPID=$(pgrep -x Hyprland | head -1)
}

# Hyprland's CPU so far, in clock ticks: utime + stime, fields 14 and 15 of
# /proc/PID/stat. The command name (field 2) has no spaces for Hyprland.
hypr_ticks() { awk '{ print $14 + $15 }' "/proc/$HPID/stat" 2>/dev/null || echo 0; }

# How many times a message stands in the Hyprland log so far.
# (grep -c prints 0 AND exits 1 when nothing matches, so no "|| echo 0" here.)
hlog_count() { _c=$(grep -c -- "$1" "$HLOG" 2>/dev/null); echo "${_c:-0}"; }

# ask_tty VAR 'prompt' 'allowed|values' -- ask the person at the terminal.
# Lines pasted ahead of time are waiting on the terminal and would be read as
# the answer (5 December: a pasted "03-fix.sh apply" became a rating), so drop
# them first and say what was dropped.
ask_tty() {
    _var=$1 _prompt=$2 _ok=$3
    [ -r /dev/tty ] && [ -w /dev/tty ] || { eval "$_var=?"; return 0; }
    _junk=$(timeout 0.3 cat /dev/tty 2>/dev/null)
    if [ -n "$_junk" ]; then
        printf '    (dropped what was pasted ahead -- run it again afterwards:)\n'
        printf '%s\n' "$_junk" | sed 's/^/        /'
    fi
    while :; do
        printf '    %s ' "$_prompt"
        IFS= read -r _ans </dev/tty || { _ans=?; break; }
        [ -z "$_ok" ] && break
        case "|$_ok|" in *"|$_ans|"*) break ;; esac
        printf '    please answer one of: %s\n' "$(echo "$_ok" | tr '|' ' ')"
    done
    eval "$_var=\$_ans"
}
