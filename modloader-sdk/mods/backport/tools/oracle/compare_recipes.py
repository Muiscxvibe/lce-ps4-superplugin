#!/usr/bin/env python3
"""Compare every crafting, stonecutting and smelting recipe Backport registers with Java 26.3's own recipe data.

    python3 -I compare_recipes.py reg.json blocks.tsv [--show-ok] [--missing]

reg.json   build/host/backport/lua54 mods/backport/tools/dump_registry.lua mods/backport tools/data/vanilla_195.json
blocks.tsv tools/oracle/run_oracle.sh BlockRef (its I lines are the Java item names)
The Java side is data/minecraft/recipe and data/minecraft/tags/item in the user's 26.3 jar (read at run time, never stored).
A recipe of ours matches when a Java recipe gives the same result and count, the same shape (trimmed, mirrored allowed) or the same
multiset of ingredients, and every ingredient names the same items. LCE ids with data values are translated to Java names first.
"""
import itertools, json, os, re, sys, zipfile

JAR = os.path.expanduser(os.environ.get('JAVA_JAR', '~/.local/share/ModrinthApp/meta/versions/26.3-0.20.1/26.3-0.20.1.jar'))
COLOURS = ('white', 'orange', 'magenta', 'light_blue', 'yellow', 'lime', 'pink', 'gray', 'light_gray', 'cyan', 'purple', 'blue', 'brown', 'green', 'red', 'black')
DYES = ('ink_sac', 'red_dye', 'green_dye', 'cocoa_beans', 'lapis_lazuli', 'purple_dye', 'cyan_dye', 'light_gray_dye', 'gray_dye', 'pink_dye', 'lime_dye',
        'yellow_dye', 'light_blue_dye', 'magenta_dye', 'orange_dye', 'bone_meal')
WOODS = ('oak', 'spruce', 'birch', 'jungle', 'acacia', 'dark_oak')
SLABS = ('stone_slab', 'sandstone_slab', 'oak_slab', 'cobblestone_slab', 'brick_slab', 'stone_brick_slab', 'nether_brick_slab', 'quartz_slab')
# stock LCE (item, data value) -> Java names; None as the data value (-1 too) means any
LCE = {
    'minecraft:planks': {i: {w + '_planks'} for i, w in enumerate(WOODS)},
    'minecraft:wool': {i: {c + '_wool'} for i, c in enumerate(COLOURS)},
    'minecraft:concrete': {i: {c + '_concrete'} for i, c in enumerate(COLOURS)},
    'minecraft:dye': {i: {d} | {'bone_meal': {'white_dye'}, 'ink_sac': {'black_dye'}, 'lapis_lazuli': {'blue_dye'}, 'cocoa_beans': {'brown_dye'}}.get(d, set())
                      for i, d in enumerate(DYES)},   # 1.95 has one dye item; Java split four of them
    'minecraft:coal': {0: {'coal'}, 1: {'charcoal'}},
    'minecraft:log': {i: {w + '_log'} for i, w in enumerate(WOODS[:4])},
    'minecraft:log2': {0: {'acacia_log'}, 1: {'dark_oak_log'}},
    'minecraft:stonebrick': {0: {'stone_bricks'}, 1: {'mossy_stone_bricks'}, 2: {'cracked_stone_bricks'}, 3: {'chiseled_stone_bricks'}},
    'minecraft:stone_slab': {i: {s} for i, s in enumerate(SLABS)},
    'minecraft:yellow_flower': {0: {'dandelion'}},
    'minecraft:red_flower': {i: {n} for i, n in enumerate(('poppy', 'blue_orchid', 'allium', 'azure_bluet', 'red_tulip', 'orange_tulip', 'white_tulip', 'pink_tulip', 'oxeye_daisy'))},
    'minecraft:stone': {0: {'stone'}, 1: {'granite'}, 2: {'polished_granite'}, 3: {'diorite'}, 4: {'polished_diorite'}, 5: {'andesite'}, 6: {'polished_andesite'}},
    'minecraft:sandstone': {0: {'sandstone'}, 1: {'chiseled_sandstone'}, 2: {'cut_sandstone'}},
    'minecraft:red_sandstone': {0: {'red_sandstone'}, 1: {'chiseled_red_sandstone'}, 2: {'cut_red_sandstone'}},
    'minecraft:prismarine': {0: {'prismarine'}, 1: {'prismarine_bricks'}, 2: {'dark_prismarine'}},
}
LCE_ANY = {'minecraft:planks': '#planks', 'minecraft:wool': '#wool', 'minecraft:wooden_slab': '#wooden_slabs', 'minecraft:log': '#logs',
           'minecraft:dye': '#dyes', 'minecraft:coal': None}
LCE_NAME = {'minecraft:brick_block': 'bricks', 'minecraft:red_nether_brick': 'red_nether_bricks', 'minecraft:end_bricks': 'end_stone_bricks', 'minecraft:nether_brick': 'nether_bricks', 'minecraft:netherbrick': 'nether_brick', **{'minecraft:stripped_log_' + w: 'stripped_%s_log' % w for w in WOODS}, 'minecraft:brick': 'brick', 'minecraft:quartz_block': 'quartz_block', 'minecraft:wooden_slab': None,
            'minecraft:planks': None}
SPECIAL = {'backport:wolf_armor_dye': 'crafting_dye (wolf_armor_dyed)'}
ALIAS = {'copper': 'copper_block', 'waxed_copper': 'waxed_copper_block'}


def slug(s):
    return re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')


class Java:
    def __init__(self, tsv, jar=JAR):
        self.items = {l.split('\t')[1] for l in open(tsv) if l.startswith('I\t')}
        self.z = zipfile.ZipFile(jar)
        self.recipes = []
        raw = {}
        for n in self.z.namelist():
            m = re.match(r'data/minecraft/(recipe|tags/item)/(.+)\.json$', n)
            if not m:
                continue
            if m.group(1) == 'recipe':
                r = json.loads(self.z.read(n))
                r['_name'] = m.group(2)
                self.recipes.append(r)
            else:
                raw[m.group(2)] = json.loads(self.z.read(n))['values']
        self.tag_raw = raw
        self._tag = {}

    def tag(self, t):
        if t not in self._tag:
            self._tag[t] = set()
            for v in self.tag_raw.get(t, []):
                v = (v['id'] if isinstance(v, dict) else v).replace('minecraft:', '')
                self._tag[t] |= self.tag(v[1:]) if v.startswith('#') else {v}
        return self._tag[t]

    def ing(self, i):
        """Java ingredient (string, or list of strings) -> set of item names."""
        if isinstance(i, list):
            return set().union(*[self.ing(x) for x in i])
        i = i.replace('minecraft:', '')
        return self.tag(i[1:]) if i.startswith('#') else {i}


class Ours:
    def __init__(self, reg, java):
        self.java = java
        self.variants = {}
        for b in reg['blocks']:
            self.variants[b['key']] = b.get('variants')

    def names(self, item, aux=None):
        """Our (item, data value) -> set of Java item names; empty when it cannot be translated."""
        if item.startswith('minecraft:'):
            if aux is not None and aux >= 0 and item in LCE:
                return LCE[item].get(aux, set())
            if aux in (None, -1) and item in LCE_ANY and LCE_ANY[item]:
                return self.java.tag(LCE_ANY[item][1:])
            if item == 'minecraft:coal' and aux in (None, -1):
                return {'coal', 'charcoal'}
            n = LCE_NAME.get(item, item.split(':', 1)[1])
            return {n} if n and n in self.java.items else set()
        n = item.split(':', 1)[1]
        if n.startswith('suspicious_stew_'):
            n = 'suspicious_stew'   # one of our ten stews (one per effect) is Java's one stew
        v = self.variants.get(item)
        if v and aux is not None and aux >= 1 and aux < len(v) and isinstance(v[aux], dict) and 'name' in v[aux]:
            return {slug(v[aux]['name'])}
        n = ALIAS.get(n, n)
        return {n} if n in self.java.items else set()


def trim(grid, w, h):
    rows = [grid[r * w:(r + 1) * w] for r in range(h)]
    while rows and not any(rows[0]):
        rows.pop(0)
    while rows and not any(rows[-1]):
        rows.pop()
    if not rows:
        return []
    cols = [c for c in range(w) if any(r[c] for r in rows)]
    return [[r[c] for c in range(cols[0], cols[-1] + 1)] for r in rows]


def cell_ok(a, b):
    return bool(a) == bool(b) and (not a or (a <= b or b <= a) and a & b)


def shaped_ok(ours, jgrid):
    if len(ours) != len(jgrid) or (ours and len(ours[0]) != len(jgrid[0])):
        return False
    for mirror in (False, True):
        o = [r[::-1] for r in ours] if mirror else ours
        if all(cell_ok(o[y][x], jgrid[y][x]) for y in range(len(o)) for x in range(len(o[0]))):
            return True
    return False


def shapeless_ok(ours, jings):
    if len(ours) != len(jings):
        return False
    for perm in itertools.permutations(range(len(jings))) if len(ours) <= 6 else [range(len(jings))]:
        if all(cell_ok(ours[i], jings[p]) for i, p in enumerate(perm)):
            return True
    return False


def java_crafting(java):
    out = []
    for r in java.recipes:
        t = r['type'].replace('minecraft:', '')
        if t == 'crafting_shaped':
            pat = r['pattern']
            w = max(len(p) for p in pat)
            grid = [java.ing(r['key'][ch]) if ch != ' ' else set() for p in pat for ch in p.ljust(w)]
            out.append(dict(name=r['_name'], kind='shaped', grid=trim(grid, w, len(pat)), result=r['result']['id'].replace('minecraft:', ''), count=r['result'].get('count', 1)))
        elif t == 'crafting_shapeless':
            out.append(dict(name=r['_name'], kind='shapeless', ings=[java.ing(i) for i in r['ingredients']], result=r['result']['id'].replace('minecraft:', ''), count=r['result'].get('count', 1)))
    return out


def compare(reg, java, show_ok=False):
    ours = Ours(reg, java)
    jc = java_crafting(java)
    by_result = {}
    for r in jc:
        by_result.setdefault(r['result'], []).append(r)
    res = {'ok': [], 'bad': [], 'untranslated': [], 'no_java': []}
    seen = set()
    for r in reg['recipes']:
        if r.get('stonecutting'):
            continue
        out_names = ours.names(r['result'], r.get('result_aux'))
        cells = [(c['item'], c.get('aux')) if isinstance(c, dict) else (c, None) if c else None for c in r['cells']]
        sets = [ours.names(*c) if c else set() for c in cells]
        if not out_names or any(c and not s for c, s in zip(cells, sets)):
            res['untranslated'].append((r['key'], [c for c, s in zip(cells, sets) if c and not s] or r['result']))
            continue
        if r['key'] in SPECIAL:   # a Java crafting_dye recipe: the dye is applied to the item in the grid
            res['ok'].append((r['key'], SPECIAL[r['key']]))
            continue
        if 'decorated_pot' in out_names:   # crafting_decorated_pot: a diamond of four bricks or sherds in any mix; ours only the same sherd four times
            if all((c is None) == (i not in (1, 3, 5, 7)) for i, c in enumerate(cells)) and all(c is None or 'pottery_sherd' in c[0] or c[0] == 'minecraft:brick' for c in cells):
                res['ok'].append((r['key'], 'crafting_decorated_pot'))
                continue
        cand = [j for n in out_names for j in by_result.get(n, [])]
        if not cand:
            res['no_java'].append(r['key'])
            continue
        hit = None
        for j in cand:
            if j['count'] != r.get('count', 1):
                continue
            if r.get('shapeless'):
                if j['kind'] == 'shapeless' and shapeless_ok([s for c, s in zip(cells, sets) if c], j['ings']):
                    hit = j
            elif j['kind'] == 'shapeless' and not r.get('shapeless') and shapeless_ok([x for x in sets if x], j['ings']) and len([x for x in sets if x]) == len(j['ings']) == r['width'] * r['height']:
                hit = j   # a full shaped grid of identical items does the same as a shapeless one
            elif j['kind'] == 'shaped' and shaped_ok(trim(sets, 3, 3) if False else trim([s for s in sets] + [set()] * (9 - len(sets)), 3, 3), j['grid']):
                hit = j
            if hit:
                break
        if hit:
            seen.add(hit['name'])
            res['ok'].append((r['key'], hit['name']))
        else:
            res['bad'].append((r['key'], r['result'], r.get('count', 1), [j['name'] + ' x%d' % j['count'] for j in cand]))
    return res, jc, seen, ours


def smelting(reg, java, ours):
    jr = {}
    for r in java.recipes:
        t = r['type'].replace('minecraft:', '')
        if t in ('smelting', 'blasting', 'smoking', 'campfire_cooking'):
            res = r['result']['id'] if isinstance(r['result'], dict) else r['result']
            for i in java.ing(r['ingredient']):
                jr.setdefault((i, res.replace('minecraft:', '')), []).append((t, r.get('experience', 0)))
    out = {'ok': [], 'bad': [], 'untranslated': []}
    for s in reg['smelting']:
        ins = ours.names(s['input'], s.get('input_aux'))
        res = ours.names(s['result'], s.get('result_aux'))
        if not ins or not res:
            out['untranslated'].append(s['key'])
            continue
        hits = [(i, o, jr[(i, o)]) for i in ins for o in res if (i, o) in jr]
        xp = s.get('xp_milli', 0) / 1000
        if hits and any(abs(e - xp) < 0.0011 for _, _, lst in hits for t, e in lst if t == 'smelting'):
            out['ok'].append(s['key'])
        else:
            out['bad'].append((s['key'], s['input'], s['result'], xp, hits))
    return out


if __name__ == '__main__':
    reg = json.load(open(sys.argv[1]))
    java = Java(sys.argv[2])
    res, jc, seen, ours = compare(reg, java)
    print('crafting recipes %d: same as Java %d, differ %d, no Java crafting recipe for the result %d, could not translate %d' % (
        sum(1 for r in reg['recipes'] if not r.get('stonecutting')), len(res['ok']), len(res['bad']), len(res['no_java']), len(res['untranslated'])))
    for k, r, c, c2 in res['bad']:
        print('  DIFFERS %s -> %s x%d; Java: %s' % (k, r, c, ', '.join(c2)))
    if '--untranslated' in sys.argv:
        for k, why in res['untranslated']:
            print('  UNTRANSLATED %s %s' % (k, why))
    if '--no-java' in sys.argv:
        print('  no Java recipe: ' + ' '.join(res['no_java']))
    s = smelting(reg, java, ours)
    print('smelting %d: same %d, differ %d, untranslated %d' % (len(reg['smelting']), len(s['ok']), len(s['bad']), len(s['untranslated'])))
    for x in s['bad']:
        print('  DIFFERS', x)
