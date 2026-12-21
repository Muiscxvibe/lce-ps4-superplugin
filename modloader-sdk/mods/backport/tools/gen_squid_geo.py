#!/usr/bin/env python3
"""models/glow_squid.geo.json from Java 26.3's SquidModel.createBodyLayer (tools/java_model_geo.py cannot run its tentacle loop):
a 12x16x12 body (CubeDeformation 0.02, UV 0,0, offset 0,8,0) and eight 2x18x2 tentacles (UV 48,0) on a ring of radius 5 at y 15,
tentacle i at angle i*2pi/8 with yRot = -i*2pi/8 + pi/2.  python3 -I tools/gen_squid_geo.py > models/glow_squid.geo.json
Java -> Bedrock as in tools/java_model_geo.py (pivot (x,y,z) -> (-x, 24-y, z), cube origin (p.x-L.x-s.x, p.y-L.y-s.y, p.z+L.z), yRot -> -yRot deg),
then every y is lowered by 11.2 px: SquidRenderer.setupRotations translates by (0, 0.5, 0) and (0, -1.2, 0) instead of the stock 1.501 drop."""
import json, math
DROP = 24 - (0.5 - 1.2 + 1.501) * 16   # 11.2


def r(v): return round(v + 0.0, 4)


bones = [{'name': 'body', 'pivot': [0, r(24 - 8 - DROP), 0],
          'cubes': [{'origin': [-6, r(24 - 8 - DROP - (-8) - 16), -6], 'size': [12, 16, 12], 'uv': [0, 0], 'inflate': 0.02}]}]
for i in range(8):
    a = i * math.pi * 2 / 8
    jx, jy, jz = math.cos(a) * 5, 15.0, math.sin(a) * 5
    ry = -i * math.pi * 2 / 8 + math.pi / 2
    px, py, pz = -jx, 24 - jy - DROP, jz
    bones.append({'name': f'tentacle{i}', 'pivot': [r(px), r(py), r(pz)], 'rotation': [0, r(-math.degrees(ry)), 0],
                  'cubes': [{'origin': [r(px - (-1) - 2), r(py - 0 - 18), r(pz + (-1))], 'size': [2, 18, 2], 'uv': [48, 0]}]})
print(json.dumps({'format_version': '1.12.0', 'minecraft:geometry': [{'description': {'identifier': 'geometry.glow_squid', 'texture_width': 64, 'texture_height': 32}, 'bones': bones}]}, indent=1))
