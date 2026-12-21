#!/usr/bin/env python3
"""Writes scripts/lib/stonecut_data.lua from Java 26.3's stonecutting recipes (jar: data/minecraft/recipe/*stonecutting*.json).
usage: gen_stonecut.py <jar> <keys.txt (feature<TAB>block key, from a Lua dump)> <needs.txt> <out.lua>"""
import sys, json, zipfile, collections
jar, keysf, needsf, out = sys.argv[1:5]
keys = {l.split()[1]: l.split()[0] for l in open(keysf)}
needs = {}
for l in open(needsf):
    p = l.rstrip('\n').split('\t')
    needs[p[0]] = set(x for x in (p[1] if len(p) > 1 else '').split(',') if x)
def closure(f):
    seen, st = set(), [f]
    while st:
        x = st.pop()
        if x in seen: continue
        seen.add(x); st.extend(needs.get(x, ()))
    return seen
TUFF = {"tuff": 0, "polished_tuff": 1, "tuff_bricks": 2, "chiseled_tuff": 3, "chiseled_tuff_bricks": 4}
STAGES = ["", "exposed_", "weathered_", "oxidized_"]
# stock items (1.95 keys and data values); None = no stock block for it
STOCK = {
 "stone": ("minecraft:stone", 0), "cobblestone": ("minecraft:cobblestone", 0), "stone_bricks": ("minecraft:stonebrick", 0),
 "chiseled_stone_bricks": ("minecraft:stonebrick", 3), "bricks": ("minecraft:brick_block", 0), "nether_bricks": ("minecraft:nether_brick", 0),
 "sandstone": ("minecraft:sandstone", 0), "chiseled_sandstone": ("minecraft:sandstone", 1), "cut_sandstone": ("minecraft:sandstone", 2),
 "red_sandstone": ("minecraft:red_sandstone", 0), "chiseled_red_sandstone": ("minecraft:red_sandstone", 1), "cut_red_sandstone": ("minecraft:red_sandstone", 2),
 "quartz_block": ("minecraft:quartz_block", 0), "chiseled_quartz_block": ("minecraft:quartz_block", 1), "quartz_pillar": ("minecraft:quartz_block", 2),
 "purpur_block": ("minecraft:purpur_block", 0), "purpur_pillar": ("minecraft:purpur_pillar", 0), "end_stone": ("minecraft:end_stone", 0),
 "end_stone_bricks": ("minecraft:end_bricks", 0), "prismarine": ("minecraft:prismarine", 0), "prismarine_bricks": ("minecraft:prismarine", 1),
 "dark_prismarine": ("minecraft:prismarine", 2), "mossy_cobblestone": ("minecraft:mossy_cobblestone", 0), "mossy_stone_bricks": ("minecraft:stonebrick", 1),
 "granite": ("minecraft:stone", 1), "polished_granite": ("minecraft:stone", 2), "diorite": ("minecraft:stone", 3), "polished_diorite": ("minecraft:stone", 4),
 "andesite": ("minecraft:stone", 5), "polished_andesite": ("minecraft:stone", 6),
 "stone_slab": ("minecraft:stone_slab", 0), "sandstone_slab": ("minecraft:stone_slab", 1), "cobblestone_slab": ("minecraft:stone_slab", 3),
 "brick_slab": ("minecraft:stone_slab", 4), "stone_brick_slab": ("minecraft:stone_slab", 5), "nether_brick_slab": ("minecraft:stone_slab", 6),
 "quartz_slab": ("minecraft:stone_slab", 7), "red_sandstone_slab": ("minecraft:stone_slab_2", 0),
 "cobblestone_wall": ("minecraft:cobblestone_wall", 0), "mossy_cobblestone_wall": ("minecraft:cobblestone_wall", 1),
}
for n in ["stone", "cobblestone", "brick", "stone_brick", "nether_brick", "sandstone", "red_sandstone", "quartz", "purpur", "prismarine", "dark_prismarine",
          "mossy_cobblestone", "mossy_stone_brick", "granite", "diorite", "andesite", "smooth_quartz", "smooth_sandstone", "smooth_red_sandstone",
          "red_nether_brick", "end_stone_brick", "prismarine_brick"]:
    pass
STAIRS = {"stone_stairs": "stone_stairs", "cobblestone_stairs": "cobblestone_stairs", "brick_stairs": "brick_stairs", "stone_brick_stairs": "stone_brick_stairs",
          "nether_brick_stairs": "nether_brick_stairs", "sandstone_stairs": "sandstone_stairs", "red_sandstone_stairs": "red_sandstone_stairs",
          "quartz_stairs": "quartz_stairs", "purpur_stairs": "purpur_stairs", "prismarine_stairs": "prismarine_stairs",
          "prismarine_brick_stairs": "prismarine_bricks_stairs", "dark_prismarine_stairs": "dark_prismarine_stairs", "mossy_cobblestone_stairs": "mossy_cobblestone_stairs",
          "mossy_stone_brick_stairs": "mossy_stone_brick_stairs", "granite_stairs": "granite_stairs", "diorite_stairs": "diorite_stairs", "andesite_stairs": "andesite_stairs",
          "smooth_quartz_stairs": "smooth_quartz_stairs", "smooth_sandstone_stairs": "smooth_sandstone_stairs", "smooth_red_sandstone_stairs": "smooth_red_sandstone_stairs",
          "red_nether_brick_stairs": "red_nether_brick_stairs", "end_stone_brick_stairs": "end_brick_stairs"}
for j, s in STAIRS.items(): STOCK[j] = ("minecraft:" + s, 0)
CONC = ["white","orange","magenta","light_blue","yellow","lime","pink","gray","light_gray","cyan","purple","blue","brown","green","red","black"]
def resolve(jid):
    """-> (item key, aux, owner feature or None for stock). None if it does not exist in 1.95 + Backport."""
    j = jid
    if j in TUFF: return ("backport:tuff", TUFF[j], "tuff_blocks")
    w = j.startswith("waxed_"); b = j[6:] if w else j
    for s, pre in enumerate(STAGES):
        if b.startswith(pre) and (pre or True):
            rest = b[len(pre):]
            if pre == "" and any(b.startswith(p) for p in STAGES[1:]): continue
            fam = {"copper_block": 0, "copper": 0, "cut_copper": 1, "chiseled_copper": 2}.get(rest)
            if fam is not None and (pre or rest != "copper"):
                return ("backport:waxed_copper" if w else "backport:copper", fam * 4 + s, "copper_waxing" if w else ("chiseled_copper" if fam == 2 else "cut_copper_steps" if fam == 1 else "copper"))
    for i, c in enumerate(CONC):
        if j == c + "_concrete": return ("minecraft:concrete", i, "wool_concrete_steps")
    if "backport:" + j in keys: return ("backport:" + j, None, keys["backport:" + j])
    if j in STOCK: return (STOCK[j][0], STOCK[j][1], None)
    return None
rows = collections.OrderedDict()
skipped = collections.Counter(); bad = []
z = zipfile.ZipFile(jar)
for n in sorted(z.namelist()):
    if not (n.startswith("data/minecraft/recipe/") and "stonecutting" in n and n.endswith(".json")): continue
    j = json.loads(z.read(n)); ing = j["ingredient"]
    if not isinstance(ing, str): print("non-simple ingredient", n); continue
    r = j["result"]; cnt = r.get("count", 1) if isinstance(r, dict) else j.get("count", 1)
    rid = (r["id"] if isinstance(r, dict) else r).replace("minecraft:", ""); iid = ing.replace("minecraft:", "")
    a, b = resolve(iid), resolve(rid)
    if not a or not b: skipped[rid] += 1; continue
    owner = b[2] or "stonecutting"
    if b[2] is None and a[2] is not None: owner = a[2]   # a stock result of a mod ingredient (none today)
    if a[0] in ("backport:copper", "backport:waxed_copper") and owner != "stonecutting": a = (a[0], a[1], owner if a[0] != "backport:copper" else "copper")   # palette blocks are always registered
    if owner != "stonecutting" and a[2] and a[2] not in closure(owner) and a[2] != owner:
        bad.append((iid, rid, a[2], owner)); continue
    if owner == "stonecutting" and a[2]: bad.append((iid, rid, a[2], owner)); continue
    rows.setdefault(owner, []).append((a, b, cnt, iid, rid))
def spec(x): return "%s|%d" % (x[0], x[1]) if x[1] is not None else x[0]
with open(out, "w") as f:
    f.write("-- Generated by tools/gen_stonecut.py from Java 26.3's stonecutting recipes. Do not edit.\n-- owner feature -> {input, result, count, input id, result id}; \"key|aux\" is a data value of a palette / stock block.\nreturn {\n")
    for o, rs in rows.items():
        f.write("  [%s] = {\n" % json.dumps(o))
        for a, b, c, i, r in rs: f.write("    {%s, %s, %d, %s, %s},\n" % (json.dumps(spec(a)), json.dumps(spec(b)), c, json.dumps(i), json.dumps(r)))
        f.write("  },\n")
    f.write("}\n")
print("rows", sum(len(v) for v in rows.values()), "owners", {k: len(v) for k, v in rows.items()})
print("skipped (no 1.95/Backport block)", sum(skipped.values()), sorted(skipped))
print("owner closure violations", bad)
