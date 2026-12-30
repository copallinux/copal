#!/bin/sh
# 04-disks.sh -- what is on the 8 TB drives, read only. Asks for your doas
# password once. Writes nothing to any disk: blkid -p and wipefs (without -a)
# only read signatures, dd only reads the ZFS label, smartctl only reads SMART.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
# shellcheck disable=SC1091  # lab.sh is found by $LAB, at run time
set -u   # not -e: a probe that fails is a result, and the script goes on
. "${LAB:-$HOME/copal-lab}/lab.sh"
lab_tee "$0" "$@"
if [ "$(id -u)" != 0 ]; then
    exec doas env LAB="$LAB" LAB_TEED="$LAB_TEED" sh "$0" "$@"
fi

big=$(lsblk -dnbo NAME,SIZE | awk '$2 > 4e12 { print $1 }')

step "A. Where each drive sits"
why "a drive that drops off shows as a hole in the controller's port list; the HBA is an LSI SAS2008 with eight ports"
for d in /sys/block/sd*; do
    n=${d##*/}
    printf '    %-4s %-22s %-14s %s\n' "$n" "$(cat "$d/device/model" 2>/dev/null)" \
        "$(cat "$d/device/vendor" 2>/dev/null)" \
        "$(readlink -f "$d/device" | grep -oE '(port-[0-9:]+|host[0-9]+/target[0-9:]+)' | head -1)"
done
note "ports present on host2 (the SAS2008):"
run "ls -d /sys/class/sas_port/port-2:* 2>/dev/null | sed 's#.*/##' | tr '\\n' ' '; echo"
run "for p in /sys/class/sas_phy/phy-2:*; do printf '%s %s\\n' \${p##*/} \"\$(cat \$p/negotiated_linkrate)\"; done"

step "B. What the kernel said about the drives since boot"
why "a link reset, a timeout or a drive that answered and went away is in dmesg, not in lsblk"
run "dmesg | grep -iE 'mpt[23]sas|sd [0-9]|ata[0-9]+(\\.[0-9]+)?:' | grep -iE 'error|fail|reset|timeout|offline|removed|link down|not ready|I/O' | tail -25"
run "dmesg | grep -iE 'Attached SCSI disk' | sed -E 's/^\\[ *([0-9.]+)\\]/\\1/'"

step "C. Signatures on each big drive"
why "blkid -p probes the device itself (not a cache); wipefs lists every signature and its offset"
for n in $big; do
    run "blkid -p -o export /dev/$n | tr '\\n' ' '; echo"
    run "wipefs /dev/$n"
done

step "D. The ZFS label, read by hand"
why "a ZFS label is an nvlist at 16 KiB into the device (or into partition 1): pool name, the host that last had it, the vdev tree and each member's path"
for n in $big; do
    for dev in /dev/$n /dev/${n}1; do
        [ -b "$dev" ] || continue
        s=$(dd if="$dev" bs=1024 skip=16 count=112 2>/dev/null | strings -n 3 | head -80 | tr '\n' ' ')
        case $s in
            *pool_guid*) printf '    %s: %s\n' "$dev" "$s" | cut -c1-900 ;;
            *) printf '    %s: no ZFS label at 16 KiB\n' "$dev" ;;
        esac
    done
done

step "E. SMART health of each big drive"
why "a drive that comes and goes is a cable, a port or the drive; UDMA_CRC_Error_Count blames the cable, pending and reallocated sectors the drive"
for n in $big; do
    printf '    -- %s\n' "$n"
    smartctl -H -i -A "/dev/$n" 2>&1 | grep -E 'Device Model|Serial Number|User Capacity|result|Power_On_Hours|Reallocated_Sector|Current_Pending|Offline_Uncorrect|UDMA_CRC' \
        | sed 's/^/       /'
done
