"""Renders the inventory icon of a Java block-model item (the 3D look Java gives a block item) as a 16x16 picture.

The 1.95 item renderers draw a block item only as the game's cube or as a flat picture, so a block whose Java item is a full block model
(sculk sensor, lightning rod, azalea ...) gets a flat icon: Java's model drawn with Java's own `display.gui` transform (rotation x 30,
y 225, scale 0.625 for block/block), orthographically, 16 pixels per unit, depth buffered, face shading as the GUI side light. Pure Python
(Pillow only for the output); nothing from the jar is stored.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402
from java_ref import default_uv  # noqa: E402

SS = 8   # supersampling
SHADE = {'up': 1.0, 'down': 0.5, 'north': 0.8, 'south': 0.8, 'west': 0.6, 'east': 0.6}


def gui_transform(model):
    d = (model.get('display') or {}).get('gui') or {}
    return d.get('rotation', [0, 0, 0]), d.get('translation', [0, 0, 0]), d.get('scale', [1, 1, 1])


def _rot(v, rx, ry, rz):
    """Quaternionf.rotationXYZ(x, y, z): Rx * Ry * Rz applied to v (z first)."""
    def mul(m, p):
        return tuple(sum(m[i][k] * p[k] for k in range(3)) for i in range(3))
    p = mul(bake.rot_matrix('z', rz), v)
    p = mul(bake.rot_matrix('y', ry), p)
    return mul(bake.rot_matrix('x', rx), p)


def render(jar, model_ref, tint=None):
    m = jar.model(model_ref)

    def tex_of(fc):
        t = fc['texture']
        return m['textures'].get(t[1:]) if t.startswith('#') else (m['textures'].get(t) if t in m['textures'] else t)
    quads = bake.bake(m['elements'], tex_of, 0, 0, False, default_uv)
    rot, tr, sc = gui_transform(m)
    W = 16 * SS
    color = [[None] * W for _ in range(W)]
    depth = [[-1e9] * W for _ in range(W)]
    for q in quads:
        tid = q['tex']
        px = jar.texture(tid) if tid else None
        if px is None:
            continue
        pts = []
        for (p, uv) in q['verts']:
            v = tuple((c / 16.0 - 0.5) * s for c, s in zip(p, sc))
            v = _rot(v, *rot)
            v = tuple(v[i] + tr[i] / 16.0 for i in range(3))
            pts.append((8 + 16 * v[0], 8 - 16 * v[1], v[2], uv))
        # the face's visibility: counter-clockwise in screen space (the camera looks along -z)
        a = [(pts[i][0], pts[i][1]) for i in range(4)]
        area = sum(a[i][0] * a[(i + 1) % 4][1] - a[(i + 1) % 4][0] * a[i][1] for i in range(4))
        if area == 0:
            continue
        shade = SHADE[q['face']] if q['shade'] else 1.0
        if area > 0:   # the vertex order is counter-clockwise on screen with y up: here y is down, so clockwise is front
            continue
        for tri in ((0, 1, 2), (0, 2, 3)):
            _fill(color, depth, [pts[i] for i in tri], px, shade, W)
    out = bytearray(16 * 16 * 4)
    for y in range(16):
        for x in range(16):
            r = g = b = a = 0.0
            for j in range(SS):
                for i in range(SS):
                    c = color[y * SS + j][x * SS + i]
                    if c:
                        r += c[0]; g += c[1]; b += c[2]; a += c[3]
            n = SS * SS
            if a > 0:
                o = (y * 16 + x) * 4
                out[o], out[o + 1], out[o + 2] = int(round(r / a)), int(round(g / a)), int(round(b / a))
                out[o + 3] = int(round(a / n))
    return bytes(out)


def _fill(color, depth, tri, px, shade, W):
    (x0, y0, z0, uv0), (x1, y1, z1, uv1), (x2, y2, z2, uv2) = tri
    den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
    if abs(den) < 1e-9:
        return
    for y in range(max(0, int(min(y0, y1, y2) * SS)), min(W, int(max(y0, y1, y2) * SS) + 1)):
        for x in range(max(0, int(min(x0, x1, x2) * SS)), min(W, int(max(x0, x1, x2) * SS) + 1)):
            sx, sy = (x + 0.5) / SS, (y + 0.5) / SS
            l0 = ((y1 - y2) * (sx - x2) + (x2 - x1) * (sy - y2)) / den
            l1 = ((y2 - y0) * (sx - x2) + (x0 - x2) * (sy - y2)) / den
            l2 = 1 - l0 - l1
            if l0 < -1e-6 or l1 < -1e-6 or l2 < -1e-6:
                continue
            z = l0 * z0 + l1 * z1 + l2 * z2
            if z <= depth[y][x]:
                continue
            u = l0 * uv0[0] + l1 * uv1[0] + l2 * uv2[0]
            v = l0 * uv0[1] + l1 * uv1[1] + l2 * uv2[1]
            tx, ty = min(15, max(0, int(u))), min(15, max(0, int(v)))
            o = (ty * 16 + tx) * 4
            if px[o + 3] < 8:
                continue
            depth[y][x] = z
            color[y][x] = (px[o] * shade * px[o + 3], px[o + 1] * shade * px[o + 3], px[o + 2] * shade * px[o + 3], float(px[o + 3]))
