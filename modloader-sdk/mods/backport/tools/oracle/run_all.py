#!/usr/bin/env python3
"""Run the Java 26.3 oracle against everything Backport registers and fail on any unexplained difference.

    cd modloader-sdk && python3 -I mods/backport/tools/oracle/run_all.py [--rows]

Steps: dump what the mod registers (tools/dump_registry.lua through the host Lua), run BlockRef.java on the Java 25 runtime with the
user's own 26.3 jar (cached in $ORACLE_CACHE, default build/oracle), then compare blocks, items, crafting, stonecutting-free recipes and
smelting. Skips (exit 0, says so) when the jar or the Java runtime is missing, so the host test run works on a machine without them.
--rows prints, for every tracking row named in tracking/evidence.py, how many registered keys were compared and how many differ.
"""
import json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.abspath(os.path.join(HERE, '..', '..'))
SDK = os.path.abspath(os.path.join(MOD, '..', '..'))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(MOD, 'tracking'))
import compare_blocks as CB, compare_effects as CE, compare_items as CI, compare_loot as CL, compare_mobs as CM, compare_recipes as CR   # noqa: E402

M = os.path.expanduser(os.environ.get('MODRINTH', '~/.local/share/ModrinthApp/meta'))
JAR = os.path.join(M, 'versions/26.3-0.20.1/26.3-0.20.1.jar')


def sh(cmd, **kw):
    return subprocess.run(cmd, check=True, capture_output=True, text=True, cwd=SDK, **kw).stdout


def main():
    jvm = os.path.join(M, 'java_versions')
    if not os.path.exists(JAR) or not os.path.isdir(jvm) or not [d for d in os.listdir(jvm) if d.startswith('zulu25')]:
        print('java oracle: skipped (no 26.3 jar or Java 25 runtime on this machine)')
        return 0
    cache = os.environ.get('ORACLE_CACHE', os.path.join(SDK, 'build/oracle'))
    os.makedirs(cache, exist_ok=True)
    tsv = os.path.join(cache, 'blocks.tsv')
    ls = os.path.join(cache, 'lightstates.tsv')
    env = dict(os.environ, ORACLE_CLASSES=os.path.join(cache, 'classes'))
    if not os.path.exists(tsv) or os.path.getmtime(tsv) < os.path.getmtime(os.path.join(HERE, 'BlockRef.java')):
        open(tsv, 'w').write(sh([os.path.join(HERE, 'run_oracle.sh'), 'BlockRef'], env=env))
        open(ls, 'w').write(sh([os.path.join(HERE, 'run_oracle.sh'), 'BlockRef', '-lightstates'], env=env))
    mobs = os.path.join(cache, 'mobs.tsv')
    if not os.path.exists(mobs) or os.path.getmtime(mobs) < os.path.getmtime(os.path.join(HERE, 'MobRef.java')):
        open(mobs, 'w').write(sh([os.path.join(HERE, 'run_oracle.sh'), 'MobRef'], env=env))
    lua = os.path.join(SDK, 'build/host/backport/lua54')
    reg = json.loads(sh([lua, 'mods/backport/tools/dump_registry.lua', 'mods/backport', 'tools/data/vanilla_195.json']))
    java_b, java_i = CB.load_java(tsv), CI.load_java(tsv)
    jar = CR.Java(tsv)
    rb = CB.compare(reg, java_b, lightstates=CB.load_lightstates(ls))
    ri = CI.compare(reg, java_i)
    rr, jc, seen, ours = CR.compare(reg, jar)
    rs = CR.smelting(reg, jar, ours)
    rm = CM.compare(reg, CM.load(mobs))
    rl = CL.compare(reg, java_b, tsv)
    import zipfile
    A, E, P = CE.load(mobs)
    zj = zipfile.ZipFile(JAR)
    ench, eb = CE.enchants(reg, zj, A)
    effs, fb = CE.effects(reg, E)
    pots, pb = CE.potions(reg, P)
    brews, bb = CE.brewing(reg, zj, P)
    stew, sb = CE.stews(reg, tsv)
    rf = eb + fb + pb + bb + sb
    bad = len(rf) + len(rl['diff']) + len(rm['diff']) + len(rb['diff']) + len(ri['diff']) + len(rr['bad']) + len(rs['bad'])
    print('java oracle: blocks %d compared, %d differ | items %d compared, %d differ | crafting %d same, %d differ, %d have no Java crafting recipe '
          '(smithing, bundle dyeing) | smelting %d same, %d differ' % (
              rb['checked'], len(rb['diff']), ri['checked'], len(ri['diff']), len(rr['ok']), len(rr['bad']), len(rr['no_java']), len(rs['ok']), len(rs['bad'])))
    print('java oracle: mobs %d compared (health, speed, attack, follow range, knockback, loot tables), %d differ' % (len(rm['ok']) + len(rm['diff']), len(rm['diff'])))
    print('java oracle: block drops %d same at Fortune 0-3, %d open and explained (compare_loot.KNOWN), %d differ, %d skipped (block-state tables, unsupported functions)' % (
        len(rl['ok']), len(rl['known']), len(rl['diff']), len(rl['skipped'])))
    print('java oracle: enchantments %d, effects %d, potions %d, brewing %d, stew recipes %d compared (costs, weight, treasure, colours, durations, reagents, the flower\'s effect), %d differ' % (len(ench), len(effs), len(pots), len(brews), len(stew), len(rf)))
    for x in rf:
        print('  DIFFERS', x)
    for n, j, d in rl['diff']:
        print('  DIFFERS %s (java %s): %s' % (n, j, d))
    for k, n, d in rm['diff']:
        print('  DIFFERS %s (java %s): %s' % (k, n, d))
    for n, j, d in rb['diff'] + ri['diff']:
        print('  DIFFERS %s (java %s): %s' % (n, j, d))
    for x in rr['bad'] + rs['bad']:
        print('  DIFFERS', x)
    if '--rows' in sys.argv:
        import evidence as E
        for rid, pats in sorted(E.ROW_KEYS.items()):
            rx = re.compile(pats)
            blocks = [b['key'] for b in reg['blocks'] if rx.search(b['key'])]
            items = [i['key'] for i in reg['items'] if rx.search(i['key'])]
            recs = [r['key'] for r in reg['recipes'] if rx.search(r['key']) and not r.get('stonecutting')]
            smelts = [s['key'] for s in reg['smelting'] if rx.search(s['key'])]
            okr = {k for k, _ in rr['ok']}
            oks = set(rs['ok'])
            print('%s: blocks %d/%d items %d/%d recipes %d/%d smelting %d/%d' % (
                rid, sum(k in rb['ok_keys'] for k in blocks), len(blocks), sum(k in ri['ok_keys'] for k in items), len(items),
                sum(k in okr for k in recs), len(recs), sum(k in oks for k in smelts), len(smelts)))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
