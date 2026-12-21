#!/usr/bin/env python3
"""Software render of a Bedrock .geo.json with a skin picture: proves a skin fits the model's UV layout (needs Pillow and numpy).

  python3 -I tools/render_geo.py <geo.json> <skin.png> <out.png> [--views front,back,left,right] [--scale 8] [--no-sheet]

Draws every cube face (box UV layout: north / east / south / west / up / down as the game's LCEG packer reads it) from the skin with
nearest sampling, rest pose (no animation), flat lit, one orthographic view per picture, and writes them side by side. `uv_report()` is used by tests/test_piglin_look.py: every face rectangle must lie inside the picture and carry opaque pixels.
"""
import json
import math
import sys

from PIL import Image

try:
    import numpy as np
except ImportError:   # uv_rects / uv_report need only Pillow; the renderer needs numpy
    np = None


def box_uv(cube, tw, th):
    """{face: (u0, v0, u1, v1, mirror)} in pixels for a cube's box UV (Bedrock layout, north = the front)."""
    u, v = cube.get('uv', [0, 0])
    sx, sy, sz = cube['size']
    return {
        'north': (u + sz, v + sz, u + sz + sx, v + sz + sy),
        'east': (u, v + sz, u + sz, v + sz + sy),
        'south': (u + sz + sx + sz, v + sz, u + 2 * sz + 2 * sx, v + sz + sy),
        'west': (u + sz + sx, v + sz, u + 2 * sz + sx, v + sz + sy),
        'up': (u + sz, v, u + sz + sx, v + sz),
        'down': (u + sz + sx, v, u + sz + 2 * sx, v + sz),
    }


def rot_matrix(rx, ry, rz):
    """Bedrock bone rotation (degrees): z, then y, then x."""
    rx, ry, rz = (math.radians(a) for a in (rx, ry, rz))
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    mx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    my = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    mz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return mx @ my @ mz


# face -> (corner order of the four vertices as (x, y, z) picks of lo / hi, outward normal)
# u runs left to right as the viewer sees the face from outside; v runs top (high y) to bottom.
def face_quads(o, s, inflate=0.0):
    x0, y0, z0 = (o[0] - inflate, o[1] - inflate, o[2] - inflate)
    x1, y1, z1 = (o[0] + s[0] + inflate, o[1] + s[1] + inflate, o[2] + s[2] + inflate)
    return {
        # seen from the front (looking toward +z) bedrock +x is on the viewer's left
        'north': ([(x1, y1, z0), (x0, y1, z0), (x0, y0, z0), (x1, y0, z0)], (0, 0, -1)),
        'south': ([(x0, y1, z1), (x1, y1, z1), (x1, y0, z1), (x0, y0, z1)], (0, 0, 1)),
        'east': ([(x1, y1, z1), (x1, y1, z0), (x1, y0, z0), (x1, y0, z1)], (1, 0, 0)),
        'west': ([(x0, y1, z0), (x0, y1, z1), (x0, y0, z1), (x0, y0, z0)], (-1, 0, 0)),
        'up': ([(x1, y1, z1), (x0, y1, z1), (x0, y1, z0), (x1, y1, z0)], (0, 1, 0)),
        'down': ([(x1, y0, z0), (x0, y0, z0), (x0, y0, z1), (x1, y0, z1)], (0, -1, 0)),
    }


def faces(geo):
    """Every cube face of the geometry (rest pose): dicts with bone, face, rect (u0, v0, u1, v1), mirror, quad (4 x 3 world points), normal."""
    g = geo['minecraft:geometry'][0] if 'minecraft:geometry' in geo else geo
    desc = g['description']
    tw, th = desc['texture_width'], desc['texture_height']
    bones = {b['name']: b for b in g['bones']}

    def chain(b):
        out = []
        while b:
            out.append(b)
            b = bones.get(b.get('parent'))
        return out[::-1]
    res = []
    for b in g['bones']:
        for c in b.get('cubes', []):
            infl = c.get('inflate', b.get('inflate', 0.0))
            quads = face_quads(c['origin'], c['size'], infl)
            uv = box_uv(c, tw, th)
            mirror = bool(c.get('mirror', b.get('mirror', False)))
            for name, (pts, nrm) in quads.items():
                p = np.array(pts, dtype=float)
                n = np.array(nrm, dtype=float)
                for bb in reversed(chain(b)):   # innermost rotation first
                    r = bb.get('rotation')
                    if r and any(r):
                        piv = np.array(bb.get('pivot', [0, 0, 0]), dtype=float)
                        m = rot_matrix(*r)
                        p = (p - piv) @ m.T + piv
                        n = n @ m.T
                res.append({'bone': b['name'], 'face': name, 'rect': uv[name], 'mirror': mirror, 'quad': p, 'normal': n, 'tw': tw, 'th': th})
    return res


def uv_rects(geo):
    """Every cube face's UV rectangle (bone, face, (u0, v0, u1, v1)) and the geometry's texture size; pure Python."""
    g = geo['minecraft:geometry'][0] if 'minecraft:geometry' in geo else geo
    desc = g['description']
    out = []
    for b in g['bones']:
        for c in b.get('cubes', []):
            for name, rect in box_uv(c, desc['texture_width'], desc['texture_height']).items():
                out.append((b['name'], name, rect))
    return out, (desc['texture_width'], desc['texture_height'])


def uv_report(geo, skin):
    """Per face: (bone, face, rect, inside the picture, opaque pixel count, pixel count); Pillow only."""
    rects, (tw, th) = uv_rects(geo)
    a = skin.convert('RGBA').getchannel('A').point(lambda v: 255 if v > 128 else 0)
    w, h = a.size
    out = []
    for bone, face, (u0, v0, u1, v1) in rects:
        sx, sy = w / tw, h / th
        x0, x1, y0, y1 = int(round(u0 * sx)), int(round(u1 * sx)), int(round(v0 * sy)), int(round(v1 * sy))
        inside = 0 <= x0 <= x1 <= w and 0 <= y0 <= y1 <= h
        area = max(0, x1 - x0) * max(0, y1 - y0)
        opaque = a.crop((x0, y0, x1, y1)).histogram()[255] if inside and area else 0
        out.append((bone, face, (u0, v0, u1, v1), inside, opaque, area))
    return out


VIEWS = {'front': 0.0, 'right': 90.0, 'back': 180.0, 'left': 270.0, 'front34': 35.0, 'back34': 215.0}


def render(geo, skin, view='front', scale=8, size=None, bg=(52, 56, 64, 255)):
    """One orthographic view as an RGBA image (z-buffered quads sampled from the skin, nearest)."""
    fs = faces(geo)
    tex = np.array(skin.convert('RGBA'))
    h_t, w_t = tex.shape[:2]
    yaw = math.radians(VIEWS[view])
    cy, sy = math.cos(yaw), math.sin(yaw)
    allp = np.concatenate([f['quad'] for f in fs])
    W = int(size[0] if size else 32 * scale)
    H = int(size[1] if size else 36 * scale)
    img = np.zeros((H, W, 4), dtype=np.uint8)
    img[:] = bg
    zbuf = np.full((H, W), 1e9)
    light = {'up': 1.0, 'down': 0.5}
    for f in fs:
        n = f['normal']
        # view space: x right on screen = -x of the model at yaw 0 (the viewer is on the -z side looking +z); depth = z
        def to_view(p):
            x = p[:, 0] * cy - p[:, 2] * sy
            z = p[:, 0] * sy + p[:, 2] * cy
            return -x, p[:, 1], z
        nx, ny, nz = to_view(np.array([n]))
        if nz[0] >= -1e-6 and abs(n[1]) < 0.99:   # facing away
            continue
        if abs(n[1]) >= 0.99:
            pass
        vx, vy, vz = to_view(f['quad'])
        sxp = W / 2 + vx * scale
        syp = H - 2 * scale - vy * scale
        u0, v0, u1, v1 = f['rect']
        qs = [(0, 0), (1, 0), (1, 1), (0, 1)]   # corner order: top-left, top-right, bottom-right, bottom-left as seen from outside
        if f['mirror']:
            qs = [(1, 0), (0, 0), (0, 1), (1, 1)]
        pts = [(sxp[i], syp[i], vz[i], qs[i]) for i in range(4)]
        shade = 0.55 + 0.45 * max(0.0, -nz[0]) if abs(ny[0]) < 0.99 else (1.0 if ny[0] > 0 else 0.5)
        for tri in ((0, 1, 2), (0, 2, 3)):
            A, B, C = (pts[i] for i in tri)
            minx, maxx = int(max(0, math.floor(min(A[0], B[0], C[0])))), int(min(W - 1, math.ceil(max(A[0], B[0], C[0]))))
            miny, maxy = int(max(0, math.floor(min(A[1], B[1], C[1])))), int(min(H - 1, math.ceil(max(A[1], B[1], C[1]))))
            if minx > maxx or miny > maxy:
                continue
            den = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1])
            if abs(den) < 1e-9:
                continue
            xs, ys = np.meshgrid(np.arange(minx, maxx + 1) + 0.5, np.arange(miny, maxy + 1) + 0.5)
            l1 = ((B[1] - C[1]) * (xs - C[0]) + (C[0] - B[0]) * (ys - C[1])) / den
            l2 = ((C[1] - A[1]) * (xs - C[0]) + (A[0] - C[0]) * (ys - C[1])) / den
            l3 = 1 - l1 - l2
            m = (l1 >= -1e-6) & (l2 >= -1e-6) & (l3 >= -1e-6)
            if not m.any():
                continue
            fu = l1 * A[3][0] + l2 * B[3][0] + l3 * C[3][0]
            fv = l1 * A[3][1] + l2 * B[3][1] + l3 * C[3][1]
            z = l1 * A[2] + l2 * B[2] + l3 * C[2]
            sxs, sys_ = w_t / f['tw'], h_t / f['th']
            tx = np.clip(((u0 + fu * (u1 - u0)) * sxs).astype(int), 0, w_t - 1)
            ty = np.clip(((v0 + fv * (v1 - v0)) * sys_).astype(int), 0, h_t - 1)
            px = tex[ty, tx]
            ok = m & (px[:, :, 3] > 8) & (z < zbuf[miny:maxy + 1, minx:maxx + 1])
            if not ok.any():
                continue
            col = (px[:, :, :3] * shade).astype(np.uint8)
            sub = img[miny:maxy + 1, minx:maxx + 1]
            sub[ok, :3] = col[ok]
            sub[ok, 3] = 255
            zbuf[miny:maxy + 1, minx:maxx + 1][ok] = z[ok]
    return Image.fromarray(img, 'RGBA')


def main(argv):
    args = [a for a in argv if not a.startswith('--')]
    opts = dict(a[2:].split('=', 1) for a in argv if a.startswith('--') and '=' in a)
    geo = json.load(open(args[0]))
    skin = Image.open(args[1])
    views = opts.get('views', 'front,back,left,right').split(',')
    scale = int(opts.get('scale', 8))
    ims = [render(geo, skin, v, scale) for v in views]
    sheet = Image.new('RGBA', (sum(i.width for i in ims), max(i.height for i in ims)), (0, 0, 0, 255))
    x = 0
    for i in ims:
        sheet.paste(i, (x, 0))
        x += i.width
    sheet.save(args[2])
    print(args[2], sheet.size)


if __name__ == '__main__':
    main(sys.argv[1:])
