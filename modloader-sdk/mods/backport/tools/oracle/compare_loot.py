#!/usr/bin/env python3
"""Compare the block drops Backport registers with Java 26.3's block loot tables, by expected count per item at Fortune 0..3.

    python3 -I compare_loot.py reg.json blocks.tsv

Java side: data/minecraft/loot_table/blocks/<name>.json from the user's jar, evaluated as an expectation with the mining tool a
plain non-silk-touch pickaxe or axe of the right tier at Fortune f (silk touch, shears and fire/explosion conditions off, "survives
explosion" on). A table that needs a block state (block_state_property), an unknown condition or function is skipped and listed.
Our side: `loot` entries (chance per Fortune level, count, ore_drops / uniform bonus), else `drop` with drop_min / drop_max (Fortune
only with ore_drops), else the block itself; `no_drop` drops nothing. Silk touch gives the block itself on both sides and is not
compared.
"""
import json, os, re, sys, zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compare_blocks as CB, compare_recipes as CR   # noqa: E402

JAR = CB.JAR


# Open differences, each with its reason: (regex over our block name, reason). Anything else that differs fails the run.
KNOWN = (
    (r'_stairs_base', 'item-less internal base block of the stairs; never placed'),
    (r'^amethyst_cluster$', 'Java: 4 shards with a pickaxe, 2 without; the engine does that (`pickaxe_full` halves it for another tool), the oracle has no pickaxe scenario'),
    (r'^pitcher_plant_top$', 'the upper half drops the plant and lib removes the lower one silently: one plant in all, as Java (the lower half drops it)'),
    (r'^candle_cake', 'the candle is dropped by a BlockBroken handler (candle_cakes.lua), not by the registration'),
)


_JAVA_BLOCKS = {}


def item_names(ours, item, aux=None):
    """Java names of one of our items; a block-state key of ours (trial_spawner_active) names its family's Java block."""
    names = ours.names(item, aux)
    if not names and item.startswith('backport:'):
        j = CB.match(item.split(':', 1)[1], _JAVA_BLOCKS)
        if j:
            names = {j}
    return names


class Unsupported(Exception):
    pass


def cond_p(c, f, tool=None):
    tool = tool or {}
    if isinstance(c, str):
        c = {'condition': c}
    t = c['condition'].replace('minecraft:', '') if 'condition' in c else c.get('type', '').replace('minecraft:', '')
    if t == 'survives_explosion':
        return 1.0
    if t == 'table_bonus':
        ch = c['chances']
        return ch[min(f, len(ch) - 1)] if c['enchantment'] in ('minecraft:fortune',) else 0.0
    if t == 'random_chance':
        v = c['chance']
        return float(v) if not isinstance(v, dict) else float(v.get('value', 0))
    if t == 'inverted':
        return 1 - cond_p(c['term'], f, tool)
    if t == 'any_of':
        q = 1.0
        for x in c['terms']:
            q *= 1 - cond_p(x, f, tool)
        return 1 - q
    if t == 'all_of':
        q = 1.0
        for x in c['terms']:
            q *= cond_p(x, f, tool)
        return q
    if t in ('tool/can_silk_touch', 'can_silk_touch'):
        return 1.0 if tool.get('silk') else 0.0
    if t in ('tool/shears', 'tool/can_shear', 'can_shear'):
        return 1.0 if tool.get('shears') else 0.0
    if t == 'match_tool':
        return 0.0   # named tools are off
    if t in ('block_state_property', 'match_block'):
        st = tool.get('state')
        if st is None:
            raise Unsupported('block state')
        for k, v in (c['properties'] if 'properties' in c else c.get('state', {})).items():
            if isinstance(v, dict):
                raise Unsupported('block state range')
            want = str(v if not isinstance(v, bool) else str(v).lower())
            if k not in st:
                raise Unsupported('block state ' + k)
            if str(st[k]) != want:
                return 0.0
        return 1.0
    if t == 'entity_properties' or t == 'killed_by_player':
        return 0.0
    raise Unsupported(t)


def conds(e):
    cs = e.get('conditions', [])
    c = e.get('condition')
    if isinstance(c, str):
        cs = cs + [{'condition': c}]
    elif isinstance(c, dict):
        cs = cs + [c]
    return cs


def count_expect(e, f, tool=None):
    """expected count of an item entry after its functions"""
    lo = hi = 1.0
    mult, add = 1.0, 0.0
    mods = e.get('functions', e.get('modifier', []))
    if isinstance(mods, dict):
        mods = [mods]
    for m in mods:
        t = m['type'].replace('minecraft:', '')
        fc = m.get('conditions', []) + ([m['condition']] if m.get('condition') else [])
        if fc:
            p = 1.0
            for c in fc:
                p *= cond_p(c, f, tool)
            if p == 0.0:
                continue
            if p != 1.0:
                raise Unsupported('function with a chance')
        if t == 'set_count':
            c = m['count']
            lo, hi = (c['min'], c['max']) if isinstance(c, dict) and 'min' in c else (c, c)
        elif t == 'apply_bonus':
            form = m['formula'].replace('minecraft:', '')
            if form == 'ore_drops':
                mult *= 1 + f * (f + 1) / (2 * (f + 2))
            elif form == 'uniform_bonus_count':
                add += f * m.get('parameters', {}).get('bonusMultiplier', 1) / 2
            elif form == 'binomial_with_bonus_count':
                p = m['parameters']
                add += (f + p['extra']) * p['probability']
            else:
                raise Unsupported(form)
        elif t in ('explosion_decay', 'limit_count', 'enchanted_count_increase'):
            if t == 'limit_count':
                raise Unsupported(t)
        elif t in ('copy_components', 'copy_state', 'set_components', 'set_name', 'set_item_name'):
            pass
        else:
            raise Unsupported(t)
    return (lo + hi) / 2 * mult + add


def entry(e, f, tool=None):
    t = e.get('type', '').replace('minecraft:', '')
    p = 1.0
    for c in conds(e):
        p *= cond_p(c, f, tool)
    out = {}
    if t == 'item':
        out[e['name'].replace('minecraft:', '')] = p * count_expect(e, f, tool)
    elif t == 'alternatives':
        left = p
        for ch in e['children']:
            pc = 1.0
            for c in conds(ch):
                pc *= cond_p(c, f, tool)
            sub = entry({k: v for k, v in ch.items() if k not in ('condition', 'conditions')}, f, tool)
            for k, v in sub.items():
                out[k] = out.get(k, 0) + left * pc * v
            left *= 1 - pc
    elif t == 'group' or t == 'sequence':
        for ch in e['children']:
            for k, v in entry(ch, f, tool).items():
                out[k] = out.get(k, 0) + p * v
    elif t == 'empty':
        pass
    else:
        raise Unsupported(t)
    return out


def java_drops(name, z, f, tool=None):
    try:
        tab = json.loads(z.read('data/minecraft/loot_table/blocks/%s.json' % name))
    except KeyError:
        return None
    out = {}
    for pool in tab.get('pools', []):
        pp = 1.0
        for c in conds(pool):
            pp *= cond_p(c, f, tool)
        rolls = pool.get('rolls', 1)
        rolls = rolls if isinstance(rolls, (int, float)) else (rolls['min'] + rolls['max']) / 2
        pmods = pool.get('functions', pool.get('modifier', []))
        pmods = [pmods] if isinstance(pmods, dict) else pmods
        for e in pool['entries']:
            if pmods and e.get('type', '').replace('minecraft:', '') == 'item':   # functions on the pool apply to each of its entries, after the entry's own
                emods = e.get('functions', e.get('modifier', []))
                e = dict(e, modifier=(emods if isinstance(emods, list) else [emods]) + pmods)
            for k, v in entry(e, f, tool).items():
                out[k] = out.get(k, 0) + pp * rolls * v
    return out


def chain_expect(entries, ours, f, tool):
    """Exact expectation with chains: an alt entry runs with the probability that no earlier entry of its chain dropped."""
    out, left = {}, 1.0
    for x in entries:
        if not x.get('alt'):
            left = 1.0
        when = x.get('when')
        when = when if isinstance(when, list) else [when] if when else []
        ok = all({'silk': bool(tool.get('silk')), 'no_silk': not tool.get('silk'), 'shears': bool(tool.get('shears')), 'no_shears': not tool.get('shears')}[w] for w in when)
        if not ok:
            continue
        cp = x.get('chance_ppm')
        p = 1.0 if not cp or not any(cp) else (cp[min(f, len(cp) - 1)] if isinstance(cp, list) else cp) / 1e6
        n = (x.get('min', 1) + x.get('max', x.get('min', 1))) / 2
        if x.get('bonus') == 'ore_drops':
            n *= 1 + f * (f + 1) / (2 * (f + 2))
        elif x.get('bonus') == 'uniform':
            n += f * x.get('bonus_mult', 1) / 2
        names = item_names(ours, x['item'], x.get('aux'))
        if len(names) != 1:
            raise Unsupported('item ' + x['item'])
        nm = next(iter(names))
        out[nm] = out.get(nm, 0) + left * p * n
        left *= 1 - p
    return out


def ours_drops(b, java_name, ours, f, tool=None):
    tool = tool or {}
    if b.get('loot'):
        return chain_expect(b['loot'], ours, f, tool)
    if b.get('no_drop'):
        return {}
    if b.get('drop'):
        n = (b.get('drop_min', 1) + b.get('drop_max', 1)) / 2
        if b.get('ore_drops'):
            n *= 1 + f * (f + 1) / (2 * (f + 2))
        names = item_names(ours, b['drop'], b.get('drop_aux'))
        if len(names) != 1:
            raise Unsupported('item ' + b['drop'])
        return {next(iter(names)): n}
    return {java_name: 1.0}   # the block itself


def block_states(name, java_name):
    """(label, Java block-state properties, how many extra items our own handlers add) for the states our key stands for; None = unknown."""
    if java_name.endswith('_slab') and not name.endswith('_stairs_base'):
        # a bottom slab, and a double slab: the engine drops one slab, lib/slabs.lua drops the second (BlockBroken, data 2)
        return [('bottom slab', {'type': 'bottom'}, 0), ('double slab', {'type': 'double'}, 1)]
    m = re.search(r'_(\d)$', name)
    if java_name in ('pink_petals', 'wildflowers', 'leaf_litter'):
        return [('flowers %d' % (int(m.group(1)) if m else 1), {'flower_amount': int(m.group(1)) if m else 1, 'segment_amount': int(m.group(1)) if m else 1}, 0)]
    if java_name == 'pale_moss_carpet':
        return [('bottom', {'bottom': 'true'}, 0)]
    if java_name == 'mangrove_propagule':
        return [('planted', {'age': '4', 'hanging': 'false'}, 0)]   # a placed propagule is age 4 (MangrovePropaguleBlock.getStateForPlacement); both of our stages
    if java_name == 'pitcher_plant':
        return [('upper', {'half': 'upper'}, 0)] if name.endswith('_top') else [('lower', {'half': 'lower'}, 0)]
    if java_name == 'sweet_berry_bush':
        return [('age %s' % m.group(1), {'age': m.group(1)}, 0)] if (m := re.search(r'stage(\d)$', name)) else [('', None, 0)]
    if java_name.endswith('_door'):
        return [('lower half', {'half': 'lower'}, 0)]
    return [('', None, 0)]


def compare(reg, java, blocks_tsv):
    z = zipfile.ZipFile(JAR)
    _JAVA_BLOCKS.update(java)
    jv = CR.Java(blocks_tsv)
    ours = CR.Ours(reg, jv)
    res = {'ok': [], 'diff': [], 'skipped': [], 'known': []}
    for b in reg['blocks']:
        name = b['key'].split(':', 1)[1]
        j = CB.match(name, java)
        if j is None or b.get('unbreakable'):
            continue
        if b.get('no_item') and not (b.get('loot') or b.get('drop') or b.get('no_drop')):
            continue
        try:
            problems = []
            silk_entries = any('silk' in (x.get('when') if isinstance(x.get('when'), list) else [x.get('when')]) for x in b.get('loot') or [])
            shears_entries = any('shears' in (x.get('when') if isinstance(x.get('when'), list) else [x.get('when')]) for x in b.get('loot') or [])
            scenes = [(f, {}) for f in (0, 1, 2, 3)] + ([(0, {'silk': True})] if silk_entries or b.get('no_silk_touch') else []) + ([(0, {'shears': True})] if shears_entries else [])
            states = block_states(name, j)
            for (f, tool), (slabel, state, extra) in [(sc, st) for sc in scenes for st in states]:
                tool = dict(tool, state=state) if state is not None else tool
                jd = java_drops(j, z, f, tool)
                if jd is None:
                    raise Unsupported('no loot table')
                od = ours_drops(b, j, ours, f, tool)
                for k in list(od):
                    od[k] += extra if k == j else 0
                jd = {k: v for k, v in jd.items() if v > 1e-9}
                od = {k: v for k, v in od.items() if v > 1e-9}
                if set(jd) != set(od) or any(abs(jd[k] - od[k]) > 0.02 * max(1, jd[k]) for k in jd):
                    problems.append('fortune %d %s: ours %s java %s' % (f, tool or 'hand', {k: round(v, 3) for k, v in od.items()}, {k: round(v, 3) for k, v in jd.items()}))
                    break
            why = next((w for rx, w in KNOWN if re.search(rx, name)), None)
            if problems and why:
                res['known'].append((name, why))
            else:
                (res['diff'].append((name, j, problems[0])) if problems else res['ok'].append(name))
        except Unsupported as e:
            res['skipped'].append((name, str(e)))
    # lce:harvest_loot rules that replace a STOCK block's drops (Silk Touch gives the stock block, so only the non-silk scenarios)
    for h in reg.get('harvests', []):
        j = h['block'].split(':', 1)[1]
        try:
            for f in (0, 1, 2, 3):
                n = (h.get('min', 1) + h.get('max', h.get('min', 1))) / 2
                if h.get('bonus') == 'ore_drops':
                    n *= 1 + f * (f + 1) / (2 * (f + 2))
                elif h.get('bonus') == 'uniform':
                    n += f * h.get('bonus_mult', 1) / 2
                nm = next(iter(item_names(ours, h['item'])), None)
                od = {nm: n * (h.get('chance_ppm', 1000000) / 1e6)}
                jd = java_drops(j, z, f, {})
                jd = {k: v for k, v in (jd or {}).items() if v > 1e-9}
                if jd is None or set(jd) != set(od) or any(abs(jd[k] - od[k]) > 0.02 * max(1, jd[k]) for k in jd):
                    res['diff'].append((h['key'], j, 'fortune %d: rule %s java %s' % (f, od, jd)))
                    break
            else:
                res['ok'].append(h['key'])
        except Unsupported as e:
            res['skipped'].append((h['key'], str(e)))
    return res


if __name__ == '__main__':
    reg = json.load(open(sys.argv[1]))
    java = CB.load_java(sys.argv[2])
    r = compare(reg, java, sys.argv[2])
    print('block drops: same as Java %d, open and explained %d, differ %d, skipped %d' % (len(r['ok']), len(r['known']), len(r['diff']), len(r['skipped'])))
    for n, j, d in r['diff']:
        print('  DIFFERS %s (java %s): %s' % (n, j, d))
    import collections
    print('  skipped reasons:', dict(collections.Counter(w for _, w in r['skipped'])))
