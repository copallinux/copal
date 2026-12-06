#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Paul Richeson -- part of Copal Linux.
"""animate.py -- glass.py recordings as an animated GIF, played on their own clock.

  animate.py OUT.gif [--slow N] [--from S] [--secs S] LABEL=RUN.npz [LABEL=RUN.npz ...]

Each recording is a panel, stacked, with its label over it. Every panel shows,
at each tick of a 50 ms clock, the frame that was on the glass at that moment
(the latest frame read at or before it), so the panels run in step. A frame
whose cursor stands behind the one before is tagged BACK; a frame with a
second cursor still on the screen is tagged GHOST. --slow 4 plays at a quarter
of the speed; --from and --secs cut a stretch of each recording, counted from
its own first frame.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from figures import trace  # noqa: E402
from glass import cursors  # noqa: E402

TICK = 0.05
BAR = 30
HEAD = 30


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def panel_frames(path):
    frames, t, step, pos, _ = trace(path)
    t = t - t[0]
    at = {p[0]: p for p in pos}
    ghost = [len(cursors(f, step)) > 1 for f in frames]
    back, prev = [], None
    for i in range(len(frames)):
        p = at.get(i)
        back.append(bool(p and prev and p[2] < prev[2]))
        if p:
            prev = p
    ys = [p[4] for p in pos]
    return frames, t, step, back, ghost, (min(ys), max(ys)) if ys else (0, 0)


def main():
    a = sys.argv[1:]
    if not a or a[0].startswith("-"):
        print(__doc__)
        sys.exit(2)
    out, a = a[0], a[1:]
    slow, start, secs, runs = 1.0, 0.0, None, []
    while a:
        k = a.pop(0)
        if k == "--slow":
            slow = float(a.pop(0))
        elif k == "--from":
            start = float(a.pop(0))
        elif k == "--secs":
            secs = float(a.pop(0))
        else:
            label, path = k.split("=", 1)
            runs.append((label, panel_frames(path)))
    # One crop for every panel: the lines that were typed on, and a margin.
    lo = min(r[5][0] for _, r in runs)
    hi = max(r[5][1] for _, r in runs)
    step = runs[0][1][2]
    h = runs[0][1][0].shape[1] * step
    y0 = max(0, (lo - 1) * 21 + 6)
    y1 = min(h, (hi + 2) * 21 + 6)
    w = runs[0][1][0].shape[2]
    end = min(r[1][-1] for _, r in runs)
    if secs:
        end = min(end, start + secs)
    ticks = np.arange(start, end, TICK)
    f_label, f_tag = font(17), font(17)
    ph = (y1 - y0) + BAR
    images = []
    for tk in ticks:
        im = Image.new("RGB", (w, HEAD + ph * len(runs)), "white")
        d = ImageDraw.Draw(im)
        for k, (label, (frames, t, st, back, ghost, _)) in enumerate(runs):
            i = int(np.searchsorted(t, tk, side="right")) - 1
            i = max(i, 0)
            g = np.repeat(frames[i], st, axis=0)[y0:y1]
            top = HEAD + k * ph
            im.paste(Image.fromarray(g).convert("RGB"), (0, top + BAR))
            d.rectangle([0, top, w, top + BAR - 1], fill=(25, 25, 25))
            d.text((10, top + 6), label, fill=(240, 240, 240), font=f_label)
            tags = []
            # a tag stays up for 0.3 s of the recording's time, so the eye can catch it
            recent = [j for j in range(i, -1, -1) if t[i] - t[j] <= 0.3]
            if any(back[j] for j in recent):
                tags.append(("BACK", (236, 70, 71)))
            if ghost[i]:
                tags.append(("GHOST", (242, 166, 0)))
            x = w - 10
            for text, col in reversed(tags):
                tw = d.textlength(text, font=f_tag)
                d.rectangle([x - tw - 12, top + 4, x, top + BAR - 5], fill=col)
                d.text((x - tw - 6, top + 6), text, fill=(25, 25, 25), font=f_tag)
                x -= tw + 20
        d.rectangle([0, 0, w, HEAD - 1], fill=(255, 255, 255))
        d.text((10, 5), "bosporus, Matrox G200eW: read from the card's VRAM", fill=(90, 90, 90), font=f_label)
        clock = f"{tk:5.2f} s" + ("" if slow == 1 else f"  1/{slow:g} speed")
        d.text((w - 10 - d.textlength(clock, font=f_label), 5), clock, fill=(90, 90, 90), font=f_label)
        images.append(im.convert("P", palette=Image.ADAPTIVE, colors=32))
    dur = int(round(TICK * 1000 * slow))
    images[0].save(out, save_all=True, append_images=images[1:], duration=dur, loop=0, optimize=True,
                   disposal=1)
    print(f"{out}: {len(images)} frames, {w}x{HEAD + ph * len(runs)}, {dur} ms each "
          f"({len(images) * dur / 1000:.1f} s), {os.path.getsize(out) / 1e6:.2f} MB")
    return images


if __name__ == "__main__":
    main()
