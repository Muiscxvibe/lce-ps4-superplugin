#!/usr/bin/env python3
"""Compare the mobs Backport registers with Java 26.3: default attributes (MobRef.java) and entity loot tables (the jar's data).

    python3 -I compare_mobs.py reg.json mobs.tsv

Compared when our registration gives the value: health, speed, attack damage, follow range, knockback resistance (milli units).
Drops: every Java loot pool item with its count range must be in ours (same range), and ours must hold nothing Java lacks.
Values we leave out are inherited from the stock base mob; they are listed as 'inherited' so a wrong stand-in shows up.
"""
import json, os, re, sys, zipfile

JAR = os.path.expanduser(os.environ.get('JAVA_JAR', '~/.local/share/ModrinthApp/meta/versions/26.3-0.20.1/26.3-0.20.1.jar'))
FIELDS = (('max_health_milli', 'health', 0), ('move_speed_milli', 'speed', 1), ('attack_damage_milli', 'attack', 2), ('follow_range_milli', 'follow', 3),
          ('knockback_resistance_milli', 'knockback', 4))
STRIP = re.compile(r'^(waxed_)?(exposed_|weathered_|oxidized_)?')
# name -> words of a difference that is on purpose, with the reason
KNOWN = {
    'armadillo': 'drops',   # no death loot (entities195 no_death_loot): drops[0] is the shed scute, dropped by the mob's own timer
    'goat': 'drops',        # same: drops[0] is the horn a ram hit leaves
    'sniffer': 'drops',     # same: drops[0] and [1] are the seeds it digs up
    'bogged': 'drops',      # inherits the stock skeleton's arrow 0-2 and bone 0-2; Java also drops a tipped poison arrow 0-1 (open)
    'parched': 'drops',     # inherits the stock skeleton's arrow 0-2 and bone 0-2; Java also drops a tipped weakness arrow 0-1 (open: no tipped arrows)
    'nautilus': 'drops',    # Java: nautilus shell, 5% when killed by a player; the item does not exist in 1.95 (open)
    'sulfur_cube': 'health speed',   # Java sets both from the size in setSize (health 4 x size = 8 for an adult, speed 0.2 + 0.1 x size); the default supplier's 20 / 0.7 is never used. Walking is off here (speed 0): the cube hops by script
    'zombified_piglin': 'drops',   # the gold ingot (killed by a player, 2.5 % + 1 % per Looting level above I: 3.5 %) is rolled by the script: the drop list holds rotten flesh and the nugget only
    'breeze': 'attack',     # ours 0 so the zombie pigman base never melees; Java's breeze attacks with wind charges only (the attribute feeds nothing here)
}


def load(path):
    out = {}
    for line in open(path):
        p = line.rstrip('\n').split('\t')
        if p[0] == 'M':
            out[p[1]] = dict(size=(float(p[3]), float(p[4])), vals=[None if x == 'NaN' else float(x) for x in p[6:]], fire=p[5] == 'true', cat=p[2])
    return out


def java_loot(name, z):
    try:
        t = json.loads(z.read('data/minecraft/loot_table/entities/%s.json' % name))
    except KeyError:
        return None
    out = []
    for pool in t.get('pools', []):
        for e in pool.get('entries', []):
            if e.get('type') != 'minecraft:item':
                continue
            lo = hi = 1
            looting = 0
            for m in e.get('functions', e.get('modifier', [])):
                if m['type'] == 'minecraft:set_count':
                    c = m['count']
                    lo, hi = (c['min'], c['max']) if isinstance(c, dict) and 'min' in c else (c, c) if not isinstance(c, dict) else (c.get('value', 1),) * 2
                elif m['type'] == 'minecraft:enchanted_count_increase':
                    looting = m['count']['max'] if isinstance(m['count'], dict) else m['count']
            out.append((e['name'].replace('minecraft:', ''), int(lo), int(hi), looting))
    return out


def compare(reg, java, z=None):
    z = z or zipfile.ZipFile(JAR)
    res = {'ok': [], 'diff': [], 'unmatched': [], 'inherited': []}
    for e in reg['entities']:
        key = e['key'].split(':', 1)[1]
        name = STRIP.sub('', key) if key.endswith('copper_golem') else key
        if name not in java:
            res['unmatched'].append(key)
            continue
        jv = java[name]['vals']
        d, inh = [], []
        for field, label, idx in FIELDS:
            j = jv[idx]
            if field in e:
                if j is None or abs(e[field] / 1000 - j) > 0.0006:
                    d.append('%s %.4g java %s' % (label, e[field] / 1000, j))
            elif j is not None and label in ('health', 'attack'):
                inh.append(label)
        jl = java_loot(name, z)
        if 'drops' in e or jl is not None:
            ours = sorted((x['item'].split(':', 1)[1], x.get('min', 1), x.get('max', 1)) for x in (e.get('drops') or []) if x.get('max', 1) > 0)   # 0..0 = replaces the stock loot with none
            theirs = sorted((n, lo, hi) for n, lo, hi, _ in (jl or []))
            if ours != theirs:
                d.append('drops %s java %s' % (ours, theirs))
            else:
                ours_l = {x['item'].split(':', 1)[1]: (x.get('looting_bonus') or x.get('looting') or 0) for x in (e.get('drops') or [])}
                for n, lo, hi, lt in jl or []:
                    if (1 if lt else 0) != (1 if ours_l.get(n) else 0):
                        d.append('looting on %s: ours %s java %s' % (n, ours_l.get(n), lt))
        d = [x for x in d if x.split()[0] not in KNOWN.get(name, '')]
        (res['diff'].append((key, name, '; '.join(d))) if d else res['ok'].append(key))
        if inh:
            res['inherited'].append((key, inh))
    return res


if __name__ == '__main__':
    reg = json.load(open(sys.argv[1]))
    r = compare(reg, load(sys.argv[2]))
    print('mobs registered %d: same as Java %d, differ %d, no Java mob of that name %d' % (len(reg['entities']), len(r['ok']), len(r['diff']), len(r['unmatched'])))
    for k, n, d in r['diff']:
        print('  DIFFERS %s (java %s): %s' % (k, n, d))
    print('  unmatched:', ' '.join(r['unmatched']))
    print('  health / attack left to the stock base mob:', ' '.join('%s(%s)' % (k, ','.join(v)) for k, v in r['inherited']))
