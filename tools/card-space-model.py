#!/usr/bin/env python3
"""Size model for the install levels against vienne's full run (docs/card-space-lab-report.md).

Reads Alpine's aarch64 APKINDEX files (v3.24 main, community, edge/testing),
the card's copal.log, and the catalogue table; resolves each package set's
dependency closure and adds up installed size (I:) and download size (S:,
what the apk cache keeps). Prints a table. Estimates only: apk's own sizes,
nothing outside apk (npm, cargo, flatpak, source builds, checkouts)."""
import re, sys, os, json
D = sys.argv[1]
idx = {}; prov = {}
for repo in ("v3.24_main", "v3.24_community", "edge_testing"):
    rec = {}
    for line in open(os.path.join(D, "apkidx", repo, "APKINDEX"), encoding="utf-8", errors="replace"):
        line = line.rstrip("\n")
        if not line:
            if "P" in rec:
                rec["repo"] = repo
                n = rec["P"]
                if n not in idx or repo != "edge_testing":
                    if n not in idx or idx[n]["repo"] == "edge_testing":
                        idx[n] = rec
            rec = {}; continue
        k, _, v = line.partition(":")
        rec[k] = v
for n, r in idx.items():
    for p in r.get("p", "").split():
        p = re.split(r"[=<>~]", p)[0]
        prov.setdefault(p, []).append(n)

def resolve(tok):
    if tok.startswith("!"): return None
    t = re.split(r"[=<>~]", tok)[0]
    if t in idx: return t
    c = prov.get(t)
    return sorted(c)[0] if c else None

def closure(names):
    seen = set(); stack = []; missing = []
    for n in names:
        r = resolve(n.split("@")[0])
        (stack.append(r) if r else missing.append(n))
    while stack:
        n = stack.pop()
        if n in seen: continue
        seen.add(n)
        for d in idx[n].get("D", "").split():
            r = resolve(d)
            if r and r not in seen: stack.append(r)
    return seen, missing

def size(s):
    I = sum(int(idx[n].get("I", 0)) for n in s); S = sum(int(idx[n].get("S", 0)) for n in s)
    return I, S

# the log: requested packages per stage, and which were skipped
stage = None; req = {}; skip = {}
for line in open(os.path.join(D, "model", "vienne-copal.log"), errors="replace"):
    m = re.match(r"^== AUTO: stage (\d+)", line)
    if m: stage = int(m.group(1)); continue
    m = re.match(r"^   ([A-Za-z0-9][\w.+-]*(?:@\w+)?) \((\d+)s\)\s*$", line)
    if m and stage: req.setdefault(stage, []).append(m.group(1)); continue
    m = re.match(r"^!! skipped (\S+) -- (.*)", line)
    if m and stage: skip.setdefault(stage, {})[m.group(1)] = m.group(2).strip()
ok = {s: [p for p in req[s] if p not in skip.get(s, {})] for s in req}

cat = [l.split("|") for l in open(os.path.join(D, "model", "catalogue.txt")) if l.count("|") >= 5]
def gate_ok(g):
    for t in g.split(","):
        if t in ("*", "64"): continue
        if t == "!a64": return False
    return True
cat = [r for r in cat if gate_ok(r[5].strip())]
excl = re.compile(r"^(gimp|blender|freecad|kicad|libreoffice-writer|calibre@testing|texlive-full|krita|chromium|com\.brave\.Browser@flathub|remmina|filezilla)$")
def pkgs(rows): return [p for r in rows for p in r[2].split() if not p.endswith("@flathub") and not excl.match(p)]
cat_all = pkgs(cat)
cat_full = [p for p in cat_all if p not in ("dillo", "netsurf", "badwolf")]
cat_term = pkgs([r for r in cat if r[4] in ("t", "h")])

GRAPHICAL_7 = {"geany", "chromium", "st", "sakura", "xfce4-terminal", "terminator", "lxterminal",
               "cool-retro-term", "tilda", "guake@testing", "guake"}
base = ["alpine-base", "linux-rpi", "raspberrypi-bootloader", "openssh", "e2fsprogs", "doas"]
early = base + sum((ok.get(s, []) for s in (1, 2, 3, 5, 6, 8)), [])
st7_console = [p for p in ok.get(7, []) if p not in GRAPHICAL_7]
st10_console = [p for p in ok.get(10, []) if p not in ("feh", "gpicview")]

sets = {
    "vienne as run (stages 1-10, 12 up to the full disk)": early + sum((ok.get(s, []) for s in (4, 17, 7, 10, 12)), []),
    "full: stages 1-10 and all of stage 12 (not 14, 18, 9)": early + sum((ok.get(s, []) for s in (4, 17, 7, 10)), []) + cat_full,
    "console: 1-3, 5-8, 10, 12 terminal rows": early + st7_console + st10_console + cat_term,
    "stage 7 as run, alone": ok.get(7, []),
    "stage 7 at console, alone": st7_console,
    "stage 12 everything (full), alone": cat_full,
    "stage 12 terminal rows (console), alone": cat_term,
}
out = []
for name, names in sets.items():
    c, miss = closure(names)
    I, S = size(c)
    out.append((name, len(set(names)), len(c), I, S, len(miss)))
print("| Set | Asked for | With dependencies | Installed (GiB) | Downloads, the apk cache (GiB) | Not in the index |")
print("|---|---:|---:|---:|---:|---:|")
for name, a, c, I, S, m in out:
    print("| %s | %d | %d | %.2f | %.2f | %d |" % (name, a, c, I / 2**30, S / 2**30, m))
print()
print("stage-7 requested ok:", len(ok.get(7, [])), " stage-12 requested:", len(req.get(12, [])), " stage-12 skipped full:",
      sum(1 for v in skip.get(12, {}).values() if "full" in v))
print("catalogue rows (a64):", len(cat), " terminal rows:", sum(1 for r in cat if r[4] in ("t","h")))
# the biggest twenty in the full set
c, _ = closure(sets["full: stages 1-10 and all of stage 12 (not 14, 18, 9)"])
big = sorted(c, key=lambda n: -int(idx[n].get("I", 0)))[:15]
print("largest packages in the full set:", ", ".join("%s %.0f MiB" % (n, int(idx[n]["I"]) / 2**20) for n in big))
c, _ = closure(cat_term); b0, _ = closure(early + st7_console + st10_console)
extra = c - b0
big = sorted(extra, key=lambda n: -int(idx[n].get("I", 0)))[:15]
print("largest the terminal rows add over stages 1-10 at console:", ", ".join("%s %.0f MiB" % (n, int(idx[n]["I"]) / 2**20) for n in big))
I, Sz = size(extra); print("terminal rows' own addition: %.2f GiB installed, %.2f GiB cache" % (I/2**30, Sz/2**30))
