"""Bakes Java block model elements into quads the way net.minecraft...FaceBakery does (element rotation, blockstate x/y
rotation, uvlock, face rotation), so two models can be compared by what they actually draw."""
import math

# FaceInfo vertex order (corner indices into from/to), per face: (x, y, z) picks 0 = from, 1 = to
FACE_VERTS = {
    'down': [(0, 0, 1), (0, 0, 0), (1, 0, 0), (1, 0, 1)],
    'up': [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)],
    'north': [(1, 1, 0), (1, 0, 0), (0, 0, 0), (0, 1, 0)],
    'south': [(0, 1, 1), (0, 0, 1), (1, 0, 1), (1, 1, 1)],
    'west': [(0, 1, 0), (0, 0, 0), (0, 0, 1), (0, 1, 1)],
    'east': [(1, 1, 1), (1, 0, 1), (1, 0, 0), (1, 1, 0)],
}
NORMAL = {'down': (0, -1, 0), 'up': (0, 1, 0), 'north': (0, 0, -1), 'south': (0, 0, 1), 'west': (-1, 0, 0), 'east': (1, 0, 0)}
DIR_OF = {v: k for k, v in NORMAL.items()}


def rot_matrix(axis, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    if axis == 'x':
        return [[1, 0, 0], [0, c, -s], [0, s, c]]
    if axis == 'y':
        return [[c, 0, s], [0, 1, 0], [-s, 0, c]]
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def apply(m, v):
    return tuple(sum(m[i][k] * v[k] for k in range(3)) for i in range(3))


def transpose(m):
    return [[m[j][i] for j in range(3)] for i in range(3)]


def nearest_dir(v):
    best = max(NORMAL, key=lambda d: sum(NORMAL[d][i] * v[i] for i in range(3)))
    return best


# BlockMath.VANILLA_UV_TRANSFORM_LOCAL_TO_GLOBAL (rotations about the block centre)
L2G = {'south': rot_matrix('y', 0), 'east': rot_matrix('y', 90), 'west': rot_matrix('y', -90), 'north': rot_matrix('y', 180),
       'up': rot_matrix('x', -90), 'down': rot_matrix('x', 90)}
G2L = {d: transpose(m) for d, m in L2G.items()}


def model_rotation(x, y):
    """Blockstate rotation as a matrix: x first, then y (Java's clockwise degrees)."""
    return mul(rot_matrix('y', -y), rot_matrix('x', -x))


def face_uv_transform(rot, d):
    m = mul(rot, L2G[d])
    nd = nearest_dir(apply(m, (0, 0, 1)))
    return mul(G2L[nd], m)


def shaded(el):
    """Directional face shading: Java 26.x writes the old "shade": false as "shade_direction_override": "up" (always full brightness)."""
    if el.get('shade', True) is False:
        return False
    return el.get('shade_direction_override') not in ('up',)


def bake(elements, tex_of, x=0, y=0, uvlock=False, default_uv=None):
    """tex_of(face dict) -> texture id. Returns a list of quad dicts."""
    R = model_rotation(x, y)
    ident = (x % 360 == 0 and y % 360 == 0)
    quads = []
    for el in elements:
        f, t = el['from'], el['to']
        rot = el.get('rotation')
        em = None
        rescale = None
        if rot and 'axis' not in rot and any(rot.get(k) for k in ('x', 'y', 'z')):
            # 26.x euler element rotation {"x", "y", "z", "origin"}: Rx * Ry * Rz (z applied first)
            em = mul(rot_matrix('x', rot.get('x', 0)), mul(rot_matrix('y', rot.get('y', 0)), rot_matrix('z', rot.get('z', 0))))
            origin = rot.get('origin', [8, 8, 8])
        elif rot and rot.get('angle', 0) != 0:
            em = rot_matrix(rot['axis'], rot['angle'])
            origin = rot.get('origin', [8, 8, 8])
            if rot.get('rescale'):
                k = 1.0 / math.cos(math.radians(abs(rot['angle'])))
                rescale = {'x': (0, 1, 1), 'y': (1, 0, 1), 'z': (1, 1, 0)}[rot['axis']]
                rescale = tuple(k if r else 1.0 for r in rescale)
        for d, fc in el.get('faces', {}).items():
            uv = fc.get('uv') or default_uv(d, f, t)
            quad = fc.get('rotation', 0) // 90 % 4
            corners = [(uv[0], uv[1]), (uv[0], uv[3]), (uv[2], uv[3]), (uv[2], uv[1])]
            verts = []
            for i, (cx, cy, cz) in enumerate(FACE_VERTS[d]):
                p = (t[0] if cx else f[0], t[1] if cy else f[1], t[2] if cz else f[2])
                if em is not None:
                    q = tuple(p[k] - origin[k] for k in range(3))
                    q = apply(em, q)
                    if rescale:
                        q = tuple(q[k] * rescale[k] for k in range(3))
                    p = tuple(q[k] + origin[k] for k in range(3))
                if not ident:
                    q = tuple(p[k] - 8 for k in range(3))
                    q = apply(R, q)
                    p = tuple(q[k] + 8 for k in range(3))
                u, v = corners[(i + quad) % 4]
                if uvlock and not ident:
                    M = face_uv_transform(R, d)
                    q = apply(M, (u - 8, v - 8, 0))
                    u, v = q[0] + 8, q[1] + 8
                verts.append((tuple(round(c, 3) + 0.0 for c in p), (round(u, 3) + 0.0, round(v, 3) + 0.0)))
            cull = fc.get('cullface')
            if cull and not ident:
                cull = nearest_dir(apply(R, NORMAL[cull]))
            quads.append({'verts': verts, 'tex': tex_of(fc), 'cull': cull, 'tint': fc.get('tintindex', -1) >= 0,
                          'shade': shaded(el), 'face': d})
    return quads


def canon(q):
    """Canonical key of a quad: vertex cycle starting at its smallest vertex (winding kept)."""
    v = q['verts']
    i = min(range(4), key=lambda k: v[k])
    cyc = tuple(v[(i + k) % 4] for k in range(4))
    return (cyc, q['tex'], q['cull'], q['tint'], q['shade'])


def sig(quads):
    return tuple(sorted(canon(q) for q in quads))
