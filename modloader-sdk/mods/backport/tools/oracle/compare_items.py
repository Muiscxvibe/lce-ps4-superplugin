#!/usr/bin/env python3
"""Compare every item Backport registers with Java 26.3's own item registry (BlockRef.java).

    python3 -I compare_items.py reg.json blocks.tsv

Compared: stack size (default 64), durability, hunger, saturation (ours is a modifier: saturation = hunger * modifier * 2, as LCE's FoodItem),
always edible, enchantability, armour points and toughness. KNOWN lists differences that are deliberate, with the reason.
"""
import json, re, sys

# item name -> words of a difference that is on purpose (the closest the 1.95 engine allows)
KNOWN = {
    'recovery_compass': 'stack',   # 32 needle frames are 32 items swapped in place; a stack of them is not supported (recovery_compass.lua)
    'brush': 'enchantability',     # 0 means "tier default" in the SDK, so 1 (the lowest) stands for Java's none (brush.lua)
    'ominous_bottle': 'hunger',   # 1.95 food needs at least one hunger point to be drunk; Java gives none (ominous_bottle.lua)
}
ALIAS = ((r'^suspicious_stew_.*$', 'suspicious_stew'), (r'^(.*)_f\d\d$', r'\1'), (r'^(.*_bucket)_.*$', r'\1'), (r'^(.*)_bottle_\d$', r'\1'), (r'^(.*)_harness$', 'white_harness'))


def load_java(path):
    items = {}
    for line in open(path):
        p = line.rstrip('\n').split('\t')
        if p[0] == 'I':
            items[p[1]] = dict(stack=int(p[2]), dmg=int(p[3]), hunger=int(p[4]), sat=float(p[5]), always=p[6] == 'true', ench=int(p[7]),
                               armor=float(p[8]), tough=float(p[9]), attack=float(p[10]), kb=float(p[11]), speed=float(p[12]))
    return items


def match(name, java):
    if name in java:
        return name
    for pat, rep in ALIAS:
        if re.match(pat, name):
            n = re.sub(pat, rep, name)
            if n in java:
                return n
    return None


def compare(reg, java):
    out = {'checked': 0, 'unmatched': [], 'diff': [], 'ok': set(), 'ok_keys': set(), 'bad_keys': set()}
    for it in reg['items']:
        name = it['key'].split(':', 1)[1]
        j = match(name, java)
        if j is None:
            out['unmatched'].append(name)
            continue
        jb = java[j]
        d = []
        if it.get('max_stack', 64) != jb['stack']:
            d.append('stack %d java %d' % (it.get('max_stack', 64), jb['stack']))
        if 'max_damage' in it and it['max_damage'] != jb['dmg']:
            d.append('durability %d java %d' % (it['max_damage'], jb['dmg']))
        if 'food_hunger' in it:
            if it['food_hunger'] != jb['hunger']:
                d.append('hunger %d java %d' % (it['food_hunger'], jb['hunger']))
            sat = it['food_hunger'] * it.get('food_saturation_milli', 0) / 1000 * 2
            if abs(sat - jb['sat']) > 0.011:
                d.append('saturation %.2f java %.2f' % (sat, jb['sat']))
            if it.get('always_edible', False) != jb['always']:
                d.append('always_edible %s java %s' % (it.get('always_edible', False), jb['always']))
        if 'enchantability' in it and it['enchantability'] != jb['ench']:
            d.append('enchantability %d java %d' % (it['enchantability'], jb['ench']))
        if 'mining_speed_milli' in it and it.get('kind') != 2 and jb['speed'] and abs(it['mining_speed_milli'] / 1000 - jb['speed']) > 0.011:
            d.append('mining speed %g java %g' % (it['mining_speed_milli'] / 1000, jb['speed']))
        if 'armor_points' in it and it['armor_points'] != jb['armor']:
            d.append('armor %d java %g' % (it['armor_points'], jb['armor']))
        if 'armor_points' in it and it.get('armor_toughness_milli', 0) / 1000 != jb['tough']:
            d.append('toughness %g java %g' % (it.get('armor_toughness_milli', 0) / 1000, jb['tough']))
        d = [x for x in d if x.split()[0] not in KNOWN.get(j, '')]
        out['checked'] += 1
        if d:
            out['diff'].append((name, j, '; '.join(d)))
            out['bad_keys'].add(it['key'])
        else:
            out['ok'].add(j)
            out['ok_keys'].add(it['key'])
    return out


if __name__ == '__main__':
    r = compare(json.load(open(sys.argv[1])), load_java(sys.argv[2]))
    print('items registered %d, matched to a Java item %d' % (len(json.load(open(sys.argv[1]))['items']), r['checked']))
    print('unmatched (%d): %s' % (len(r['unmatched']), ' '.join(r['unmatched'])))
    print('differences (%d)' % len(r['diff']))
    for n, j, d in r['diff']:
        print('  %s (java %s): %s' % (n, j, d))
