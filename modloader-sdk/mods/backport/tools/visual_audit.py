#!/usr/bin/env python3
"""Backport visual parity audit: every registered block / state against what Java Edition 26.3 draws.

  cd modloader-sdk
  python3 -I mods/backport/tools/import_java_art.py <jar>        # the mod's pictures must be the Java ones first
  build/host/backport/lua54 mods/backport/tools/dump_registry.lua mods/backport tools/data/vanilla_195.json > reg.json
  python3 -I mods/backport/tools/visual_audit.py reg.json <jar> [--md mods/backport/docs/visual-audit.md]

For every block (and every data value of a variant block) it resolves what the mod draws and what Java draws:
  * model   the mod's model elements baked to quads (positions, UVs, face rotation, cull faces, shading, picture hash) against
            the baked quads of the matching Java blockstate model (element / blockstate rotation, uvlock, parents resolved);
  * faces   blocks without a model: the picture on each face against the Java cube's faces, or the set of pictures a Java
            block of another shape draws (stairs, doors, plants ...);
  * layer   the render layer: Java 26.x takes it per quad from the picture's pixels (alpha 0 -> cutout, 0 < alpha < 255 ->
            translucent), the mod from the model layer / transparent flag;
  * tint    blocks Java colours by biome or a constant (BlockColors);
  * item    flat picture or 3D block, as Java's items/<name>.json model.
Exit status 1 when any row FAILs. Needs Pillow. Reads the jar at run time; nothing from it is stored.
"""
import hashlib
import json
import sys
from collections import Counter, OrderedDict, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import audit_map  # noqa: E402
import bake  # noqa: E402
from java_ref import Jar, default_uv, java_states  # noqa: E402

DIRS = ('down', 'up', 'north', 'south', 'west', 'east')


def h(px):
    return hashlib.md5(px).hexdigest()[:10] if px is not None else 'MISSING'


# Java blocks coloured by BlockColors (net.minecraft.client.color.block.BlockColors in 26.3): block -> colour source
JAVA_TINT = {'oak_leaves': 'foliage', 'jungle_leaves': 'foliage', 'acacia_leaves': 'foliage', 'dark_oak_leaves': 'foliage',
             'vine': 'foliage', 'birch_leaves': 'constant 0x80A755', 'spruce_leaves': 'constant 0x619961',
             'short_grass': 'grass', 'fern': 'grass', 'bush': 'grass', 'tall_grass': 'grass', 'large_fern': 'grass',
             'grass_block': 'grass', 'pink_petals': 'grass (stem)', 'wildflowers': 'grass (stem)', 'leaf_litter': 'dry foliage',
             'sugar_cane': 'sugar cane', 'lily_pad': 'constant'}
# what the mod bakes into the picture of a tinted face: constants exactly (FoliageColor.FOLIAGE_MANGROVE); biome colours as the
# plains values of Java's colormaps (mod blocks have no biome tint hook)
CONST_TINT = {'mangrove_leaves': 0x92C648}
PLAINS_TINT = {}
GRASS_TINT = ('bush', 'pink_petals', 'wildflowers')   # the model's tint = "grass" (the game's BlockColor)
DRY_TINT = ('leaf_litter',)                           # the model's tint = "dry_foliage" (the mod's resolver and Java's dry_foliage colormap)
JAVA_LIGHT = {'glow_lichen': 7, 'sculk_catalyst': 6, 'sculk_sensor': 1, 'calibrated_sculk_sensor': 1, 'lantern': 15, 'soul_lantern': 10,
              'copper_lantern': 15, 'exposed_copper_lantern': 15, 'weathered_copper_lantern': 15, 'oxidized_copper_lantern': 15,
              'amethyst_cluster': 5, 'large_amethyst_bud': 4, 'medium_amethyst_bud': 2, 'small_amethyst_bud': 1,
              'crying_obsidian': 10, 'shroomlight': 15, 'ochre_froglight': 15, 'verdant_froglight': 15, 'pearlescent_froglight': 15,
              'sculk_shrieker': 0, 'lodestone': 0, 'honey_block': 0, 'target': 0}
LAYER_RANK = {'solid': 0, 'cutout': 1, 'cutout_mipped': 1, 'translucent': 2}


import re  # noqa: E402

# Differences that cannot be matched on 1.95 (reason documented in PARITY.md): (key regex, check, reason)
LIMITS = [
]


class Audit:
    def __init__(self, reg_path, jar_path):
        reg = json.load(open(reg_path))
        self.jar = Jar(jar_path)
        self.strip = {t['key']: (bytes.fromhex(t['rgba']), t.get('frametime', 0)) for t in reg['textures'] if t['atlas'] == 'terrain' and len(t['rgba']) > 2048}
        self.tex = {t['key']: bytes.fromhex(t['rgba'])[:1024] if t['atlas'] == 'terrain' else bytes.fromhex(t['rgba']) for t in reg['textures']}
        self.texatlas = {t['key']: t['atlas'] for t in reg['textures']}
        self.blocks = reg['blocks']
        self.items = {i['key']: i for i in reg['items']}
        self.models = defaultdict(list)
        for m in reg['models']:
            self.models[m['block']].append(m)
        self._jq = {}
        self._cur = None
        self.names = {}
        self.rows = []

    # ------------------------------------------------------------------ Java side
    def java_quads(self, part):
        ref, x, y, ul = part
        m = self.jar.model(ref)
        raw = []

        def tex_of(fc):
            t = fc['texture']
            t = m['textures'].get(t[1:]) if t.startswith('#') else (m['textures'].get(t) if t in m['textures'] else t)   # heavy_core names "all" without #
            return t
        quads = bake.bake(m['elements'], tex_of, x, y, ul, default_uv)
        tint = CONST_TINT.get(self._cur) or PLAINS_TINT.get(self._cur)
        for q in quads:
            tid = q['tex']
            px = self.jar.texture(tid) if tid else None
            if tint and px is not None and (q['tint'] or self._cur in CONST_TINT):
                px = self.tinted(px, tint)
            q['tid'] = tid
            q['tex'] = h(px)
            self.names.setdefault(q['tex'], 'J:' + str(tid).split('/')[-1])
            q['layer'] = self.quad_layer(px, q['verts'])
        return quads

    @staticmethod
    def quad_layer(px, verts):
        """Chunk layer of a quad: the pixels of its UV rectangle (SpriteContents.computeTransparency)."""
        if px is None:
            return 'solid'
        us = [v[1][0] for v in verts]
        vs = [v[1][1] for v in verts]
        x0, x1 = int(min(us)), int(-(-max(us) // 1))
        y0, y1 = int(min(vs)), int(-(-max(vs) // 1))
        x0, y0 = max(0, min(15, x0)), max(0, min(15, y0))
        x1, y1 = max(x0 + 1, min(16, x1)), max(y0 + 1, min(16, y1))
        trans = transl = False
        for yy in range(y0, y1):
            for xx in range(x0, x1):
                a = px[(yy * 16 + xx) * 4 + 3]
                if a == 0:
                    trans = True
                elif a != 255:
                    transl = True
        return 'translucent' if transl else ('cutout' if trans else 'solid')

    @staticmethod
    def tinted(px, tint):
        b = bytearray(px)
        tr, tg, tb = (tint >> 16) & 255, (tint >> 8) & 255, tint & 255
        for i in range(0, len(b), 4):
            b[i] = b[i] * tr // 255
            b[i + 1] = b[i + 1] * tg // 255
            b[i + 2] = b[i + 2] * tb // 255
        return bytes(b)

    def java_states(self, name):
        self._cur = name
        if name == 'soul_fire' and name not in self._jq:
            # Java draws the floor and the four sides, each one of its random alternatives per position; the mod has 16 fixed combinations
            # (data = floor alternative + a side seed: lib nether/soul_fire_torch.lua, tools/gen_java_models.py)
            side = ('soul_fire_side0', 'soul_fire_side1', 'soul_fire_side_alt0', 'soul_fire_side_alt1')
            out = []
            for v in range(16):
                parts = [(f'block/soul_fire_floor{v & 1}', 0, 0, False)] + [(f'block/{side[((v >> 1) * (i + 1) + i) % 4]}', 0, 90 * i, False) for i in range(4)]
                qs = []
                for p in parts:
                    qs += self.java_quads(p)
                out.append(({'variant': str(v)}, bake.sig(qs), qs, parts))
            self._jq[name] = out
        if name not in self._jq:
            out = []
            for st, parts in java_states(self.jar, name):
                qs = []
                for p in parts:
                    qs += self.java_quads(p)
                out.append((st, bake.sig(qs), qs, parts))
            self._jq[name] = out
        return self._jq[name]

    # ------------------------------------------------------------------ mod side
    def mod_quads(self, m):
        j = json.loads(m['json'])
        tm = j.get('textures', {})

        def tex_of(fc):
            t = fc['texture']
            n = 0
            while t.startswith('#') and n < 20:
                t = tm.get(t[1:], t)
                n += 1
            return t
        quads = bake.bake(j['elements'], tex_of, m.get('x') or 0, m.get('y') or 0, False, default_uv)
        for q in quads:
            q['tid'] = q['tex']
            q['tex'] = h(self.tex.get(q['tex']))
            self.names.setdefault(q['tex'], 'M:' + str(q['tid']).split(':')[-1])
        return quads

    def mod_faces(self, b, variant):
        t = b['texture']
        if variant is not None and b.get('variants') and variant < len(b['variants']) and isinstance(b['variants'][variant], dict) and b['variants'][variant].get('texture'):
            t = b['variants'][variant]['texture']
        if isinstance(t, str):
            return {d: t for d in DIRS}
        out = {}
        side = t.get('side')
        for d in DIRS:
            out[d] = t.get(d) or (side if d in ('north', 'south', 'west', 'east') else None)
        return out

    # ------------------------------------------------------------------ rows
    def add(self, block, unit, check, ok, detail=''):
        if not ok:
            for rx, chk, why in LIMITS:
                if chk == check and re.search(rx, block):
                    self.rows.append({'block': block, 'unit': unit, 'check': check, 'ok': True, 'limit': why, 'detail': detail})
                    return
        self.rows.append({'block': block, 'unit': unit, 'check': check, 'ok': ok, 'detail': detail})

    # ------------------------------------------------------------------ mod items
    ITEM_ALIAS = {'breeze_charge': 'wind_charge'}

    def java_item_name(self, key):
        n = key.split(':', 1)[1]
        n = re.sub(r'^waxed_', '', n)
        n = re.sub(r'^ominous_bottle_\d$', 'ominous_bottle', n)
        n = re.sub(r'^axolotl_bucket_.*$', 'axolotl_bucket', n)
        return self.ITEM_ALIAS.get(n, n)

    def item_leaf(self, node):
        """The model an item definition shows by default (select fallback, condition false, range_dispatch fallback, composite first)."""
        for _ in range(8):
            t = node.get('type')
            if t == 'minecraft:model':
                return node
            nxt = node.get('fallback') or node.get('on_false') or (node.get('cases') or [{}])[0].get('model') or (node.get('models') or [None])[0]
            if not nxt:
                return node
            node = nxt
        return node

    def run_items(self):
        for key, it in self.items.items():
            jn = self.java_item_name(key)
            if jn == 'crafter_slot_marker':   # a GUI sprite (container/crafter/disabled_slot) shown as an item
                jp = self.jar.texture('gui/sprites/container/crafter/disabled_slot')
                ok = self.tex.get(it['texture']) == jp
                self.add(key, '', 'item_icon', ok, '' if ok else 'picture differs from the Java crafter disabled-slot sprite')
                continue
            d = self.jar.item_def(jn)
            if not d:
                self.add(key, '', 'item_icon', False, f'no Java item definition {jn}')
                continue
            leaf = self.item_leaf(d['model'])
            ref = leaf.get('model')
            if not ref:
                self.add(key, '', 'item_icon', False, f'Java item {jn} has no plain model')
                continue
            m = self.jar.model(ref)
            texs = [m['textures'][k] for k in sorted(m['textures']) if k.startswith('layer')]
            if not texs:
                self.add(key, '', 'item_icon', False, f'Java item {jn}: model {ref} has no layer picture')
                continue
            jp = self.jar.texture(texs[0])
            mp = self.tex.get(it['texture'])
            ok = jp is not None and mp == jp
            self.add(key, '', 'item_icon', ok, '' if ok else f'picture {it["texture"]} differs from Java {texs[0]}')
            # held transform class: generated (flat) / handheld (tool style); the game has one hand-equipped flag
            chain = ' '.join(m['chain'])
            java_hand = 'handheld' in chain
            mod_hand = bool(it.get('handheld')) or ((it.get('kind') or 0) in (2, 3, 4, 5, 6) and not it.get('flat'))
            self.add(key, '', 'item_hand', java_hand == mod_hand,
                     '' if java_hand == mod_hand else f'Java parent {m["chain"][1] if len(m["chain"]) > 1 else m["chain"]}: held like {"a tool" if java_hand else "a flat item"}, the mod does not')
            # the hand transform itself: 1.95 draws every tool-style item with ONE transform (Java's item/handheld display); an item whose Java model
            # overrides the display (handheld_mace, handheld_rod ...) is held differently in Java
            if java_hand and mod_hand:
                base = self.jar.model('item/handheld')['display']
                diffs = []
                for ctx in ('thirdperson_righthand', 'thirdperson_lefthand', 'firstperson_righthand', 'firstperson_lefthand'):
                    want, have = m['display'].get(ctx) or {}, base.get(ctx) or {}
                    for k in ('rotation', 'translation', 'scale'):
                        if [float(x) for x in want.get(k, [0, 0, 0])] != [float(x) for x in have.get(k, [0, 0, 0])]:
                            diffs.append(f'{ctx} {k} {want.get(k)} vs the game\'s {have.get(k)}')
                self.add(key, '', 'item_transform', not diffs,
                         '' if not diffs else f'Java {m["chain"][1] if len(m["chain"]) > 1 else m["chain"]} display: ' + '; '.join(diffs[:2]) +
                         (f' (+{len(diffs) - 2} more)' if len(diffs) > 2 else '') + ': 1.95 has one hand-equipped transform for every tool')
            # extra picture layers (potion / dyed overlays) and tints
            layers = len(texs)
            tints = (leaf.get('tints') or [])
            if layers > 1 or tints:
                self.add(key, '', 'item_layers', False, f'Java draws {layers} layer(s) with {len(tints)} tint(s); the mod draws one picture')

    def run(self):
        self.run_items()
        for b in self.blocks:
            key = b['key']
            mods = self.models.get(key, [])
            if key == 'backport:particle_sprites':
                continue   # the mod's own carrier of the particle pictures (scripts/updates/caves_cliffs_1/particle_sprites.lua): not a Java block
            if re.search(r'copper_chest$|copper_golem_statue$', key):   # drawn by a block entity renderer in Java (block model empty)
                if not key.startswith('backport:waxed_'):
                    why = ('Java draws it with CopperChestRenderer: ChestModel (body, lid that opens, latch) over entity/chest/copper*.png; the mod block is the stock ChestBlock cube '
                           '(blocks195 hides the stock chest model with a view distance of -1). A block model cannot open the lid, and the stock renderer binds the one chest texture, '
                           'so the chest model needs a texture-bind hook (.text) or a mod renderer')
                    if 'golem_statue' in key:
                        why = ('Java draws it with CopperGolemStatueRenderer: the golem model in one of four poses (pose rotations applied by the renderer) over '
                               'entity/copper_golem/*.png; the mod statue is a block model authored by hand: its boxes are not compared with the Java model in pose yet')
                    self.add(key, '', 'entity_render', False, why)
                continue
            if re.match(r'^backport:decorated_pot', key):
                continue   # Java's block model is empty (entity renderer): audit_entities.pot_rows compares the entity model
            if mods:
                for m in mods:
                    v = m.get('variant')
                    if re.match(r'^backport:(glow_lichen|sculk_vein|resin_clump_film)_0$', key) and v == 0:
                        continue   # the empty set of faces: never placed (lib/multiface.lua)
                    unit = None if v is None else ('all' if v == 'all' else int(v))
                    self.check_model(b, m, unit)
            else:
                nvar = len(b['variants']) if b.get('variants') else 0
                units = [None] if nvar < 2 else list(range(nvar))
                for u in units:
                    self.check_faces(b, u)
            self.check_item(b)
            self.check_light(b)

    def jfilter(self, key, unit):
        jn, want = audit_map.constraint(key, unit if isinstance(unit, int) else None)
        allst = self.java_states(jn)
        seen = {}
        for s in allst:
            for k, v in s[0].items():
                seen.setdefault(k, set()).add(v)
        # a multipart property's value no part names (flower_amount=1) is the "other" state
        states = [s for s in allst if want is None or all(s[0].get(k) == v or (v not in seen.get(k, ()) and s[0].get(k) == '__other__') for k, v in want.items())]
        return jn, states

    def check_model(self, b, m, unit):
        key = b['key']
        jn, states = self.jfilter(key, unit)
        tag = unit if unit is not None else ''
        if not states:
            self.add(key, tag, 'model', False, f'no Java state ({jn})')
            return
        qs = self.mod_quads(m)
        sig = bake.sig(qs)
        if any(s[1] == sig for s in states):
            self.add(key, tag, 'model', True)
        else:
            # nearest state: fewest differing quads
            best = max(states, key=lambda s: len(set(s[1]) & set(sig)))
            only_j = [c for c in best[1] if c not in set(sig)]
            only_m = [c for c in sig if c not in set(best[1])]
            ex = ''
            if len(only_j) + len(only_m) <= 4:   # small differences: say which quad (first vertex, picture, cull face)
                ex = ' [' + '; '.join(('Java ' if c in only_j else 'mod ') + str(c[0][0][0]) + ' ' + str(c[1]) + ' cull=' + str(c[2]) for c in only_j + only_m) + ']'
            self.add(key, tag, 'model', False, f'{jn} {best[0]}: {len(only_j)} Java quads missing, {len(only_m)} mod quads extra' + ex)
        # layer (the mod's is one per block)
        ml = m.get('layer', 'cutout')
        jl = self.java_layer([s for s in states if s[1] == sig] or states)
        ok_l, why = self.layer_ok(ml, jl)
        self.add(key, tag, 'layer', ok_l, why)
        self.check_tint(key, tag, jn, [s for s in states if s[1] == sig] or states, m)
        self.check_animation(key, tag, [s for s in states if s[1] == sig] or states, {q['tid'] for q in qs})

    def java_layer(self, states):
        r = 0
        for s in states:
            for q in s[2]:
                r = max(r, LAYER_RANK[q['layer']])
        return ('solid', 'cutout', 'translucent')[r]

    def check_animation(self, key, tag, states, modkeys=()):
        """A Java picture that is an animated strip: the mod's picture must be that strip (the importer's expansion of its .png.mcmeta to equal
        frame times), which the game's sprite animation plays (b195_sprite_animate)."""
        import import_java_art as imp
        strips = {}
        for s in states:
            for q in s[2]:
                if q.get('tid') and self.jar.frames(q['tid']) > 1:
                    strips[str(q['tid']).split(':')[-1]] = True
        bad = []
        for path in sorted(strips):
            entry = f'assets/minecraft/textures/{path}.png'
            want = imp.strip_frames(self.jar.z, entry, self.jar.names)
            mk = [k for k in modkeys if imp.TERRAIN.get(k) == path and k in self.strip]
            if not want or not mk or self.strip[mk[0]][0] != want[0] or self.strip[mk[0]][1] != want[1]:
                bad.append(path.split('/')[-1])
        if strips:
            self.add(key, tag, 'animation', not bad, '' if not bad else f'Java animates {", ".join(bad)}: the mod picture is not that strip')

    def check_tint(self, key, tag, jn, states, m=None):
        jt = JAVA_TINT.get(jn)
        if jn in GRASS_TINT:   # the block model asks the game's own grass BlockColor for faces with a tintindex
            ok = bool(m) and m.get('tint') == 'grass' and any(q['tint'] for q in self.mod_quads(m))
            self.add(key, tag, 'tint', ok, '' if ok else f'Java colours {jn} by the grass colour; the model has no tint = "grass"')
        elif jn in DRY_TINT:
            import import_java_art as imp
            want = imp.dry_colormap(self.jar.z, self.jar.names)
            have = next((v[0] for k, v in self.strip.items() if k.endswith(':colormap_dry_foliage')), None)
            ok = bool(m) and m.get('tint') == 'dry_foliage' and have == want and any(q['tint'] for q in self.mod_quads(m))
            self.add(key, tag, 'tint', ok, '' if ok else f'Java colours {jn} by the dry foliage colormap; the model has no tint = "dry_foliage" or the colormap strip is missing')
        elif jn in PLAINS_TINT:
            self.rows.append({'block': key, 'unit': tag, 'check': 'tint', 'ok': True, 'detail': '',
                              'limit': f'Java colours {jn} by biome ({jt}); 1.95 mod blocks have no biome tint hook, the plains colour is baked into the picture'})
        elif jt:
            self.add(key, tag, 'tint', False, f'Java colours {jn} by {jt}; mod blocks have no biome tint')

    def check_faces(self, b, unit):
        key = b['key']
        jn, states = self.jfilter(key, unit)
        tag = unit if unit is not None else ''
        if not states:
            self.add(key, tag, 'faces', False, f'no Java state ({jn})')
            return
        if b.get('board_texture'):   # signs: the game's sign model reads a 64x32 sheet; Java's board picture is laid on it (private sign renderer, blocks195)
            from import_java_art import board_sheet
            from PIL import Image
            import io
            wood = jn.replace('_wall_sign', '').replace('_sign', '')
            entry = f'assets/minecraft/textures/block/{wood}_sign.png'
            ok_s, why = False, f'no Java picture {entry}'
            if entry in self.jar.names:
                im = Image.open(io.BytesIO(self.jar.z.read(entry))).convert('RGBA')
                want = board_sheet(im).tobytes()
                have = self.tex.get(b['board_texture'])
                ok_s = have == want
                why = '' if ok_s else f'board sheet {b["board_texture"]} differs from Java\'s {wood}_sign laid on the sign model sheet'
            self.add(key, tag, 'faces', ok_s, why)
            self.add(key, tag, 'geometry', True, '')
            return
        if b.get('invisible'):   # the light block draws nothing unless held; Java's models have no elements either
            ok_i = all(not s[2] for s in states)
            self.add(key, tag, 'faces', ok_i, '' if ok_i else f'{jn}: Java draws quads, the mod nothing')
            return
        mf = self.mod_faces(b, unit)
        mh = {d: (h(self.tex.get(t)) if t else None) for d, t in mf.items()}
        for d, t in mf.items():
            if t:
                self.names.setdefault(mh[d], 'M:' + t.split(':')[-1])
        # cube candidates: states whose quads are six full faces
        ok = False
        detail = ''
        for s in states:
            qs = s[2]
            full = {}
            for q in qs:
                xs = {v[0] for v in q['verts']}
                if q['face'] in full:
                    full = None
                    break
                full[q['face']] = q['tex']
            # a quad on the cube surface: the face keeps its direction through rotations only for axis-aligned states, so compare by normal
            cube = self.cube_faces(qs)
            if cube is not None and not b.get('cross') and not b.get('shape'):
                if all(cube.get(d) == mh.get(d) for d in DIRS):
                    ok = True
                    break
                detail = f'{jn}: Java faces {self.nmd(cube)} mod {self.nmd(mh)}'
        if not ok:
            jset = set()
            for s in states:
                for q in s[2]:
                    jset.add(q['tex'])
            mset = {x for x in mh.values() if x}
            if b.get('shape') in ('door', 'trapdoor', 'stairs', 'wall', 'fence', 'fence_gate', 'button', 'pressure_plate', 'sign', 'wall_sign', 'carpet', 'bars') or b.get('cross') or detail == '' or True:
                if mset == jset or (b.get('cross') and mset <= jset):
                    ok = True
                else:
                    detail = f'{jn}: Java pictures {sorted(self.nm(x) for x in jset)} mod {sorted(self.nm(x) for x in mset)}'
        self.add(key, tag, 'faces', ok, detail if not ok else '')
        jl = self.java_layer(states)
        ml = self.block_layer(b)
        ok_l, why = self.layer_ok(ml, jl, b)
        self.add(key, tag, 'layer', ok_l, why)
        self.check_animation(key, tag, states, {v for v in mf.values() if v} if not b.get('invisible') else ())
        if not b.get('invisible'):
            ok_g, why = self.geometry_ok(b, states, jn)
            self.add(key, tag, 'geometry', ok_g, why)
        self.check_tint(key, tag, jn, states)

    STOCK_SHAPES = ('torch', 'stairs', 'door', 'trapdoor', 'bars', 'fence', 'fence_gate', 'wall', 'button', 'pressure_plate', 'sign', 'wall_sign', 'carpet')

    def geometry_ok(self, b, states, jn):
        """A block without a model is drawn by the game: a plain cube / box, a stock shape (stairs, doors ...) or the flower cross."""
        shape = b.get('shape')
        if shape in self.STOCK_SHAPES:
            return True, ''
        if b.get('cross'):
            if any(self.is_cross(s[2]) for s in states):
                return True, ''
            return False, f'{jn}: Java is not the plain cross model ({len(states[0][2])} quads)'
        if any(self.cube_faces(s[2]) is not None for s in states):
            boxes = b.get('boxes') or ([b['box']] if b.get('box') else None)
            if boxes and not (len(boxes) == 1 and list(boxes[0]) == [0, 0, 0, 16, 16, 16]):
                return False, f'{jn}: Java draws a full cube, the mod boxes {boxes[:2]}'
            return True, ''
        return False, f'{jn}: Java draws a model of {len(states[0][2])} quads, the mod a plain cube / box'

    @staticmethod
    def is_cross(qs):
        if len(qs) != 4:
            return False
        for q in qs:
            ys = {round(v[0][1], 2) for v in q['verts']}
            if ys != {0.0, 16.0}:
                return False
        xs = [v[0][0] for q in qs for v in q['verts']]
        return abs(min(xs) - 0.8) < 0.1 and abs(max(xs) - 15.2) < 0.1

    @staticmethod
    def layer_ok(ml, jl, b=None):
        """The 1.95 terrain pass alpha-tests every non-translucent layer, so solid vs cutout differ only for what the block lets
        through: a plain opaque cube of a Java cutout picture hides its neighbours' faces (see-through gaps lost)."""
        if (ml == 'translucent') != (jl == 'translucent'):
            return False, f'mod {ml}, Java {jl}'
        if jl == 'cutout' and ml == 'solid':
            return False, 'mod solid cube, Java cutout (picture has holes)'
        return True, ''

    def nm(self, x):
        return self.names.get(x, x)

    def nmd(self, d):
        return {k: self.nm(v) for k, v in d.items() if v}

    @staticmethod
    def block_layer(b):
        if b.get('transparent') or b.get('cross') or b.get('invisible') or b.get('shape') in ('door', 'trapdoor', 'bars', 'fence', 'fence_gate', 'wall', 'button', 'pressure_plate', 'sign', 'wall_sign', 'carpet') or b.get('boxes') or b.get('box'):
            return 'cutout'
        return 'solid'

    @staticmethod
    def short(d):
        return {k: v for k, v in d.items() if v}

    @staticmethod
    def cube_faces(qs):
        """Direction -> picture of a block drawn as one full cube (six quads on the cube surface), else None."""
        if len(qs) != 6:
            return None
        out = {}
        for q in qs:
            pts = [v[0] for v in q['verts']]
            for axis, d0, d1 in ((0, 'west', 'east'), (1, 'down', 'up'), (2, 'north', 'south')):
                vals = {round(p[axis], 2) for p in pts}
                if vals == {0.0}:
                    d = d0
                elif vals == {16.0}:
                    d = d1
                else:
                    continue
                if all(0.0 <= p[a] <= 16.0 for p in pts for a in range(3)) and len({round(p[(axis + 1) % 3], 1) for p in pts}) == 2:
                    out[d] = q['tex']
        return out if len(out) == 6 else None

    # ------------------------------------------------------------------ items
    def java_item(self, name):
        """('flat'|'block'|'special', layer-0 picture ids, model ref) of Java's item model for a block item."""
        d = self.jar.item_def(name)
        if not d:
            return None
        node = d['model']
        while node.get('type') in ('minecraft:condition', 'minecraft:select', 'minecraft:range_dispatch', 'minecraft:composite'):
            node = node.get('on_false') or node.get('fallback') or (node.get('entries') or [{}])[0].get('model') or (node.get('models') or [{}])[0] or node
            if node.get('type') == 'minecraft:model':
                break
        if node.get('type') != 'minecraft:model':
            return ('special', [], None)
        m = self.jar.model(node['model'])
        kind = 'flat' if m['builtin'] == 'builtin/generated' else 'block'
        texs = [m['textures'][k] for k in sorted(m['textures']) if k.startswith('layer')] if kind == 'flat' else []
        return kind, texs, node['model']

    ITEM_LIMIT = 'the game draws a block item only as its own cube or as a flat picture; Java draws the full 3D block model'

    def check_item(self, b):
        if b.get('no_item'):
            return
        key = b['key']
        jn = audit_map.java_name(key)
        info = self.java_item(jn)
        if info is None:
            return
        kind, texs, ref = info
        mlight = re.match(r'^backport:light_(\d+)$', key)
        if mlight:
            texs = ['item/light_%02d' % int(mlight.group(1))]
        models = self.models.get(key, [])
        if models:
            mod_kind = 'cube' if any(m.get('item') == 'cube' for m in models) else 'flat'
        elif b.get('cross') or b.get('invisible') or b.get('shape') in ('door', 'sign', 'bars', 'torch'):
            mod_kind = 'flat'
        else:
            mod_kind = 'cube'
        ok, detail = True, ''
        if kind == 'flat':
            if mod_kind == 'cube':
                ok, detail = False, 'Java flat picture, mod 3D cube'
            else:
                t = b['texture'] if isinstance(b['texture'], str) else (b['texture'].get('up') or b['texture'].get('side'))
                jp = self.jar.texture(texs[0]) if texs else None
                if jn == 'bush' and jp is not None:   # items/bush.json: grass colormap at temperature 0.5, downfall 1.0
                    jp = self.tinted(jp, 0x7CBD6B)
                if h(self.tex.get(t)) != h(jp):
                    ok, detail = False, f'icon is the block picture {t}, Java item picture {texs[0] if texs else "?"} differs'
        elif kind == 'block' and ref and not models:
            pass   # a plain cube or stock shape (stairs, slab, fence ...): the game draws it as a 3D block item like Java's block-model item
        elif kind == 'block' and ref:
            jcube = self.cube_faces(self.java_quads((ref.split(':')[-1], 0, 0, False))) is not None
            if jcube and mod_kind == 'flat':
                ok, detail = False, 'Java draws a cube, mod a flat picture'
            elif not jcube:   # the icon is Java's model rendered with its own gui transform (tools/icon3d.py)
                import icon3d
                want = icon3d.render(self.jar, ref.split(':')[-1])
                t = b['texture'] if isinstance(b['texture'], str) else (b['texture'].get('up') or b['texture'].get('side'))
                if mod_kind == 'flat' and self.tex.get(t) == want:
                    pass
                else:
                    ok, detail = False, 'Java draws the full block model as the item; the mod icon is not its rendering'
        self.add(key, '', 'item', ok, detail)

    def check_light(self, b):
        jn = audit_map.java_name(b['key'])
        if jn in JAVA_LIGHT:
            ml = b.get('light_emission') or 0
            # candles etc. vary per state; only single-light blocks are compared
            if ml != JAVA_LIGHT[jn]:
                self.add(b['key'], '', 'light', False, f'mod {ml}, Java {JAVA_LIGHT[jn]}')

    # ------------------------------------------------------------------ report
    def summary(self):
        c = Counter((r['check'], r['ok']) for r in self.rows)
        return c

    def markdown(self):
        out = ['# Backport visual audit (Java Edition 26.3)', '',
               'Generated by `tools/visual_audit.py` from the registered blocks and the Java client jar. One row per block / state / check;',
               'PASS rows are folded into one line per block. Pictures are compared by pixel hash, models as baked quads (position, UV, face',
               'rotation, cull face, shading), render layers from the pixels of each quad as Java 26.x does.', '']
        by = OrderedDict()
        for r in self.rows:
            by.setdefault(r['block'], []).append(r)
        fails = [r for r in self.rows if not r['ok']]
        c = self.summary()
        nl = sum(1 for r in self.rows if r.get('limit'))
        out.append(f'Checks: {len(self.rows)} over {len(by)} blocks: {len(fails)} FAIL, {nl} documented limits, {len(self.rows) - len(fails) - nl} PASS.')
        out.append('')
        out.append('| check | PASS | FAIL |')
        out.append('|---|---|---|')
        for chk in sorted({r['check'] for r in self.rows}):
            out.append(f'| {chk} | {c[(chk, True)]} | {c[(chk, False)]} |')
        out += ['', '## Failures', '', '| block | state | check | difference |', '|---|---|---|---|']
        for r in fails:
            out.append(f"| {r['block']} | {r['unit']} | {r['check']} | {r['detail']} |")
        lims = [r for r in self.rows if r.get('limit')]
        out += ['', f'## Documented limits ({len(lims)} rows)', '', '| block | state | check | why it cannot match on 1.95 |', '|---|---|---|---|']
        seen = set()
        for r in lims:
            k = (r['block'], r['unit'], r['check'])
            if k not in seen:
                seen.add(k)
                out.append(f"| {r['block']} | {r['unit']} | {r['check']} | {r['limit']} |")
        out += ['', '## Every block, state and check', '', '| block | state | check | result | difference |', '|---|---|---|---|---|']
        for r in self.rows:
            res = 'FAIL' if not r['ok'] else ('LIMIT' if r.get('limit') else 'PASS')
            out.append(f"| {r['block']} | {r['unit']} | {r['check']} | {res} | {r['detail'] if res == 'FAIL' else ''} |")
        return '\n'.join(out) + '\n'


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    a = Audit(sys.argv[1], sys.argv[2])
    a.run()
    # mobs (models, skins, animation clips, baby forms), particles and GUI pictures
    import audit_entities
    a.rows += audit_entities.run(sys.argv[2])
    a.rows += audit_entities.other_rows(sys.argv[2])
    a.rows += audit_entities.code_anim_rows(sys.argv[2])
    a.rows += audit_entities.pot_rows(sys.argv[2])
    fails = [r for r in a.rows if not r['ok']]
    print(f'{len(a.rows)} checks, {len(fails)} FAIL')
    for chk in sorted({r['check'] for r in a.rows}):
        print(f"  {chk}: {sum(1 for r in a.rows if r['check'] == chk and r['ok'])} pass, {sum(1 for r in a.rows if r['check'] == chk and not r['ok'])} fail")
    if '--md' in sys.argv:
        Path(sys.argv[sys.argv.index('--md') + 1]).write_text(a.markdown())
    if '--list' in sys.argv:
        for r in fails:
            print(f"FAIL {r['block']} [{r['unit']}] {r['check']}: {r['detail']}")
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
