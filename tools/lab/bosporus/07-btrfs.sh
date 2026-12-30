#!/bin/sh
# 07-btrfs.sh -- can twelveQuad be mounted? Read only, as root (doas once).
#
# 04-disks.sh found no ZFS: every 8 TB drive carries a btrfs superblock with
# the label twelveQuad and one filesystem UUID, and the filesystem's size is
# exactly twelve of them. This reads what that filesystem says about itself:
# how many devices it was made of, which are here, how its data and metadata
# are laid out (single, RAID1, RAID10, RAID5/6 ...), and so how much of it is
# readable without the absent ones. It mounts nothing and writes to no data
# disk. It installs btrfs-progs if it is missing (a package on the root disk;
# 'doas apk del btrfs-progs' removes it) and loads the btrfs module.
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
# shellcheck disable=SC1091  # lab.sh is found by $LAB, at run time
# shellcheck disable=SC2086,SC2116  # lists split into words on purpose
set -u   # not -e: a probe that fails is a result, and the script goes on
. "${LAB:-$HOME/copal-lab}/lab.sh"
lab_tee "$0" "$@"
if [ "$(id -u)" != 0 ]; then
    exec doas env LAB="$LAB" LAB_TEED="$LAB_TEED" sh "$0" "$@"
fi

LABEL=${1:-twelveQuad}
devs=$(blkid -o device -t LABEL="$LABEL" 2>/dev/null | sort)
[ -n "$devs" ] || devs=$(for d in $(lsblk -dnbo NAME,SIZE | awk '$2 > 4e12 { print $1 }'); do
    blkid -p -o value -s LABEL "/dev/$d" 2>/dev/null | grep -qx "$LABEL" && echo "/dev/$d"; done)
[ -n "$devs" ] || { echo "no device is labelled $LABEL"; exit 1; }

step "A. The drives, after this boot"
why "the drive on the SAS2008's sixth port timed out and was removed last boot; a reboot re-enumerates the controller"
run "ls -d /sys/class/sas_port/port-2:* 2>/dev/null | sed 's#.*/##' | tr '\\n' ' '; echo"
run "for p in /sys/class/sas_port/port-2:*; do printf '%s: %s -> %s\\n' \"\${p##*/}\" \"\$(ls \$p/device 2>/dev/null | grep -o 'phy-2:[0-9]*' | tr '\\n' ' ')\" \"\$(ls -d \$p/device/end_device-*/target*/*/block/* 2>/dev/null | sed 's#.*/##')\"; done"
run "dmesg | grep -E 'sd 2:0:[0-9]+:0: (attempting task abort|Power-on or device reset)|transport_port_remove' | wc -l"
note "devices labelled $LABEL: $(echo $devs | tr '\n' ' ')"

step "B. Each superblock, read by hand"
why "the primary btrfs superblock is at 64 KiB: generation (a drive left behind has an older one), the number of devices the filesystem has, this device's devid, and a log tree that a mount would replay"
python3 - $devs <<'PY'
import struct, sys, uuid
rows = []
for dev in sys.argv[1:]:
    with open(dev, 'rb') as f:
        f.seek(0x10000)
        sb = f.read(4096)
    if sb[0x40:0x48] != b'_BHRfS_M':
        print(f'    {dev}: no btrfs magic at 64 KiB'); continue
    fsid = uuid.UUID(bytes=sb[0x20:0x30])
    gen, = struct.unpack_from('<Q', sb, 0x48)
    log_root, = struct.unpack_from('<Q', sb, 0x60)
    total, used, _, ndev = struct.unpack_from('<4Q', sb, 0x70)
    devid, dtotal, dused = struct.unpack_from('<3Q', sb, 0xc9)
    dev_uuid = uuid.UUID(bytes=sb[0xc9 + 66:0xc9 + 82])
    label = sb[0x12b:0x12b + 256].split(b'\0')[0].decode(errors='replace')
    rows.append((devid, dev, gen, ndev, log_root, dtotal, dused, dev_uuid, label, fsid, total, used))
print('    %-9s %-6s %-10s %-8s %-10s %s' % ('device', 'devid', 'generation', 'devices', 'used', 'device uuid'))
for r in sorted(rows):
    print('    %-9s %-6d %-10d %-8d %-10s %s' % (r[1], r[0], r[2], r[3], '%.2f TB' % (r[6] / 1e12), r[7]))
if rows:
    r = rows[0]
    gens = sorted({x[2] for x in rows})
    print(f'    -> label {r[8]}, fsid {r[9]}')
    print(f'    -> {r[3]} devices, {r[10] / 1e12:.1f} TB raw, {r[11] / 1e12:.2f} TB used; {len(rows)} here')
    print('    -> generations ' + ('all equal: the same moment on every drive here' if len(gens) == 1
                                   else f'differ: {gens} (a drive behind the others was left out of later writes)'))
    print('    -> log tree ' + ('present: a mount would replay it (rescue=nologreplay avoids that for a look)'
                                if any(x[4] for x in rows) else 'empty: it was unmounted cleanly'))
PY

step "C. The tools"
why "btrfs-progs reads the trees on an unmounted filesystem; the kernel module mounts it"
if ! command -v btrfs >/dev/null 2>&1; then
    note "btrfs-progs is not installed; installing it (the root disk only; apk del btrfs-progs removes it)"
    run "apk add --quiet btrfs-progs && apk info -v btrfs-progs"
fi
run "modprobe btrfs && grep -w btrfs /proc/filesystems"
run "btrfs --version"

step "D. The filesystem as btrfs sees it"
why "'filesystem show' names each devid and its drive, and says 'Some devices missing' with how many"
run "btrfs device scan $(echo $devs) 2>&1 | tail -3"
run "btrfs filesystem show $LABEL"

step "E. Every device it was made of, and every chunk"
why "the chunk tree lists each device the filesystem has (DEV_ITEM) and each block group (CHUNK_ITEM): its profile and the devids its copies sit on. A chunk with no complete copy on the drives here is lost; metadata lost means no mount at all"
tree=$LOGS/07-btrfs-chunk-tree-$(date +%Y%m%d-%H%M%S).txt
first=$(echo $devs | cut -d' ' -f1)
run "btrfs inspect-internal dump-tree -t chunk $first > $tree 2>&1; echo \"exit \$?, \$(wc -l < $tree) lines in $tree\"; grep -iE 'warn|error|missing|fail' $tree | sort | uniq -c | head"
present=$(for d in $devs; do blkid -p -o value -s UUID_SUB "$d"; done | tr '\n' ' ')
python3 - "$tree" $present <<'PY'
import re, sys, collections
tree, present_uuids = sys.argv[1], set(sys.argv[2:])
devs, chunks, cur = {}, [], None
for line in open(tree, errors='replace'):
    s = line.strip()
    m = re.match(r'devid (\d+) total_bytes (\d+) bytes_used (\d+)', s)
    if m:
        cur_dev = int(m[1]); devs[cur_dev] = {'size': int(m[2]), 'used': int(m[3]), 'uuid': None}; cur = ('dev', cur_dev); continue
    m = re.match(r'uuid ([0-9a-f-]{36})$', s)
    if m and cur and cur[0] == 'dev' and devs[cur[1]]['uuid'] is None:
        devs[cur[1]]['uuid'] = m[1]; continue
    m = re.match(r'length (\d+) owner \d+ stripe_len \d+ type (\S+)', s)
    if m:
        chunks.append({'len': int(m[1]), 'type': m[2], 'sub': 1, 'stripes': []}); cur = ('chunk',); continue
    m = re.match(r'num_stripes (\d+) sub_stripes (\d+)', s)
    if m and chunks:
        chunks[-1]['sub'] = max(1, int(m[2])); continue
    m = re.match(r'stripe \d+ devid (\d+) offset', s)
    if m and chunks:
        chunks[-1]['stripes'].append(int(m[1]))
if not devs:
    print('    -> no DEV_ITEM read: the chunk tree did not open (see the warnings above)'); sys.exit()
here = {d for d, v in devs.items() if v['uuid'] in present_uuids}
gone = sorted(set(devs) - here)
print('    devices the filesystem has:')
for d in sorted(devs):
    v = devs[d]
    print(f'      devid {d:<3} {v["size"] / 1e12:5.2f} TB, {v["used"] / 1e12:5.2f} TB used, uuid {v["uuid"]}  {"here" if d in here else "ABSENT"}')
print(f'    -> {len(devs)} devices, {len(here)} here, absent devids: {gone or "none"}')

def kind(t):
    parts = t.split('|'); prof = [p for p in parts if p.startswith(('RAID', 'DUP'))]
    return parts[0], (prof[0] if prof else 'SINGLE')

def readable(c):
    k, prof = kind(c['type']); st = c['stripes']; miss = [x not in here for x in st]; n = sum(miss)
    if n == 0: return 'whole'
    if prof in ('SINGLE', 'RAID0', 'DUP'): return 'lost'
    if prof.startswith('RAID1') and prof != 'RAID10': return 'lost' if n == len(st) else 'degraded'
    if prof == 'RAID10':
        sub = c['sub']; pairs = [miss[i:i + sub] for i in range(0, len(miss), sub)]
        return 'lost' if any(all(p) for p in pairs) else 'degraded'
    if prof == 'RAID5': return 'lost' if n > 1 else 'degraded'
    if prof == 'RAID6': return 'lost' if n > 2 else 'degraded'
    return 'unknown'

def hb(n):
    return f'{n / 1e12:.2f} TB' if n >= 1e12 else f'{n / 1e9:.1f} GB' if n >= 1e9 else f'{n / 1e6:.0f} MB'

tally = collections.defaultdict(lambda: collections.Counter())
size = collections.defaultdict(lambda: collections.Counter())
for c in chunks:
    k, prof = kind(c['type']); r = readable(c)
    tally[(k, prof)][r] += 1; size[(k, prof)][r] += c['len']
print('    chunks by kind and profile (count, and size):')
for key in sorted(tally):
    t, z = tally[key], size[key]
    print('      %-9s %-8s ' % key + '  '.join(f'{r} {t[r]} ({hb(z[r])})' for r in ('whole', 'degraded', 'lost', 'unknown') if t[r]))
lost_meta = sum(tally[k]['lost'] for k in tally if k[0] in ('METADATA', 'SYSTEM'))
lost_data = sum(size[k]['lost'] for k in tally if k[0] == 'DATA')
if not chunks:
    print('    -> no CHUNK_ITEM read')
elif lost_meta:
    print(f'    -> VERDICT: {lost_meta} metadata/system chunks have no copy on the drives here: it will not mount, not even degraded, until absent drives return')
elif lost_data:
    print(f'    -> VERDICT: metadata is whole or recoverable; {hb(lost_data)} of data chunks have no copy here. A degraded read-only mount would open, with the files in those chunks unreadable')
elif gone:
    print('    -> VERDICT: every chunk has a complete copy on the drives here: it mounts degraded (read-only first), and nothing is lost')
else:
    print('    -> VERDICT: every device is here: it mounts normally')
PY
note "the full chunk tree is kept in $tree"
