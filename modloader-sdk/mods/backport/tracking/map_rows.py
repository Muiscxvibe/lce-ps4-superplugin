#!/usr/bin/env python3
"""Check tracking/rowcode.py against the tree and write tracking/mapped.json.

    cd modloader-sdk && python3 -I mods/backport/tracking/map_rows.py          write
    cd modloader-sdk && python3 -I mods/backport/tracking/map_rows.py --check  fail when mapped.json is out of date or a claim is false

The registered keys come from tools/dump_registry.lua run in the host Lua (no Java needed).
"""
import glob, json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.abspath(os.path.join(HERE, '..'))
SDK = os.path.abspath(os.path.join(MOD, '..', '..'))
sys.path.insert(0, HERE)
import rowcode as RC   # noqa: E402
import sources as S    # noqa: E402

OUT = os.path.join(HERE, 'mapped.json')


def registered():
    lua = os.path.join(SDK, 'build/host/backport/lua54')
    out = subprocess.run([lua, 'mods/backport/tools/dump_registry.lua', 'mods/backport', 'tools/data/vanilla_195.json'], cwd=SDK, check=True,
                         capture_output=True, text=True).stdout
    reg = json.loads(out)
    return ([b['key'] for b in reg['blocks']], [i['key'] for i in reg['items']], [e['key'] for e in reg['entities']],
            [r['key'] for r in reg['recipes'] if not r.get('stonecutting')])


def not_done(files):
    """The 'Not done' / 'Not here' sentences of the files' header comments: what the author says is missing (kept in the evidence)."""
    out = []
    for f in files:
        head = [l for l in open(os.path.join(MOD, 'scripts', f), encoding='utf-8').read().split('\n')[:60] if l.startswith('--')]
        text = ' '.join(l.lstrip('- ').strip() for l in head)
        m = re.search(r'(Not (?:done|here|built|covered)[^.]*(?:\.[^.]{0,120}){0,1})', text)
        if m:
            out.append(re.sub(r'\s+', ' ', m.group(1))[:260])
    return out


def build():
    blocks, items, ents, recs = registered()
    tests = {os.path.basename(p): open(p, encoding='utf-8').read() for p in glob.glob(os.path.join(MOD, 'tests/*.lua'))
             if not p.endswith('mock_lce.lua')}
    mapped, bad = {}, []
    rows = dict(RC.ROWCODE)
    for rid, _grp, name, _ver, _st in S.features_items():   # FEATURES.md rows are mapped by the regex on their name
        if rid not in rows:
            for rx, keys, files, tre, note in RC.FEATURE_NAMES:
                if re.search(rx, name):
                    rows[rid] = (keys, files, tre, note)
                    break
    for rid, (keys, files, tre, note) in sorted(rows.items()):
        for f in files:
            if not os.path.exists(os.path.join(MOD, 'scripts', f)):
                bad.append('%s: file scripts/%s does not exist' % (rid, f))
        parts = []
        if keys:
            rx = re.compile(keys)
            n = [sum(bool(rx.search(k)) for k in ks) for ks in (blocks, items, ents, recs)]
            if not sum(n):
                bad.append('%s: no registered key matches %r' % (rid, keys))
            parts.append('registered by the mod (host Lua dump): ' + ', '.join('%d %s' % (c, w) for c, w in zip(n, ('blocks', 'items', 'mobs', 'recipes')) if c))
        hit = sorted(n for n, t in tests.items() if tre and re.search(tre, t, re.I))
        text = 'code in scripts/%s%s; %s; %s. Host tests are mocks, not the game, and say nothing about Java; not run on a PS4' % (
            ', scripts/'.join(files), ' (' + note + ')' if note else '', '; '.join(parts) if parts else 'no registered key to count',
            'tests/%s name it' % ', tests/'.join(hit) if hit else 'no host test names it')
        nd = not_done(files)
        if nd:
            text += '. The file itself says: ' + ' | '.join(nd)
        mapped[rid] = ['built', text]
    return mapped, bad


def main():
    mapped, bad = build()
    for b in bad:
        print('FAIL', b)
    text = json.dumps(mapped, indent=1, sort_keys=True) + '\n'
    if '--check' in sys.argv:
        if not os.path.exists(OUT) or open(OUT).read() != text:
            print('FAIL mapped.json is out of date: run tracking/map_rows.py')
            bad.append('stale')
    elif not bad:
        open(OUT, 'w').write(text)
    print('map_rows: %d rows mapped, %d failure(s)' % (len(mapped), len(bad)))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
