#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
"""figures.py -- the post-mortem's figures, from two glass.py recordings.

  figures.py STOCK.npz FIX.npz OUTDIR [SECONDS]

  OUTDIR/cursor-trace.svg   where the cursor was on the glass, frame by frame,
                            stock above and the fix below, over the SECONDS (3)
                            of the stock run with the most backward steps
  OUTDIR/frames.png         consecutive frames from the card's memory across
                            one backward step of the stock run
  prints the numbers behind both, and a table of every backward step
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glass import cursors  # noqa: E402

LINE_H = 21
CELL_W = 9.0


def trace(path):
    d = np.load(path)
    frames, t = d["frames"], d["t"]
    step = int(d["step"]) if "step" in d.files else 1
    found = [cursors(f, step) for f in frames]
    ys = [max(c)[0] for c in found if c]
    y0 = min(ys) if ys else 0
    pts = []
    for i, c in enumerate(found):
        if not c:
            continue
        y, x = max(c)
        pts.append((i, float(t[i]), round((y - y0) / LINE_H), round(x / CELL_W), len(c) - 1))
    width = max(p[3] for p in pts) + 1 if pts else 1          # columns on a line
    pos = [(i, tt, ln * width + col, g, ln, col) for i, tt, ln, col, g in pts]
    return frames, t, step, pos, width


def backward(pos):
    return [(a, b) for a, b in zip(pos, pos[1:]) if b[2] < a[2]]


def window(pos, secs):
    """Start of the SECONDS-long window with the most backward steps."""
    backs = [b[1] for _, b in backward(pos)]
    if not backs:
        return pos[0][1] if pos else 0.0
    best = max(backs, key=lambda s: sum(s <= u < s + secs for u in backs))
    return max(pos[0][1], best - 0.25)


SVG_STYLE = """<style>
  .surface { fill: #ffffff; }  .grid { stroke: #e6e6e6; stroke-width: 1; }
  .axis { stroke: #8c8c8c; stroke-width: 1; }  .ink { fill: #191919; }  .ink2 { fill: #666666; }
  .stock { stroke: #f47230; fill: #f47230; }  .fix { stroke: #257de0; fill: #257de0; }
  .back { stroke: #191919; fill: none; stroke-width: 1.5; }
  .line { fill: none; stroke-width: 2; stroke-linejoin: round; }
  text { font: 12px -apple-system, "Segoe UI", Helvetica, Arial, sans-serif; }
  .title { font-weight: 600; font-size: 13px; }
  @media (prefers-color-scheme: dark) {
    .surface { fill: #191919; }  .grid { stroke: #333333; }  .axis { stroke: #777777; }
    .ink { fill: #efefef; }  .ink2 { fill: #9c9c9c; }
    .stock { stroke: #e76624; fill: #e76624; }  .fix { stroke: #338ced; fill: #338ced; }
    .back { stroke: #efefef; }
  }
</style>"""


def panel(out, pos, t0, secs, ymin, ymax, top, cls, title, W=760, H=190, L=58, R=16):
    pw, ph = W - L - R, H - 62
    px = lambda tt: L + (tt - t0) / secs * pw                       # noqa: E731
    py = lambda v: top + 34 + ph - (v - ymin) / max(ymax - ymin, 1) * ph   # noqa: E731
    inwin = [p for p in pos if t0 <= p[1] <= t0 + secs]
    backs = [(a, b) for a, b in backward(pos) if t0 <= b[1] <= t0 + secs]
    out.append(f'<text class="ink title" x="{L}" y="{top + 18}">{title}</text>')
    out.append(f'<text class="ink2" x="{W - R}" y="{top + 18}" text-anchor="end">'
               f'{len(inwin)} frames, {len(backs)} backward</text>')
    span = ymax - ymin
    stepv = 5 if span <= 40 else 10 if span <= 90 else 20
    k = 0
    while ymin + k * stepv <= ymax:
        v = ymin + k * stepv
        out.append(f'<line class="grid" x1="{L}" x2="{L + pw}" y1="{py(v):.1f}" y2="{py(v):.1f}"/>')
        out.append(f'<text class="ink2" x="{L - 8}" y="{py(v) + 4:.1f}" text-anchor="end">{k * stepv}</text>')
        k += 1
    out.append(f'<line class="axis" x1="{L}" x2="{L + pw}" y1="{top + 34 + ph}" y2="{top + 34 + ph}"/>')
    for k in range(int(secs / 0.5) + 1):
        x = px(t0 + k * 0.5)
        out.append(f'<line class="axis" x1="{x:.1f}" x2="{x:.1f}" y1="{top + 34 + ph}" y2="{top + 38 + ph}"/>')
        out.append(f'<text class="ink2" x="{x:.1f}" y="{top + 52 + ph}" text-anchor="middle">{k * 0.5:.1f} s</text>')
    if inwin:
        d = " ".join(f'{"M" if j == 0 else "L"}{px(p[1]):.1f},{py(p[2]):.1f}' for j, p in enumerate(inwin))
        out.append(f'<path class="{cls} line" d="{d}"/>')
        for p in inwin:
            out.append(f'<circle class="{cls}" cx="{px(p[1]):.1f}" cy="{py(p[2]):.1f}" r="3"><title>'
                       f'{p[1] - t0:.3f} s: line {p[4]}, column {p[5]}</title></circle>')
    for a, b in backs:
        out.append(f'<circle class="back" cx="{px(b[1]):.1f}" cy="{py(b[2]):.1f}" r="6.5"><title>'
                   f'{b[1] - t0:.3f} s: back {a[2] - b[2]} characters</title></circle>')


def svg(stock, fix, secs, path):
    ts = window(stock, secs)
    # The fix run, over the same stretch of its own typing.
    tf = ts - stock[0][1] + fix[0][1] if fix else 0.0
    ws = [p[2] for p in stock if ts <= p[1] <= ts + secs]
    wf = [p[2] for p in fix if tf <= p[1] <= tf + secs]
    span = max((max(ws) - min(ws)) if ws else 1, (max(wf) - min(wf)) if wf else 1) + 2
    W, H = 760, 2 * 190 + 40
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
           'role="img" aria-labelledby="t d">',
           '<title id="t">The cursor on the glass, frame by frame: stock Hyprland 0.54.3 and with copal glfinish</title>',
           '<desc id="d">Characters typed against time, read from the Matrox VRAM while a terminal types 20 '
           'characters a second. Ringed points are frames where the cursor stood behind the frame before.</desc>',
           SVG_STYLE, f'<rect class="surface" width="{W}" height="{H}"/>']
    ms = min(ws) if ws else 0
    mf = min(wf) if wf else 0
    panel(out, stock, ts, secs, ms, ms + span, 0, "stock", "Stock Hyprland 0.54.3 (glFlush)")
    panel(out, fix, tf, secs, mf, mf + span, 190, "fix", "With copal glfinish (glFinish)")
    out.append(f'<text class="ink2" x="12" y="{H / 2:.0f}" transform="rotate(-90 12 {H / 2:.0f})" '
               'text-anchor="middle">characters typed</text>')
    out.append(f'<text class="ink2" x="58" y="{H - 8}">Ringed: the glass showed the cursor behind '
               'where the frame before had it.</text>')
    out.append('</svg>')
    with open(path, "w") as f:
        f.write("\n".join(out) + "\n")
    return ts, tf


def strip(frames, step, pos, path, n=8):
    """n consecutive frames around the stock run's first clean backward step,
    cropped to the cursor's line and the one above it, rows restored."""
    from PIL import Image, ImageDraw, ImageFont
    backs = backward(pos)
    if not backs:
        return None
    a, b = backs[min(len(backs) - 1, len(backs) // 2)]
    i0 = max(0, pos.index(a) - 3)
    sel = pos[i0:i0 + n]
    ln = max(p[4] for p in sel)
    ys = [max(cursors(frames[p[0]], step))[0] for p in sel]
    yc = int(np.median(ys))
    r0, r1 = max(0, (yc - LINE_H - 4) // step), min(frames.shape[1], (yc + LINE_H + 4) // step)
    cols = [p[5] for p in sel]
    c0 = max(0, int((min(cols) - 14) * CELL_W))
    c1 = min(frames.shape[2], int((max(cols) + 6) * CELL_W))
    scale = 2
    tiles = []
    for p in sel:
        crop = frames[p[0], r0:r1, c0:c1]
        crop = np.repeat(crop, step, axis=0)                      # every third row, restored
        im = Image.fromarray(crop).resize((crop.shape[1] * scale, crop.shape[0] * scale), Image.NEAREST)
        tiles.append((p, im.convert("RGB")))
    tw, th = tiles[0][1].size
    cols, gut, pad = 2, 118, 10
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (gut + tw) + (cols + 1) * pad, rows * (th + pad) + pad), "white")
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.load_default(size=17)
    except TypeError:                                   # Pillow before 10.1
        font = ImageFont.load_default()
    for k, (p, im) in enumerate(tiles):
        r, c = divmod(k, cols)
        x = pad + c * (gut + tw + pad)
        y = pad + r * (th + pad)
        sheet.paste(im, (x + gut, y))
        back = k > 0 and p[2] < tiles[k - 1][0][2]
        draw.text((x + 4, y + th // 2 - 20), f"{p[1] - sel[0][1]:.3f} s", fill=(25, 25, 25), font=font)
        draw.text((x + 4, y + th // 2 + 2), "BACK" if back else f"col {p[5]}",
                  fill=(216, 31, 20) if back else (25, 25, 25), font=font)
    sheet.save(path)
    return sel, ln


def main():
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(2)
    sp, fp, outdir = sys.argv[1:4]
    secs = float(sys.argv[4]) if len(sys.argv) > 4 else 3.0
    os.makedirs(outdir, exist_ok=True)
    sf, st, sstep, spos, sw = trace(sp)
    _, _, _, fpos, fw = trace(fp)
    for name, pos, w in (("stock", spos, sw), ("fix", fpos, fw)):
        bk = backward(pos)
        sizes = sorted(a[2] - b[2] for a, b in bk)
        print(f"{name}: {len(pos)} frames with a cursor, {w} columns a line, {len(bk)} backward"
              + (f", sizes {sizes[:20]}" if sizes else ""))
    ts, tf = svg(spos, fpos, secs, os.path.join(outdir, "cursor-trace.svg"))
    print(f"cursor-trace.svg: stock from {ts:.2f} s, fix from {tf:.2f} s, {secs:.1f} s each")
    r = strip(sf, sstep, spos, os.path.join(outdir, "frames.png"))
    print("frames.png: " + ("no backward step to show" if not r else
                             f"{len(r[0])} frames from {r[0][0][1]:.3f} s, columns " + " ".join(str(p[5]) for p in r[0])))
    print("backward steps, stock (t, from column, to column, characters):")
    for a, b in backward(spos)[:40]:
        print(f"  {b[1]:7.3f}  line {a[4]} col {a[5]} -> line {b[4]} col {b[5]}  -{a[2] - b[2]}")


if __name__ == "__main__":
    main()
