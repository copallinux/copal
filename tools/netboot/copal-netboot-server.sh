#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson
#
#  copal-netboot-server.sh -- a Raspberry Pi 4 boot server on an Alpine machine.
#
#  Run as root, from the folder copal-netboot.sh push left here:
#     sh copal-netboot-server.sh install [--iface eth0] [--port 8069]
#  After that it is also /usr/local/sbin/copal-netboot:
#     copal-netboot status              what runs, who is listed, what happened
#     copal-netboot add MAC NAME        let this board start from here, as NAME
#     copal-netboot remove MAC          and no longer
#     copal-netboot answers MAC FILE    what to install on this one board
#     copal-netboot answers default FILE    and on a listed board with no file
#                                       of its own. '--none' for FILE takes it
#                                       away. With neither, nothing is installed
#     copal-netboot off                 stop, and stay stopped after a restart
#     copal-netboot on                  start, now and at every start
#     copal-netboot uninstall           take all of it away again
#  Each may be run twice. 'install' again takes a newer boot folder and keeps
#  the list.
#
#  WHAT IT IS. dnsmasq as a PROXY DHCP server and a TFTP server, and darkhttpd
#  for the large files. It gives nobody an address and answers no names: the
#  router goes on doing both. It answers only the hardware addresses that were
#  added; with none added it answers nobody. Both listen on one interface.
#
#  THE LIST COMES FIRST. A default answers file never lets a board start here.
#
#  EVERYTHING IT SERVES CAN BE READ BY ANYONE ON THE NETWORK, so no password
#  hash, token or private key belongs in the boot folder; 'install' refuses one
#  that looks like it holds any.
#
#  WHAT IT CHANGES HERE: /srv/copal-netboot, /etc/copal-netboot, two logs in
#  /var/log, /etc/init.d/copal-netboot, /usr/local/sbin/copal-netboot, and the
#  packages dnsmasq and darkhttpd if they are not here. It does not touch
#  /etc/dnsmasq.conf, the network settings or the firewall.
set -eu
ME=copal-netboot
SRV=/srv/$ME; ETC=/etc/$ME; BIN=/usr/local/sbin/$ME; RC=/etc/init.d/$ME
DLOG=/var/log/$ME-dhcp.log; HLOG=/var/log/$ME-http.log; RUN=/run/$ME
die()  { echo "error: $*" >&2; exit 1; }
info() { echo "==> $*"; }
root() { [ "$(id -u)" = 0 ] || die "this needs root: doas $0 $*"; }
here() { [ -f "$ETC/settings" ] || die "not installed here. Run: sh copal-netboot-server.sh install"; . "$ETC/settings"; }
names() { cut -d: -f1 "$1" | sort; }
mac_of() {
    _m=$(printf '%s' "${1:-}" | tr 'A-F-' 'a-f:')
    printf '%s\n' "$_m" | grep -qxE '([0-9a-f]{2}:){5}[0-9a-f]{2}' || die "'${1:-}' is not a hardware address like dc:a6:32:12:34:56"
    case "$_m" in ?[13579bdf]:*|00:00:00:00:00:00) die "$_m is not one machine's address" ;; esac
}
addr() {  # sets IP, NETWORK and NETMASK from the interface as it is now
    _a=$(ip -4 -o addr show dev "$IFACE" scope global 2>/dev/null | awk '{ print $4; exit }')
    [ -n "$_a" ] || return 1
    IP=${_a%/*}; eval "$(ipcalc -n -m "$_a" | grep -E '^(NETWORK|NETMASK)=[0-9.]+$')"
}
restart() { if rc-service -q $ME status >/dev/null 2>&1; then rc-service -q $ME restart; fi; }

# The address may have changed since the last start, and the Pi is told it in
# three places, so all of them are written at every start.
conf() {
    here; addr || die "$IFACE has no address yet"
    cat > "$ETC/dnsmasq.conf" <<CONF
# Written by $BIN at every start. The list is $ETC/machines.
port=0
interface=$IFACE
except-interface=lo
bind-interfaces
no-resolv
no-hosts
user=dnsmasq
pid-file=$RUN/dnsmasq.pid
log-facility=$DLOG
# Proxy: the router gives the addresses. This only adds the name of the files.
dhcp-range=$NETWORK,proxy,$NETMASK
leasefile-ro
# Only the listed boards. Everybody else is not answered at all.
dhcp-hostsfile=$ETC/hosts
dhcp-ignore=tag:!known
pxe-service=tag:known,0,"Raspberry Pi Boot"
enable-tftp=$IFACE
tftp-root=$SRV/tftp
tftp-unique-root=mac
CONF
    : > "$ETC/hosts.new"; rm -rf "$SRV/tftp.new"; mkdir -p "$SRV/tftp.new"
    while read -r m n; do
        [ -n "$m" ] || continue
        echo "$m,set:known" >> "$ETC/hosts.new"
        ln -s ../boot "$SRV/tftp.new/$(echo "$m" | tr : -)"
    done < "$ETC/machines"
    mv "$ETC/hosts.new" "$ETC/hosts"; chmod 644 "$ETC/hosts" "$ETC/dnsmasq.conf"
    rm -rf "$SRV/tftp"; mv "$SRV/tftp.new" "$SRV/tftp"; chmod 755 "$SRV/tftp"
    put_answers
    u="http://$IP:$PORT"
    echo "modules=loop,squashfs ip=dhcp alpine_repo=$u/apks modloop=$u/modloop-rpi apkovl=$u/netboot.apkovl.tar.gz $(cat "$SRV/cmdline.extra" 2>/dev/null)" > "$SRV/boot/cmdline.txt"
    mkdir -p "$RUN"
    for l in "$DLOG" "$HLOG"; do
        [ ! -f "$l" ] || [ "$(wc -c < "$l")" -lt 2000000 ] || : > "$l"
        touch "$l"; chmod 644 "$l"
    done
    chown dnsmasq "$DLOG"
}

put_answers() {
    rm -rf "$SRV/http/answers"; mkdir -p "$ETC/answers" "$SRV/http/answers"
    for _f in "$ETC"/answers/*.txt; do [ ! -f "$_f" ] || cp "$_f" "$SRV/http/answers/"; done
    chmod 755 "$ETC/answers" "$SRV/http/answers"; chmod 644 "$SRV"/http/answers/*.txt 2>/dev/null || true
}
answers() {
    root answers; here; w=${1:-}; f=${2:-}
    if [ "$w" = default ]; then n=default; else mac_of "$w"; w=$_m; n=$(echo "$_m" | tr : -); fi
    [ -n "$f" ] || die "which file? $ME answers $w FILE, or --none"
    if [ "$f" = --none ]; then rm -f "$ETC/answers/$n.txt"; put_answers; info "no answers file for $w"; return 0; fi
    [ -f "$f" ] || die "there is no $f"
    _e=$(sh "$ETC/netinstall" check "$f" "$w") || die "$f will not do: $_e. Nothing was changed"
    mkdir -p "$ETC/answers"; cp "$f" "$ETC/answers/$n.txt"; chmod 644 "$ETC/answers/$n.txt"; put_answers
    info "answers for $w: $(grep '^COPAL_' "$f" | tr '\n' ' ')"
    [ "$w" = default ] || grep -q "^$w " "$ETC/machines" || info "but $w is not on the list, so it cannot start here: $ME add $w NAME"
}

# Is there anything in this folder that must not be served? The Mac searched
# what is in the large files; here it is names, and the contents of small ones.
clean() {
    _n='(^|/)(answers\.txt|copal\.conf|authorized_keys|id_[a-z0-9]+|[^/]*\.key)$'
    ! find "$1" ! -type d | grep -qE "$_n" && ! tar -tf "$1/http/card.tar" | grep -qE "$_n" &&
    [ -z "$(find "$1" ! -type f ! -type d | head -1)" ] &&
    ! find "$1" -type f -size -100k ! -name '*.apk' -exec grep -lE -- '-----BEGIN [A-Z ]*PRIVATE KEY|^COPAL_(ROOT_PW_HASH|FLEET_TOKEN|FLEET_PSK|FLEET_REMOTE_PASSWORD)=' {} + | grep -q .
}

install_() {
    root install
    IFACE=''; PORT=''; [ ! -f "$ETC/settings" ] || . "$ETC/settings"
    while [ $# -gt 0 ]; do case "$1" in
        --iface) IFACE=${2:?}; shift 2 ;; --port) PORT=${2:?}; shift 2 ;; *) die "unknown option $1" ;;
    esac; done
    [ -f /etc/alpine-release ] || die "this is for Alpine Linux"
    : "${PORT:=8069}"
    [ -n "$IFACE" ] || IFACE=$(ip -4 route show default | awk '{ for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit } }')
    [ -n "$IFACE" ] || die "which interface is the local network on? --iface eth0"
    addr || die "$IFACE has no IPv4 address"
    B=$(cd "$(dirname "$0")" && pwd)
    if [ "$B/$ME" = "$BIN" ]; then B=''; [ -d "$SRV/boot" ] || die "run 'install' from the folder the Mac sent"; fi
    if [ -n "$B" ]; then
        [ -f "$B/files/SHA256SUMS" ] || die "$B/files is not the boot folder copal-netboot.sh makes"
        ( cd "$B/files" && sha256sum -c SHA256SUMS >/dev/null 2>&1 ) || die "the boot folder did not arrive whole: push it again"
        clean "$B/files" || die "the boot folder holds something that must not be served (a key, a password hash, answers.txt). Nothing was changed"
        _need=$(du -sk "$B/files" | cut -f1); _free=$(df -Pk /srv | awk 'END { print $4 }')
        [ "$_free" -gt $((_need + 51200)) ] || die "/srv has $((_free / 1024)) MB free, and this needs $((_need / 1024 + 50)). Nothing was changed"
    fi
    if [ ! -f "$ETC/settings" ]; then
        _b=$(netstat -lnu 2>/dev/null | grep -E '[:.](67|69|4011) ' | head -1) || true
        [ -z "$_b" ] || die "something here already answers DHCP or TFTP: $_b. Nothing was changed"
    fi
    mkdir -p "$ETC"
    # What was here before, once, so that 'uninstall' takes away no more.
    if [ ! -f "$ETC/before.done" ]; then
        names /etc/passwd > "$ETC/before.users"; names /etc/group > "$ETC/before.groups"
        [ -d /usr/local/sbin ] || : > "$ETC/before.no-sbin"
        cp -p /etc/apk/world "$ETC/before.world"
        : > "$ETC/before.done"
    fi
    info "packages: dnsmasq, darkhttpd"
    apk add -q --virtual .$ME dnsmasq darkhttpd || die "apk could not add the packages. Run 'install' again, or 'uninstall'"
    if [ -n "$B" ]; then
        info "copying the boot folder to $SRV"
        rm -rf "$SRV.new"; mkdir -p "$SRV.new"
        cp -R "$B/files/boot" "$B/files/http" "$SRV.new/"
        [ ! -f "$B/files/cmdline.extra" ] || cp "$B/files/cmdline.extra" "$SRV.new/"
        chown -R root:root "$SRV.new"; chmod -R u=rwX,go=rX "$SRV.new"
        rm -rf "$SRV"; mv "$SRV.new" "$SRV"
        cp "$B/netinstall.sh" "$ETC/netinstall"
        mkdir -p /usr/local/sbin
        cp "$0" "$BIN.new"; chmod 755 "$BIN.new"; chown root:root "$BIN.new"; mv "$BIN.new" "$BIN"
    fi
    printf 'IFACE=%s\nPORT=%s\n' "$IFACE" "$PORT" > "$ETC/settings"
    touch "$ETC/machines"; chmod 755 "$ETC"; chmod 644 "$ETC/settings" "$ETC/machines"
    cat > "$RC" <<SERVICE
#!/sbin/openrc-run
# Copal's Raspberry Pi boot server. Written by $BIN; '$ME uninstall' removes it.
description="Copal: proxy DHCP, TFTP and HTTP for listed Raspberry Pis"
depend() {
    need net
    after firewall
}
start() {
    ebegin "Starting the Copal boot server"
    $BIN _conf || { eend 1; return 1; }
    . $ETC/settings
    start-stop-daemon --start --pidfile $RUN/dnsmasq.pid --exec /usr/sbin/dnsmasq -- --conf-file=$ETC/dnsmasq.conf &&
    start-stop-daemon --start --background --make-pidfile --pidfile $RUN/http.pid --exec /usr/bin/darkhttpd -- \\
        $SRV/http --addr "\$($BIN _ip)" --port "\$PORT" --log $HLOG --no-listing --no-server-id --timeout 300 --chroot --uid nobody --gid nobody
    eend \$?
}
stop() {
    ebegin "Stopping the Copal boot server"
    start-stop-daemon --stop --quiet --oknodo --retry TERM/10/KILL/5 --pidfile $RUN/http.pid
    start-stop-daemon --stop --quiet --oknodo --retry TERM/10/KILL/5 --pidfile $RUN/dnsmasq.pid
    eend 0
}
SERVICE
    chmod 755 "$RC"
    on
    info "installed. Boards are listed with:  $ME add MAC NAME"
}

on()  { root on; here; rc-update -q add $ME default 2>/dev/null || true
        rc-service -q $ME status >/dev/null 2>&1 && rc-service -q $ME stop; rc-service -q $ME start || die "it did not start; see $DLOG"
        info "on, now and at every start"; }
off() { root off; here; rc-service -q $ME stop 2>/dev/null || true; rc-update -q del $ME default 2>/dev/null || true
        info "off, and it stays off after a restart. The list is kept"; }

add() {
    root add; here; mac_of "${1:-}"; n=${2:-}
    case "$n" in ''|*[!a-z0-9-]*|-*|*-) die "a name is small letters, digits and hyphens: $ME add $_m NAME" ;; esac
    # A machine that is up on this network does not need starting from it.
    if [ "${3:-}" != --it-is-up ]; then
        _i=$(ip neigh show dev "$IFACE" | awk -v m="$_m" 'tolower($0) ~ m && !/FAILED/ { print $1; exit }')
        if [ -n "$_i" ] && ping -c 1 -W 2 "$_i" >/dev/null 2>&1; then
            die "$_m is running now, at $_i. Is that the one? If you are sure: $ME add $_m $n --it-is-up"
        fi
    fi
    awk -v n="$n" -v m="$_m" '$2 == n && $1 != m { f = 1 } END { exit !f }' "$ETC/machines" && die "the name $n is taken"
    { awk -v m="$_m" '$1 != m' "$ETC/machines"; echo "$_m $n"; } > "$ETC/machines.new"
    chmod 644 "$ETC/machines.new"; mv "$ETC/machines.new" "$ETC/machines"
    restart; info "$_m may start from here, as $n"
    rc-service -q $ME status >/dev/null 2>&1 || info "but the server is off: $ME on"
}
remove() {
    root remove; here; mac_of "${1:-}"
    awk -v m="$_m" '$1 != m' "$ETC/machines" > "$ETC/machines.new"
    chmod 644 "$ETC/machines.new"; mv "$ETC/machines.new" "$ETC/machines"
    restart; info "$_m is not answered"
}

status() {
    here
    if rc-service -q $ME status >/dev/null 2>&1; then s=running; else s='NOT running'; fi
    if [ -e "/etc/runlevels/default/$ME" ]; then b='starts with the machine'; else b='does not start with the machine'; fi
    addr || IP='(no address)'
    echo "boot server: $s, $b"
    echo "on $IFACE, $IP: proxy DHCP and TFTP, and http://$IP:$PORT/"
    [ -s "$ETC/machines" ] || echo "no boards are listed: nobody is answered"
    while read -r m n; do
        [ -n "$m" ] || continue
        echo "  $m  $n"
        a=$(echo "$m" | tr : -); [ -f "$ETC/answers/$a.txt" ] || a=default
        if [ -f "$ETC/answers/$a.txt" ]; then echo "      answers: $a.txt, level $(sed -n "s/^COPAL_LEVEL=['\"]*\([a-z]*\).*/\1/p" "$ETC/answers/$a.txt")"
        else echo "      answers: NONE, so nothing will be installed"; fi
        # The last words the board left in the web server's log.
        l=$(grep -F "/report/$m/" "$HLOG" 2>/dev/null | tail -1 | tr -cd 'A-Za-z0-9 _.:,/[]+-' | sed 's|^[^[]*\[\([^]]*\)\].*/report/[^/]*/\([^ ]*\).*|\1  \2|' | tr _ ' ')
        [ -z "$l" ] || echo "      $l"
    done < "$ETC/machines"
}

uninstall() {
    root uninstall
    if [ ! -d "$ETC" ] && [ ! -e "$RC" ]; then info "nothing of this is here"; exit 0; fi
    rc-service -q $ME stop 2>/dev/null || true
    rc-update -q del $ME default 2>/dev/null || true
    rm -f "$RC"
    apk del -q .$ME 2>/dev/null || true
    # Alpine keeps the accounts a package made; these were not here before.
    if [ -f "$ETC/before.done" ]; then
        for u in $(names /etc/passwd | grep -vxF -f "$ETC/before.users"); do case "$u" in dnsmasq|darkhttpd) apk info -qe "$u" || deluser "$u" ;; esac; done
        for g in $(names /etc/group | grep -vxF -f "$ETC/before.groups"); do case "$g" in dnsmasq|darkhttpd) apk info -qe "$g" || delgroup "$g" ;; esac; done
    fi
    rm -rf "$SRV" "$SRV.new" "$RUN" "$DLOG" "$HLOG"
    rm -f "$BIN" "$BIN.new"; [ ! -e "$ETC/before.no-sbin" ] || rmdir /usr/local/sbin 2>/dev/null || true
    rm -rf "$ETC"
    info "gone. The folder the Mac sent is still where it was"
}

v=${1:-}; [ $# -eq 0 ] || shift
case "$v" in
    install) install_ "$@" ;;
    on|off|status|uninstall) $v ;;
    add|remove|answers) $v "$@" ;;
    _conf) root; conf ;;
    _ip) here; addr; echo "$IP" ;;
    *) sed -n '5,39p' "$0" | sed 's/^# \{0,1\}//'; [ -z "$v" ] || exit 2 ;;
esac
