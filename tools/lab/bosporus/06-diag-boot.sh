#!/bin/sh
# 06-diag-boot.sh status | add | once | remove -- a separate boot entry,
# "Copal Linux (diagnostic: iomem=relaxed)", for recording the screen.
#
#   add      put the entry in the GRUB menu (the default stays Copal Linux)
#   once     add it AND boot it next time only: GRUB sources
#            /boot/grub/copal-next.cfg when it exists, and a boot script
#            deletes that file as soon as the diagnostic boot is up
#   remove   take the entry, the next-boot file and the boot script out
#
# Why: Alpine's kernel is built with CONFIG_IO_STRICT_DEVMEM, which keeps even
# root from mapping memory a driver holds. mgag200 holds the card's VRAM
# ("mgadrmfb_vram"), so glass.py cannot read the screen. iomem=relaxed lifts
# that for the boot it is on, and only that boot. Asks for doas once.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
# shellcheck disable=SC1091  # lab.sh is found by $LAB, at run time
set -u   # not -e: a probe that fails is a result, and the script goes on
. "${LAB:-$HOME/copal-lab}/lab.sh"
lab_tee "$0" "$@"
if [ "$(id -u)" != 0 ]; then
    exec doas env LAB="$LAB" LAB_TEED="$LAB_TEED" sh "$0" "$@"
fi

CFG=/boot/boot/grub/grub.cfg        # GRUB reads it as (boot partition)/boot/grub/grub.cfg
NEXT=/boot/boot/grub/copal-next.cfg
HOOK=/etc/local.d/copal-next-boot.start
ID=copal-diag
TITLE='Copal Linux (diagnostic: iomem=relaxed)'
B1='# >>> copal-lab diagnostic entry >>>'
E1='# <<< copal-lab diagnostic entry <<<'
B2='# >>> copal-lab next boot >>>'
E2='# <<< copal-lab next boot <<<'

[ -f "$CFG" ] || { echo "no $CFG"; exit 1; }

strip() {
    awk -v b1="$B1" -v e1="$E1" -v b2="$B2" -v e2="$E2" '
        $0 == b1 || $0 == b2 { skip = 1 }
        !skip { print }
        $0 == e1 || $0 == e2 { skip = 0 }' "$CFG" > "$CFG.lab-tmp" \
    && cat "$CFG.lab-tmp" > "$CFG" && rm -f "$CFG.lab-tmp"
    # a blank line left where the entry was is the only trace; squeeze doubles
    awk 'NF || !blank { print } { blank = !NF }' "$CFG" > "$CFG.lab-tmp" \
    && cat "$CFG.lab-tmp" > "$CFG" && rm -f "$CFG.lab-tmp"
}

status() {
    step "The menu as GRUB will read it"
    run "grep -nE '^(set default|menuentry)|copal-lab|copal-next' $CFG"
    run "ls -l $NEXT $HOOK 2>&1; cat $NEXT 2>/dev/null; true"
    step "This boot"
    run "cat /proc/cmdline"
    if grep -qw 'iomem=relaxed' /proc/cmdline; then
        note "booted with iomem=relaxed: 05-glass.sh can read the card's memory"
    else
        note "a normal boot: the card's memory is closed to user space"
    fi
}

add() {
    step "Add the diagnostic entry"
    why "a copy of the first entry, Copal Linux, with iomem=relaxed on its kernel line; the menu's default is unchanged"
    [ -f "$CFG.before-copal-lab" ] || { cp -p "$CFG" "$CFG.before-copal-lab"; note "kept $CFG.before-copal-lab"; }
    strip
    ENTRY=$(awk -v id="$ID" -v t="$TITLE" '
        !inb && /^menuentry / { inb = 1; print "menuentry \"" t "\" --id " id " {"; next }
        inb && /^[ \t]*linux / { print $0 " iomem=relaxed"; next }
        inb && /^}/ { print; exit }
        inb { print }' "$CFG")
    export ENTRY
    awk -v b1="$B1" -v e1="$E1" -v b2="$B2" -v e2="$E2" '
        { print }
        !d && /^set default=/ {
            print b2
            print "if [ -f /boot/grub/copal-next.cfg ]; then source /boot/grub/copal-next.cfg; fi"
            print e2
            d = 1 }
        !seen && /^menuentry / { inm = 1; seen = 1 }
        inm && /^}/ {
            inm = 0
            print ""
            print b1
            print "# iomem=relaxed lets root read a PCI BAR a driver holds (the G200 VRAM)"
            print "# for ~/copal-lab/05-glass.sh. Remove: ~/copal-lab/06-diag-boot.sh remove"
            print ENVIRON["ENTRY"]
            print e1 }' "$CFG" > "$CFG.lab-tmp" && cat "$CFG.lab-tmp" > "$CFG" && rm -f "$CFG.lab-tmp"
    run "diff -u $CFG.before-copal-lab $CFG; true"
}

case ${1:-status} in
    status) status ;;
    add) add; status ;;
    once)
        add
        step "Boot it next time only"
        why "GRUB has no loadenv here (Copal's BIOS core.img), so the one-shot is a file GRUB sources and Linux deletes"
        printf 'set default=%s\n' "$ID" > "$NEXT"
        cat > "$HOOK" <<'EOF'
#!/bin/sh
# copal-lab: the diagnostic boot is up; the next boot is the normal one again.
rm -f /boot/boot/grub/copal-next.cfg
EOF
        chmod 755 "$HOOK"
        run "cat $NEXT $HOOK"
        status
        note "now: doas reboot. The fleet's jobs on bosporus stop with it."
        ;;
    remove)
        step "Take the diagnostic entry out"
        strip; rm -f "$NEXT" "$HOOK"
        run "diff -u $CFG.before-copal-lab $CFG && echo 'grub.cfg is as it was'; true"
        status ;;
    *) echo "usage: $0 status | add | once | remove"; exit 2 ;;
esac
