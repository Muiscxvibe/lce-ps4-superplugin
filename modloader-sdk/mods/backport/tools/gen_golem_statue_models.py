#!/usr/bin/env python3
"""Copper golem statue block models from Java 26.3's own geometry and skin layout (tools/data/golem_layers_26_3.txt, made by tools/data/gen_golem_dump.sh).

  python3 -I tools/gen_golem_statue_models.py        writes scripts/lib/golem_statue_models.lua, scripts/lib/golem_statue_tiles.lua, tools/data/golem_atlas_26_3.json

Each pose layer (standing, sitting, running, star) is a part tree: part pose offset + rotation (ZYX order, radians) and cubes. The model space is Java's
entity space (y down, 16 units per block, the golem looks towards -z); the statue block turns it into block space like the renderer's scale(-1, -1, 1)
(a half turn about z): x' = 8 - x, y' = -y (shifted so the lowest point stands on the floor), z' = 8 + z.

Rotation: a cube's final orientation is split into a multiple of 90 degrees (the box turned, exact) and a rest Rc(g) Rb(b) Ra(a): the element's turn about its axis
(exact angle, -45..45) and its two tilts about the next two axes (lce_model_element::tilt, 0.1 degree steps, -12.6..12.6). Only the rounding of the tilts to 0.1 degree
is approximate.

Skin: the terrain atlas takes 16 x 16 tiles, the golem skin is 64 x 64. Every distinct face rectangle of the skin (a cube face is at most 10 x 10 texels) is packed
into 16 x 16 tiles (shelf packing, at most 8 tiles: the limit of one model); each cube face is a block model face with the uv of its rectangle in its tile, the
vertex order (flips, quarter turns) read from the entity polygon's own vertex uvs and the baker's vertex table (modules/blocks195/model195.cpp kVert), so the
picture lands as the entity draws it. The tiles of each oxidation stage are cut from that stage's skin (own stand-in skins: textures/copper_golem*.png; Java's in
private builds, tools/import_java_art.py through tools/data/golem_atlas_26_3.json)."""
import importlib.util, itertools, json, math
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('golem_dump', Path(__file__).resolve().parent / 'golem_dump.py')
gd = importlib.util.module_from_spec(spec); spec.loader.exec_module(gd)

KVERT = [   # modules/blocks195/model195.cpp: vertex i of face f takes (x, y, z) from (0 = from, 1 = to)
    [(0, 0, 1), (0, 0, 0), (1, 0, 0), (1, 0, 1)],   # down
    [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)],   # up
    [(1, 1, 0), (1, 0, 0), (0, 0, 0), (0, 1, 0)],   # north
    [(0, 1, 1), (0, 0, 1), (1, 0, 1), (1, 1, 1)],   # south
    [(0, 1, 0), (0, 0, 0), (0, 0, 1), (0, 1, 1)],   # west
    [(1, 1, 1), (1, 0, 1), (1, 0, 0), (1, 1, 0)],   # east
]
FACE_NAMES = ['down', 'up', 'north', 'south', 'west', 'east']
FACE_DIRS = [(0, -1, 0), (0, 1, 0), (0, 0, -1), (0, 0, 1), (-1, 0, 0), (1, 0, 0)]


def mat_mul(a, b): return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
def mat_vec(m, v): return [sum(m[i][k] * v[k] for k in range(3)) for i in range(3)]
def rot_x(t): c, s = math.cos(t), math.sin(t); return [[1, 0, 0], [0, c, -s], [0, s, c]]
def rot_y(t): c, s = math.cos(t), math.sin(t); return [[c, 0, s], [0, 1, 0], [-s, 0, c]]
def rot_z(t): c, s = math.cos(t), math.sin(t); return [[c, -s, 0], [s, c, 0], [0, 0, 1]]
def zyx(x, y, z): return mat_mul(rot_z(z), mat_mul(rot_y(y), rot_x(x)))
def clean(t): return t   # every component is kept: the element holds a main turn and two tilts
def transposed(m): return [[m[j][i] for j in range(3)] for i in range(3)]


def cube_rotations():
    out = []
    for perm in itertools.permutations(range(3)):
        for signs in itertools.product((1, -1), repeat=3):
            m = [[0] * 3 for _ in range(3)]
            for i in range(3): m[i][perm[i]] = signs[i]
            det = (m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0]) + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0]))
            if det == 1: out.append(m)
    return out
CUBE_ROT = cube_rotations()


def euler(q, k):
    """Q = Rc(g) Rb(b) Ra(a) with the axes (a, b, c) = (k, k + 1, k + 2) mod 3; returns (a, b, g) in radians."""
    p = [[1 if r == (c + k) % 3 else 0 for c in range(3)] for r in range(3)]   # the standard axis c is the real axis (c + k) % 3
    qq = mat_mul(transposed(p), mat_mul(q, p))
    b = -math.asin(max(-1.0, min(1.0, qq[2][0])))
    a = math.atan2(qq[2][1], qq[2][2])
    g = math.atan2(qq[1][0], qq[0][0])
    return a, b, g


def split_rotation(r):
    """r = Q * S with S a quarter-turn cube rotation and Q = Rc(g) Rb(b) Ra(a): a within +-45 degrees, b and g within +-12.6 degrees (the element's tilts, 0.1 degree each).
    Returns (S, k, a, b, g) with the smallest tilts."""
    best = None
    for s in CUBE_ROT:
        q = mat_mul(r, transposed(s))
        for k in range(3):
            a, b, g = euler(q, k)
            if abs(a) > math.radians(45.0) or abs(b) > math.radians(12.6) or abs(g) > math.radians(12.6): continue
            cost = (abs(b) + abs(g), abs(a))
            if best is None or cost < best[0]: best = (cost, s, k, a, b, g)
    assert best is not None, 'no split into one main turn and two small tilts'
    return best[1:]


def model_to_block(p, shift): return [8 - p[0], shift - p[1], 8 + p[2]]


def pack_rects(rects):
    """shelf packing of (w, h) rectangles into 16 x 16 tiles; returns {rect: (tile, x, y)} and the tile count"""
    order = sorted(rects, key=lambda r: (-(r[3] - r[1]), -(r[2] - r[0]), r))
    tiles, where = [], {}   # tile: list of shelves [y, height, x_next]
    for r in order:
        w, h = r[2] - r[0], r[3] - r[1]
        assert w <= 16 and h <= 16, r
        for ti, shelves in enumerate(tiles):
            placed = False
            for sh in shelves:
                if h <= sh[1] and sh[2] + w <= 16:
                    where[r] = (ti, sh[2], sh[0]); sh[2] += w; placed = True; break
            if placed: break
            used = sum(s[1] for s in shelves)
            if used + h <= 16:
                shelves.append([used, h, w]); where[r] = (ti, 0, used); placed = True; break
        else:
            tiles.append([[0, h, w]]); where[r] = (len(tiles) - 1, 0, 0)
    return where, len(tiles)


def build_layer(layer, where):
    parts = layer['parts']
    world = {}
    for path in sorted(parts, key=lambda s: s.count('/')):
        p = parts[path]
        parent = path.rsplit('/', 1)[0] if '/' in path else None
        pr, po = world[parent] if parent in world else ([[1, 0, 0], [0, 1, 0], [0, 0, 1]], [0.0, 0.0, 0.0])
        own = zyx(*[clean(a) for a in p['rot']])
        origin = [po[i] + sum(pr[i][k] * p['pos'][k] for k in range(3)) for i in range(3)]
        world[path] = (mat_mul(pr, own), origin)
    elems = []
    for cube in layer['cubes']:
        r, o = world[cube['part']]
        x0, y0, z0, x1, y1, z1 = cube['box']
        s, ax, ang, tb, tg = split_rotation(r)
        pts = [mat_vec(s, [x, y, z]) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        lo = [min(p[i] for p in pts) for i in range(3)]; hi = [max(p[i] for p in pts) for i in range(3)]
        elems.append({'org': o, 's': s, 'ax': ax, 'ang': ang, 'tb': tb, 'tg': tg, 'lo': lo, 'hi': hi, 'cube': cube})
    low = min(-(e['org'][1] + e['hi'][1]) for e in elems)
    shift = -low
    out = []
    for e in elems:
        lo = [e['org'][i] + e['lo'][i] for i in range(3)]; hi = [e['org'][i] + e['hi'][i] for i in range(3)]
        frm = [8 - hi[0], shift - hi[1], 8 + lo[2]]; to = [8 - lo[0], shift - lo[1], 8 + hi[2]]
        el = {'from': [round(v, 4) for v in frm], 'to': [round(v, 4) for v in to]}
        if abs(e['ang']) > 1e-9 or abs(e['tb']) > 1e-9 or abs(e['tg']) > 1e-9:
            flip = lambda ax, v: -v if ax in (0, 1) else v   # the model -> block map is a half turn about z: x and y turns go the other way
            org = model_to_block(e['org'], shift)
            rot = {'angle': round(math.degrees(flip(e['ax'], e['ang'])), 4), 'axis': 'xyz'[e['ax']], 'origin': [round(v, 4) for v in org]}
            tb, tg = round(math.degrees(flip((e['ax'] + 1) % 3, e['tb'])), 1), round(math.degrees(flip((e['ax'] + 2) % 3, e['tg'])), 1)
            if tb or tg: rot['tilt'] = [tb, tg]
            el['rotation'] = rot
        faces = {}
        for poly in e['cube']['faces']:
            n = mat_vec(e['s'], list(poly['n']))
            d = (round(-n[0]), round(-n[1]), round(n[2]))
            f = FACE_DIRS.index(d)
            corners = []
            for (px, py, pz, u, v) in poly['v']:
                q = model_to_block([e['org'][i] + c for i, c in enumerate(mat_vec(e['s'], [px, py, pz]))], shift)
                corners.append((tuple(1 if abs(q[a] - el['to'][a]) < abs(q[a] - el['from'][a]) else 0 for a in range(3)), u, v))
            by_vertex = {}
            for k in range(4):
                for c, u, v in corners:
                    if c == KVERT[f][k]: by_vertex[k] = (u, v)
            assert len(by_vertex) == 4, ('vertex match', e['cube']['part'], FACE_NAMES[f], corners)
            rect = gd.rect(poly)
            tile, tx, ty = where[tuple(rect)]
            local = {k: (by_vertex[k][0] - rect[0] + tx, by_vertex[k][1] - rect[1] + ty) for k in range(4)}
            sol = None
            for rot in range(4):   # BlockFaceUV.getVertexRotated: vertex i takes uv corner (i + rot) % 4
                ok, us, vs = True, {}, {}
                for i in range(4):
                    rr = (i + rot) % 4
                    cu, cv = (1 if rr in (2, 3) else 0), (1 if rr in (1, 2) else 0)
                    for store, c, val in ((us, cu, local[i][0]), (vs, cv, local[i][1])):
                        if c in store and abs(store[c] - val) > 1e-3: ok = False
                        store[c] = val
                if ok and len(us) == 2 and len(vs) == 2: sol = (rot, [us[0], vs[0], us[1], vs[1]]); break
            assert sol is not None, ('uv corners', e['cube']['part'], FACE_NAMES[f], local)
            face = {'uv': [round(x, 3) for x in sol[1]], 'texture': '#t%d' % tile}
            if sol[0]: face['rotation'] = sol[0] * 90
            faces[FACE_NAMES[f]] = face
        el['faces'] = faces
        out.append(el)
    return out


def main():
    layers = gd.parse()
    rects = set()
    for layer in layers.values():
        for c in layer['cubes']:
            for f in c['faces']: rects.add(tuple(gd.rect(f)))
    where, ntiles = pack_rects(rects)
    assert ntiles <= 8, ntiles
    order = ['standing', 'sitting', 'running', 'star']   # Java's CopperGolemStatueBlock.Pose order
    lines = ['-- Java 26.3 CopperGolemModel statue poses as block model elements (tools/gen_golem_statue_models.py from tools/data/golem_layers_26_3.txt;',
             '-- geometry and uv layout only, no pictures). The statue faces north. Textures "#t0".."#t%d" are the packed skin tiles of copper_golem_statue.lua.' % (ntiles - 1),
             'return {', '  tiles = %d,' % ntiles]
    for name in order:
        lines.append('  %s = [=[%s]=],' % (name, json.dumps({'elements': build_layer(layers[name], where)}, separators=(',', ':'))))
    lines.append('}')
    (HERE / 'scripts' / 'lib' / 'golem_statue_models.lua').write_text('\n'.join(lines) + '\n')
    atlas = {'tiles': ntiles, 'rects': [{'src': list(r), 'tile': t, 'dst': [x, y]} for r, (t, x, y) in sorted(where.items(), key=lambda kv: kv[1])]}
    (HERE.parent.parent / 'tools' / 'data' / 'golem_atlas_26_3.json').write_text(json.dumps(atlas, indent=1) + '\n')
    # own stand-in tiles: cut from the committed stand-in skins (textures/copper_golem*.png)
    from PIL import Image
    stages = ['copper_golem', 'copper_golem_exposed', 'copper_golem_weathered', 'copper_golem_oxidized']
    out = ['-- Packed skin tiles of the copper golem statue, cut from the own stand-in skins by tools/gen_golem_statue_models.py (private builds replace them with',
           "-- Java's skin tiles through tools/import_java_art.py). return {[stage] = {[tile] = 1024-byte RGBA string}}", 'return {']
    for st, nm in enumerate(stages):
        skin = Image.open(HERE / 'textures' / (nm + '.png')).convert('RGBA')
        out.append('  [%d] = {' % st)
        for t in range(ntiles):
            tile = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
            for r, (rt, x, y) in where.items():
                if rt != t: continue
                tile.paste(skin.crop(tuple(r)), (x, y))
            out.append('    [%d] = "%s",' % (t, ''.join('\\x%02x' % b for b in tile.tobytes())))
        out.append('  },')
    out.append('}')
    (HERE / 'scripts' / 'lib' / 'golem_statue_tiles.lua').write_text('\n'.join(out) + '\n', encoding='ascii')
    print('tiles', ntiles, 'rects', len(where))


if __name__ == '__main__':
    main()
