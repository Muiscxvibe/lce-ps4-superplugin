#!/usr/bin/env python3
"""Piglin / piglin brute look: the packaged model has Java's boxes (4 wide arms, 0.25 grown sleeves and pants), the skin fits the model's
UV layout (every body face is painted), the ears and arms follow Java's AbstractPiglinModel.setupAnim, and the held item anchor swings with the
right arm. A private build's real skins (private/textures, tools/import_java_art.py) are held to the same layout.

    python3 -I modloader-sdk/mods/backport/tests/test_piglin_look.py
"""
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(MOD, 'tools'))

from PIL import Image  # noqa: E402
import render_geo  # noqa: E402

OVERLAY = {'left_sleeve', 'right_sleeve', 'left_pants', 'right_pants'}   # Java's piglin.png leaves these layers empty
fails = []


def check(ok, msg):
    if not ok:
        fails.append(msg)


def molang(expr, **q):
    """The clip expressions use only + - * / ( ), math.cos (degrees) and query.* numbers."""
    e = expr.replace('math.cos', '_cos')
    e = re.sub(r'query\.(\w+)', lambda m: repr(q[m.group(1)]), e)
    return eval(e, {'_cos': lambda d: math.cos(math.radians(d))})


def main():
    mod = json.load(open(os.path.join(MOD, 'mod.json'), encoding='utf-8'))
    models = {m['key']: m for m in mod['entity_models']}
    geo = json.load(open(os.path.join(MOD, 'models', 'piglin.geo.json')))
    bones = {b['name']: b for b in geo['minecraft:geometry'][0]['bones']}
    clip = json.load(open(os.path.join(MOD, 'animations', 'piglin.animation.json')))['animations']['animation.piglin.limbs']['bones']

    # geometry: what Java's PlayerModel.createMesh(NONE, slim = false) builds under the piglin (tools/audit_entities.py checks all of it against the jar)
    arm = bones['right_arm']['cubes'][0]
    check(arm['size'] == [4.0, 12.0, 4.0], f'right arm is {arm["size"]}, Java is 4 x 12 x 4 (the slim 3 wide arm belongs to Alex)')
    check(bones['left_arm']['cubes'][0]['size'] == [4.0, 12.0, 4.0], 'left arm size')
    for n in OVERLAY:
        check(bones[n]['cubes'][0].get('inflate') == 0.25, f'{n} must be grown by 0.25 (flat on the arm / leg it z-fights)')

    # held item anchor: a root bone at the right shoulder that swings with the right arm
    held = bones.get('held_item')
    check(held is not None and 'parent' not in held and held['pivot'] == bones['right_arm']['pivot'], 'held_item: root bone at the right arm pivot')
    check(held is not None and 'cubes' not in held, 'held_item is an empty anchor')
    check(clip.get('held_item') == clip.get('right_arm'), 'held_item must use the right arm clip')

    # a child bone swings with its parent: a clip on it as well would double the swing (sleeves, pants)
    for n, b in bones.items():
        if b.get('parent') in clip and n in clip and n not in ('left_ear', 'right_ear'):
            fails.append(f'{n} is a child of {b["parent"]} and has its own clip too (the swing doubles)')

    # ears: rest angle is in the geometry (+-30 degrees), the clip adds only the wiggle: total = Java's zRot = -+(30 deg + cos(..) * (0.08 + 0.4 speed))
    for side, sign in (('left_ear', 1), ('right_ear', -1)):
        rest = bones[side]['rotation'][2]
        check(abs(rest - sign * 30.0) < 0.01, f'{side} rest rotation {rest}')
        for life, dist, speed in ((0.0, 0.0, 0.0), (1.3, 0.7, 0.4), (4.0, 2.2, 1.0)):
            z = rest + molang(clip[side]['rotation'][2], life_time=life, modified_distance_moved=dist, modified_move_speed=speed)
            pos = life * 20 * 0.1 + dist * 0.5   # ageInTicks * 0.1 + walkAnimationPos * 0.5 (life_time is seconds)
            g = 0.08 + speed * 0.4
            want = -math.degrees(-math.radians(30) - math.cos(pos * 1.2) * g) if side == 'left_ear' else -math.degrees(math.radians(30) + math.cos(pos) * g)
            check(abs(z - want) < 0.05, f'{side} angle {z:.3f} but Java gives {want:.3f} (life {life}, walk {dist}, speed {speed})')

    # skins: the model's own UV layout against each picture the brute / piglin / baby entries name (stand-in and, when imported, the private Java skin)
    for key, geom in (('backport:piglin', 'models/piglin.geo.json'), ('backport:piglin_brute', 'models/piglin.geo.json')):
        spec = models[key]
        g = json.load(open(os.path.join(MOD, geom)))
        for rel in (spec['texture'], os.path.join('private', spec['texture'])):
            path = os.path.join(MOD, rel)
            if not os.path.isfile(path):
                continue
            im = Image.open(path)
            check(im.size == (64, 64), f'{rel}: {im.size}, Java piglin skins are 64 x 64')
            for bone, face, rect, inside, opaque, area in render_geo.uv_report(g, im):
                check(inside, f'{rel}: {bone}.{face} {rect} is outside the picture')
                if bone not in OVERLAY and area:
                    check(opaque * 2 >= area, f'{rel}: {bone}.{face} {rect} is {opaque}/{area} opaque (an unpainted face draws as a hole)')
    baby = json.load(open(os.path.join(MOD, 'models', 'piglin_baby.geo.json')))
    for rel in (models['backport:piglin']['layers'][0]['texture'], os.path.join('private', models['backport:piglin']['layers'][0]['texture'])):
        path = os.path.join(MOD, rel)
        if os.path.isfile(path):
            for bone, face, rect, inside, opaque, area in render_geo.uv_report(baby, Image.open(path)):
                check(inside and opaque * 2 >= area, f'{rel}: baby {bone}.{face} {rect} {opaque}/{area}')

    if fails:
        print('FAIL test_piglin_look:\n  ' + '\n  '.join(fails))
        sys.exit(1)
    print('ok test_piglin_look')


if __name__ == '__main__':
    main()
