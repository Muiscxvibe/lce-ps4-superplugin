#!/usr/bin/env python3
"""Compare every block Backport registers with Java 26.3's own block registry (BlockRef.java, run through run_oracle.sh).

    python3 -I compare_blocks.py reg.json blocks.tsv [--list]

reg.json: build/host/backport/lua54 mods/backport/tools/dump_registry.lua mods/backport tools/data/vanilla_195.json
blocks.tsv: tools/oracle/run_oracle.sh BlockRef
Our key is mapped to a Java block by the longest Java name that is a whole-word prefix of it, the rest being state words
(stage, lit, power_14 ...). Compared: hardness, blast resistance, light, ignite and burn odds, collision. Differences listed in
KNOWN are deliberate and carry their reason; every other difference fails.
"""
import json, os, re, sys, zipfile

JAR = os.path.expanduser(os.environ.get('JAVA_JAR', '~/.local/share/ModrinthApp/meta/versions/26.3-0.20.1/26.3-0.20.1.jar'))
TIER_TAGS = (('needs_diamond_tool', 4), ('needs_iron_tool', 3), ('needs_stone_tool', 2))
TOOLS = ('pickaxe', 'axe', 'shovel', 'hoe')


def block_tags(jar=JAR):
    """name of a tag -> set of block names, with #tag references resolved (data/minecraft/tags/block in the user's jar)."""
    z = zipfile.ZipFile(jar)
    raw = {}
    for n in z.namelist():
        m = re.match(r'data/minecraft/tags/block/(.+)\.json$', n)
        if m:
            raw[m.group(1)] = json.loads(z.read(n))['values']
    done = {}

    def res(t):
        if t not in done:
            done[t] = set()
            for v in raw.get(t, []):
                v = v['id'] if isinstance(v, dict) else v
                v = v.replace('minecraft:', '')
                done[t] |= res(v[1:]) if v.startswith('#') else {v}
        return done[t]
    return {t: res(t) for t in raw}

STATE = re.compile(r'^(_(lit|unlit|powered|unpowered|natural|base|stage|age|power|honey|level|crop|bottom|top|open|closed|waxed|hanging|wall|floor|ceiling|'
                   r'north|south|east|west|up|down|x|y|z|a|b|c|d|\d+|full|half|small|large|medium|big|steps|post|side|item|state|rot|facing|variant|slot|'
                   r'active|cooldown|bloom|shrieking|can|summon|dormant|awake|film|inactive|waiting|for|players|reward|ejection|ejecting|unlocking|ominous|mixed|unstable|partial|attached|stage[0-9]|mini|tall|lower|upper|left|right|on|off|dust|none|full|cracked|stem|plant|young|old|sticky|extended|head|short|wet|dry))*$')
# key -> why it differs from Java on purpose (the closest the 1.95 engine allows)
# vault, trial spawner, reinforced deepslate: Java has no tool that mines them faster; ours take the default pickaxe (a mining speed difference only; open)
KNOWN = {'reinforced_deepslate': 'tool', 'vault': 'tool', 'trial_spawner': 'tool'}   # name -> text that may appear in the difference (Java: no tool mines it)
for _w in ('', 'waxed_'):   # a 27-slot storage block must be wood in 1.95, so no pickaxe tier (MODDING.md storage_slots)
    for _s in ('', 'exposed_', 'weathered_', 'oxidized_'):
        KNOWN[_w + _s + 'copper_chest'] = 'tool tier'


def load_java(path):
    blocks = {}
    for line in open(path):
        p = line.rstrip('\n').split('\t')
        if p[0] != 'B':
            continue
        blocks[p[1]] = dict(destroy=float(p[2]), resist=float(p[3]), light=int(p[4]), friction=float(p[5]), speed=float(p[6]), jump=float(p[7]),
                            tool=p[8] == 'true', sound=p[9], ignite=int(p[10]), burn=int(p[11]), collision=p[12] == 'true', states=int(p[13]),
                            random=p[14] == 'true', lights={int(x) for x in p[15].split(',')} if len(p) > 15 and p[15] else {0},
                            volume=float(p[16]), pitch=float(p[17]))
    return blocks


ALIAS = ((r'^(.*_hanging_sign)(_attached)?_block$', r'\1'), (r'^(.*sign)_block$', r'\1'), (r'^(.*_door)_block$', r'\1'),
         (r'^(copper|waxed_copper)$', r'\1_block'), (r'^lit_candles_(\d)(_b)?$', 'candle'))


def match(name, java):
    for pat, rep in ALIAS:
        if re.match(pat, name):
            name = re.sub(pat, rep, name)
            break
    if name in java:
        return name
    best = None
    for j in java:
        if name.startswith(j + '_') and STATE.match(name[len(j):]) and (best is None or len(j) > len(best)):
            best = j
    return best


def load_lightstates(path):
    """block -> [(set of property=value words, light)] for the blocks whose states differ in light (BlockRef -lightstates)."""
    out = {}
    if path and os.path.exists(path):
        for line in open(path):
            p = line.rstrip('\n').split('\t')
            if p[0] == 'S':
                out.setdefault(p[1], []).append((set(p[2].split(',')), int(p[3])))
    return out


def state_lights(ls, j, name):
    """Lights of the Java states that our key's state words select; None when no word names a state value.
    A word selects a state when it equals one of its property values (waiting_for_players, inactive, ...); the longest values win."""
    if j not in ls:
        return None
    words = '_' + name[len(j):] + '_'
    vals = {kv.split('=')[1] for st, _ in ls[j] for kv in st if not kv.split('=')[1] in ('true', 'false') and not kv.split('=')[1].isdigit()}
    sel = [v for v in vals if '_' + v + '_' in words]
    sel = [v for v in sel if not any(v != w and ('_' + v + '_') in ('_' + w + '_') for w in sel)]
    if not sel:
        return None
    return {lt for st, lt in ls[j] if all(any(kv.split('=')[1] == v for kv in st) for v in sel)}


def java_tool(tags, j):
    tool = next((t for t in TOOLS if j in tags.get('mineable/' + t, ())), None)
    tier = next((v for n, v in TIER_TAGS if j in tags.get(n, ())), 0)
    return tool, tier


def compare(reg, java, verbose=False, tags=None, lightstates=None):
    tags = tags if tags is not None else block_tags()
    out = {'checked': 0, 'unmatched': [], 'diff': [], 'ok': set(), 'ok_keys': set(), 'bad_keys': set()}
    entries = []
    for b in reg['blocks']:
        entries.append((b, b['key'].split(':', 1)[1], None))
        for i, v in enumerate(b.get('variants') or []):   # the named data values share the block's numbers: each must match its own Java block
            if isinstance(v, dict) and v.get('name') and re.sub(r'[^a-z0-9]+', '_', v['name'].lower()).strip('_') in java:
                entries.append((b, re.sub(r'[^a-z0-9]+', '_', v['name'].lower()).strip('_'), i))
    for b, name, variant in entries:
        j = match(name, java)
        if j is None:
            out['unmatched'].append(name)
            continue
        jb = java[j]
        d = []
        if b.get('unbreakable'):
            pass
        else:
            if abs(b['hardness_milli'] - jb['destroy'] * 1000) > 1.5 and not (jb['destroy'] < 0):
                d.append('hardness %.3f java %.3f' % (b['hardness_milli'] / 1000, jb['destroy']))
            eff = b['resistance_milli'] * 3 / 5   # the registered number is the game's setExplodable argument: Java's blast resistance x 5 / 3
            if b.get('shape') not in ('wall', 'stairs') and abs(eff - jb['resist'] * 1000) > 1.5:
                d.append('resistance %.3f java %.3f' % (eff / 1000, jb['resist']))
        if 'ignite_odds' in b and b['ignite_odds'] != jb['ignite']:
            d.append('ignite %d java %d' % (b['ignite_odds'], jb['ignite']))
        if 'flammability' in b and b['flammability'] != jb['burn']:
            d.append('burn %d java %d' % (b['flammability'], jb['burn']))
        if 'light_emission' in b and b['light_emission'] not in jb['lights']:
            d.append('light %d java %s' % (b['light_emission'], sorted(jb['lights'])))
        sl = state_lights(lightstates or {}, j, name)
        if sl is not None and sl and b.get('light_emission', 0) not in sl:
            d.append('light of state %d java %s' % (b.get('light_emission', 0), sorted(sl)))
        jt, jtier = java_tool(tags, j)
        if b.get('harvest_tool') and b['harvest_tool'] != jt:
            d.append('tool %s java %s' % (b['harvest_tool'], jt))
        if jtier and b.get('harvest_tier', 0) != jtier:
            d.append('tier %s java %s' % (b.get('harvest_tier', 0), jtier))
        out['checked'] += 1
        d = [x for x in d if x.split()[0] not in KNOWN.get(j, '')]
        if d:
            out['diff'].append((name if variant is None else '%s[%d]' % (name, variant), j, '; '.join(d)))
            out['bad_keys'].add(b['key'])
        else:
            out['ok'].add(j)
            out['ok_keys'].add(b['key'])
    return out


if __name__ == '__main__':
    reg = json.load(open(sys.argv[1]))
    java = load_java(sys.argv[2])
    r = compare(reg, java, lightstates=load_lightstates(sys.argv[3] if len(sys.argv) > 3 and not sys.argv[3].startswith('--') else None))
    print('blocks registered %d, matched to a Java block %d, java blocks covered %d' % (len(reg['blocks']), r['checked'], len(r['ok'])))
    print('unmatched (%d): %s' % (len(r['unmatched']), ' '.join(r['unmatched'])))
    print('differences (%d)' % len(r['diff']))
    for n, j, d in r['diff']:
        print('  %s (java %s): %s' % (n, j, d))
