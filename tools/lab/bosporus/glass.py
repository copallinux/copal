#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
"""glass.py -- read what the card is actually scanning out, from its own memory.

grim asks the compositor for a picture, so it shows what Hyprland drew, never
what reached the glass. The Matrox G200eW scans the monitor out of its VRAM,
which the kernel exposes as PCI BAR0 (/sys/bus/pci/devices/.../resource0).
Reading that memory, as root, is a recording of the screen taken from inside
the machine. mgag200 keeps the primary plane at offset 0, XRGB8888, pitch =
width * 4; `snap` writes a full frame to check that against grim.

  glass.py snap OUT.png [W H]
  glass.py record SECS X Y W H OUT.npz     green channel of the region, as fast as it reads
  glass.py compare A.png B.png             mean difference: is the VRAM frame grim's picture?
  glass.py score IN.npz                    find foot's block cursor in each frame, count steps
"""
import mmap
import os
import sys
import time

import numpy as np

BAR = os.environ.get("GLASS_BAR", "/sys/bus/pci/devices/0000:01:03.0/resource0")


def vram():
    fd = os.open(BAR, os.O_RDONLY)
    size = os.fstat(fd).st_size
    try:
        return mmap.mmap(fd, size, mmap.MAP_SHARED, mmap.PROT_READ)
    except OSError as e:
        # pci_mmap_resource() refuses a BAR that a driver holds busy when the
        # kernel has CONFIG_IO_STRICT_DEVMEM, as Alpine's does: mgag200 holds
        # it as "mgadrmfb_vram" (/proc/iomem). Booting once with iomem=relaxed
        # lifts that for the one boot.
        sys.exit(f"glass: cannot map {BAR}: {e.strerror}. The kernel keeps a driver's memory from "
                 "user space (CONFIG_IO_STRICT_DEVMEM; mgag200 holds it as mgadrmfb_vram). "
                 "Boot once with iomem=relaxed to record the glass.")


def snap(out, w=1024, h=768):
    from PIL import Image
    mm = vram()
    pitch = w * 4
    raw = mm[0:pitch * h]                      # one memcpy out of the BAR
    a = np.frombuffer(raw, np.uint8).reshape(h, w, 4)
    Image.fromarray(a[:, :, 2::-1].copy()).save(out)   # XRGB in memory is B,G,R,X
    print(f"snap {w}x{h} from {BAR} -> {out}")


def compare(a, b):
    """Mean absolute difference between two pictures, 0..255 per channel."""
    from PIL import Image
    x = np.asarray(Image.open(a).convert("RGB"), np.int16)
    y = np.asarray(Image.open(b).convert("RGB"), np.int16)
    if x.shape != y.shape:
        print(f"compare: sizes differ, {x.shape} against {y.shape}")
        return
    d = np.abs(x - y).mean()
    rows = np.abs(x - y).mean(axis=(1, 2))
    worst = int(rows.argmax())
    verdict = "the same picture: VRAM is the screen" if d < 8 else "DIFFERENT: offset or pitch is wrong, or the screen changed between the two"
    print(f"compare: mean difference {d:.2f} of 255, worst row {worst} ({rows[worst]:.1f}): {verdict}")


def record(secs, x, y, w, h, out, screen_w=1024):
    mm = vram()
    pitch = screen_w * 4
    rows = [(r * pitch + x * 4) for r in range(y, y + h)]
    cap = int(secs * 200) + 10
    frames = np.empty((cap, h, w), np.uint8)
    ts = np.empty(cap, np.float64)
    n = 0
    t0 = time.monotonic()
    end = t0 + secs
    while n < cap:
        t = time.monotonic()
        if t >= end:
            break
        for i, off in enumerate(rows):
            line = mm[off:off + w * 4]               # contiguous read, wide loads
            frames[n, i] = np.frombuffer(line, np.uint8)[1::4]   # green
        ts[n] = (t + time.monotonic()) / 2 - t0      # the middle of the read
        n += 1
    np.savez_compressed(out, frames=frames[:n], t=ts[:n], region=np.array([x, y, w, h]))
    took = ts[n - 1] if n else 0
    per = (took / (n - 1) * 1000) if n > 1 else 0
    print(f"record {n} frames of {w}x{h} in {took:.2f} s: {n / max(took, 1e-9):.1f} a second, {per:.1f} ms each -> {out}")


def cursor(frame, dark=110, kw=6, kh=12):
    """Top-left of foot's block cursor: the only dark area solid enough to hold
    a kw x kh box (glyph strokes are one or two pixels wide). None if absent."""
    m = (frame < dark).astype(np.int32)
    s = np.zeros((m.shape[0] + 1, m.shape[1] + 1), np.int32)
    s[1:, 1:] = m.cumsum(0).cumsum(1)
    box = s[kh:, kw:] - s[:-kh, kw:] - s[kh:, :-kw] + s[:-kh, :-kw]
    ys, xs = np.nonzero(box == kw * kh)
    if len(ys) == 0:
        return None
    return int(ys.min()), int(xs.min())


def score(path, line_h=21):
    d = np.load(path)
    frames, t = d["frames"], d["t"]
    pos = [cursor(f) for f in frames]
    seen = [(i, p) for i, p in enumerate(pos) if p is not None]
    # Cell width: the commonest small forward step on one line.
    steps = [b[1][1] - a[1][1] for a, b in zip(seen, seen[1:])
             if abs(b[1][0] - a[1][0]) < line_h // 2 and 4 <= b[1][1] - a[1][1] <= 14]
    cw = float(np.median(steps)) if steps else 9.33
    fwd = same = back = wrap = unwrap = 0
    backs = []
    trail = []
    for (i, (y0, x0)), (j, (y1, x1)) in zip(seen, seen[1:]):
        dl = round((y1 - y0) / line_h)
        dc = round((x1 - x0) / cw)
        if dl == 0 and dc == 0:
            same += 1
        elif dl == 0 and dc > 0:
            fwd += 1
        elif dl == 0 and dc < 0:
            back += 1
            backs.append((round(float(t[j]), 3), dc))
        elif dl > 0:
            wrap += 1
        else:
            unwrap += 1                         # the cursor went UP a line: back across a wrap
            backs.append((round(float(t[j]), 3), f"line{dl}"))
        trail.append(f"{t[j]:.3f} {y1 // line_h} {round(x1 / cw)}")
    with open(path.replace(".npz", "-cursor.txt"), "w") as f:
        f.write("# t(s) line column -- foot's cursor as the glass showed it\n" + "\n".join(trail) + "\n")
    n = len(frames)
    rate = n / t[-1] if n > 1 and t[-1] > 0 else 0
    print(f"frames {n} ({rate:.1f}/s), cursor found in {len(seen)}, cell {cw:.2f} px")
    print(f"steps: forward {fwd}, held {same}, BACKWARD {back}, up a line {unwrap}, wraps {wrap}")
    if backs:
        print("first backward steps (t, characters): " + ", ".join(f"{a}:{b}" for a, b in backs[:12]))
    print(f"GLASS frames={n} found={len(seen)} forward={fwd} held={same} backward={back + unwrap}")


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["snap"]:
        snap(a[1], *(int(v) for v in a[2:4]))
    elif a[:1] == ["record"]:
        record(float(a[1]), *(int(v) for v in a[2:6]), a[6])
    elif a[:1] == ["compare"]:
        compare(a[1], a[2])
    elif a[:1] == ["score"]:
        score(a[1])
    else:
        print(__doc__)
        sys.exit(2)
