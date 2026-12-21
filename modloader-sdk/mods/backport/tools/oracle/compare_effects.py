#!/usr/bin/env python3
"""Compare Backport's enchantments, mob effects, potions and brewing with Java 26.3.

    python3 -I compare_effects.py reg.json mobs.tsv

Enchantments: weight, max level, min / max cost (base and step), treasure (the jar's tag), and the constants their rules use (Soul Speed's speed add and
damage chance, Swift Sneak's per-level add, the sneaking speed's default) against data/minecraft/enchantment/*.json and the attribute registry.
Effects: colour and whether it is beneficial (BuiltInRegistries.MOB_EFFECT). Potions: effects, durations, amplifiers (BuiltInRegistries.POTION).
Brewing: reagent and the potion made, against data/minecraft/recipe/brewing/*.json (stone, slime block and cobweb on an awkward potion).
"""
import json, os, sys, zipfile

JAR = os.path.expanduser(os.environ.get('JAVA_JAR', '~/.local/share/ModrinthApp/meta/versions/26.3-0.20.1/26.3-0.20.1.jar'))
# our LCE names for the reagents of Java's brewing recipes
REAGENT = {'minecraft:stone': 'minecraft:stone', 'minecraft:slime_block': 'minecraft:slime', 'minecraft:cobweb': 'minecraft:web'}


def stews(reg, blocks_tsv):
    """Our suspicious stews: the effect and duration of the item must be what the game gives the flower in each of its recipes (SuspiciousEffectHolder)."""
    import compare_recipes as CR
    T = {}
    for line in open(blocks_tsv):
        p = line.rstrip('\n').split('\t')
        if p[0] == 'T':
            T[p[1]] = (p[2], int(p[3]))
    java = CR.Java(blocks_tsv)
    ours = CR.Ours(reg, java)
    items = {i['key']: i for i in reg['items']}
    ok, bad = [], []
    for r in reg['recipes']:
        if not r['result'].startswith('backport:suspicious_stew_'):
            continue
        it = items[r['result']]
        fx = it['food_effects'][0]
        flower = next(c for c in r['cells'] if c and c not in ('minecraft:bowl', 'minecraft:brown_mushroom', 'minecraft:red_mushroom'))
        names = ours.names(flower['item'] if isinstance(flower, dict) else flower, flower.get('aux') if isinstance(flower, dict) else None)
        want = {T[n] for n in names if n in T}
        have = (fx['effect'].split(':', 1)[1], fx['duration'])
        (ok if want == {have} else bad).append(r['key'] if want == {have} else '%s: ours %s java %s' % (r['key'], have, want))
    return ok, bad


def load(path):
    A, E, P = {}, {}, {}
    for line in open(path):
        p = line.rstrip('\n').split('\t')
        if p[0] == 'A':
            A[p[1]] = float(p[2])
        elif p[0] == 'E':
            E[p[1]] = (p[2], int(p[3]))
        elif p[0] == 'P':
            P.setdefault(p[1], []).append((p[2], int(p[3]), int(p[4])))
    return A, E, P


def enchants(reg, z, A):
    out, bad = [], []
    treasure = {v.replace('minecraft:', '') for v in json.loads(z.read('data/minecraft/tags/enchantment/treasure.json'))['values']}
    for e in reg['enchantment_defs']:
        n = e['key'].split(':', 1)[1]
        j = json.loads(z.read('data/minecraft/enchantment/%s.json' % n))
        want = {'weight': j['weight'], 'max_level': j['max_level'], 'min_cost': j['min_cost']['base'], 'min_step': j['min_cost']['per_level_above_first'],
                'max_cost': j['max_cost']['base'], 'max_step': j['max_cost']['per_level_above_first']}
        for k, v in want.items():
            if e.get(k) != v:
                bad.append('%s: %s ours %s java %s' % (n, k, e.get(k), v))
        if bool(e.get('treasure')) != (n in treasure):
            bad.append('%s: treasure ours %s java %s' % (n, bool(e.get('treasure')), n in treasure))
        c = e.get('consts', {})
        if n == 'soul_speed':
            amt = j['effects']['minecraft:location_changed'][0]['effect']['effects'][0]['amount']
            dmg = j['effects']['minecraft:location_changed'][1]['requirements']['terms'][0]['chance']['amount']
            for k, v in (('ADD_BASE', amt['base']), ('ADD_PER_LEVEL', amt['per_level_above_first']), ('DAMAGE_CHANCE', dmg), ('BASE_ATTRIBUTE', 0.1)):
                if abs(c.get(k, -1) - v) > 1e-9:
                    bad.append('soul_speed: %s ours %s java %s' % (k, c.get(k), v))
        if n == 'swift_sneak':
            amt = j['effects']['minecraft:attributes'][0]['amount']
            if abs(c.get('PER_LEVEL', -1) - amt['per_level_above_first']) > 1e-9 or abs(amt['base'] - amt['per_level_above_first']) > 1e-9:
                bad.append('swift_sneak: PER_LEVEL ours %s java %s' % (c.get('PER_LEVEL'), amt))
            if abs(c.get('SNEAK_BASE', -1) - A['sneaking_speed']) > 1e-9:
                bad.append('swift_sneak: SNEAK_BASE ours %s java %s' % (c.get('SNEAK_BASE'), A['sneaking_speed']))
        out.append(n)
    return out, bad


def effects(reg, E):
    ok, bad = [], []
    for e in reg['effects']:
        n = e['key'].split(':', 1)[1]
        if n not in E:
            bad.append('%s: no Java effect of that name' % n)
            continue
        cat, color = E[n]
        if e.get('color_rgb') != color:
            bad.append('%s: colour ours %s java %s' % (n, e.get('color_rgb'), color))
        if bool(e.get('beneficial')) != (cat == 'BENEFICIAL'):
            bad.append('%s: beneficial ours %s java %s' % (n, e.get('beneficial'), cat))
        ok.append(n)
    return ok, bad


def java_potion_of(p, P):
    """The Java potion whose effects (name, duration, amplifier) equal one of ours; ours are named by what they do (potion_infestation = Java's infested)."""
    ours = sorted((x['effect'].split(':', 1)[1], x.get('duration_ticks', 0), x.get('amplifier', 0)) for x in p['effects'])
    hit = [n for n, v in P.items() if sorted(v) == ours and not n.startswith(('long_', 'strong_'))]
    return hit[0] if len(hit) == 1 else None


def potions(reg, P):
    ok, bad = [], []
    for p in reg['potions']:
        j = java_potion_of(p, P)
        (ok.append(p['key']) if j else bad.append('%s: no Java potion with effects %s' % (p['key'], p['effects'])))
    return ok, bad


def brewing(reg, z, P):
    java = {}
    for n in z.namelist():
        if n.startswith('data/minecraft/recipe/brewing/') and n.endswith('.json'):
            j = json.loads(z.read(n))
            out = j['output']
            if out.get('id') == 'minecraft:potion' and 'minecraft:potion_contents' in out.get('components', {}):
                java[(j['input'].get('potion_contents', {}).get('potions'), j['reagent']['item'])] = out['components']['minecraft:potion_contents']['potion'].replace('minecraft:', '')
    by_key = {p['key']: p for p in reg['potions']}
    ok, bad = [], []
    for b in reg['brewings']:
        jp = java_potion_of(by_key[b['output']], P) if b['output'] in by_key else None
        hit = [r for (i, r), o in java.items() if o == jp and i == 'minecraft:awkward' and REAGENT.get(r) == b['reagent']]
        good = bool(hit) and b['input'] == 'minecraft:awkward'
        (ok if good else bad).append(b['key'] if good else '%s: ours %s on %s, java %s' % (b['key'], b['reagent'], b['input'], [k for k, o in java.items() if o == jp]))
    return ok, bad


if __name__ == '__main__':
    reg = json.load(open(sys.argv[1]))
    A, E, P = load(sys.argv[2])
    z = zipfile.ZipFile(JAR)
    en, eb = enchants(reg, z, A)
    ef, fb = effects(reg, E)
    po, pb = potions(reg, P)
    br, bb = brewing(reg, z, P)
    st, sb = stews(reg, os.path.join(os.path.dirname(sys.argv[2]), 'blocks.tsv'))
    bb = bb + sb
    print('enchantments %d, effects %d, potions %d, brewing %d compared; differences: %d' % (len(en), len(ef), len(po), len(br), len(eb + fb + pb + bb)))
    for x in eb + fb + pb + bb:
        print('  DIFFERS', x)
    sys.exit(1 if eb + fb + pb + bb else 0)
