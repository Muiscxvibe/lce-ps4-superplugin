"""Turn TreeBake output into scripts/lib/tree_data.lua.

  1. javac -cp <26.3 client jar + libraries> TreeBake.java   (needs Java 25 to run, the client jar and its libraries on the class path)
  2. for g in CHERRY POPLAR MANGROVE AZALEA: java TreeBake $g 32 > tree_$g.txt;  java TreeBake PALE_OAK 20 5000 mega > tree_PALE_OAK.txt
     (keep the lines starting with "S " and "B ")
  3. python3 -I bake_trees.py <out: scripts/lib/tree_data.lua> <directory with the tree_*.txt files>
"""
import re, sys
S = sys.argv[2].rstrip("/") + "/"   # the directory holding tree_<GROWER>.txt
ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
AXIS = {"y": 0, "x": 4, "z": 8}
LOGS = {"cherry_log", "mangrove_log", "pale_oak_log", "poplar_log"}
LEAVES = {"cherry_leaves", "mangrove_leaves", "pale_oak_leaves", "red_poplar_leaves", "orange_poplar_leaves", "yellow_poplar_leaves",
          "azalea_leaves", "flowering_azalea_leaves"}
SOFT = {"moss_carpet", "pale_moss_carpet", "pale_moss_block", "pale_hanging_moss"}
VINE = {"south": 1, "west": 2, "north": 4, "east": 8}


def mapped(state):
    m = re.match(r"Block\{minecraft:(\w+)\}(?:\[(.*)\])?", state)
    name, props = m.group(1), dict(p.split("=") for p in (m.group(2) or "").split(",") if p)
    if name in LOGS:
        return ("backport:" + name, AXIS[props["axis"]], "solid")
    if name == "creaking_heart":
        return ("backport:creaking_heart_natural_dormant", AXIS[props["axis"]], "solid")
    if name == "oak_log":
        return ("minecraft:log", AXIS[props["axis"]], "solid")
    if name in LEAVES:
        return ("backport:" + name, 0, "leaf")
    if name == "dirt":
        return ("minecraft:dirt", 0, "ground")
    if name == "rooted_dirt":
        return ("backport:rooted_dirt", 0, "ground")
    if name == "mangrove_roots":
        return ("backport:mangrove_roots", 0, "solid")
    if name == "muddy_mangrove_roots":
        return ("backport:muddy_mangrove_roots", AXIS[props.get("axis", "y")], "ground")
    if name in SOFT:
        return ("backport:" + name, 0, "leaf")
    if name == "vine":
        d = sum(bit for side, bit in VINE.items() if props.get(side) == "true")
        return ("minecraft:vine", d, "leaf") if d else None
    return None


out = ["-- Samples of Java 26.3's own sapling trees, baked by running its TreeFeature headless (tools/bake_trees: 32 seeds each, 20 for the 2x2",
       "-- pale oak). Each sample is cells of 4 characters (x + 32, y + 16, z + 32 and the palette index, 6 bits each, base 64 'A-Za-z0-9+/'),",
       "-- relative to the sapling (the north-west sapling of a 2x2). A palette entry is {block key, data, kind}: solid (must be free), leaf",
       "-- (only into air), ground (always).", "return {"]
for name, f in (("cherry", "CHERRY"), ("poplar", "POPLAR"), ("mangrove", "MANGROVE"), ("azalea", "AZALEA"), ("pale_oak", "PALE_OAK"), ("pale_oak_creaking", "PALE_OAK_CREAKING")):
    samples, cur, ok = [], None, True
    for line in open(S + f"tree_{f}.txt"):
        line = line.rstrip("\n")
        if line.startswith("S "):
            if cur is not None and ok:
                samples.append(cur)
            cur, ok = [], line.endswith("true")
        elif line.startswith("B "):
            _, x, y, z, st = line.split(" ", 4)
            cur.append((int(x), int(y), int(z), st))
    if cur is not None and ok:
        samples.append(cur)
    if name == "pale_oak_creaking":
        # CreakingHeartDecorator (probability 1.0): shuffle the tree's logs, the first log with a log on all six sides becomes a dormant
        # natural creaking heart (the oracle's decorator context cannot read those cells, so the rule is applied here, uniformly among them)
        import random
        rng = random.Random(263)
        D6 = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]
        for i, cells in enumerate(samples):
            logs = {(x, y, z) for x, y, z, st in cells if "pale_oak_log" in st}
            cand = sorted(p for p in logs if all((p[0] + d[0], p[1] + d[1], p[2] + d[2]) in logs for d in D6))
            if cand:
                hx, hy, hz = rng.choice(cand)
                samples[i] = [(x, y, z, "Block{minecraft:creaking_heart}[axis=y,state=dormant,natural=true]" if (x, y, z) == (hx, hy, hz) else st)
                              for x, y, z, st in cells]
    palette, index, enc = [], {}, []
    for cells in samples:
        s = []
        for x, y, z, st in cells:
            mp = mapped(st)
            if mp is None:
                continue
            if mp not in index:
                index[mp] = len(palette)
                palette.append(mp)
            c = index[mp]
            assert -32 <= x < 32 and -16 <= y < 48 and -32 <= z < 32 and c < 64, (name, x, y, z, c)
            v = ((x + 32) << 18) | ((y + 16) << 12) | ((z + 32) << 6) | c
            s.append(ALPHA[(v >> 18) & 63] + ALPHA[(v >> 12) & 63] + ALPHA[(v >> 6) & 63] + ALPHA[v & 63])
        enc.append("".join(s))
    out.append(f"  {name} = {{")
    out.append("    palette = {" + ", ".join('{"%s", %d, "%s"}' % p for p in palette) + "},")
    out.append("    samples = {")
    for e in enc:
        out.append(f'      "{e}",')
    out.append("    },")
    out.append("  },")
    print(name, len(samples), "samples,", len(palette), "palette,", sum(len(e) // 4 for e in enc), "cells", file=sys.stderr)
out.append("}")
open(sys.argv[1], "w").write("\n".join(out) + "\n")
