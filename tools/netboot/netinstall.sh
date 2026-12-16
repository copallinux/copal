#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson
#
#  netinstall.sh -- runs on a Raspberry Pi 4 that started from the network, and
#  fills its SD card as a Copal card. copal-netboot.sh puts it in the overlay
#  the boot server serves, as /etc/copal/netinstall.
#
#     netinstall key     before sshd: the host key a marked card carries
#     netinstall run     the work, in the background
#     netinstall take    over ssh, from the Mac: the private half, on stdin
#
# IT WRITES TO ONE DISK: an SD card in the Pi's own slot. Not eMMC, not USB, not
# NVMe. And only when that card is one of these:
#
#   blank      the first 16 MiB and the last 1 MiB are all zeros, or all ones
#   approved   a partition on it holds the file copal-erase-approved, naming
#              this board's MAC address (copal-netboot.sh mark)
#   ours       this script began it and was cut off: the approval is carried in
#              sector 8 until the card is whole
#
# Anything else is refused, said, and left as it was.
#
# The private half (the answers with the password hash, the fleet's secrets) is
# not on the server, because anyone on the network can read what it serves. This
# waits for it to arrive over ssh.
RUN=/run/copal-netinstall; mkdir -p "$RUN"; chmod 700 "$RUN"
LOG=/var/log/copal-netinstall.log
MNT=$RUN/card
BOOT_MIB=4096                        # copal-prep.sh's BOOT_SIZE
DISKID=0x4c504f43                    # "COPL": the table this script writes
WORDS='COPAL ERASE APPROVED'
SERVER=$(sed -n 's|.*apkovl=\(http://[^/ ]*\)/.*|\1|p' /proc/cmdline)
[ -f /etc/copal/netinstall.conf ] && . /etc/copal/netinstall.conf
: "${BOARD:=pi4}"

say()   { echo "$(date '+%F %T') $*" >> "$LOG"; echo "copal-netinstall: $*" > /dev/console 2>/dev/null; }
# The server keeps no uploads. Asking it for a page that is not there leaves the
# words in its log, which is all a report needs.
state() {
    echo "$*" > "$RUN/state"; say "$*"
    [ -z "$SERVER" ] || wget -q -T 5 -O /dev/null "$SERVER/report/$(mac_here)/$(printf '%s' "$*" | tr ' ' '_' | tr -cd 'A-Za-z0-9_.:,-' | cut -c1-200)" 2>/dev/null
}
stop_here() { state "$*"; sync; exit 1; }
mac_here() { for i in /sys/class/net/*; do [ -e "$i/device" ] && { cat "$i/address"; return; }; done; }

# ------------------------------------------------------------- the one disk ---
CARD=''
find_card() {
    n=0
    while [ "$n" -lt 20 ]; do
        set --
        for b in /sys/block/mmcblk*; do
            case "${b##*/}" in *boot*|*rpmb*) continue ;; esac
            [ "$(cat "$b/device/type" 2>/dev/null)" = SD ] && set -- "$@" "${b##*/}"
        done
        [ $# -gt 0 ] && break
        n=$((n + 1)); sleep 1
    done
    [ $# -eq 1 ] || { WHY="$# SD cards in this board, and it takes exactly one"; return 1; }
    CARD=$1; SECTORS=$(cat "/sys/block/$CARD/size")
    [ "$(cat "/sys/block/$CARD/ro")" = 0 ] || { WHY="the card is write protected"; return 1; }
    [ "$SECTORS" -ge 13672448 ] || { WHY="the card is smaller than 7 GB"; return 1; }
}
only() { [ "$(tr -d "$1" | head -c 1 | wc -c)" -eq 0 ]; }
is_blank() {
    for c in '\000' '\377'; do
        dd if="/dev/$CARD" bs=1M count=16 2>/dev/null | only "$c" &&
            dd if="/dev/$CARD" bs=512 skip=$((SECTORS - 2048)) count=2048 2>/dev/null | only "$c" && return 0
    done
    return 1
}
look_at() { mkdir -p "$MNT"; mount -t vfat -o ro "$1" "$MNT" 2>/dev/null || mount -t exfat -o ro "$1" "$MNT" 2>/dev/null; }
names_us() { grep -qx "MAC=$(mac_here)" "$1" && head -1 "$1" | grep -qx "$WORDS"; }
gap() { dd if="/dev/$CARD" bs=512 skip=8 count=1 2>/dev/null | tr -d '\000'; }
diskid() { dd if="/dev/$CARD" bs=1 skip=440 count=4 2>/dev/null | od -An -tx1 | tr -d ' \n'; }
# Sets HOW (blank, approved, ours), or WHY and fails. Reads only.
may_erase() {
    HOW=''
    find_card || return 1
    if is_blank; then HOW=blank; return 0; fi
    other=''
    for p in "/dev/$CARD" /dev/"$CARD"p[0-9]*; do
        [ -b "$p" ] && look_at "$p" || continue
        if [ -f "$MNT/copal-erase-approved" ]; then
            if names_us "$MNT/copal-erase-approved"; then HOW=approved; else other=1; fi
            [ "$HOW" = approved ] && [ "${1:-}" = key ] && [ -s "$MNT/copal-erase-approved.key" ] &&
                install -m 600 "$MNT/copal-erase-approved.key" /etc/ssh/ssh_host_ed25519_key
        fi
        umount "$MNT"
        [ -z "$HOW" ] || return 0
    done
    if gap > "$RUN/gap"; names_us "$RUN/gap"; then
        case "$(diskid)" in
            00000000|434f504c)
                # Ours, unless somebody has put files of their own there since.
                look_at "/dev/${CARD}p1" || { HOW=ours; return 0; }
                if [ -f "$MNT/copal-unfinished" ] || [ -z "$(ls -A "$MNT")" ]; then HOW=ours; fi
                umount "$MNT"
                [ -z "$HOW" ] || return 0 ;;
        esac
    fi
    WHY="the card is not blank and not approved for erasing${other:+ on this board (its approval names another)}: $(blkid /dev/"$CARD" /dev/"$CARD"p* 2>/dev/null | sed 's/ UUID="[^"]*"//; s|/dev/||' | tr '\n"' ', ' | cut -c1-120)"
    return 1
}

# ------------------------------------------------------------------- verbs ---
case "${1:-}" in
key)
    may_erase key
    exit 0 ;;
take)
    case "$(cat "$RUN/state" 2>/dev/null)" in READY*) ;; *) echo "not ready: $(cat "$RUN/state" 2>/dev/null)"; exit 1 ;; esac
    umask 077
    cat > "$RUN/private.part" && tar -tf "$RUN/private.part" > "$RUN/list" 2>/dev/null || { echo "that did not arrive whole"; exit 1; }
    grep -qE '^/|(^|/)\.\.(/|$)' "$RUN/list" && { echo "that names files outside the card"; exit 1; }
    for f in answers.txt copal-first.apkovl.tar.gz copal-headless copal-card.sums; do
        grep -qE "^(\./)?$f\$" "$RUN/list" || { echo "that has no $f"; exit 1; }
    done
    tar -xOf "$RUN/private.part" ./answers.txt | grep -i "^COPAL_TARGET_MACS=" | tr 'A-F' 'a-f' | grep -q "$(mac_here)" ||
        { echo "that was written for another board: this one is $(mac_here)"; exit 1; }
    mv "$RUN/private.part" "$RUN/private.tar"
    echo "taken"; exit 0 ;;
run) ;;
*)  sed -n '5,28p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

MAC=$(mac_here)
model=$(tr -d '\0' < /proc/device-tree/model 2>/dev/null)
case "$BOARD:$model" in
    "pi4:Raspberry Pi 4 Model B"*|"cm4:Raspberry Pi Compute Module 4"*) ;;
    *) stop_here "REFUSED: this server fills cards for a $BOARD, and this board is ${model:-of no known model}" ;;
esac
may_erase || stop_here "REFUSED: $WHY. Nothing was written"
state "READY: $model, SD card $((SECTORS / 1953125)) GB, $HOW. Waiting for the private half from the Mac"
n=0
while [ ! -f "$RUN/private.tar" ]; do
    sleep 2; n=$((n + 1)); [ $((n % 150)) = 0 ] && state "READY: still waiting for the private half from the Mac"
done

# ------------------------------------------------------------------- write ---
# Asked again: the card may have been changed while it waited.
was=$CARD:$HOW:$SECTORS
may_erase || stop_here "REFUSED: $WHY. Nothing was written"
[ "$was" = "$CARD:$HOW:$SECTORS" ] || stop_here "REFUSED: the card was changed while this waited. Start the Pi again. Nothing was written"
D=/dev/$CARD
fail() { umount "$MNT" 2>/dev/null; rm -f "$RUN/private.tar"; stop_here "FAILED: $*. The card will not start; take the power away and give it back to try again"; }
state "WRITING"
# The approval goes into sector 8 before anything is erased, so that a power cut
# at any later moment leaves a card this may begin again.
{ printf '%s\nMAC=%s\n' "$WORDS" "$MAC"; dd if=/dev/zero bs=512 count=1 2>/dev/null; } | head -c 512 | dd of="$D" bs=512 seek=8 conv=notrunc,fsync 2>/dev/null || fail "the card cannot be written"
dd if=/dev/zero of="$D" bs=512 count=8 conv=notrunc,fsync 2>/dev/null || fail "the card cannot be written"
dd if=/dev/zero of="$D" bs=512 seek=9 count=2039 conv=notrunc,fsync 2>/dev/null
dd if=/dev/zero of="$D" bs=512 seek=$((SECTORS - 2048)) count=2048 conv=notrunc,fsync 2>/dev/null
end=$((2048 + BOOT_MIB * 2048))
for at in 2048 "$end"; do dd if=/dev/zero of="$D" bs=1M seek=$((at / 2048)) count=4 conv=notrunc,fsync 2>/dev/null; done
printf 'label: dos\nlabel-id: %s\nstart=2048, size=%s, type=c, bootable\nstart=%s, type=83\n' "$DISKID" $((BOOT_MIB * 2048)) "$end" |
    sfdisk --quiet --wipe never "$D" >> "$LOG" 2>&1 || fail "sfdisk could not partition the card"
n=0; while [ ! -b "${D}p2" ] && [ "$n" -lt 20 ]; do mdev -s; n=$((n + 1)); sleep 1; done
[ -b "${D}p1" ] && [ -b "${D}p2" ] || fail "the new partitions did not appear"
mkfs.vfat -n COPALBOOT "${D}p1" >> "$LOG" 2>&1 || fail "mkfs.vfat failed"
mount -t vfat -o rw "${D}p1" "$MNT" || fail "the new boot partition cannot be mounted"
: > "$MNT/copal-unfinished"; sync
# start4.elf travels in copal-last/ and goes into place at the very end: until
# then the Pi's bootloader finds nothing to start on this card.
wget -T 60 -O - "$SERVER/card.tar" 2>> "$LOG" | tar -x -o -f - -C "$MNT" 2>> "$LOG" || fail "the public half did not arrive whole"
tar -x -o -f "$RUN/private.tar" -C "$MNT" 2>> "$LOG" || fail "the private half could not be written"
umount "$MNT" || fail "the card would not let go"
sync; echo 3 > /proc/sys/vm/drop_caches
state "CHECKING"
mount -t vfat -o ro "${D}p1" "$MNT" || fail "the card cannot be read back"
# The sums came over ssh, so this also catches a public half that was tampered with.
( cd "$MNT" && sha256sum -c copal-card.sums ) > "$RUN/check" 2>&1 || { grep -v ': OK$' "$RUN/check" | head -5 >> "$LOG"; fail "files on the card are not what the Mac sent"; }
umount "$MNT"
dd if=/dev/zero of="$D" bs=512 seek=8 count=1 conv=notrunc,fsync 2>/dev/null || fail "the card cannot be written"
mount -t vfat -o rw "${D}p1" "$MNT" || fail "the card cannot be mounted to finish it"
mv "$MNT"/copal-last/* "$MNT/" && rmdir "$MNT/copal-last" && rm -f "$MNT/copal-unfinished" "$MNT/copal-card.sums" || fail "the last files could not be put in place"
umount "$MNT" || fail "the card would not let go"
sync; rm -f "$RUN/private.tar"
state "DONE: $(wc -l < "$RUN/check") files written and read back. Restarting from the card"
sleep 3
reboot
