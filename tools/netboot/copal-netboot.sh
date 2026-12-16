#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson
#
#  copal-netboot.sh -- the Mac's half of the Raspberry Pi 4 boot server.
#
#   copal-netboot.sh prepare            make the boot folder, from the Alpine
#                                       payload copal-prep.sh verifies, and split
#                                       it: what may be served, and what may not
#   copal-netboot.sh push USER@HOST     send what may be served to the server
#   copal-netboot.sh mark VOLUME MAC    approve ONE card, in this Mac, for erasing
#                                       by ONE board. For a card that is not blank,
#                                       which a new one from the shop is not
#   copal-netboot.sh hand USER@HOST [MAC ...]
#                                       wait for the listed boards to start from
#                                       the network, and give each its private half
#       --unproven                      also to a board that cannot prove who it is
#                                       (one whose card was blank, not marked)
#
# Root on the server is a person's: after 'push', that person runs
#   cd copal-netboot && doas sh copal-netboot-server.sh install
#   doas copal-netboot add MAC NAME
#   doas copal-netboot answers default answers.txt      (or: answers MAC FILE)
#
# WHAT IS PRIVATE. Every file on the card that is not the Alpine payload byte
# for byte, nor one of the few named in PUBLIC below. So a file nobody thought
# of is private. The public half is then searched for the secrets themselves.
#
# WHO GETS THE PRIVATE HALF. It goes over ssh, by key, to root on a board that
# is listed on the server. A marked card carries an ssh host key made for it
# here, so the Mac can tell that board from a machine pretending to be it. A
# blank card carries nothing: --unproven then sends the password hash and the
# fleet token to whatever answers with that hardware address.
set -euo pipefail
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }
info() { printf '==> %s\n' "$*"; }
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd)
HEADLESS=${COPAL_HEADLESS:-$REPO/tools/copal-headless.sh}
BUILDDIR=${BUILDDIR:-$REPO/build}; CACHEDIR=${CACHEDIR:-$BUILDDIR/cache}
N=$BUILDDIR/netboot                  # out/ is sent; card/ and hostkeys/ are not
BOARD=${NETBOOT_BOARD:-pi4}
PUBLIC='copal-init.sh waters.txt usercfg.txt copal-build copal-stick tools themes'
SSHO="-o BatchMode=yes -o ConnectTimeout=6 -o LogLevel=ERROR ${COPAL_SSH_OPTS:-}"
TMP=''; trap '[ -z "$TMP" ] || rm -rf "$TMP"' EXIT
tmp() { TMP=$(mktemp -d "${TMPDIR:-/tmp}/copal-netboot.XXXXXX"); chmod 700 "$TMP"; }
answer() { sed -n "s/^$1=[\"']\{0,1\}\(.*\)/\1/p" "$2" | sed "s/[\"']\{0,1\}[[:space:]]*\$//" | head -1; }
sums() { (cd "$1" && find . -type f ! -name copal-card.sums | LC_ALL=C sort | tr '\n' '\0' | xargs -0 shasum -a 256); }
packed() { COPYFILE_DISABLE=1 tar --no-xattrs --uid 0 --gid 0 -cf - -C "$1" .; }
mac_of() {
    MAC=$(printf '%s' "$1" | tr 'A-F-' 'a-f:')
    [[ $MAC =~ ^([0-9a-f]{2}:){5}[0-9a-f]{2}$ ]] || die "'$1' is not a hardware address like dc:a6:32:12:34:56"
}

# ---------------------------------------------------------------- prepare ---
prepare() {
    [ -f "$HEADLESS" ] || die "no $HEADLESS: the unattended card (copal-headless.sh) is needed first"
    grep -q -- '--auto' "$HEADLESS" || die "$HEADLESS is older than --auto"
    mkdir -p "$N"; chmod 700 "$N"; tmp
    local img="$N/card.img" dev p f pay sum
    info "writing a $BOARD card to an image file (no disk is touched)"
    BUILDDIR=$BUILDDIR CACHEDIR=$CACHEDIR IMAGE_SIZE=8g "$REPO/copal" build "$BOARD" --auto --out "$img" || die "the card image was not made"
    hdiutil attach -nomount -readonly "$img" >/dev/null
    dev=$(hdiutil info | awk -v f="$img" '/^image-path/{l=$0; sub(/^image-path[ \t]*:[ \t]*/,"",l); c=(l==f)} c&&/^\/dev\/disk[0-9]+[ \t]/{print $1; exit}')
    [ -n "$dev" ] || die "cannot find the image that was just attached"
    mkdir "$TMP/mnt"; rm -rf "$N/card"; mkdir -m 700 "$N/card"
    if diskutil mount readOnly -mountPoint "$TMP/mnt" "${dev}s1" >/dev/null; then
        COPYFILE_DISABLE=1 tar -cf - --exclude .fseventsd --exclude '.Spotlight*' --exclude .Trashes --exclude '._*' -C "$TMP/mnt" . | tar -xf - -C "$N/card" || true
    fi
    hdiutil detach "$dev" >/dev/null || hdiutil detach -force "$dev" >/dev/null
    rm -f "$img"       # it holds the password hash, and everything on it is in card/
    [ -f "$N/card/answers.txt" ] && [ -f "$N/card/start4.elf" ] || die "the image did not read back whole"

    info "checking the Alpine payload again, and splitting the card"
    sum=$(ls -t "$CACHEDIR"/alpine-rpi-"$(sed -n 's/^COPAL_ALPINE_VER="\(.*\)"/\1/p' "$N/card/copal-build")"-aarch64.tar.gz.sha256)
    (cd "$CACHEDIR" && shasum -a 256 -c "$sum" >/dev/null) || die "the Alpine payload in $CACHEDIR is not what Alpine published"
    pay=$TMP/payload; mkdir "$pay"; tar -xzf "${sum%.sha256}" -C "$pay"
    local out=$N/out.new pub=$TMP/pub
    rm -rf "$out"; mkdir -p "$out/files/boot" "$out/files/http" "$pub"
    (cd "$N/card" && find . -type f) | sed 's|^\./||' | while IFS= read -r f; do
        if cmp -s "$N/card/$f" "$pay/$f"; then :; else
            case " $PUBLIC " in *" ${f%%/*} "*) ;; *) continue ;; esac
        fi
        mkdir -p "$pub/$(dirname "$f")"; cp "$N/card/$f" "$pub/$f"
    done

    # The Pi asks for these by TFTP. The whole payload's kernel and device trees,
    # with a cmdline.txt the server writes when it knows its own address.
    cp "$pub"/{start4.elf,fixup4.dat,config.txt,usercfg.txt} "$pub"/bcm2711-*.dtb "$out/files/boot/"
    cp -R "$pub/overlays" "$out/files/boot/"
    mkdir "$out/files/boot/boot"; cp "$pub"/boot/{vmlinuz-rpi,initramfs-rpi} "$out/files/boot/boot/"
    # And these by HTTP.
    cp -R "$pub/apks" "$out/files/http/"; cp "$pub/boot/modloop-rpi" "$out/files/http/"
    mkdir "$pub/copal-last"; mv "$pub"/start*.elf "$pub/copal-last/"
    sums "$pub" > "$N/public.sums"
    packed "$pub" > "$out/files/http/card.tar"
    overlay "$out/files/http/netboot.apkovl.tar.gz"
    [ -z "${NETBOOT_CMDLINE_EXTRA:-}" ] || printf '%s\n' "$NETBOOT_CMDLINE_EXTRA" > "$out/files/cmdline.extra"
    cp "$HERE/copal-netboot-server.sh" "$HERE/netinstall.sh" "$out/"
    f=$(answer COPAL_LEVEL "$N/card/answers.txt")
    printf "# What to install on a board the server lists. Anyone on the network can read it.\nCOPAL_FLEET_AUTO='1'\nCOPAL_LEVEL='%s'\nCOPAL_HOSTNAME='random'\nCOPAL_TARGET_BOARD='%s'\nCOPAL_TARGET_MACS='auto'\nCOPAL_TARGET_DISK='sd'\n" "${f:-console}" "$BOARD" > "$out/answers.txt"

    info "searching what will be served for the secrets"
    mkdir "$TMP/ovl"; tar -xzf "$out/files/http/netboot.apkovl.tar.gz" -C "$TMP/ovl"
    for f in ROOT_PW_HASH FLEET_TOKEN FLEET_PSK FLEET_REMOTE_PASSWORD GIT_EMAIL MAIL_ADDRESS; do
        p=$(answer "COPAL_$f" "$N/card/answers.txt"); [ -n "$p" ] || continue
        # An address that is in the program itself is already published with it.
        case "$f" in GIT_EMAIL|MAIL_ADDRESS) grep -qF -- "$p" "$REPO/copal-prep.sh" && continue ;; esac
        if grep -rqF -- "$p" "$pub" "$TMP/ovl" "$out/files/boot"; then rm -rf "$out"; die "COPAL_$f is in a file that would be served. Nothing was made"; fi
    done
    if grep -rqE -- '-----BEGIN [A-Z ]*PRIVATE KEY' "$pub" "$TMP/ovl" "$out/files/boot"; then rm -rf "$out"; die "a private key is in a file that would be served. Nothing was made"; fi
    (cd "$out/files" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | tr '\n' '\0' | xargs -0 shasum -a 256 > "$TMP/s" && mv "$TMP/s" SHA256SUMS)
    rm -rf "$N/out"; mv "$out" "$N/out"
    info "to be served:    $N/out ($(du -sh "$N/out" | cut -f1 | tr -d ' '))"
    info "kept on the Mac: $(cd "$N/card" && find . -type f | sed 's|^\./||' | while read -r f; do [ -f "$pub/$f" ] || [ -f "$pub/copal-last/$f" ] || printf '%s ' "$f"; done)"
}

# The overlay the netbooted Pi runs: copal-headless.sh's own, for its network,
# sshd and key, with the service that fills a card in place of the one that
# installs a system.
overlay() {
    local c=$TMP/c r=$TMP/r
    cp -R "$N/card" "$c"; mkdir "$r"
    "$HEADLESS" "$c" --name copal-netboot --level console >/dev/null || die "copal-headless.sh could not make the overlay"
    tar -xzf "$c/copal-first.apkovl.tar.gz" -C "$r"
    [ -e "$r/etc/init.d/copal-headless" ] && [ -f "$r/root/.ssh/authorized_keys" ] || die "copal-headless.sh's overlay is not the one this knows"
    rm -f "$r/etc/init.d/copal-headless" "$r/etc/runlevels/default/copal-headless" "$r/etc/copal/headless" "$r/etc/profile.d/copal-setup.sh"
    # The key is public; the name of its owner, after it, need not be.
    awk '$1 ~ /^(ssh-|ecdsa-|sk-)/ { print $1, $2 }' "$c/authorized_keys" > "$r/root/.ssh/authorized_keys"
    [ -s "$r/root/.ssh/authorized_keys" ] || die "authorized_keys holds no plain public key"
    printf 'This Raspberry Pi started from the network. Its state: cat /run/copal-netinstall/state\n' > "$r/etc/motd"
    printf 'alpine-base\nopenssh\nsfdisk\n' > "$r/etc/apk/world"
    cp "$HERE/netinstall.sh" "$r/etc/copal/netinstall"; printf 'BOARD=%s\n' "$BOARD" > "$r/etc/copal/netinstall.conf"
    cat > "$r/etc/init.d/copal-netinstall" <<'SERVICE'
#!/sbin/openrc-run
description="Copal: fill this board's SD card from the network"
depend() {
    need localmount
    after networking modloop hwdrivers
    before sshd
}
start() {
    ebegin "Copal: filling the SD card from the network"
    /bin/sh /etc/copal/netinstall key
    start-stop-daemon --start --background --make-pidfile --pidfile /run/copal-netinstall.pid --exec /bin/sh -- /etc/copal/netinstall run
    eend $?
}
stop() { return 0; }
SERVICE
    chmod 755 "$r/etc/init.d/copal-netinstall" "$r/etc/copal/netinstall"
    ln -sf /etc/init.d/copal-netinstall "$r/etc/runlevels/default/copal-netinstall"
    chmod 700 "$r/root" "$r/root/.ssh"; chmod 600 "$r/root/.ssh/authorized_keys"
    COPYFILE_DISABLE=1 tar --no-xattrs -czf "$1" --uid 0 --gid 0 -C "$r" etc root
}

push() {
    [ -f "$N/out/files/SHA256SUMS" ] || die "nothing to send yet: run 'prepare' first"
    info "sending the boot folder to $1:copal-netboot"
    # shellcheck disable=SC2086  # words on purpose
    packed "$N/out" | ssh $SSHO "$1" 'rm -rf copal-netboot.new && mkdir copal-netboot.new && tar -xf - -C copal-netboot.new && cd copal-netboot.new/files && sha256sum -c SHA256SUMS >/dev/null && cd ../.. && rm -rf copal-netboot && mv copal-netboot.new copal-netboot' || die "it did not arrive whole"
    info "there. Now, on ${1#*@}, as root:"
    printf '      cd ~/copal-netboot && doas sh copal-netboot-server.sh install\n      doas copal-netboot add MAC NAME\n      doas copal-netboot answers default answers.txt\n'
}

# ------------------------------------------------------------------- mark ---
mark() {
    local v=$1 i dev whole ans
    mac_of "$2"
    case "$v" in /Volumes/?*) ;; *) die "which card? Its name under /Volumes, e.g. /Volumes/UNTITLED" ;; esac
    i=$(diskutil info "$v" 2>/dev/null) || die "$v is not a mounted volume"
    get() { printf '%s\n' "$i" | sed -n "s/^ *$1: *//p" | head -1; }
    [ "$(get 'Mount Point')" = "$v" ] || die "$v is a folder, not a card"
    dev=$(get 'Device Node'); whole=$(get 'Part of Whole')
    case "$(get 'Protocol')" in 'Secure Digital'|USB|'Disk Image') ;; *) die "$v is on $(get Protocol), not on a card. Nothing was changed" ;; esac
    case "$(get 'File System Personality')" in *FAT*) ;; *) die "$v is not FAT or exFAT. Nothing was changed" ;; esac
    [ ! -e "$v/copal-auto" ] || info "NOTE: an install had begun on this card"
    echo; diskutil list "/dev/$whole"; echo
    ls "$v" | head -20
    printf '\nThis approves the WHOLE card %s (%s) for erasing, by the board %s and no other.\nType ERASE to approve it: ' "$whole" "$v" "$MAC"
    read -r ans || ans=''
    [ "$ans" = ERASE ] || die "not approved. Nothing was changed"
    tmp; mkdir -p "$N/hostkeys"; chmod 700 "$N"
    ssh-keygen -q -t ed25519 -N '' -C '' -f "$TMP/k"
    cp -X "$TMP/k" "$v/copal-erase-approved.key"
    printf 'COPAL ERASE APPROVED\nMAC=%s\n' "$MAC" > "$TMP/m"; cp -X "$TMP/m" "$v/copal-erase-approved"
    cp "$TMP/k.pub" "$N/hostkeys/${MAC//:/-}.pub"
    # With these the Pi would start the card, and never ask the network.
    for i in start4.elf start.elf; do [ ! -f "$v/$i" ] || mv "$v/$i" "$v/$i.copal-off"; done
    rm -f "$v"/._copal-erase-approved* "$v"/._start*.copal-off
    sync; diskutil eject "/dev/$whole" >/dev/null && info "approved and ejected. Put it in the board $MAC"
    info "Second thoughts? Put the card back here, delete the two copal-erase-approved files, and take .copal-off off start4.elf"
}

# ------------------------------------------------------------------- hand ---
bundle() {  # MAC NAME LEVEL -> $TMP/private.tar
    local c=$TMP/c p=$TMP/p f
    rm -rf "$c" "$p"; cp -R "$N/card" "$c"; mkdir "$p"
    "$HEADLESS" "$c" --auto --board "$BOARD" --macs "$1" --name "$2" --level "$3" >"$TMP/h.out" 2>&1 || { cat "$TMP/h.out" >&2; die "copal-headless.sh refused"; }
    mkdir "$c/copal-last"; mv "$c"/start*.elf "$c/copal-last/"
    sums "$c" > "$TMP/all.sums"
    # Private is whatever the public half does not hold, or holds differently.
    grep -vxF -f "$N/public.sums" "$TMP/all.sums" | cut -c67- | while IFS= read -r f; do
        mkdir -p "$p/$(dirname "$f")"; cp "$c/$f" "$p/$f"
    done
    cp "$TMP/all.sums" "$p/copal-card.sums"
    packed "$p" > "$TMP/private.tar"
}
hand() {
    local h='' srv=$1 unproven=0 want='' m n ip st opt last='' left done_=' '; shift
    while [ $# -gt 0 ]; do case "$1" in --unproven) unproven=1 ;; *) mac_of "$1"; want="$want $MAC" ;; esac; shift; done
    [ -d "$N/card" ] || die "run 'prepare' first"
    tmp; info "waiting for the listed boards to start from the network (Ctrl-C stops waiting)"
    while :; do
        # shellcheck disable=SC2086
        ssh $SSHO "$srv" 'cat /etc/copal-netboot/machines; echo --; ip -4 neigh' </dev/null > "$TMP/list" || { sleep 10; continue; }
        left=0
        while read -r m n; do
            [ -z "$want" ] || case " $want " in *" $m "*) ;; *) continue ;; esac
            case "$done_" in *" $m "*) continue ;; esac
            left=1
            ip=$(sed '1,/^--$/d' "$TMP/list" | awk -v m="$m" 'index(tolower($0), m) && !/FAILED/ { print $1; exit }')
            [ -n "$ip" ] || continue
            if [ -f "$N/hostkeys/${m//:/-}.pub" ]; then
                echo "$ip $(cut -d' ' -f1,2 "$N/hostkeys/${m//:/-}.pub")" > "$TMP/known"; opt="-o StrictHostKeyChecking=yes"
            else : > "$TMP/known"; opt="-o StrictHostKeyChecking=no"; fi
            opt="$opt -o UserKnownHostsFile=$TMP/known -o GlobalKnownHostsFile=/dev/null -o PasswordAuthentication=no"
            # shellcheck disable=SC2086
            st=$(ssh $SSHO $opt "root@$ip" 'cat /run/copal-netinstall/state' </dev/null 2>"$TMP/err") || {
                grep -q 'verification failed' "$TMP/err" && st="cannot prove it is the board the card was marked for: nothing is sent" || continue; }
            [ "$st" = "$last" ] || info "$n ($m, $ip): $st"; last=$st
            case "$st" in
                READY*)
                    if [ "$opt" = "${opt#*=yes}" ] && [ "$unproven" = 0 ]; then
                        die "$n's card was blank, so it cannot prove it is the board you listed. If you trust this network now, run it again with --unproven: the password hash and fleet token then go to whatever answers as $m"
                    fi
                    # The same file the board read, but over ssh and from the server.
                    # shellcheck disable=SC2086
                    ssh $SSHO "$srv" "cd /etc/copal-netboot/answers; cat ${m//:/-}.txt 2>/dev/null || cat default.txt" </dev/null > "$TMP/answers" || die "there is no answers file for $n on the server"
                    sh "$HERE/netinstall.sh" check "$TMP/answers" "$m" "$BOARD" || die "the answers file on the server will not do"
                    h=$(answer COPAL_HOSTNAME "$TMP/answers"); case "$h" in ''|random) h=$n ;; esac
                    bundle "$m" "$h" "$(answer COPAL_LEVEL "$TMP/answers")"
                    # shellcheck disable=SC2086
                    st=$(ssh $SSHO $opt "root@$ip" 'sh /etc/copal/netinstall take' < "$TMP/private.tar") && info "$n: the private half is handed over" || info "$n: $st" ;;
                REFUSED*|FAILED*) done_="$done_$m " ;;
                DONE*) done_="$done_$m "; info "$n restarts from its card. Follow it:  $HEADLESS --watch ${h:-$n}" ;;
            esac
        done < <(sed '/^--$/,$d' "$TMP/list")
        [ "$left" = 1 ] || break
        sleep "${NETBOOT_POLL:-3}"
    done
}

case "${1:-}" in
    prepare) prepare ;;
    push) [ $# -eq 2 ] || die "push USER@HOST"; push "$2" ;;
    mark) [ $# -eq 3 ] || die "mark /Volumes/CARD MAC"; mark "$2" "$3" ;;
    hand) [ $# -ge 2 ] || die "hand USER@HOST [MAC ...]"; shift; hand "$@" ;;
    *) sed -n '5,36p' "$0" | sed 's/^# \{0,1\}//'; [ $# -eq 0 ] || exit 2 ;;
esac
