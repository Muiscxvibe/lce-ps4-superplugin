#!/usr/bin/env python3
"""Backport mob assets: every mob's packaged model (mod.json entity_models) has its geometry, animation and texture, the
animation only names bones the geometry has, the texture has the geometry's UV aspect, and each mob descriptor's `model`
names a packaged model of its key.

    python3 -I modloader-sdk/mods/backport/tests/test_mob_assets.py
"""
import json
import os
import re
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)


def png_size(path):
    with open(path, 'rb') as f:
        head = f.read(24)
    assert head[:8] == b'\x89PNG\r\n\x1a\n', path
    return struct.unpack('>II', head[16:24])


def main():
    mod = json.load(open(os.path.join(MOD, 'mod.json'), encoding='utf-8'))
    models = {m['key']: m for m in mod.get('entity_models', [])}
    fails, n = [], 0
    # descriptors: key = KEY / "backport:x" and model = "x" in each feature file
    described = {}
    for root, _, files in os.walk(os.path.join(MOD, 'scripts', 'updates')):
        for fn in files:
            src = open(os.path.join(root, fn), encoding='utf-8').read()
            for m in re.finditer(r'\{key = (?:KEY|"(backport:[a-z_]+)"),[^{}]*?model = "([a-z_]+)"', src):
                key = m.group(1) or re.search(r'local KEY(?:, \w+)* = "(backport:[a-z_]+)"', src).group(1)
                described[key] = m.group(2)
    for key, model in sorted(described.items()):
        n += 1
        if key not in models:
            fails.append(f'{key}: no entity_models entry in mod.json')
            continue
        e = models[key]
        if key.split(':', 1)[1] != model:
            fails.append(f'{key}: descriptor model {model!r} is not the key name')
        for field in ('geometry', 'texture', 'animations'):
            if field in e and not os.path.isfile(os.path.join(MOD, e[field])):
                # a private build may hold the real picture under private/, the drawn one is always committed
                fails.append(f'{key}: {field} {e[field]} missing')
        geo = json.load(open(os.path.join(MOD, e['geometry']), encoding='utf-8'))['minecraft:geometry'][0]
        bones = {b['name'] for b in geo['bones']}
        desc = geo['description']
        if desc['identifier'] != 'geometry.' + model:
            fails.append(f'{key}: geometry identifier {desc["identifier"]!r}')
        for b in geo['bones']:
            if 'parent' in b and b['parent'] not in bones:
                fails.append(f'{key}: bone {b["name"]} has unknown parent {b["parent"]}')
        w, h = png_size(os.path.join(MOD, e['texture']))
        if w * desc['texture_height'] != h * desc['texture_width']:
            fails.append(f'{key}: texture {w}x{h} does not have the UV aspect {desc["texture_width"]}x{desc["texture_height"]}')
        # the skin must never be blank: the drawn stand-in always has opaque pixels, and a private (real) skin of the same
        # name, when imported, has the geometry's UV aspect too
        try:
            from PIL import Image
            for rel in (e['texture'], os.path.join('private', e['texture'])):
                path = os.path.join(MOD, rel)
                if not os.path.isfile(path):
                    continue
                im = Image.open(path).convert('RGBA')
                opaque = sum(1 for px in im.getdata() if px[3] > 128)
                if opaque < 32:
                    fails.append(f'{key}: {rel} is blank ({opaque} opaque pixels)')
                if im.size[0] * desc['texture_height'] != im.size[1] * desc['texture_width']:
                    fails.append(f'{key}: {rel} {im.size} does not have the UV aspect')
        except ImportError:
            pass
        for v in e.get('variants', []):
            if png_size(os.path.join(MOD, v)) != (w, h):
                fails.append(f'{key}: variant {v} is not {w}x{h}')
        if 'animations' in e:
            anim = json.load(open(os.path.join(MOD, e['animations']), encoding='utf-8'))
            for name, clip in anim['animations'].items():
                for bone in clip.get('bones', {}):
                    if bone not in bones:
                        fails.append(f'{key}: {name} animates {bone}, which the geometry lacks')
                if any(w_ in name.lower() for w_ in ('walk', 'idle', 'move', 'attack')) and name not in e.get('clips', {}):
                    # lce_models derives a clip's drive from its name (walk = weighted by move speed); the limb clips
                    # carry the speed in their own formulas, so they must stay "always" (weight 1)
                    fails.append(f'{key}: clip {name} is named like a drive; name it otherwise or set "clips" in mod.json')
    for f in fails:
        print('FAIL', f)
    print(f'mob assets: {n} mobs, {len(fails)} failure(s)')
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
