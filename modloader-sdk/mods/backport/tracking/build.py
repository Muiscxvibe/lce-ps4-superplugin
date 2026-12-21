#!/usr/bin/env python3
"""Build and check mods/backport/TRACKING.tsv.

    python3 -I mods/backport/tracking/build.py            write the table
    python3 -I mods/backport/tracking/build.py --check    fail unless it is current and complete

The check fails when: a checklist checkbox, bullet, table row, entry, phase or rule, or a FEATURES.md row, has no row; a
count found in the raw files differs from the parsed count; the checklist copy changed; a note names a row that does not
exist; a status, 1.95 state or 'checked' value is unknown; a row past "not started" has no evidence; a "page" check names no page; or the file is out of date.
"""
import collections, hashlib, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import notes as N          # noqa: E402
import evidence as EV      # noqa: E402
import sources as S        # noqa: E402

OUT = os.path.join(HERE, '..', 'TRACKING.tsv')
SDK = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
# The user's list as pasted (backport-plan/USER-CHECKLIST-20261129.md). Edit it only when the user changes the list.
CHECKLIST_SHA256 = 'ef32d8215d125db99e97c124ee6c44b3b6595209ed82a32a58db291d2c2e980d'
COLUMNS = ('id', 'from', 'section', 'name', 'detail', 'java', 'version_source', 'version_checked', 'checklist_fix', 'depends',
           'lce195', 'lce195_evidence', 'engine_work', 'toggle', 'toggle_scope', 'local_world', 'split_screen', 'lce_server',
           'tests', 'status', 'evidence', 'owner')


def stock_names():
    names = {i['name'] for i in json.load(open(os.path.join(SDK, 'tools/data/vanilla_195.json')))['items']}
    mobs = set(re.findall(r'"([a-z_]+)"', open(os.path.join(SDK, 'modules/entities195/base_mobs195.inc')).read()))
    return names, mobs


def make(rid, frm, section, name, detail, profile, java, source, checked, note, over, state, why):
    over = dict(over)
    profile = over.pop('profile', profile)
    engine, toggle, scope, places, tests = N.P[profile]
    row = dict(id=rid, section=section, name=name, detail=detail, java=java, version_source=source, version_checked=checked,
               checklist_fix=note, depends=N.DEPENDS[profile], lce195=state, lce195_evidence=why, engine_work=engine, toggle=toggle,
               toggle_scope=scope, local_world=places[0], split_screen=places[1], lce_server=places[2], tests=tests,
               status='researched' if checked == 'page' else 'not started', evidence='', owner='tall-world agent' if profile == 'worldgen' else 'backport-main')
    row['from'] = frm
    for k, v in over.items():
        row[{'source': 'version_source', 'checked': 'version_checked', 'fix': 'checklist_fix'}.get(k, k)] = v
    if row['version_checked'] == 'page' and row['status'] == 'not started':
        row['status'] = 'researched'
    if row['status'] == 'researched' and not row['evidence']:
        row['evidence'] = 'version and rule read on the source page; nothing is built'
    return row


def build():
    names, mobs = stock_names()
    used, rows, bad = set(), [], []

    def state_of(reg=None, mob=None):
        if reg:
            return ('has', 'registered as "%s" (vanilla_195.json)' % reg) if reg in names else \
                   ('missing', 'no registration "%s" in the retail item list (vanilla_195.json)' % reg)
        if mob:
            return ('has', 'cloneable mob "%s" (base_mobs195.inc)' % mob) if mob in mobs else \
                   ('missing', 'not in the cloneable mobs (base_mobs195.inc)')
        return 'unknown', 'not traced: record what stock does before changing it'

    for rid, sec, sub, name, detail, form in S.checklist_items():
        over = N.ROWS.get(rid, {})
        used.add(rid)
        profile = 'rule' if form == 'rule' else N.SECTION[sec]
        ver = re.search(r'\b(1\.\d+(?:\.\d+)?|26\.\d)\b', name + ' ' + detail + ' ' + sub)
        java = ver.group(1) if ver and sec in (1, 7, 8, 9) else N.SECTION_JAVA.get(sec, '')
        if sec == 8 and sub.startswith('1.21.4 through'):
            java = '1.21.4 to 26.3 (find the release of each)'
        source = N.SECTION_SOURCE.get(sec) or (N.W + 'Java_Edition_' + (ver.group(1) if ver else N.JAVA_TARGET))
        mob = re.sub(r'[^a-z]+', '_', name.lower()) if sec == 7 else None
        state, why = state_of(N.REG.get(rid), mob if mob in N.MOBS else None)
        if form in ('rule', 'phase') or sec in (14, 15):
            state, why = 'unknown', 'not a game feature'
        if sec == 7 and mob not in N.MOBS:
            bad.append('mob row %r has no name in notes.MOBS' % name)
        rows.append(make(rid, 'checklist:' + form, '%d %s' % (sec, sub) if sub else str(sec), name, detail, profile, java, source, 'no', '', over, state, why))

    doing = {(g, k): False for g, ks in N.DONE_FEATURES.items() for k in ks}
    for rid, group, name, ver, st in S.features_items():
        over = dict(N.ROWS.get(rid, {}))
        used.add(rid)
        profile = 'mob' if 'entity models' in st else 'block_entity' if 'block entities' in st else 'block' if 'block models' in st \
            else 'worldgen' if 'worldgen' in st else 'block'
        hit = next(((g, k) for g, k in doing if g == group and rid.split('.', 2)[2].startswith(k)), None)
        if hit:
            doing[hit] = True
            over.setdefault('status', 'built')
            over.setdefault('evidence', 'code in scripts/updates/%s; mods/backport/tests/test_backport.lua and the composite test run it with '
                            'mocks, not the game; never compared with Java; not run on a PS4' % group)
        state, why = ('unknown', 'FEATURES.md says: ' + st) if group == 'vp_leftovers' else ('missing', 'newer than the 1.95 content baseline (Java 1.14, FEATURES.md section 2)')
        rows.append(make(rid, 'FEATURES.md', group, name, st, profile, ver, '%sJava_Edition_%s' % (N.W, re.split(r'[^0-9.]', ver)[0] or 'version_history'),
                         'features', '', over, state, why))
    bad += ['DONE_FEATURES %s/%s matches no FEATURES.md row' % k for k, seen in doing.items() if not seen]
    extras = [('x.wood.%s.%s' % (w, S.slug(p)), '%s: %s' % (w.replace('_', ' '), p), 'wood', ver, N.W + 'Planks', 'no', '')
              for w, ver in N.WOODS for p in N.WOOD_PARTS] + N.EXTRA
    for rid, name, profile, java, source, checked, note in extras:
        used.add(rid)
        rows.append(make(rid, 'extra', rid.split('.')[1], name, '', profile, java, source, checked, note, N.ROWS.get(rid, {}), *state_of()))
    bad += ['notes.ROWS names a row that does not exist: ' + k for k in N.ROWS if k not in used]
    bad += ['notes.REG names a row that does not exist: ' + k for k in N.REG if k not in used]
    shipped = S.shipped_ids()
    for r in rows:   # a row with a check mark has a feature file in scripts/updates/<group> (test_features_md.py) and runs in the host tests
        if r['id'] in shipped and r['status'] in ('not started', 'researched'):
            r['status'] = 'built'
            r['evidence'] = ('code in scripts/updates/%s (FEATURES.md check mark, proved by tests/test_features_md.py); the host tests in mods/backport/tests '
                             'run it with mocks, not the game; not run on a PS4' % r['section'])
    byid = {r['id']: r for r in rows}
    mapped_path = os.path.join(HERE, 'mapped.json')   # rows tied to code by map_rows.py (rowcode.py)
    for rid, (status, text) in (json.load(open(mapped_path)).items() if os.path.exists(mapped_path) else []):
        if rid not in byid:
            bad.append('mapped.json names a row that does not exist: ' + rid)
        elif byid[rid]['status'] in ('not started', 'researched'):
            byid[rid]['status'], byid[rid]['evidence'] = status, text
    for rid, (status, text) in EV.EVIDENCE.items():
        if rid not in byid:
            bad.append('evidence.EVIDENCE names a row that does not exist: ' + rid)
        else:
            byid[rid]['status'], byid[rid]['evidence'] = status, text
    bad += ['evidence.ROW_KEYS names a row that does not exist: ' + k for k in EV.ROW_KEYS if k not in byid]

    return rows, bad


def problems(rows, bad):
    out = list(bad)
    raw = open(S.CHECKLIST, encoding='utf-8').read()
    if hashlib.sha256(raw.encode()).hexdigest() != CHECKLIST_SHA256:
        out.append('USER-CHECKLIST.md changed: update CHECKLIST_SHA256 only if the user changed the list')
    lines = raw.split('\n')                                  # counted here without the parser's code
    body = lines[next(i for i, l in enumerate(lines) if l.startswith('1. ')):]
    form = collections.Counter(r['from'] for r in rows)
    want = {'checkbox': sum(l.startswith('- [ ] ') for l in body),
            'bullet': sum(l.startswith('- ') and not l.startswith('- [ ] ') for l in body),
            'table': sum(bool(re.search(r'\S {4}\S', l)) for l in body) - len(S.HEADERS),
            'entry': sum(bool(re.match(r'^[A-Z].*\(1\.\d+(\.\d+)?\)$', l)) for l in body),
            'phase': sum(l.startswith('Phase ') for l in body), 'rule': len(S.RULES)}
    for k, n in want.items():
        if form['checklist:' + k] != n:
            out.append('%s rows: %d in the table, %d in the checklist' % (k, form['checklist:' + k], n))
    m = re.search(r'\((\d+) rows;', open(S.FEATURES, encoding='utf-8').read())
    if not m or form['FEATURES.md'] != int(m.group(1)):
        out.append('FEATURES.md rows: %d in the table, its section 5 says %s' % (form['FEATURES.md'], m and m.group(1)))
    ids = collections.Counter(r['id'] for r in rows)
    out += ['duplicate id ' + i for i, n in ids.items() if n > 1]
    for r in rows:
        if r['status'] not in N.STATUSES:
            out.append('%s: unknown status %r' % (r['id'], r['status']))
        if r['lce195'] not in N.STATES:
            out.append('%s: unknown 1.95 state %r' % (r['id'], r['lce195']))
        if r['version_checked'] not in ('page', 'features', 'no'):
            out.append('%s: unknown version_checked %r' % (r['id'], r['version_checked']))
        if r['version_checked'] == 'page' and not r['version_source'].startswith('https://'):
            out.append('%s: "page" needs the page that was read' % r['id'])
        if r['status'] != 'not started' and len(r['evidence']) < 20:
            out.append('%s: %s needs evidence' % (r['id'], r['status']))
        if r['status'] in ('built', 'PC-tested', 'PS4-tested') and not re.search(r'test|run', r['evidence'], re.I):
            out.append('%s: %s must say what was run' % (r['id'], r['status']))
        if r['status'] == 'PS4-tested' and not re.search(r'PS4.*20\d\d', r['evidence']):
            out.append('%s: PS4-tested needs the PS4 run and its date' % r['id'])
        for c in COLUMNS:
            if '\t' in str(r[c]) or '\n' in str(r[c]) or r[c] is None:
                out.append('%s: bad text in %s' % (r['id'], c))
            if not r[c] and c not in ('detail', 'checklist_fix', 'evidence'):
                out.append('%s: %s is empty' % (r['id'], c))
    return out


def main():
    rows, bad = build()
    out = problems(rows, bad)
    text = '\t'.join(COLUMNS) + '\n' + ''.join('\t'.join(str(r[c]) for c in COLUMNS) + '\n' for r in rows)
    if '--check' in sys.argv:
        have = open(OUT, encoding='utf-8').read() if os.path.exists(OUT) else ''
        if have != text:
            out.append('TRACKING.tsv is out of date: run tracking/build.py')
    elif not out:
        open(OUT, 'w', encoding='utf-8').write(text)
    for p in out:
        print('FAIL', p)
    count = collections.Counter(r['status'] for r in rows)
    print('tracking: %d rows (%s); %s; 1.95 state: %s; versions checked: %s; %d failure(s)' % (
        len(rows), ', '.join('%s %d' % kv for kv in sorted(collections.Counter(r['from'].split(':')[0] for r in rows).items())),
        ', '.join('%s %d' % (s, count[s]) for s in N.STATUSES if count[s]),
        ', '.join('%s %d' % kv for kv in sorted(collections.Counter(r['lce195'] for r in rows).items())),
        ', '.join('%s %d' % kv for kv in sorted(collections.Counter(r['version_checked'] for r in rows).items())), len(out)))
    return 1 if out else 0


if __name__ == '__main__':
    sys.exit(main())
