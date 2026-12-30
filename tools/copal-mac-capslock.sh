#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
#
# copal-mac-capslock.sh -- run ON THE MAC: Caps Lock becomes F18, and a Copal
# guest in UTM makes F18 a second Super key.
#
# Why: Copal's desktops take Super (the Mac's Command key) for nearly every
# binding, and macOS keeps Cmd+Q, Cmd+W, Cmd+Space and others for itself
# unless UTM has captured the input. Caps Lock is the key macOS reserves
# nothing on -- but macOS turns it into a LOCK before UTM sees it: one press
# is "on", the next is "off", so held as a modifier it is either stuck or
# missing, and the Mac's own caps light and capitals come along with it.
#
# hidutil, built into macOS, remaps the key below all of that, at the HID
# layer: Caps Lock (usage 0x39) is reported as F18 (0x6D), an ordinary key
# that is pressed and released and that no Mac program uses. The Mac's caps
# lock is gone -- no light, no capitals -- and the Copal guest reads F18 as
# Super (stage 17's ~/.config/xkb, option copal:f18_super). The whole story
# is docs/capslock-f18-lab-report.md.
#
#   sh tools/copal-mac-capslock.sh install   remap now, and at every login
#   sh tools/copal-mac-capslock.sh remove    Caps Lock back to Caps Lock
#   sh tools/copal-mac-capslock.sh status    what is mapped now
#
# It applies to every keyboard on the Mac, the built-in one and any USB one,
# and it replaces any other hidutil remapping already set: 'status' shows one.

set -u

LABEL=org.copallinux.capslock-f18
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
MAP='{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x70000006D}]}'
NONE='{"UserKeyMapping":[]}'

die() { printf 'copal-mac-capslock: %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] || die "this is for the Mac that runs UTM, not for the guest."
command -v hidutil >/dev/null 2>&1 || die "no hidutil -- it ships with macOS 10.12 and later."

status() {
    # hidutil prints the usages in decimal: 0x700000039 is 30064771129 and
    # 0x70000006D is 30064771181.
    _m=$(hidutil property --get UserKeyMapping 2>/dev/null)
    if printf '%s' "$_m" | grep -q 30064771129 && printf '%s' "$_m" | grep -q 30064771181; then
        echo "Caps Lock -> F18 (Copal's mapping): on"
    elif printf '%s' "$_m" | grep -q HIDKeyboard; then
        printf 'another mapping is set:\n%s\n' "$_m"
    else
        echo "no key mapping: Caps Lock is Caps Lock"
    fi
    if [ -f "$PLIST" ]; then echo "at login: yes ($PLIST)"; else echo "at login: no"; fi
}

install_map() {
    hidutil property --set "$MAP" >/dev/null || die "hidutil refused the mapping"
    mkdir -p "$HOME/Library/LaunchAgents"
    cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<!-- Written by Copal's tools/copal-mac-capslock.sh: Caps Lock as F18 at every
     login, for a Copal guest in UTM. 'sh tools/copal-mac-capslock.sh remove'
     deletes this file and puts Caps Lock back. -->
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/hidutil</string>
        <string>property</string>
        <string>--set</string>
        <string>$MAP</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
PLISTEOF
    launchctl bootout "gui/$(id -u)/$LABEL" >/dev/null 2>&1 || true
    launchctl bootstrap "gui/$(id -u)" "$PLIST" >/dev/null 2>&1 || true
    echo "Caps Lock is F18 now, and at every login."
    echo "In the Copal guest, hold it like Super: Caps+Return is a terminal."
}

remove_map() {
    launchctl bootout "gui/$(id -u)/$LABEL" >/dev/null 2>&1 || true
    rm -f "$PLIST"
    hidutil property --set "$NONE" >/dev/null || die "hidutil refused to clear the mapping"
    echo "Caps Lock is Caps Lock again."
}

case "${1:-status}" in
    install) install_map ;;
    remove)  remove_map ;;
    status)  status ;;
    *)       die "usage: sh tools/copal-mac-capslock.sh install|remove|status" ;;
esac
