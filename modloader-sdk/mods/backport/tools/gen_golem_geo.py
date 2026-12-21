#!/usr/bin/env python3
"""Copper golem entity geometry (Bedrock geo.json for tools/lce_models.py) from Java 26.3's own standing layer
(tools/data/golem_layers_26_3.txt, made by tools/data/gen_golem_dump.sh):  python3 -I tools/gen_golem_geo.py > models/copper_golem.geo.json
The conversion is java_model_geo.py's: pivot (x, y, z) -> (-x, 24 - y, z), cube origin = pivot - local origin - size (x, y), pivot.z + local origin.z, with the
part offsets summed down the tree (the standing layer has no rotations). The box-UV offset is read back from each cube's top face (u + depth, v)."""
import json
from pathlib import Path

DUMP = Path(__file__).resolve().parent.parent.parent.parent / 'tools' / 'data' / 'golem_layers_26_3.txt'


def main():
    import importlib.util
    spec = importlib.util.spec_from_file_location('golem_dump', Path(__file__).resolve().parent / 'golem_dump.py')
    gd = importlib.util.module_from_spec(spec); spec.loader.exec_module(gd)
    layer = gd.parse()['standing']
    parts = {k: v['pos'] for k, v in layer['parts'].items()}
    cubes = {}
    for c in layer['cubes']:
        top = next(f for f in c['faces'] if f['n'] == (0.0, -1.0, 0.0))
        cubes.setdefault(c['part'], []).append((c['box'], gd.rect(top)))
    bones, absolute = [], {'root': tuple(parts['root'])}   # the root's own pose (0, 24, 0) is part of the chain
    for path in sorted(parts, key=lambda s: (s.count('/'), s)):
        if path == 'root' or path.endswith('rightItem'): continue
        parent = path.rsplit('/', 1)[0]
        base = absolute.get(parent, (0.0, 0.0, 0.0))
        j = tuple(base[i] + parts[path][i] for i in range(3))
        absolute[path] = j
        piv = [-j[0], 24.0 - j[1], j[2]]
        out = []
        for (x0, y0, z0, x1, y1, z1), rect in cubes.get(path, []):
            s = (x1 - x0, y1 - y0, z1 - z0)
            out.append({'origin': [round(piv[0] - x0 - s[0], 4), round(piv[1] - y0 - s[1], 4), round(piv[2] + z0, 4)], 'size': [round(v, 4) for v in s],
                        'uv': [rect[0] - int(round(s[2])), rect[1]]})
        b = {'name': path.rsplit('/', 1)[1], 'pivot': [round(v, 4) for v in piv]}
        if parent != 'root': b['parent'] = parent.rsplit('/', 1)[1]
        if out: b['cubes'] = out
        bones.append(b)
    # the held item anchor (lce.entity.set_held_item): a root bone named held_item, Java (0, 17, -6): in front of the chest, 3 pixels off the body
    bones.append({'name': 'held_item', 'pivot': [0.0, 24.0 - 17.0, -6.0]})
    print(json.dumps({'format_version': '1.12.0', 'minecraft:geometry': [{'description': {'identifier': 'copper_golem', 'texture_width': 64, 'texture_height': 64},
                                                                         'bones': bones}]}, indent=1))


main()
