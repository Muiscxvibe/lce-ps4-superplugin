"""Parse the two row sources of the tracking table. Nothing here is filtered: every checkbox, bullet, table row and titled
entry of the user's checklist, and every row of FEATURES.md, becomes one item with a stable id."""
import os, re

HERE = os.path.dirname(os.path.abspath(__file__))
CHECKLIST = os.path.join(HERE, 'USER-CHECKLIST.md')
FEATURES = os.path.join(HERE, '..', 'FEATURES.md')


# Prose in the checklist that is a requirement (each must match exactly one line). Other prose is context, not a row.
RULES = ('LCE allows pistons', 'Every new comparator-readable block', 'Game events must propagate', 'Each new wood type',
         'For each wood type', 'Copper needs its own shared system', 'Important: Modern Java removed',
         'Some machines depend on', "I'd make exploit compatibility", 'These should be optional because',
         'Optimizations must not change', 'The most important thing')


def slug(text):
    return re.sub(r'[^a-z0-9]+', '_', text.lower()).strip('_')[:70]


# Headings that are not numbered, as the paste has them. "Wood ..." rows etc. are table headers, not items.
SUBS = ('Redstone dust', 'Pistons and sticky pistons', 'Observers', 'Repeaters and comparators', 'Other existing components',
        'Redstone experiments:', 'Minecart experiments:')
HEADERS = ('Additional component', 'Block    Output', 'Mob    Version', 'Wood type', 'Mechanic    ', 'System    ')


def checklist_items():
    """(id, section number, sub heading, name, detail, form), in file order. form: checkbox, bullet, table, entry, phase,
    rule. Prose that gives a rule (not a feature) is kept as a 'rule' row, so it cannot be forgotten either."""
    out, seen = [], {}
    sec, sub, pending, text = 0, '', None, open(CHECKLIST, encoding='utf-8').read().split('\n')

    def add(name, detail, form):
        base = 'c%02d.%s%s' % (sec, slug(sub) + '.' if sub else '', slug(name))
        n = seen.get(base, 0)
        seen[base] = n + 1
        out.append((base if not n else '%s_%d' % (base, n + 1), sec, sub, name, detail, form))

    for line in text:
        m = re.match(r'^(\d+)\. (.+)$', line)
        if m and int(m.group(1)) == sec + 1:
            sec, sub, pending = int(m.group(1)), '', None
            continue
        if not sec or not line.strip():
            continue
        if line in SUBS or (sec == 8 and re.match(r'^1\.\d+.*:|^1\.21\.4 through', line)):
            sub = line.rstrip(':')
            continue
        if line.startswith('- [ ] '):
            add(line[6:], '', 'checkbox')
        elif line.startswith('- '):
            add(line[2:], '', 'bullet')
        elif any(line.startswith(h) for h in HEADERS):
            continue
        elif re.search(r'\S {4}\S', line):
            cells = re.split(r' {4}', line)
            add(cells[0], ' | '.join(cells[1:]), 'table')
        elif sec == 1 and re.match(r'^[A-Z].*\(\d+(\.\d+)*\)$', line):
            pending = line
        elif pending:
            phase = re.match(r'^Phase (\d)(.*)$', pending)
            add('Phase %s: %s' % phase.groups() if phase else pending, line, 'phase' if phase else 'entry')
            pending = None
        elif sec == 16 and line.startswith('Phase '):
            pending = line
        elif any(line.startswith(r) for r in RULES):
            add('rule: ' + line[:60], line, 'rule')
    return out


def features_items():
    """(id, section, name, java version, status) for every FEATURES.md feature row (the rows its own test counts)."""
    out, seen, section = [], {}, ''
    for line in open(FEATURES, encoding='utf-8'):
        if line.startswith('## '):
            section = line[3:].strip()
        if not line.startswith('|') or set(line.replace('|', '').strip()) <= set('-: '):
            continue
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        if section.startswith('4.') and len(cells) == 7 and cells[0] != 'Feature':
            name, ver, status, group = cells[0].lstrip('✅ '), cells[1], cells[4], cells[6]
        elif section.startswith('2.') and len(cells) == 4 and cells[0] != 'Feature':
            name, ver, status, group = cells[0], '1.14', cells[2], 'vp_leftovers'
        else:
            continue
        base = 'f.%s.%s' % (slug(group), slug(name))
        n = seen.get(base, 0)
        seen[base] = n + 1
        out.append((base if not n else '%s_%d' % (base, n + 1), group, name, ver, status))
    return out


def shipped_ids():
    """Ids of the FEATURES.md rows marked with a check mark (their feature file exists: tests/test_features_md.py)."""
    ids = [r[0] for r in features_items()]
    out, section, i = set(), '', 0
    for line in open(FEATURES, encoding='utf-8'):
        if line.startswith('## '):
            section = line[3:].strip()
        if not line.startswith('|') or set(line.replace('|', '').strip()) <= set('-: '):
            continue
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        if (section.startswith('4.') and len(cells) == 7 or section.startswith('2.') and len(cells) == 4) and cells[0] != 'Feature':
            if cells[0].startswith('✅'):
                out.add(ids[i])
            i += 1
    return out


if __name__ == '__main__':
    import collections, signal
    signal.signal(signal.SIGPIPE, signal.SIG_DFL)
    items = checklist_items()
    print(len(items), 'checklist items', dict(collections.Counter(i[5] for i in items)))
    print(len(features_items()), 'FEATURES.md rows')
    for i in items:
        print(i[0], '|', i[4][:70])
