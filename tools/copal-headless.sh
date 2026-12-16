#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson
#
#  copal-headless.sh -- a card for a board with no monitor and no keyboard.
#
#   tools/copal-headless.sh /Volumes/COPALBOOT           ssh only: the board
#                             starts, takes an address, lets this Mac's key in
#                             as root, and waits to be told to install
#   tools/copal-headless.sh /Volumes/COPALBOOT --auto    the whole install, by
#                             itself, from the first power-on to the last reboot
#       --board BOARD   the only kind of board it may install: pi4, pi5, ...
#       --macs LIST     the only boards, by MAC address; or 'auto': the first
#                       board it starts on, and never another
#       --level LEVEL   server, console (the default), medium or full
#       --name NAME     the machine's name; else one is drawn from the card's
#                       waters.txt, skipping names this Mac has met
#   tools/copal-headless.sh --show [BOARD]    answers.txt as such a card would
#                             use it, secrets withheld, and what the card will do
#   tools/copal-headless.sh --watch NAME      follow the install from here
#       --user USER     the admin user, once root is closed (default: user)
#
# Paul, 16 December 2026: "I should be able to format an SD card which is set
# with an answers file and set to fully automate the [install], with no keyboard
# or mouse ... But it also only should run on destination hardware."
#
# WHAT IT CHANGES ON THE CARD. Small files on the boot partition, nothing
# else, and each one it replaces is kept in copal-headless-backup/ first:
#
#   copal-first.apkovl.tar.gz   the starter overlay copal-prep.sh wrote, with
#                               these added: the name, DHCP on eth0, openssh
#                               (in the Pi payload's own apks, so no network is
#                               needed for it), this Mac's public key for root,
#                               and the copal-headless service
#   answers.txt                 the name, and for --auto the COPAL_FLEET_AUTO,
#                               COPAL_LEVEL and COPAL_TARGET_* lines
#   copal-init.sh               only for --auto, and only when the card's is
#                               older than this mode
#   copal-profile, copal-headless    the level, and the marker the service wants
#
# It never partitions, formats or erases, and refuses a folder that is not a
# Copal boot partition or a card that has already been installed.
#
# THE GATE, in the service's script below: the board's model AND its MAC. It is
# asked at every start, before anything is written. A refusal changes nothing,
# says why in copal.log on the boot partition, and leaves ssh up.
#
# WHO CAN GET IN. Before setup root has an empty password; sshd is told keys
# only, so that is worth nothing over the network. The key is the one already
# on the card in authorized_keys. Stage 6 closes root over ssh and opens the
# admin user with the same key, and after the last reboot the service takes
# root's key and itself away.
set -eu

die()  { printf 'error: %s\n' "$*" >&2; exit 1; }
info() { printf '==> %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }

HERE=$(cd "$(dirname "$0")/.." && pwd)
MNT=''; NAME=''; LEVEL=''; AUTO=0; BOARD=''; MACS=''; WATCH=''; WUSER=user; MODE=card
while [ $# -gt 0 ]; do
    case "$1" in
        --name)  NAME=${2:-};  [ -n "$NAME" ]  || die "--name needs a name"; shift 2 ;;
        --level) LEVEL=${2:-}; [ -n "$LEVEL" ] || die "--level needs a level"; shift 2 ;;
        --board) BOARD=${2:-}; [ -n "$BOARD" ] || die "--board needs a board"; shift 2 ;;
        --macs)  MACS=${2:-};  [ -n "$MACS" ]  || die "--macs needs addresses, or auto"; shift 2 ;;
        --auto)  AUTO=1; shift ;;
        --check) MODE=check; AUTO=1; shift ;;
        --show)  MODE=show; AUTO=1; shift; case "${1:-}" in ''|-*) ;; *) BOARD=$1; shift ;; esac ;;
        --watch) WATCH=${2:-}; [ -n "$WATCH" ] || die "--watch needs the machine's name"; shift 2 ;;
        --user)  WUSER=${2:-user}; shift 2 ;;
        -h|--help) sed -n '5,56p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*)      die "unknown option '$1' (see --help)" ;;
        *)       [ -z "$MNT" ] || die "one card at a time"; MNT=$1; shift ;;
    esac
done
answer() {  # <file> <variable>
    sed -n "s/^$2=[\"']\{0,1\}\(.*\)/\1/p" "$1" 2>/dev/null | sed "s/[\"']\{0,1\}[[:space:]]*\$//" | head -1
}
check_target() {  # BOARD, MACS and LEVEL, or the reason they will not do
    case "$LEVEL" in server|console|medium|full) ;; *) die "level '$LEVEL': server, console, medium or full. Nothing was changed." ;; esac
    [ "$AUTO" = 1 ] || return 0
    case "$BOARD" in
        zero2|pi3|pi4|cm4|pi5|vm) ;;
        '') die "which board is it for? COPAL_TARGET_BOARD, or --board pi4. Nothing was changed." ;;
        *)  die "board '$BOARD': zero2, pi3, pi4, cm4, pi5 or vm. Nothing was changed." ;;
    esac
    MACS=$(printf '%s' "$MACS" | tr 'A-F,' 'a-f ' | tr -s ' ')
    [ "$MACS" = auto ] && return 0
    [ -n "$MACS" ] || die "no MAC address, and not 'auto'. Nothing was changed."
    for _m in $MACS; do
        printf '%s\n' "$_m" | grep -qE '^([0-9a-f]{2}:){5}[0-9a-f]{2}$' || die "'$_m' is not a MAC address like e4:5f:01:12:34:56. Nothing was changed."
    done
}
# What such a card does, said to the person about to make one.
dire() {
    _who="the FIRST $BOARD it is started in, and no other after that"
    [ "$MACS" = auto ] || _who="a $BOARD whose MAC address is one of: $MACS"
    cat <<MSG

  ######################################################################
  #   THIS CARD INSTALLS BY ITSELF. IT WILL ASK NOBODY ANYTHING.       #
  ######################################################################

    Put it in a board, give it a network and power, and it erases its own
    second partition, installs Copal there, and restarts, twice, with no
    question, no warning and no way to say no but pulling the plug.

    It will do that to: $_who.
    Any other board is refused and nothing is written.
    It writes to no disk but the card itself.

    DO NOT leave it lying about unlabeled, and do not put it in a machine
    to see what is on it. Writing it ERASES the card you choose, all of it.

MSG
}

if [ "$MODE" != card ]; then
    ANS=${COPAL_ANSWERS:-$HERE/answers.txt}
    if [ "$MODE" = show ]; then
        [ -f "$ANS" ] || die "no answers.txt yet. Run: make answers"
        [ -n "$BOARD" ] || BOARD=$(answer "$ANS" COPAL_TARGET_BOARD)
        [ -n "$MACS" ]  || MACS=$(answer "$ANS" COPAL_TARGET_MACS)
        [ -n "$LEVEL" ] || LEVEL=$(answer "$ANS" COPAL_LEVEL)
    fi
    : "${MACS:=auto}" "${LEVEL:=console}"
    check_target
    [ "$MODE" = show ] || exit 0
    info "the answers this card will use ($ANS), secrets withheld:"
    for _k in USER HOSTNAME TIMEZONE KEYMAP SSH_KEY SSH_PASSWORD_LOGIN GIT_NAME GIT_EMAIL GIT_REPOS FLEET; do
        printf '    %-26s %s\n' "COPAL_$_k" "$(answer "$ANS" "COPAL_$_k")"
    done
    for _k in ROOT_PW_HASH FLEET_TOKEN FLEET_PSK FLEET_REMOTE_PASSWORD; do
        _v=$(answer "$ANS" "COPAL_$_k"); printf '    %-26s %s\n' "COPAL_$_k" "${_v:+<set, withheld>}"
    done
    printf '    %-26s %s\n' COPAL_FLEET_AUTO 1 COPAL_LEVEL "$LEVEL" COPAL_TARGET_BOARD "$BOARD" COPAL_TARGET_MACS "$MACS" COPAL_TARGET_DISK sd
    [ -n "$(answer "$ANS" COPAL_ROOT_PW_HASH)" ] || die "no root password hash: run 'make answers' first."
    dire
    exit 0
fi

# ------------------------------------------------------------------ watch ---
# Follows copal.log through the reboot in the middle: root until stage 6
# closes it, the admin user from then on.
if [ -n "$WATCH" ]; then
    # shellcheck disable=SC2016  # expanded on the machine
    REMOTE='f=""; for d in /boot /media/*; do [ -f "$d/copal-init.sh" ] && { f=$d; break; }; done
        fs=$(awk "\$2 == \"/\" { t = \$3 } END { print t }" /proc/mounts)
        if [ "$fs" != tmpfs ] && [ ! -f "$f/copal-auto" ]; then echo "COPAL-HEADLESS-DONE $(hostname)"; exit 0; fi
        echo "--- $(hostname), as $(id -un): $f/copal.log ---"
        tail -n 15 -F "$f/copal.log" 2>/dev/null & t=$!
        while kill -0 $t 2>/dev/null; do sleep 5; [ "$fs" = tmpfs ] || [ -f "$f/copal-auto" ] || { kill $t; echo "COPAL-HEADLESS-DONE $(hostname)"; exit 0; }; done'
    info "looking for $WATCH (Ctrl-C stops watching; the install goes on)"
    OUT=$(mktemp) || exit 1
    trap 'rm -f "$OUT"' EXIT
    while :; do
        for _t in "root@$WATCH.lan" "$WUSER@$WATCH.lan" "root@$WATCH" "$WUSER@$WATCH"; do
            # shellcheck disable=SC2086  # COPAL_SSH_OPTS is words on purpose
            ssh -o ConnectTimeout=5 -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no \
                -o StrictHostKeyChecking=accept-new -o ServerAliveInterval=10 -o LogLevel=ERROR \
                ${COPAL_SSH_OPTS:-} "$_t" "$REMOTE" 2>/dev/null | tee "$OUT" || true
            if grep -q '^COPAL-HEADLESS-DONE' "$OUT"; then
                info "the install has finished. Log in:  ssh $WUSER@$WATCH.lan"; exit 0
            fi
        done
        sleep 5
    done
fi

# ----------------------------------------------------------- is it a card ---
[ -n "$MNT" ] || die "which card? e.g.  $0 /Volumes/COPALBOOT   (see --help)"
[ -d "$MNT" ] || die "$MNT is not there. Is the card in, and mounted?"
MNT=$(cd "$MNT" && pwd -P)
for _f in answers.txt copal-init.sh copal-first.apkovl.tar.gz cmdline.txt; do
    [ -f "$MNT/$_f" ] || {
        # A PC or VM card has grub in place of the Pi's cmdline.txt.
        [ "$_f" = cmdline.txt ] && [ -f "$MNT/boot/grub/grub.cfg" ] && continue
        die "$MNT has no $_f: not a Copal boot partition as 'make sd-BOARD' leaves it. Nothing was changed."
    }
done
grep -q 'generated by copal-prep.sh' "$MNT/answers.txt" || die "$MNT/answers.txt was not written by copal-prep.sh. Nothing was changed."
[ ! -e "$MNT/copal-auto" ] && [ ! -e "$MNT/copal-installed" ] || die "an install has already begun on this card. Nothing was changed."
for _f in "$MNT"/*.apkovl.tar.gz; do
    case "$_f" in */copal-first.apkovl.tar.gz|*/._*) ;; *) die "this card holds a set-up machine (${_f##*/}). Nothing was changed." ;; esac
done
[ -f "$MNT/authorized_keys" ] || die "no authorized_keys on the card: with no screen and no key there is no way in. Nothing was changed."
grep -q 'PRIVATE KEY' "$MNT/authorized_keys" && die "authorized_keys holds a PRIVATE key. Nothing was changed."
grep -qE '^(ssh-(ed25519|rsa)|ecdsa-sha2-|sk-)' "$MNT/authorized_keys" || die "authorized_keys holds no public key. Nothing was changed."
# setup-alpine asks for a root password, for ever, when the card has none.
grep -qE "^COPAL_ROOT_PW_HASH=['\"]?\\\$[^\$]+\\\$" "$MNT/answers.txt" \
    || die "answers.txt has no root password (COPAL_ROOT_PW_HASH), and nobody could type one. Run 'make answers', then write the card again. Nothing was changed."

[ "$(answer "$MNT/answers.txt" COPAL_FLEET_AUTO)" = 1 ] && AUTO=1
[ -n "$BOARD" ] || BOARD=$(answer "$MNT/answers.txt" COPAL_TARGET_BOARD)
[ -n "$MACS" ]  || MACS=$(answer "$MNT/answers.txt" COPAL_TARGET_MACS)
[ -n "$LEVEL" ] || LEVEL=$(answer "$MNT/answers.txt" COPAL_LEVEL)
: "${MACS:=auto}" "${LEVEL:=console}"
check_target
case "$AUTO:$BOARD:$([ -f "$MNT/config.txt" ] && echo pi)" in
    1:vm:pi|1:pi*:|1:cm4:|1:zero2:) die "this card was not written for a '$BOARD'. Nothing was changed." ;;
esac

# ------------------------------------------------------------------- name ---
OLD=$(sed -n 's/^HOSTNAMEOPTS="-n \(.*\)"$/\1/p' "$MNT/answers.txt" | head -1)
[ -n "$OLD" ] || die "answers.txt has no HOSTNAMEOPTS. Nothing was changed."
known() {  # has this Mac met a machine of that name?
    grep -qE "(^|[, ])$1([., ]|$)" "$HOME/.ssh/known_hosts" "$HOME/.ssh/config" 2>/dev/null && return 0
    command -v dscacheutil >/dev/null 2>&1 && [ -n "$(dscacheutil -q host -a name "$1.lan" 2>/dev/null)" ]
}
if [ -z "$NAME" ] && [ "$OLD" = COPAL_RANDOM_WATER ]; then
    [ -s "$MNT/waters.txt" ] || die "no waters.txt on the card to draw a name from: give one with --name"
    _n=0
    while [ "$_n" -lt 50 ]; do
        _n=$((_n + 1))
        _r=$(od -An -N4 -tu4 /dev/urandom | tr -d ' ')
        NAME=$(awk -v r="$_r" '{ a[NR] = $1 } END { print a[(r % NR) + 1] }' "$MNT/waters.txt")
        known "$NAME" || break
        NAME=''
    done
    [ -n "$NAME" ] || die "could not draw an unused name: give one with --name"
fi
[ -n "$NAME" ] || NAME=$OLD
case "$NAME" in *[!a-z0-9-]*|-*|*-|'') die "'$NAME' is not a host name: small letters, digits and hyphens" ;; esac

# ---------------------------------------------------------------- overlay ---
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
R="$TMP/root"; mkdir -p "$R"
tar -xzf "$MNT/copal-first.apkovl.tar.gz" -C "$R" || die "cannot read the starter overlay. Nothing was changed."
# Without this file the machine boots with no drivers and no network: see
# copal-prep.sh, where the starter is written.
[ -e "$R/etc/.default_boot_services" ] || die "the starter overlay is not the one copal-prep.sh writes. Nothing was changed."
mkdir -p "$R/etc/network" "$R/etc/apk" "$R/etc/ssh/sshd_config.d" "$R/etc/copal" "$R/etc/init.d" \
    "$R/etc/runlevels/boot" "$R/etc/runlevels/default" "$R/root/.ssh"
printf '%s\n' "$NAME" > "$R/etc/hostname"
printf 'auto lo\niface lo inet loopback\n\nauto eth0\niface eth0 inet dhcp\n    hostname %s\n' "$NAME" > "$R/etc/network/interfaces"
# The initramfs installs what 'world' names, from the card's own apks.
printf 'alpine-base\nopenssh\n' > "$R/etc/apk/world"
cat > "$R/etc/ssh/sshd_config.d/10-copal-headless.conf" <<'SSHD'
# Copal, installing without a screen: keys only. Root has no password yet.
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
PermitRootLogin prohibit-password
SSHD
cp "$MNT/authorized_keys" "$R/root/.ssh/authorized_keys"
ln -sf /etc/init.d/networking     "$R/etc/runlevels/boot/networking"
ln -sf /etc/init.d/sshd           "$R/etc/runlevels/default/sshd"
ln -sf /etc/init.d/copal-headless "$R/etc/runlevels/default/copal-headless"

# lbu keeps /etc but not /etc/init.d, so stage 1's commit would leave the
# service behind and nothing would carry on after stage 3's reboot.
mkdir -p "$R/etc/apk/protected_paths.d"
printf '+etc/init.d/copal-headless\n+root/.ssh\n' > "$R/etc/apk/protected_paths.d/copal-headless.list"

cat > "$R/etc/init.d/copal-headless" <<'SERVICE'
#!/sbin/openrc-run
# Copal: the install with no screen. tools/copal-headless.sh put this here; it
# takes itself away at the first boot after the install has finished.
description="Copal's install, started and resumed without a login"
depend() {
    need localmount
    after networking sshd chronyd modloop
}
start() {
    ebegin "Copal: the install without a screen"
    # Not start-stop-daemon: its work done, it would be listed as "crashed".
    setsid /bin/sh /etc/copal/headless < /dev/null > /dev/null 2>&1 &
    eend 0
}
# Nothing to stop: stopping this must not stop an install.
stop() { return 0; }
SERVICE

cat > "$R/etc/copal/headless" <<'RUNNER'
#!/bin/sh
# Copal: the install with nobody there. Run at every start by the copal-headless
# service until the install has finished. By hand, over ssh:
#     setsid sh /etc/copal/headless go >/dev/null 2>&1 &
# 'go' starts a card that waits to be told, and forgets the tries counted so far.
# One at a time: setup-alpine, in stage 1, starts every service of the default
# runlevel, this one again among them.
_pid=$(cat /run/copal-headless.pid 2>/dev/null)
if [ -n "$_pid" ] && [ "$_pid" != "$$" ] && grep -q copal/headless "/proc/$_pid/cmdline" 2>/dev/null; then
    echo "copal-headless: running already (process $_pid)"; exit 0
fi
echo "$$" > /run/copal-headless.pid
exec >> /var/log/copal-headless.log 2>&1
CB=''
say() {  # also in copal.log on the card, which any computer can read
    echo "$(date '+%F %T') $*"
    [ -z "$CB" ] || echo "$(date '+%F %T') copal-headless: $*" >> "$CB/copal.log"
}
answer() { sed -n "s/^$1=[\"']\{0,1\}\(.*\)/\1/p" "$CB/answers.txt" | sed "s/[\"']\{0,1\}[[:space:]]*\$//" | head -1; }
disk_of() { for c in /sys/block/*/"$1"; do [ -e "$c" ] && { c=${c%/*}; echo "${c##*/}"; return; }; done; }

# The card this machine started from. On a Pi that is an SD slot and nothing
# else: a Copal stick in a USB port is not it.
for d in /boot /media/*; do
    [ -f "$d/copal-headless" ] && [ -f "$d/copal-init.sh" ] && [ -f "$d/answers.txt" ] || continue
    dev=$(awk -v m="$d" '$2 == m { d = $1 } END { print d }' /proc/mounts); dev=${dev#/dev/}
    [ -n "$dev" ] || continue
    [ -f "$d/config.txt" ] && case "$dev" in mmcblk*) ;; *) continue ;; esac
    CB=$d; DISK=$(disk_of "$dev"); break
done
[ -n "$CB" ] || { say "no Copal card with a copal-headless marker: nothing to do"; exit 0; }
mount -o remount,rw "$CB"
ROOTFS=$(awk '$2 == "/" { t = $3 } END { print t }' /proc/mounts)
TRIES="$CB/copal-headless-tries"
AUTO=0; [ "$(answer COPAL_FLEET_AUTO)" = 1 ] && AUTO=1

# --- finished: root is on the card and the install's own state file is gone ---
if [ "$ROOTFS" != tmpfs ] && [ ! -f "$CB/copal-auto" ]; then
    # Root's key goes only when the admin user's way in is there.
    if grep -q '^AllowUsers' /etc/ssh/sshd_config 2>/dev/null && ls /home/*/.ssh/authorized_keys >/dev/null 2>&1; then
        say "the install has finished: taking root's key and this service away"
        cmp -s /root/.ssh/authorized_keys "$CB/authorized_keys" && rm -f /root/.ssh/authorized_keys
        rm -f /etc/ssh/sshd_config.d/10-copal-headless.conf /etc/runlevels/default/copal-headless \
            /etc/init.d/copal-headless /etc/apk/protected_paths.d/copal-headless.list
        sed -i "s/^COPAL_FLEET_AUTO=.*/COPAL_FLEET_AUTO='done'/" "$CB/answers.txt"
        rm -rf "$CB/copal-headless" "$TRIES" "$CB/copal-headless-backup"
        sync
        rc-service sshd reload
        rm -f /etc/copal/headless
    else
        say "the install is over, but the admin user cannot log in by key yet: leaving root's key"
    fi
    exit 0
fi

# --- the gate ---------------------------------------------------------------
refuse() { say "REFUSED: $*. Nothing was installed or erased. ssh stays up, by key."; sync; exit 1; }
# The addresses of the machine's own ports; a bridge or a tunnel has no device.
macs_here() { for i in /sys/class/net/*; do [ -e "$i/device" ] && cat "$i/address"; done 2>/dev/null; }
gate() {
    board=$(answer COPAL_TARGET_BOARD); want=$(answer COPAL_TARGET_MACS | tr 'A-F,' 'a-f ')
    [ "$(answer COPAL_TARGET_DISK)" = sd ] || refuse "COPAL_TARGET_DISK is not 'sd'"
    model=$(cat /proc/device-tree/model 2>/dev/null | tr -d '\0')
    serial=$(cat /proc/device-tree/serial-number 2>/dev/null | tr -d '\0')
    [ -n "$model" ] || model=$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)
    case "$board:$model" in
        "pi4:Raspberry Pi 4 Model B"*)           ;;
        "cm4:Raspberry Pi Compute Module 4"*)    ;;
        "pi5:Raspberry Pi 5 Model B"*)           ;;
        "pi3:Raspberry Pi 3 Model "*)            ;;
        "zero2:Raspberry Pi Zero 2 W"*)          ;;
        "vm:QEMU"*)                              ;;
        *) refuse "this card is for a '$board', and this board is '${model:-of no known model}'" ;;
    esac
    n=0; while [ -z "$(macs_here)" ] && [ "$n" -lt 30 ]; do n=$((n + 1)); sleep 1; done
    here=$(macs_here | tr '\n' ' ' | sed 's/ $//')
    [ -n "$here" ] || refuse "this board shows no network port, so no MAC address to know it by"
    if [ "$want" = auto ]; then
        if [ -s "$CB/copal-bound" ]; then
            mac=$(sed -n 's/^MAC=//p' "$CB/copal-bound"); was=$(sed -n 's/^SERIAL=//p' "$CB/copal-bound")
            case " $here " in *" $mac "*) ;; *) refuse "this card belongs to the board with MAC $mac, and this one has $here" ;; esac
            [ "$was" = "$serial" ] || refuse "this card belongs to the board with serial '$was', and this one is '$serial'"
        fi
    elif [ -n "$want" ]; then
        ok=0; for m in $want; do case " $here " in *" $m "*) ok=1 ;; esac; done
        [ "$ok" = 1 ] || refuse "this board's MAC ($here) is not one this card was written for ($want)"
    else
        refuse "COPAL_TARGET_MACS names no board, and is not 'auto'"
    fi
    # Root goes on the card's own second partition, so there must be one, and
    # the card must be a card: a soldered eMMC says MMC here.
    case "$DISK" in *[0-9]) p2=${DISK}p2 ;; *) p2=${DISK}2 ;; esac
    [ -b "/dev/$p2" ] || refuse "the card ($DISK) has no second partition"
    [ "$board" = vm ] || [ "$(cat "/sys/block/$DISK/device/type" 2>/dev/null)" = SD ] || refuse "$DISK is not an SD card"
    if [ "$want" = auto ] && [ ! -s "$CB/copal-bound" ]; then
        printf 'MAC=%s\nSERIAL=%s\nMODEL=%s\n' "${here%% *}" "$serial" "$model" > "$CB/copal-bound"; sync
        say "bound to this board: $model, MAC ${here%% *}, serial ${serial:-none}"
    fi
    say "the gate is passed: $model, $here; root goes on /dev/$p2"
}
if [ "$AUTO" = 1 ]; then
    gate
elif [ "${1:-}" != go ] && [ ! -f "$CB/copal-auto" ]; then
    say "waiting to be told: sh /etc/copal/headless go"; exit 0
fi
[ "${1:-}" = go ] && rm -f "$TRIES"

# --- the install, begun or carried on ----------------------------------------
# With SSH_CONNECTION set setup-alpine spares the network, and leaves the new
# name for the next boot. Nobody's session hangs on this one.
unset SSH_CONNECTION SSH_CLIENT SSH_TTY
HOME=/root; USER=root; TERM=dumb; COPAL_TUI=0; COPAL_BOOT_DIR=$CB
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export HOME USER TERM COPAL_TUI COPAL_BOOT_DIR PATH
cd /
while :; do
    # The install carries on past a stage that failed, so begun without a
    # network it would run to its end having done nothing. Wait for one.
    n=0
    until wget -q -T 10 -O /dev/null http://dl-cdn.alpinelinux.org/alpine/MIRRORS.txt; do
        [ $((n % 30)) = 0 ] && say "no network yet: waiting for one (is the cable in?)"
        n=$((n + 1))
        ip route | grep -q '^default' || { ifdown -f eth0; ifup eth0; } >/dev/null 2>&1
        sleep 10
    done
    # A stage is marked done before it runs, so the one a power cut broke off
    # would be passed over. Until root is on the card everything starts again
    # from stage 1; after that, the stage with a beginning and no end does.
    # (Stage 3 never has an end: it restarts the machine from inside itself.)
    at=1
    if [ "$ROOTFS" = tmpfs ]; then
        [ -f "$CB/copal-auto" ] && { say "stage 3 never finished: starting again from stage 1"; rm -f "$CB/copal-auto"; }
        rm -f "$CB/copal-timings"
    else
        at=$(awk '$1 == "START" { s = $2 } $1 == "END" && $2 == s { s = "" } END { print s }' "$CB/copal-timings" 2>/dev/null)
        if [ -n "$at" ] && [ "$at" != 3 ]; then
            say "stage $at was broken off: doing it again"
            awk -v s="$at" '/^DONE=/ { n = split(substr($0, 6), a, " "); o = "DONE="; for (i = 1; i <= n; i++) if (a[i] != s) o = o " " a[i]; print o; next } { print }' \
                "$CB/copal-auto" > /tmp/copal-auto.new && cat /tmp/copal-auto.new > "$CB/copal-auto"
        fi
        at=${at:-between}
    fi
    # Three tries at one place and ten in all, then stop: never for ever.
    if [ "$(grep -cx "$at" "$TRIES" 2>/dev/null)" -ge 3 ] 2>/dev/null || [ "$(grep -c . "$TRIES" 2>/dev/null)" -ge 10 ] 2>/dev/null; then
        say "STOPPED: $(grep -c . "$TRIES") tries, the last at '$at', and the install has not finished. The reason is above in this log. To try again: sh /etc/copal/headless go"
        sync; exit 1
    fi
    echo "$at" >> "$TRIES"; sync
    say "try $(grep -c . "$TRIES"): copal-init.sh --auto, from $at"
    # No terminal: every question takes the automatic answer, and root stays on
    # the card, because a whole disk is only ever given up by somebody typing.
    setsid sh "$CB/copal-init.sh" --auto < /dev/null && exit 0
    mount -o remount,rw "$CB" 2>/dev/null
    say "copal-init.sh stopped before its end; trying again in a minute"
    sleep 60
done
RUNNER

chmod 0755 "$R/etc/init.d/copal-headless" "$R/etc/copal/headless" "$R/root" "$R/etc" "$R"/etc/*/
chmod 0700 "$R/root" "$R/root/.ssh"
chmod 0600 "$R/root/.ssh/authorized_keys"
if tar --version 2>/dev/null | grep -q 'GNU tar'; then _own='--owner=0 --group=0 --numeric-owner'; else _own='--uid 0 --gid 0'; fi
# shellcheck disable=SC2086  # two or three words, on purpose
COPYFILE_DISABLE=1 tar -czf "$TMP/new.tar.gz" $_own --exclude '._*' -C "$R" etc root || die "could not make the overlay. Nothing was changed."
tar -tzf "$TMP/new.tar.gz" | grep -q '^etc/\.default_boot_services$' || die "the new overlay is incomplete. Nothing was changed."

# ------------------------------------------------------------------ write ---
B="$MNT/copal-headless-backup"
if [ ! -d "$B" ]; then   # a second run must not back up the first run's work
    mkdir "$B"
    cp "$MNT/copal-first.apkovl.tar.gz" "$B/starter-overlay.bak"
    cp "$MNT/answers.txt" "$B/answers.txt"
fi
sed -e "s/COPAL_RANDOM_WATER/$NAME/g" -e "s/^HOSTNAMEOPTS=.*/HOSTNAMEOPTS=\"-n $NAME\"/" \
    -e "s/^\( *hostname \)$OLD\$/\1$NAME/" \
    -e '/^COPAL_AUTO=/d; /^COPAL_FLEET_AUTO=/d; /^COPAL_LEVEL=/d; /^COPAL_TARGET_/d; /^# Installs itself:/d' \
    "$MNT/answers.txt" > "$TMP/answers.txt"
# Without COPAL_AUTO stage 1 stops to ask for a git identity and repositories.
printf "COPAL_AUTO='1'\n" >> "$TMP/answers.txt"
if [ "$AUTO" = 1 ]; then
    printf "# Installs itself: only on this board, and only on this card. See tools/copal-headless.sh.\nCOPAL_FLEET_AUTO='1'\nCOPAL_LEVEL='%s'\nCOPAL_TARGET_BOARD='%s'\nCOPAL_TARGET_MACS='%s'\nCOPAL_TARGET_DISK='sd'\n" \
        "$LEVEL" "$BOARD" "$MACS" >> "$TMP/answers.txt"
    # The installer on the card must know this mode: one written before it did
    # would look at the other disks, and could be left half committed.
    if ! grep -q '^fleet_auto()' "$MNT/copal-init.sh"; then
        sed -n "/^cat > \"\\\$MNT\/copal-init.sh\" <<'COPALINIT'\$/,/^COPALINIT\$/p" "$HERE/copal-prep.sh" 2>/dev/null | sed '1d;$d' > "$TMP/init.sh"
        grep -q '^fleet_auto()' "$TMP/init.sh" && sh -n "$TMP/init.sh" \
            || die "the installer on this card is older than --auto, and $HERE/copal-prep.sh has no newer one. Nothing on the card was changed but a backup folder."
        [ -f "$B/copal-init.sh" ] || cp "$MNT/copal-init.sh" "$B/copal-init.sh"
        cp "$TMP/init.sh" "$MNT/copal-init.sh"
        info "the card's copal-init.sh was older than this mode: replaced, the old one is in copal-headless-backup/"
    fi
fi
cp "$TMP/answers.txt" "$MNT/answers.txt"
cp "$TMP/new.tar.gz" "$MNT/copal-first.apkovl.tar.gz"
printf '%s\n' "$LEVEL" > "$MNT/copal-profile"
printf 'name=%s\n' "$NAME" > "$MNT/copal-headless"
rm -f "$MNT/copal-headless-tries" "$MNT/copal-bound"
# macOS leaves a ._ file beside each file it writes on FAT; not on this card.
for _f in copal-first.apkovl.tar.gz answers.txt copal-profile copal-headless copal-headless-backup \
    copal-headless-backup/answers.txt copal-headless-backup/starter-overlay.bak \
    copal-init.sh copal-headless-backup/copal-init.sh; do
    rm -f "$MNT/$(dirname "$_f")/._${_f##*/}"
done
sync
cmp -s "$TMP/new.tar.gz" "$MNT/copal-first.apkovl.tar.gz" || die "the overlay did not read back as written: take the card out, put it in, and run this again"

info "this card is $NAME, level $LEVEL, for $(awk '{ print $1, $NF; exit }' "$MNT/authorized_keys")"
if [ "$AUTO" = 1 ]; then
    dire
    info "label the card: $NAME, $BOARD, INSTALLS ITSELF. Then card, network cable, power."
else
    info "put it in, then the network cable, then the power. Start the install with:"
    info "    ssh root@$NAME.lan 'setsid sh /etc/copal/headless go >/dev/null 2>&1 &'"
fi
info "watch it from this Mac:   $HERE/tools/copal-headless.sh --watch $NAME"
