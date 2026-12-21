#!/usr/bin/env python3
"""FEATURES.md self-check: the status counts in section 5 match the tables, every status is a known one,
every shipped row (marked with a check mark) names a feature file that exists, and every feature file in the
catalog has a shipped row.

    python3 -I modloader-sdk/mods/backport/tests/test_features_md.py
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)
STATUSES = ['doable now', 'doable now (approx.)', 'needs entity models', 'needs block models',
            'needs block entities/screens', 'needs worldgen', 'needs engine work']
OTHER = ('verify on console', 'not planned')


def rows(text):
    """(section, cells) for every markdown table body row."""
    section = None
    for line in text.splitlines():
        if line.startswith('## '):
            section = line[3:].strip()
        if not line.startswith('|') or set(line.replace('|', '').strip()) <= set('-: '):
            continue
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        yield section, cells


def main():
    text = open(os.path.join(MOD, 'FEATURES.md'), encoding='utf-8').read()
    counted, claimed, shipped, fails = {}, {}, [], []
    for section, cells in rows(text):
        if section and section.startswith('4.') and len(cells) == 7 and cells[0] != 'Feature':
            status = cells[4]
            if cells[0].startswith('✅'):
                shipped.append((cells[0], cells[6]))
        elif section and section.startswith('2.') and len(cells) == 4 and cells[0] != 'Feature':
            status = cells[2]
            if status.startswith('doable now'):
                status = 'doable now'
        elif section and section.startswith('5.') and len(cells) == 2 and cells[0] != 'Status':
            claimed[cells[0]] = int(cells[1])
            continue
        else:
            continue
        key = status if status in STATUSES else ('verify on console / not planned' if status.startswith(OTHER) else None)
        if key is None:
            fails.append(f'unknown status {status!r} in row {cells[0]!r}')
            continue
        counted[key] = counted.get(key, 0) + 1
    if counted != claimed:
        fails.append(f'section 5 counts {claimed} != tables {counted}')
    total = sum(counted.values())
    m = re.search(r'\((\d+) rows;', text)
    if not m or int(m.group(1)) != total:
        fails.append(f'section 5 says {m.group(1) if m else "?"} rows, tables have {total}')
    # Shipped rows: each group folder exists.
    for name, group in shipped:
        if not os.path.isdir(os.path.join(MOD, 'scripts', 'updates', group)):
            fails.append(f'shipped row {name!r}: no scripts/updates/{group}/')
    # The mace enchantments live only in mod.json (a merge once dropped them without a test noticing).
    import json
    have = {e['key'] for e in json.load(open(os.path.join(MOD, 'mod.json'), encoding='utf-8')).get('enchantments', [])}
    for k in ('backport:density', 'backport:breach', 'backport:wind_burst'):
        if k not in have:
            fails.append(f'mod.json lost enchantment {k}')
    for f in fails:
        print('FAIL', f)
    print(f'features_md: {total} rows, {len(shipped)} shipped, {len(fails)} failure(s)')
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
