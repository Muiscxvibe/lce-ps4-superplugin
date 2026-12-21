"""Reader of tools/data/golem_layers_26_3.txt (Java 26.3's four copper golem layers, made by tools/data/gen_golem_dump.sh).

parse() -> {layer: {'parts': {path: {'pos': [x, y, z], 'rot': [x, y, z]}}, 'cubes': [{'part', 'box': [x0, y0, z0, x1, y1, z1], 'faces': [{'n': (x, y, z), 'v': [(x, y, z, u, v) * 4]}]}]}}
Positions are model pixels (16 per block, y down), u / v are texels of the 64 x 64 skin. Loaded by path (python -I does not look next to the script)."""
from pathlib import Path

DUMP = Path(__file__).resolve().parent.parent.parent.parent / 'tools' / 'data' / 'golem_layers_26_3.txt'


def parse():
    layers, cur = {}, None
    for line in DUMP.read_text().splitlines():
        p = line.split()
        if p[0] == 'LAYER':
            cur = layers.setdefault(p[1], {'parts': {}, 'cubes': []})
        elif p[0] == 'PART':
            cur['parts'][p[1]] = {'pos': [float(x) for x in p[3:6]], 'rot': [float(x) for x in p[7:10]]}
        elif p[0] == 'CUBE':
            faces = []
            for f in p[9:]:
                n, vs = f.split(':')
                faces.append({'n': tuple(float(x) for x in n.split(',')), 'v': [tuple(float(x) for x in v.split(',')) for v in vs.split('|')]})
            cur['cubes'].append({'part': p[1], 'box': [float(x) for x in p[2:8]], 'faces': faces})
    return layers


def rect(face):
    us = [v[3] for v in face['v']]; vs = [v[4] for v in face['v']]
    return [round(min(us)), round(min(vs)), round(max(us)), round(max(vs))]
