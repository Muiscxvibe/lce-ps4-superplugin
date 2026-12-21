#!/usr/bin/env python3
"""Writes Backport's sulfur cube model, its squish animation and its drawn stand-in pictures (committed; private builds use Java's own pictures,
tools/import_java_art.py composes them from sulfur_cube_outer / _inner).

  python3 -I tools/gen_sulfur_cube_assets.py

The boxes are Java 26.3's SulfurCubeModel / SmallSulfurCubeModel (outer 18 px at texOffs (0,0) and inner 16 px at (0,36) in 128 x 128; small: outer 10 px and inner 8 px at
(0,0) and (0,20) in 64 x 64), put where SulfurCubeRenderer.scale puts them: the renderer's scale / translate (downscale .999, size x extra downscale = 1,
translate(0, vOffset - 1/16) with vOffset 0.98 adult / 1.24 baby, then LivingEntityRenderer's translate(0, -1.501)) leaves the cube's centre 0.5835 blocks (adult) /
0.3235 blocks (baby) above the feet. Both cubes share one picture here (outer and inner halves composed), so one model draws both. The squish (AbstractCubeMob
applySizeAndSquish: scale (w, 1/w, w) about the feet, w = 1 / (ss + 1), ss = squish / (size / 2 + 1)) is the clip "squish": query.factor0 = ss + 0.5 (a script sends it).
"""
import json
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent.parent
PX = 16.0
ADULT_CY = -(-1.501 + 0.98 - 0.0625) * PX   # centre height of the cube above the feet, in model pixels
BABY_CY = -(-1.501 + 1.24 - 0.0625) * PX


def geo(ident, w, h, outer, inner, cy, uv_inner):
    bones = [{'name': 'root', 'pivot': [0, 0, 0]},
             {'name': 'outer', 'pivot': [0, round(cy, 4), 0], 'parent': 'root',
              'cubes': [{'origin': [-outer / 2, round(cy - outer / 2, 4), -outer / 2], 'size': [outer] * 3, 'uv': [0, 0]}]},
             {'name': 'inner', 'pivot': [0, round(cy, 4), 0], 'parent': 'root',
              'cubes': [{'origin': [-inner / 2, round(cy - inner / 2, 4), -inner / 2], 'size': [inner] * 3, 'uv': uv_inner}]}]
    return {'format_version': '1.12.0', 'minecraft:geometry': [{'description': {'identifier': 'geometry.' + ident, 'texture_width': w, 'texture_height': h}, 'bones': bones}]}


def anim(name):
    return {'format_version': '1.8.0', 'animations': {'animation.%s.squish' % name: {'loop': True, 'bones': {'root': {'scale': ['1.0 / (query.factor0 + 0.5)', 'query.factor0 + 0.5', '1.0 / (query.factor0 + 0.5)']}}}}}


def box_uv_regions(size, u0, v0):
    """(box, name) pixel rectangles of a box-UV cube of `size` px at (u0, v0): top, bottom, right, front, left, back."""
    s = size
    return {'top': (u0 + s, v0, u0 + 2 * s, v0 + s), 'bottom': (u0 + 2 * s, v0, u0 + 3 * s, v0 + s), 'right': (u0, v0 + s, u0 + s, v0 + 2 * s),
            'front': (u0 + s, v0 + s, u0 + 2 * s, v0 + 2 * s), 'left': (u0 + 2 * s, v0 + s, u0 + 3 * s, v0 + 2 * s), 'back': (u0 + 3 * s, v0 + s, u0 + 4 * s, v0 + 2 * s)}


def stand_in(w, outer, inner, uv_inner):
    """Own drawn picture: a pale yellow translucent shell and a yellow-green core (Java's real pictures come with the private import)."""
    im = Image.new('RGBA', (w, w), (0, 0, 0, 0))
    for box, colour in ((box_uv_regions(outer, 0, 0), (224, 200, 42, 140)), (box_uv_regions(inner, *uv_inner), (176, 170, 40, 255))):
        for r in box.values():
            im.paste(Image.new('RGBA', (r[2] - r[0], r[3] - r[1]), colour), (r[0], r[1]))
    return im


def main():
    (HERE / 'models').mkdir(exist_ok=True)
    for name, w, outer, inner, cy, uvi in (('sulfur_cube', 128, 18, 16, ADULT_CY, [0, 36]), ('sulfur_cube_baby', 64, 10, 8, BABY_CY, [0, 20])):
        (HERE / 'models' / f'{name}.geo.json').write_text(json.dumps(geo(name, w, w, outer, inner, cy, uvi), indent=1) + '\n')
        stand_in(w, outer, inner, uvi).save(HERE / 'textures' / f'{name}.png')
    (HERE / 'animations' / 'sulfur_cube.animation.json').write_text(json.dumps(anim('sulfur_cube'), indent=1) + '\n')
    print('sulfur_cube: adult centre %.3f px, baby %.3f px' % (ADULT_CY, BABY_CY))


if __name__ == '__main__':
    main()
