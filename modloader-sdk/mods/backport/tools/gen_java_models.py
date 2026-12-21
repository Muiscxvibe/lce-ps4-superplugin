#!/usr/bin/env python3
"""Writes scripts/lib/java_models.lua: Java Edition's block model GEOMETRY (elements, UVs, rotations, cull faces) for the Backport
blocks that were drawn as plain boxes, resolved from the blockstate and parent chain of your own client jar. Geometry only: no
pictures. Texture names are Backport texture keys (backport:<java texture name>); the pictures themselves come from
tools/import_java_art.py (tools/java_textures.json lists which Java picture each new key stands for).

  cd modloader-sdk
  build/host/backport/lua54 mods/backport/tools/dump_registry.lua mods/backport tools/data/vanilla_195.json > reg.json
  python3 -I mods/backport/tools/gen_java_models.py reg.json <jar>
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import audit_map  # noqa: E402
import visual_audit  # noqa: E402
from java_ref import java_states  # noqa: E402

FACES = audit_map.FACES
STAGES = ('', 'exposed_', 'weathered_', 'oxidized_')

# (mod block key, mod data value or None, java block, java state properties)
SPEC = []


def spec(key, variant, java, state):
    SPEC.append((f'backport:{key}', variant, java, state))


for st in STAGES:
    for waxed in ('', 'waxed_'):
        for on in ('', '_on'):
            for v in range(6):
                spec(f'{waxed}{st}lightning_rod{on}', v, f'{st}lightning_rod', {'facing': FACES[v], 'powered': 'true' if on else 'false'})
for om in ('', '_ominous'):
    for s in ('inactive', 'waiting_for_players', 'active', 'waiting_for_reward_ejection', 'ejecting_reward', 'cooldown'):
        spec(f'trial_spawner_{s}{om}', None, 'trial_spawner', {'trial_spawner_state': s, 'ominous': 'true' if om else 'false'})
for om in ('', '_ominous'):
    for s_ in ('inactive', 'active', 'unlocking', 'ejecting'):
        for v in range(4):
            spec(f'vault_{s_}{om}', v, 'vault', {'facing': ('north', 'east', 'south', 'west')[v], 'ominous': 'true' if om else 'false', 'vault_state': s_})
spec('mangrove_roots', None, 'mangrove_roots', {})
spec('tinted_glass', None, 'tinted_glass', {})
spec('bush', None, 'bush', {})
for v in range(16):   # soul fire: Java draws the floor and the four sides, each one of its random alternatives (lib: data = floor alt + 8 side seeds)
    spec('soul_fire', v, '__fire__', {'variant': v})
spec('heavy_core', None, 'heavy_core', {})
spec('nether_sprouts', None, 'nether_sprouts', {})
spec('weeping_vines', None, 'weeping_vines', {})
spec('twisting_vines', None, 'twisting_vines', {})
F4 = ('north', 'east', 'south', 'west')   # data 0..3 = facing (lib/facing4.lua)
for n in range(1, 5):
    for v in range(4):
        spec('pink_petals' + ('' if n == 1 else f'_{n}'), v, 'pink_petals', {'facing': F4[v], 'flower_amount': str(n)})
        spec('wildflowers' + ('' if n == 1 else f'_{n}'), v, 'wildflowers', {'facing': F4[v], 'flower_amount': str(n)})
        spec('leaf_litter' + ('' if n == 1 else f'_{n}'), v, 'leaf_litter', {'facing': F4[v], 'segment_amount': str(n)})
spec('bamboo', None, 'bamboo', {'age': '0', 'leaves': 'none'})
for key, tilt in (('big_dripleaf', 'none'), ('big_dripleaf_unstable', 'unstable'), ('big_dripleaf_partial', 'partial'), ('big_dripleaf_full', 'full')):
    for v in range(4):
        spec(key, v, 'big_dripleaf', {'facing': F4[v], 'tilt': tilt})
for v in range(4):
    spec('big_dripleaf_stem', v, 'big_dripleaf_stem', {'facing': F4[v]})
    spec('small_dripleaf_stem_bottom', v, 'small_dripleaf', {'facing': F4[v], 'half': 'lower'})
    spec('small_dripleaf_stem_top', v, 'small_dripleaf', {'facing': F4[v], 'half': 'upper'})
for age in (0, 1):
    for f in ('north', 'east', 'south', 'west'):
        spec(f'shelf_mushroom_{age}_{f}', None, 'shelf_mushroom', {'age': str(age), 'facing': f})
for v in range(4):
    spec('straw_bed', v, 'straw_bed', {'facing': F4[v], 'part': 'foot'})
    spec('straw_bed_head', v, 'straw_bed', {'facing': F4[v], 'part': 'head'})
for n in range(1, 5):
    spec(f'pitcher_crop_bottom_stage_{n}', None, 'pitcher_crop', {'age': str(n), 'half': 'lower'})
spec('pitcher_plant', None, 'pitcher_plant', {'half': 'lower'})
spec('pitcher_plant_top', None, 'pitcher_plant', {'half': 'upper'})
spec('mangrove_propagule', None, 'mangrove_propagule', {'age': '0', 'hanging': 'false'})
spec('mangrove_propagule_stage1', None, 'mangrove_propagule', {'age': '1', 'hanging': 'false'})
spec('firefly_bush', None, 'firefly_bush', {})
spec('spore_blossom', None, 'spore_blossom', {})
for n in range(3):   # sniffer egg: the hatch level 0..2 is the block key
    spec('sniffer_egg' + ('' if n == 0 else f'_{n}'), None, 'sniffer_egg', {'hatch': str(n)})
for n in range(4):   # dried ghast: the hydration level 0..3 is the block key (facing is not kept: north)
    spec('dried_ghast' + ('' if n == 0 else f'_{n}'), None, 'dried_ghast', {'facing': 'north', 'hydration': str(n)})
spec('powder_snow', None, 'powder_snow', {})
spec('open_eyeblossom', None, 'open_eyeblossom', {})
spec('closed_eyeblossom', None, 'closed_eyeblossom', {})


EXTRA_TEXTURES = {
    'backport:reinforced_deepslate_bottom': 'block/reinforced_deepslate_bottom',
    'backport:chiseled_tuff_top': 'block/chiseled_tuff_top', 'backport:chiseled_tuff_bricks_top': 'block/chiseled_tuff_bricks_top',
    'backport:crafter_south': 'block/crafter_south', 'backport:crafter_west': 'block/crafter_west',
    'backport:colormap_dry_foliage': 'colormap/dry_foliage',   # data, not a picture: the dry foliage colormap the leaf litter tint reads (128x128 as 64 frames)
    'backport:bamboo_fence': 'block/bamboo_fence', 'backport:bamboo_fence_gate': 'block/bamboo_fence_gate',
}


# Java BlockColors: blocks whose faces with a tintindex take the biome grass colour (the mod's block-model tint = "grass")
GRASS_TINTED = ('bush', 'pink_petals', 'wildflowers', 'short_grass', 'fern')
DRY_TINTED = ('leaf_litter',)   # BlockTintSources.dryFoliage


def pick(states, want):
    seen = {}
    for st, _ in states:
        for k, v in st.items():
            seen.setdefault(k, set()).add(v)
    for st, parts in states:
        if all(st.get(k) == v or (v not in seen.get(k, ()) and st.get(k) == '__other__') for k, v in want.items()):
            return parts
    return None


def boxes_of(elements):
    """Collision / outline boxes the packer would derive: the unrotated, solid elements (else the bounds of everything), 1/16 units."""
    out = []
    for e in elements:
        f, t = e['from'], e['to']
        rot = e.get('rotation')
        if (rot and rot.get('angle', 0)) or sum(1 for i in range(3) if t[i] > f[i]) < 3:
            continue
        out.append([max(0, f[0]), max(0, f[1]), max(0, f[2]), min(16, t[0]), min(16, t[1]), min(16, t[2])])
    if not out and elements:
        lo = [min(e['from'][i] for e in elements) for i in range(3)]
        hi = [max(e['to'][i] for e in elements) for i in range(3)]
        out = [[max(0, lo[0]), max(0, lo[1]), max(0, lo[2]), min(16, max(hi[0], lo[0] + 0.1)), min(16, max(hi[1], lo[1] + 0.1)), min(16, max(hi[2], lo[2] + 0.1))]]
    return out


def planes_of(el):
    """An element with from > to on an axis (Java's inner-faces cube: a mirrored box seen from inside) as one flat element per face
    that bakes to the same quads: the mod's models need from <= to."""
    import bake
    from java_ref import default_uv
    quads = bake.bake([el], lambda fc: fc['texture'], 0, 0, False, default_uv)
    out = []
    for q in quads:
        v = [p for p, _ in q['verts']]
        a = [v[1][i] - v[0][i] for i in range(3)]
        b = [v[2][i] - v[1][i] for i in range(3)]
        n = tuple(int(round(a[(i + 1) % 3] * b[(i + 2) % 3] - a[(i + 2) % 3] * b[(i + 1) % 3])) for i in range(3))
        n = tuple((x > 0) - (x < 0) for x in n)
        d = bake.DIR_OF[n]
        lo = [min(p[i] for p in v) for i in range(3)]
        hi = [max(p[i] for p in v) for i in range(3)]
        fit = None
        for rot in (0, 90, 180, 270):
            us = [uv_[0] for _, uv_ in q['verts']]
            vs = [uv_[1] for _, uv_ in q['verts']]
            u0, u1, v0, v1 = min(us), max(us), min(vs), max(vs)
            for uv in ((u0, v0, u1, v1), (u1, v0, u0, v1), (u0, v1, u1, v0), (u1, v1, u0, v0)):
                face = {'uv': list(uv), 'texture': q['tex']}
                if rot:
                    face['rotation'] = rot
                if q['cull']:
                    face['cullface'] = q['cull']
                e = {'from': lo, 'to': hi, 'faces': {d: face}}
                if not q['shade']:
                    e['shade'] = False
                b2 = bake.bake([e], lambda fc: fc['texture'], 0, 0, False, default_uv)[0]
                if bake.canon(b2) == bake.canon(q):
                    fit = e
                    break
            if fit:
                break
        if not fit:
            raise SystemExit(f'cannot express a flat face of an inverted element: {el}')
        out.append(fit)
    return out


def rotate_element_y(e, y):
    """The element turned about the block's vertical axis by the blockstate rotation y (0/90/180/270): boxes turn exactly, the faces change
    side, an element rotation keeps its angle about the turned axis (no uvlock: the pictures stay on their faces)."""
    import bake
    if y % 360 == 0:
        return e
    R = bake.model_rotation(0, y)

    def pt(p):
        v = bake.apply(R, tuple(c - 8 for c in p))
        return [round(c + 8, 4) for c in v]
    a, b = pt(e['from']), pt(e['to'])
    out = dict(e)
    out['from'] = [min(a[i], b[i]) for i in range(3)]
    out['to'] = [max(a[i], b[i]) for i in range(3)]
    if e.get('rotation'):
        r = dict(e['rotation'])
        ax = {'x': (1, 0, 0), 'y': (0, 1, 0), 'z': (0, 0, 1)}[r['axis']]
        na = bake.apply(R, ax)
        k = max(range(3), key=lambda i: abs(na[i]))
        r['axis'] = 'xyz'[k]
        r['angle'] = r['angle'] * (1 if na[k] > 0 else -1)
        r['origin'] = pt(r.get('origin', [8, 8, 8]))
        out['rotation'] = r
    faces = {}
    for d, fc in e['faces'].items():
        nd = bake.nearest_dir(bake.apply(R, bake.NORMAL[d]))
        fc = dict(fc)
        if fc.get('cullface'):
            fc['cullface'] = bake.nearest_dir(bake.apply(R, bake.NORMAL[fc['cullface']]))
        faces[nd] = fc
    out['faces'] = faces
    return out


def build(a, jar, parts, reserved):
    """One mod model JSON from the parts of a Java state (all share one blockstate rotation). Returns (json text, x, y, layer, textures)."""
    rots = {(p[1], p[2]) for p in parts}
    if len(rots) == 1:
        x, y = next(iter(rots))
        turn = {}
    else:   # parts turned differently (fire sides): the turn of each is applied to its elements, the model itself is not turned
        if any(p[1] for p in parts):
            raise SystemExit(f'parts with different x rotations: {parts}')
        x, y = 0, 0
        turn = {i: p[2] for i, p in enumerate(parts)}
    elements, tex_map, used = [], {}, {}
    for pi, (ref, _, _, _) in enumerate(parts):
        m = jar.model(ref)
        for el in m['elements']:
            e = json.loads(json.dumps(el))
            if turn.get(pi):
                e = rotate_element_y(e, turn[pi])
            if e.pop('shade_direction_override', None) == 'up':
                e['shade'] = False
            for fc in e['faces'].values():
                t = fc['texture']
                t = m['textures'].get(t[1:]) if t.startswith('#') else (m['textures'].get(t) if t in m['textures'] else t)
                base = t.split('/')[-1]
                var = 't_' + base
                used[var] = t
                fc['texture'] = '#' + var
            if any(e['from'][i] > e['to'][i] for i in range(3)):
                elements.extend(planes_of(e))
            else:
                elements.append(e)
    for var, t in used.items():
        tex_map[var] = t
    base = lambda t: t.split('/')[-1]
    keys = {}
    for var, t in tex_map.items():
        k = f'backport:{base(t)}'
        if k in reserved and reserved[k] != t.split(':')[-1]:
            k = f'backport:j_{base(t)}'
        keys[var] = (k, t.split(':')[-1])
    first = next(iter(keys.values()))[0]
    doc = {'textures': {'particle': first, **{v: k for v, (k, _) in keys.items()}}, 'elements': elements}
    if len(elements) > 64 or len(keys) > 7:
        print(f'WARNING {a}: {len(elements)} elements, {len(keys)} textures (limits 64 / 8)', file=sys.stderr)
    layer = 'solid'
    return json.dumps(doc, separators=(',', ':')), x, y, keys


def main():
    reg, jarpath = sys.argv[1], sys.argv[2]
    au = visual_audit.Audit(reg, jarpath)
    jar = au.jar
    sys.path.insert(0, str(HERE))
    import import_java_art as imp  # noqa: E402
    reserved = {k: v for k, v in {**imp.TERRAIN, **imp.ITEMS}.items()}
    reserved = {k: v.replace('block/', 'block/') for k, v in reserved.items()}
    existing = set(au.tex)
    out_models, newtex = {}, {}
    # pictures plain blocks need besides their models (per-face pictures, own fence textures)
    for k, path in EXTRA_TEXTURES.items():
        if k not in existing:
            newtex[k] = path
    for key, variant, java, want in SPEC:
        if java == '__fire__':
            v = want['variant']
            side = ('soul_fire_side0', 'soul_fire_side1', 'soul_fire_side_alt0', 'soul_fire_side_alt1')
            parts = [(f'block/soul_fire_floor{v & 1}', 0, 0, False)] + [
                (f'block/{side[((v >> 1) * (i + 1) + i) % 4]}', 0, 90 * i, False) for i in range(4)]
        else:
            states = java_states(jar, java)
            parts = pick(states, want)
        if not parts:
            print(f'SKIP {key}: no Java state {java} {want}', file=sys.stderr)
            continue
        text, x, y, keys = build(key, jar, parts, {k: v for k, v in reserved.items()})
        qs = []
        for p in parts:
            qs += au.java_quads(p)
        layer = au.java_layer([(None, None, qs)])
        for k, (kk, path) in keys.items():
            if kk not in existing:
                newtex[kk] = path
        info = au.java_item('soul_fire' if java == '__fire__' else java)
        bx = boxes_of(json.loads(text)['elements'])
        tint = 'grass' if java in GRASS_TINTED else 'dry_foliage' if java in DRY_TINTED else None
        out_models.setdefault(key, []).append({'tint': tint, 'variant': variant, 'json': text, 'x': x, 'y': y, 'layer': layer, 'cube': bool(info and info[0] == 'block' and (any(b == [0, 0, 0, 16, 16, 16] for b in bx) or (min(e['from'][i] for e in json.loads(text)['elements'] for i in range(3)) <= 0 and max(e['to'][i] for e in json.loads(text)['elements'] for i in range(3)) >= 16))), 'boxes': bx})
    lines = ['-- Java 26.3 block model geometry (elements, UVs, rotations, cull faces) of blocks Backport drew as plain boxes. GENERATED by',
             '-- tools/gen_java_models.py from the Java client jar: geometry only, no pictures (candle_models.lua does the same).',
             'local M = {}', '']
    for key in sorted(out_models):
        lines.append(f'M[{json.dumps(key)}] = {{')
        for m in out_models[key]:
            bx = '{' + ', '.join('{' + ', '.join(('%g' % c) for c in b) + '}' for b in m['boxes']) + '}'
            lines.append('  {variant = %s, x = %d, y = %d, layer = %s, item = %s, tint = %s, boxes = %s, json = [=[%s]=]},' % (
                'nil' if m['variant'] is None else m['variant'], m['x'], m['y'], json.dumps(m['layer']), '"cube"' if m['cube'] else 'nil',
                json.dumps(m['tint']) if m['tint'] else 'nil', bx, m['json']))
        lines.append('}')
    # block items whose Java item model is a full 3D block model (not a cube): a flat icon rendered from that model (tools/icon3d.py)
    icon3d = {}
    keys3d = set(au.models) | {k for k, _, _, _ in SPEC}
    for k in sorted(keys3d):
        if k not in {b['key'] for b in au.blocks}:
            continue
        info = au.java_item(audit_map.java_name(k))
        if info and info[0] == 'block' and info[2]:
            ref = info[2].split(':')[-1]
            if au.cube_faces(au.java_quads((ref, 0, 0, False))) is None:
                icon3d[k] = ref
    icons = json.loads((HERE / 'java_icons.json').read_text())
    icon_of = {}
    for k, path in sorted(icons.items()):
        ik = 'backport:icon_' + path.split('/')[-1]
        icon_of[k] = ik
        newtex[ik] = path
    lines += ['', '-- block key -> terrain texture holding the Java item picture: the flat inventory / hand icon of blocks drawn from models', 'M.ICONS = {']
    for k in sorted(icon_of):
        lines.append(f'  [{json.dumps(k)}] = {json.dumps(icon_of[k])},')
    lines += ['}']
    icon3d_of = {}
    for k, ref in sorted(icon3d.items()):
        ik = 'backport:icon3d_' + ref.split('/')[-1]
        icon3d_of[k] = ik
        newtex[ik] = '3d:' + ref
    lines += ['', '-- block key -> terrain texture holding the rendered 3D inventory icon of its Java block-model item (tools/icon3d.py)', 'M.ICONS3D = {']
    for k in sorted(icon3d_of):
        lines.append(f'  [{json.dumps(k)}] = {json.dumps(icon3d_of[k])},')
    lines += ['}']
    lines += ['', '-- texture keys the models name that no feature registers yet (key -> Java picture path)', 'M.TEXTURES = {']
    for k in sorted(newtex):
        lines.append(f'  [{json.dumps(k)}] = {json.dumps(newtex[k])},')
    lines += ['}', 'return M', '']
    (HERE.parent / 'scripts' / 'lib' / 'java_models.lua').write_text('\n'.join(lines))
    (HERE / 'java_textures.json').write_text(json.dumps(newtex, indent=1, sort_keys=True) + '\n')
    print(f'{len(out_models)} blocks, {sum(len(v) for v in out_models.values())} models, {len(newtex)} new textures')


if __name__ == '__main__':
    main()
