#!/usr/bin/env python3
"""Backport's own drawn mob skins (committed; private builds use the real ones from tools/import_java_art.py).

  python3 -I tools/draw_entity_art.py      writes textures/<mob>.png from models/<mob>.geo.json

Each cube's box-UV faces are painted from a per-bone palette, so the stand-in always matches the model's UV layout.
"""
import json
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent.parent

# bone -> (top, side, front, stripe or None)
BEE = {'body': ((238, 196, 60), (232, 184, 48), (70, 44, 28), (52, 36, 26)), 'stinger': ((120, 110, 100),) * 3 + (None,),
       'left_antenna': ((50, 34, 26),) * 3 + (None,), 'right_antenna': ((50, 34, 26),) * 3 + (None,),
       'left_wing': ((214, 236, 250),) * 3 + (None,), 'right_wing': ((214, 236, 250),) * 3 + (None,),
       'front_legs': ((44, 30, 22),) * 3 + (None,), 'middle_legs': ((44, 30, 22),) * 3 + (None,),
       'back_legs': ((44, 30, 22),) * 3 + (None,)}

# Java goat: a white coat, tan horns, a grey muzzle (own stand-in; private builds use Java's goat.png)
_W, _G, _H = (232, 230, 222), (206, 203, 194), (196, 184, 150)
GOAT = {'head': (_W, _W, _W, None), 'left_horn': (_H,) * 3 + (None,), 'right_horn': (_H,) * 3 + (None,),
        'nose': (_G, _G, (226, 222, 212), None), 'body': (_W, _W, _W, None),
        'left_hind_leg': (_G, _G, _G, None), 'right_hind_leg': (_G, _G, _G, None),
        'left_front_leg': (_G, _G, _G, None), 'right_front_leg': (_G, _G, _G, None)}


# Java hoglin: tan-brown hide, a darker mane, pink ears and snout, pale tusks (own stand-in; private builds use hoglin.png)
def _hog(body, mane, ear, horn):
    return {'body': (body, body, body, None), 'mane': (mane, mane, mane, None), 'head': (body, body, ear, None),
            'right_ear': (ear,) * 3 + (None,), 'left_ear': (ear,) * 3 + (None,), 'right_horn': (horn,) * 3 + (None,),
            'left_horn': (horn,) * 3 + (None,), 'right_front_leg': (mane,) * 3 + (None,), 'left_front_leg': (mane,) * 3 + (None,),
            'right_hind_leg': (mane,) * 3 + (None,), 'left_hind_leg': (mane,) * 3 + (None,)}
HOGLIN = _hog((176, 128, 98), (120, 78, 58), (206, 140, 130), (236, 228, 204))
ZOGLIN = _hog((122, 134, 104), (84, 92, 72), (150, 120, 110), (214, 210, 190))


# Java fox: orange coat, white belly / muzzle / tail tip, dark legs and ear backs (own stand-in; private builds use fox.png); the
# snow fox is the same shape in white-grey. Not the real UV paint, a flat fill per bone like the other stand-ins.
def _fox(coat, belly, dark):
    return {'head': (coat, coat, belly, None), 'right_ear': (dark,) * 3 + (None,), 'left_ear': (dark,) * 3 + (None,),
            'nose': (dark,) * 3 + (None,), 'body': (coat, coat, belly, None), 'tail': (coat, coat, belly, None),
            'right_hind_leg': (dark,) * 3 + (None,), 'left_hind_leg': (dark,) * 3 + (None,),
            'right_front_leg': (dark,) * 3 + (None,), 'left_front_leg': (dark,) * 3 + (None,)}
def _frog(skin, dark, belly):
    names = ('body', 'head', 'eyes', 'right_eye', 'left_eye', 'croaking_body', 'tongue', 'left_arm', 'left_hand', 'right_arm',
             'right_hand', 'left_leg', 'left_foot', 'right_leg', 'right_foot', 'root')
    pal = {n: (skin, skin, skin, None) for n in names}
    for n in ('eyes', 'right_eye', 'left_eye'):
        pal[n] = ((236, 226, 150),) * 3 + (None,)
    pal['croaking_body'] = (belly,) * 3 + (None,)
    pal['tongue'] = ((206, 90, 110),) * 3 + (None,)
    for n in ('left_hand', 'right_hand', 'left_foot', 'right_foot'):
        pal[n] = (dark,) * 3 + (None,)
    return pal
FROG = _frog((120, 148, 72), (84, 110, 52), (214, 220, 160))   # the temperate frog: green (own stand-in; private builds use frog_temperate.png)
ARMADILLO = {'body': ((150, 112, 96), (150, 112, 96), (180, 140, 120), None), 'tail': ((120, 90, 78),) * 3 + (None,),
             'head': ((176, 136, 118),) * 3 + (None,), 'head_cube': ((176, 136, 118),) * 3 + (None,),
             'right_ear': ((150, 112, 96),) * 3 + (None,), 'right_ear_cube': ((150, 112, 96),) * 3 + (None,),
             'left_ear': ((150, 112, 96),) * 3 + (None,), 'left_ear_cube': ((150, 112, 96),) * 3 + (None,),
             'right_hind_leg': ((120, 90, 78),) * 3 + (None,), 'left_hind_leg': ((120, 90, 78),) * 3 + (None,),
             'right_front_leg': ((120, 90, 78),) * 3 + (None,), 'left_front_leg': ((120, 90, 78),) * 3 + (None,),
             'cube': ((150, 112, 96),) * 3 + (None,)}
def _axolotl(body, gills, belly):
    return {'body': (body, body, belly, None), 'head': (body, body, body, None), 'top_gills': (gills,) * 3 + (None,),
            'left_gills': (gills,) * 3 + (None,), 'right_gills': (gills,) * 3 + (None,),
            'right_hind_leg': (body,) * 3 + (None,), 'left_hind_leg': (body,) * 3 + (None,),
            'right_front_leg': (body,) * 3 + (None,), 'left_front_leg': (body,) * 3 + (None,), 'tail': (body, body, belly, None)}
AXOLOTL = {'axolotl': _axolotl((248, 190, 200), (222, 110, 140), (252, 226, 230)),          # lucy: pink
           'axolotl_wild': _axolotl((150, 108, 78), (118, 80, 56), (196, 160, 130)),
           'axolotl_gold': _axolotl((236, 200, 90), (210, 160, 60), (248, 232, 170)),
           'axolotl_cyan': _axolotl((150, 214, 226), (96, 168, 190), (214, 240, 246)),
           'axolotl_blue': _axolotl((92, 110, 214), (60, 78, 170), (170, 182, 238))}
# Java glow squid: a teal body with pale glowing speckle (own stand-in; private builds use glow_squid.png)
GLOW_SQUID = {'body': ((40, 150, 150), (24, 110, 120), (80, 210, 190), (120, 235, 215))}
# Java allay: a light blue body with a paler face and translucent cyan wings; tadpole: a dark brown-black body (own stand-ins)
ALLAY = {'body': ((70, 190, 240), (50, 150, 220), (150, 225, 250), None), 'head': ((90, 205, 245), (60, 165, 230), (170, 235, 252), None),
         'right_wing': ((120, 220, 250), (90, 190, 240), (180, 240, 252), None), 'left_wing': ((120, 220, 250), (90, 190, 240), (180, 240, 252), None)}
TADPOLE = {'body': ((60, 44, 34), (44, 32, 26), (80, 58, 44), None), 'tail': ((52, 38, 30), (40, 30, 24), (70, 52, 40), None)}
# Java sniffer: a dark red-brown body with a mossy back, a lighter beak and nose, green-tinged ears (own stand-in; private builds use sniffer.png)
_R, _D, _M, _B = (122, 52, 44), (92, 38, 34), (96, 128, 64), (206, 170, 120)
SNIFFER = {'body': (_M, _R, _R, None), 'bone': (_R,) * 3 + (None,), 'head': (_R, _R, _R, None), 'lower_beak': (_B,) * 3 + (None,),
           'nose': (_B, _B, (232, 200, 150), None), 'left_ear': (_D,) * 3 + (None,), 'right_ear': (_D,) * 3 + (None,),
           'left_front_leg': (_D,) * 3 + (None,), 'right_front_leg': (_D,) * 3 + (None,), 'left_mid_leg': (_D,) * 3 + (None,),
           'right_mid_leg': (_D,) * 3 + (None,), 'left_hind_leg': (_D,) * 3 + (None,), 'right_hind_leg': (_D,) * 3 + (None,)}
# Java camel: sand-coloured coat, a darker hump / tail / ears, lighter muzzle (own stand-in; private builds use camel.png)
_S, _SD, _SL = (214, 178, 112), (176, 140, 84), (232, 208, 160)
CAMEL = {'body': (_S, _S, _S, None), 'hump': (_SD, _SD, _SD, None), 'tail': (_SD,) * 3 + (None,), 'head': (_S, _S, _SL, None),
         'left_ear': (_SD,) * 3 + (None,), 'right_ear': (_SD,) * 3 + (None,), 'left_hind_leg': (_SD,) * 3 + (None,),
         'right_hind_leg': (_SD,) * 3 + (None,), 'left_front_leg': (_SD,) * 3 + (None,), 'right_front_leg': (_SD,) * 3 + (None,)}
# Java nautilus: a cream shell with brown and rust bands, a pale body and mouth parts (own stand-in; private builds use nautilus.png)
_N, _NB, _NR, _NP = (226, 208, 178), (150, 110, 78), (176, 96, 64), (232, 196, 176)
NAUTILUS = {'shell': (_N, _NB, _NR, (120, 80, 56)), 'body': (_NP,) * 3 + (None,), 'upper_mouth': (_NP,) * 3 + (None,),
            'inner_mouth': ((200, 120, 110),) * 3 + (None,), 'lower_mouth': (_NP,) * 3 + (None,), 'root': (_N,) * 3 + (None,)}
# Java zombie nautilus: the same shell in the drowned's greys and greens (own stand-in; private builds use zombie_nautilus.png)
_Z, _ZB, _ZR, _ZP = (122, 138, 120), (70, 84, 76), (92, 112, 84), (150, 164, 140)
ZOMBIE_NAUTILUS = {'shell': (_Z, _ZB, _ZR, (60, 72, 60)), 'body': (_ZP,) * 3 + (None,), 'upper_mouth': (_ZP,) * 3 + (None,),
                   'inner_mouth': ((120, 70, 70),) * 3 + (None,), 'lower_mouth': (_ZP,) * 3 + (None,), 'root': (_Z,) * 3 + (None,)}
# the zombie nautilus' coral skin (warm oceans): the same shell with pink / orange coral growing from it (own stand-in)
_C, _CB, _CR = (170, 128, 120), (116, 76, 70), (206, 112, 96)
ZOMBIE_NAUTILUS_CORAL = dict(ZOMBIE_NAUTILUS, shell=(_C, _CB, _CR, (214, 150, 80)), root=(_C,) * 3 + (None,),
                             **{f'{c}_coral{k}': ((col,) * 3 + (None,)) for c, col in (('yellow', (226, 200, 70)), ('pink', (230, 120, 170)), ('blue', (70, 110, 220)), ('red', (210, 60, 60)))
                                for k in ('', '_first', '_second')},
                             blue_first=((70, 110, 220),) * 3 + (None,), blue_second=((70, 110, 220),) * 3 + (None,), corals=((200, 120, 120),) * 3 + (None,))
# nautilus armour (Java's NautilusArmorModel: a plate over the shell; own stand-ins in the metal's colour) and the saddle (own stand-in: leather straps)
NAUTILUS_METAL = {'copper': (196, 112, 76), 'iron': (214, 214, 220), 'gold': (240, 208, 64), 'diamond': (70, 220, 210), 'netherite': (74, 68, 80)}
# Java happy ghast: a white-grey body with a soft face, pale tentacles; the harness colours are painted as straps over the body faces (own stand-in)
_H, _HD, _HT = (238, 238, 244), (214, 214, 226), (226, 226, 238)
HAPPY_GHAST = {'body': (_H, _H, _H, None), 'inner_body': (_HD,) * 3 + (None,)}
for _i in range(9):
    HAPPY_GHAST[f'tentacle{_i}'] = (_HT,) * 3 + (None,)
HARNESS = {'white': (240, 240, 240), 'orange': (240, 140, 40), 'magenta': (200, 80, 190), 'light_blue': (90, 170, 230), 'yellow': (240, 210, 50),
           'lime': (130, 200, 40), 'pink': (240, 150, 190), 'gray': (90, 90, 96), 'light_gray': (160, 160, 166), 'cyan': (30, 150, 160),
           'purple': (130, 60, 190), 'blue': (50, 70, 190), 'brown': (120, 80, 50), 'green': (80, 120, 40), 'red': (190, 50, 50), 'black': (30, 30, 34)}
FOX = _fox((214, 112, 38), (240, 232, 220), (58, 38, 30))
FOX_SNOW = _fox((226, 228, 232), (250, 250, 252), (110, 110, 118))

# Wolf armour (Java's armadillo-scute wolf_body layer, 64x32 on the wolf UV sheet: body (18,14) and mane (21,0)): own stand-in plates, a pale overlay and
# the three crack stages (private builds use Java's pictures). The geometry is only the UV carrier of the layer's textures.
WOLF_ARMOR = {'body': ((176, 132, 110), (150, 112, 96), (166, 124, 104), (120, 90, 78)), 'mane': ((176, 132, 110), (150, 112, 96), (166, 124, 104), (120, 90, 78))}


def wolf_armor_variants():
    base = Image.open(HERE / 'textures' / 'wolf_armor.png').convert('RGBA')
    overlay = Image.new('RGBA', base.size, (0, 0, 0, 0))
    for nm, step in (('wolf_armor_overlay', 0), ('wolf_armor_crackiness_low', 6), ('wolf_armor_crackiness_medium', 4), ('wolf_armor_crackiness_high', 2)):
        im = Image.new('RGBA', base.size, (0, 0, 0, 0))
        src, dst = base.load(), im.load()
        for y in range(base.height):
            for x in range(base.width):
                if not src[x, y][3]:
                    continue
                if nm == 'wolf_armor_overlay':
                    dst[x, y] = (255, 255, 255, 110) if (x + y) % 3 == 0 else (230, 230, 230, 60)
                elif (x * 5 + y * 3) % step == 0 and (x + 2 * y) % 5 < 2:
                    dst[x, y] = (30, 20, 16, 200)   # a darker crack line
        im.save(HERE / 'textures' / f'{nm}.png')
        print(HERE / 'textures' / f'{nm}.png')


def draw(name, palette, geo=None, post=None):
    geo = json.loads((HERE / 'models' / f'{geo or name}.geo.json').read_text())['minecraft:geometry'][0]
    w, h = geo['description']['texture_width'], geo['description']['texture_height']
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    px = im.load()

    def fill(x0, y0, fw, fh, rgb, stripe=None, along=0):
        for y in range(y0, y0 + fh):
            for x in range(x0, x0 + fw):
                if 0 <= x < w and 0 <= y < h:
                    k = (x - x0) if along == 0 else (y - y0)
                    px[x, y] = (*(stripe if stripe and k % 4 in (2, 3) else rgb), 200 if 'wing' in bone else 255)

    for b in geo['bones']:
        bone = b['name']
        if palette.get(bone) == 'skip':   # an overlay layer (sleeves, pants) that stays transparent
            continue
        top, side, front, stripe = palette.get(bone) or palette.get('body') or palette.get('head') or ((200, 200, 200),) * 3 + (None,)   # a baby bone the adult lacks takes the body's colours
        for c in b.get('cubes', []):
            u, v = c['uv']
            sw, sh, sd = (int(round(n)) for n in c['size'])
            fill(u + sd, v, sw, sd, top, stripe, 1)                 # top
            fill(u + sd + sw, v, sw, sd, top, stripe, 1)            # bottom
            fill(u, v + sd, sd, sh, side, stripe, 0)                # right side
            fill(u + sd, v + sd, sw, sh, front)                     # front (the face)
            fill(u + sd + sw, v + sd, sd, sh, side, stripe, 0)      # left side
            fill(u + 2 * sd + sw, v + sd, sw, sh, side)             # back
    if post:
        post(px)
    out = HERE / 'textures' / f'{name}.png'
    im.save(out)
    print(out)


def draw_harness(name, rgb):
    """Own-art harness overlay for the happy ghast: transparent except two vertical straps and a belt on the four sides, a cross on top and bottom, and a
    dark goggles bar (UV block 0,32) with a frame in the dye colour. Private builds use Java's harness textures."""
    im = Image.new('RGBA', (64, 64), (0, 0, 0, 0))
    px = im.load()
    col, dark, leather = (*rgb, 255), (40, 40, 48, 255), (110, 80, 52, 255)
    def rect(x0, y0, w, h, c):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                px[x, y] = c
    # a 16 x 16 x 16 cube at (0, 0): top (16,0), bottom (32,0), sides at rows 16..32: right (0,16), front (16,16), left (32,16), back (48,16)
    for sx in (0, 16, 32, 48):
        rect(sx + 3, 16, 2, 16, col)       # two straps
        rect(sx + 11, 16, 2, 16, col)
        rect(sx, 22, 16, 3, leather)       # the belt
    for tx in (16, 32):
        rect(tx + 7, 0, 2, 16, col)        # a cross on the top and the bottom
        rect(tx, 7, 16, 2, col)
    rect(5, 37, 16, 5, dark)               # the goggles bar (cube 16 x 5 x 5 at UV 0,32: its front face)
    rect(5, 37, 16, 1, col)
    rect(5, 41, 16, 1, col)
    out = HERE / 'textures' / f'{name}.png'
    im.save(out)
    print(out)


def bee_baby_variants():
    """The baby bee's angry / nectar skins from its own base picture (Java's bee_angry_baby, bee_nectar_baby, bee_angry_nectar_baby)."""
    base = Image.open(HERE / 'textures' / 'bee_baby.png').convert('RGBA')
    def tint(im, angry, nectar):
        im = im.copy()
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if not a:
                    continue
                if angry and y < 10:
                    px[x, y] = (min(255, r + 70), g // 2, b // 2, a)
                if nectar and (x * 7 + y * 13) % 11 == 0:
                    px[x, y] = (250, 220, 90, a)
        return im
    for name, (an, ne) in (('bee_angry_baby', (1, 0)), ('bee_nectar_baby', (0, 1)), ('bee_angry_nectar_baby', (1, 1))):
        out = HERE / 'textures' / f'{name}.png'
        tint(base, an, ne).save(out)
        print(out)


def copy_texture(src, dst):
    """A skin that is the same picture under another name (the own-art fox draws no eyes, so the sleeping skins are copies; Java's have closed eyes)."""
    out = HERE / 'textures' / f'{dst}.png'
    Image.open(HERE / 'textures' / f'{src}.png').convert('RGBA').save(out)
    print(out)


def bee_variants():
    """Own-art bee variants (Java's bee_angry / bee_nectar / bee_angry_nectar): a red-tinted face when angry, pollen
    specks on the body with nectar. Private builds use Java's own pictures (import_java_art.py)."""
    base = Image.open(HERE / 'textures' / 'bee.png').convert('RGBA')
    def angry(im):
        im = im.copy()
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a and y < 14:   # the head / face band of the body cuboid
                    px[x, y] = (min(255, r + 70), g // 2, b // 2, a)
        return im
    def nectar(im):
        im = im.copy()
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a and (x * 7 + y * 13) % 11 == 0:
                    px[x, y] = (250, 220, 90, a)
        return im
    for name, im in (('bee_angry', angry(base)), ('bee_nectar', nectar(base)), ('bee_angry_nectar', nectar(angry(base)))):
        out = HERE / 'textures' / f'{name}.png'
        im.save(out)
        print(out)


# Java copper golem: copper shades per oxidation stage (own stand-in flat fill per bone; private builds use Java's copper_golem*.png)
def _golem(body, head, limb, dark):
    return {'body': (body, body, body, None), 'head': (head, head, head, None), 'left_arm': (limb,) * 3 + (None,), 'right_arm': (limb,) * 3 + (None,),
            'left_leg': (dark,) * 3 + (None,), 'right_leg': (dark,) * 3 + (None,)}
GOLEM = {'copper_golem': _golem((192, 107, 63), (217, 132, 90), (160, 88, 52), (143, 74, 42)),
         'copper_golem_exposed': _golem((167, 130, 106), (189, 154, 128), (140, 108, 88), (138, 101, 81)),
         'copper_golem_weathered': _golem((102, 156, 123), (128, 179, 145), (80, 130, 98), (77, 125, 95)),
         'copper_golem_oxidized': _golem((71, 156, 135), (95, 179, 157), (52, 125, 108), (52, 125, 108))}


# Java piglin / piglin brute: pink skin, a flatter pink snout with two nostrils and two pale tusks, big ears, a brown loincloth with a gold buckle, red-brown boots
# line; the brute is darker with black shoulder pads and a gold arm band (own stand-ins painted on the model's UV layout; private builds use piglin.png / piglin_brute.png)
def _piglin(skin, snout, cloth, dark, brute=False):
    pal = {'head': (skin, skin, skin, None), 'left_ear': (snout,) * 3 + (None,), 'right_ear': (snout,) * 3 + (None,), 'body': (cloth, cloth, cloth, None)}
    for n in ('left_arm', 'right_arm'):
        pal[n] = (skin,) * 3 + (None,)
    for n in ('left_leg', 'right_leg'):
        pal[n] = (skin,) * 3 + (None,)
    for n in ('left_sleeve', 'right_sleeve', 'left_pants', 'right_pants'):
        pal[n] = 'skip'   # the overlay layers are transparent (the loincloth is painted on the body and the upper legs)
    pal['snout'] = pal['head']

    def post(px):
        def put(x, y, c):
            px[x, y] = (*c, 255)
        gold, tusk, eye, white = (236, 190, 48), (232, 226, 196), (60, 24, 24), (240, 236, 230)
        # head: front face (8, 8) 10 x 8; the snout cube (31, 1) 4 x 4 x 1: front (32, 2) 4 x 4; tusks at (2, 4) and (2, 0) 1 x 2 x 1: front (3, 5) / (3, 1)
        for y in range(8, 16):
            for x in range(8, 18):
                put(x, y, skin)
        put(10, 11, white); put(11, 11, eye); put(16, 11, white); put(15, 11, eye)   # eyes
        for y in range(2, 6):
            for x in range(32, 36):
                put(x, y, snout)
        put(33, 4, dark); put(34, 4, dark)   # nostrils
        for (x, y) in ((3, 5), (3, 6), (3, 1), (3, 2)):
            put(x, y, tusk)
        # body front (20, 20) 8 x 12: loincloth below a skin chest, buckle on the belt line
        for y in range(20, 26):
            for x in range(20, 28):
                put(x, y, skin)
        for y in range(26, 32):
            for x in range(20, 28):
                put(x, y, cloth)
        for x in range(20, 28):
            put(x, 26, dark)
        put(23, 26, gold); put(24, 26, gold)
        # the upper legs wear the loincloth's lower edge: a cloth band on the front / sides of each leg (right leg uv (0, 16), left (16, 48)), 4 x 12 x 4
        for (u, v) in ((0, 16), (16, 48)):
            for y in range(v + 4, v + 8):
                for x in range(u, u + 16):
                    if px[x, y][3]:
                        put(x, y, cloth)
        if brute:
            pad, band = (30, 28, 34), gold
            for (u, v) in ((40, 16), (32, 48)):   # arms: black shoulder pad on the top 3 rows of every side, a gold band under it
                for y in range(v + 4, v + 7):
                    for x in range(u, u + 16):
                        if px[x, y][3]:
                            put(x, y, pad)
                for x in range(u, u + 16):
                    if px[x, v + 7][3]:
                        put(x, v + 7, band)
    return pal, post
PIGLIN = _piglin((222, 154, 136), (190, 112, 100), (118, 76, 48), (88, 56, 40))
PIGLIN_BRUTE = _piglin((196, 128, 108), (160, 92, 80), (60, 52, 58), (40, 34, 38), True)


def desert_mobs():
    """Java 1.21.11's parched and camel husk. The parched is the skeleton's body (SkeletonModel: the same boxes as the bogged without its mushrooms and clothing
    layer), so its model and clips are the bogged's with those bones dropped; its own stand-in skin is the bogged's picture in desert sand with cloth wraps. The camel
    husk uses the camel's model (CamelHuskRenderer builds AdultCamelModel); its stand-in skin is the camel's picture gone grey-green and dry. Private builds use Java's
    parched.png and camel_husk.png (import_java_art.py)."""
    # models/parched.geo.json is Java's own SkeletonModel.createSingleModelDualBodyLayer (64x64: the clothing layer is part of the same bones), dumped with
    #   python3 -I tools/java_model_geo.py <jar> net.minecraft.client.model.monster.skeleton.SkeletonModel geometry.parched createSingleModelDualBodyLayer
    keep = {b['name'] for b in json.loads((HERE / 'models' / 'parched.geo.json').read_text())['minecraft:geometry'][0]['bones']}
    an = json.loads((HERE / 'animations' / 'bogged.animation.json').read_text())
    out = {}
    for name, clip in an['animations'].items():
        if name.endswith('.sheared'):
            continue
        clip = dict(clip)
        clip['bones'] = {k: v for k, v in clip['bones'].items() if k in keep}
        out[name.replace('animation.bogged.', 'animation.parched.')] = clip
    an['animations'] = out
    (HERE / 'animations' / 'parched.animation.json').write_text(json.dumps(an, indent=1) + '\n')
    src = Image.open(HERE / 'textures' / 'bogged.png').convert('RGBA')
    base = Image.new('RGBA', (64, 64), (0, 0, 0, 0))   # Java's parched.png is 64x64: the skeleton sheet on top, the clothing layer (cubes at y 32..63) below
    base.paste(src, (0, 0))
    base.paste(src.crop((40, 16, 56, 32)), (56, 16))   # the left arm has its own cells in this layout
    px = base.load()
    for y in range(base.height):
        for x in range(base.width):
            r, gg, b, a = px[x, y]
            if not a:
                continue
            lum = (r * 3 + gg * 6 + b) // 10
            sand = (min(255, lum + 70), min(255, lum + 50), min(255, lum + 5))   # bone and cloth in desert sand
            if (y // 3 + x // 4) % 5 == 0 and y > 8:   # cloth wraps: darker strips
                sand = (sand[0] * 3 // 4, sand[1] * 3 // 4, sand[2] * 3 // 4)
            px[x, y] = sand + (a,)
    base.save(HERE / 'textures' / 'parched.png')
    cg = json.loads((HERE / 'models' / 'camel.geo.json').read_text())   # the camel husk: the camel's geometry and clips under its own names
    cg['minecraft:geometry'][0]['description']['identifier'] = 'geometry.camel_husk'
    (HERE / 'models' / 'camel_husk.geo.json').write_text(json.dumps(cg, indent=1) + '\n')
    ca = json.loads((HERE / 'animations' / 'camel.animation.json').read_text())
    ca['animations'] = {k.replace('animation.camel.', 'animation.camel_husk.'): v for k, v in ca['animations'].items()}
    (HERE / 'animations' / 'camel_husk.animation.json').write_text(json.dumps(ca, indent=1) + '\n')
    camel = Image.open(HERE / 'textures' / 'camel.png').convert('RGBA')
    px = camel.load()
    for y in range(camel.height):
        for x in range(camel.width):
            r, gg, b, a = px[x, y]
            if not a:
                continue
            lum = (r * 3 + gg * 6 + b) // 10
            rot = (x * 5 + y * 11) % 17 == 0
            col = (lum * 7 // 10 + 10, lum * 8 // 10 + 28, lum * 6 // 10 + 5) if not rot else (60, 78, 40)
            px[x, y] = tuple(min(255, c) for c in col) + (a,)
    camel.save(HERE / 'textures' / 'camel_husk.png')
    print('parched, camel_husk')


# Java 1.20.5 wolf variants (wolf_variant/*.json), in the order of the skin numbers 1..9 the engine hook takes: name, coat, belly, dark. Own stand-in pictures on the wolf's UV layout (the
# stock wolf's boxes: head 0,0 6x6x4; ear 16,14 2x2x1; snout 0,10 3x3x4; body 18,14 6x9x6; mane 21,0 8x6x7; legs 0,18 2x8x2; tail 9,18 2x8x2); private builds use Java's wolf_<name>[_tame|_angry].png.
WOLF_SKINS = (
    ('pale', (214, 206, 196), (236, 230, 222), (150, 140, 128)),
    ('spotted', (196, 164, 110), (222, 196, 150), (96, 66, 38)),
    ('snowy', (240, 244, 246), (255, 255, 255), (186, 196, 204)),
    ('black', (38, 36, 40), (62, 60, 66), (14, 14, 16)),
    ('ashen', (152, 156, 160), (188, 192, 196), (92, 96, 102)),
    ('rusty', (178, 100, 58), (214, 150, 104), (110, 56, 30)),
    ('woods', (130, 100, 70), (170, 140, 104), (78, 58, 40)),
    ('chestnut', (116, 70, 44), (160, 108, 76), (66, 38, 22)),
    ('striped', (190, 150, 96), (222, 190, 140), (92, 66, 36)),
)


def wolf_skins():
    """textures/wolf_skin_<name>[_tame|_angry].png: 27 stand-in pictures for the wolf variants (the engine hook swaps the stock wolf's picture for these)."""
    g = json.loads((HERE / 'models' / 'wolf_armor.geo.json').read_text())   # the carrier model: the wolf's own geometry (the engine only takes its textures)
    g['minecraft:geometry'][0]['description']['identifier'] = 'geometry.wolf_skins'
    (HERE / 'models' / 'wolf_skins.geo.json').write_text(json.dumps(g, indent=1) + '\n')
    boxes = (((0, 0), (6, 6, 4), 'head'), ((16, 14), (2, 2, 1), 'ear'), ((0, 10), (3, 3, 4), 'snout'), ((18, 14), (6, 9, 6), 'body'),
             ((21, 0), (8, 6, 7), 'mane'), ((0, 18), (2, 8, 2), 'leg'), ((9, 18), (2, 8, 2), 'tail'))
    for name, coat, belly, dark in WOLF_SKINS:
        for state in ('', '_tame', '_angry'):
            im = Image.new('RGBA', (64, 32), (0, 0, 0, 0))
            px = im.load()
            def put(x, y, c):
                if 0 <= x < 64 and 0 <= y < 32:
                    px[x, y] = c + (255,)
            for (u, v), (w, h, d), part in boxes:
                faces = (('top', u + d, v, w, d), ('bottom', u + d + w, v, w, d), ('right', u, v + d, d, h), ('front', u + d, v + d, w, h), ('left', u + d + w, v + d, d, h), ('back', u + 2 * d + w, v + d, w, h))
                for face, fx, fy, fw, fh in faces:
                    for yy in range(fh):
                        for xx in range(fw):
                            shade = 1.0 if face != 'bottom' else 0.82
                            base = belly if (part in ('body', 'snout') and face == 'bottom') or (part == 'mane' and yy > fh // 2 and face != 'top') else coat
                            if name == 'spotted' and (xx * 3 + yy * 5 + fx) % 7 == 0:
                                base = dark
                            if name == 'striped' and (xx + fx) % 3 == 0 and part in ('body', 'mane', 'leg'):
                                base = dark
                            if part in ('ear', 'tail') and (yy == fh - 1 or face == 'top'):
                                base = dark
                            if part == 'leg' and yy >= fh - 2:
                                base = tuple(int(c * 0.88) for c in base)
                            c = tuple(max(0, min(255, int(ch * shade))) for ch in base)
                            put(fx + xx, fy + yy, c)
            # the face: eyes on the head front (u 4..., v 4...), nose on the snout front
            eye = (200, 30, 20) if state == '_angry' else (40, 28, 20)
            for ex in (1, 4):
                put(4 + ex, 4 + 2, eye)
                put(4 + ex, 4 + 3, eye)
            for nx in range(3):
                put(4 + nx, 14, (24, 20, 20))
            im.save(HERE / 'textures' / f'wolf_skin_{name}{state}.png')
    print('wolf skins')


def _box_faces(u, v, w, h, d):
    """The six unfolded faces of a box at UV (u, v): (name, x, y, width, height)."""
    return (('top', u + d, v, w, d), ('bottom', u + d + w, v, w, d), ('right', u, v + d, d, h), ('front', u + d, v + d, w, h), ('left', u + d + w, v + d, d, h), ('back', u + 2 * d + w, v + d, w, h))


def strider_art():
    """Java's strider pictures (textures/entity/strider/strider[_cold][_baby].png) as own stand-ins on the real UV layouts: the adult is 64x128 (body 16x14x16 at 0,0; legs 4x16x4 at 0,32 and
    0,55; three 12x16 bristle planes at 16,33 / 16,49 / 16,65), the baby 32x32 (body 7x7x8 at 0,0; legs 2x4x2 at 0,24 and 8,24; bristle planes 7x3 at 0,15 / 0,18 / 0,21). The cold picture is the
    shivering, suffocating strider (blue-grey). Private builds use Java's (import_java_art.py)."""
    warm = {'body': (156, 38, 26), 'leg': (112, 28, 20), 'bristle': (214, 96, 46), 'belly': (190, 66, 36)}
    cold = {'body': (92, 96, 112), 'leg': (70, 74, 88), 'bristle': (130, 136, 152), 'belly': (110, 114, 130)}
    def paint(size, boxes, pal, name):
        im = Image.new('RGBA', size, (0, 0, 0, 0))
        px = im.load()
        for (u, v, w, h, d), kind in boxes:
            for face, fx, fy, fw, fh in _box_faces(u, v, w, h, d):
                if fw <= 0 or fh <= 0:
                    continue
                for yy in range(fh):
                    for xx in range(fw):
                        base = pal[kind]
                        if kind == 'body' and face == 'bottom':
                            base = pal['belly']
                        if kind == 'body' and (xx * 5 + yy * 3 + fx) % 9 == 0:   # crust
                            base = tuple(int(c * 0.82) for c in base)
                        if kind == 'bristle' and yy > fh * 3 // 4:
                            base = tuple(min(255, int(c * 1.15)) for c in base)
                        px[fx + xx, fy + yy] = base + (255,)
        im.save(HERE / 'textures' / name)
    adult = [((0, 0, 16, 14, 16), 'body'), ((0, 32, 4, 16, 4), 'leg'), ((0, 55, 4, 16, 4), 'leg'), ((16, 33, 12, 0, 16), 'bristle'), ((16, 49, 12, 0, 16), 'bristle'), ((16, 65, 12, 0, 16), 'bristle')]
    baby = [((0, 0, 7, 7, 8), 'body'), ((0, 24, 2, 4, 2), 'leg'), ((8, 24, 2, 4, 2), 'leg'), ((0, 15, 7, 3, 0), 'bristle'), ((0, 18, 7, 3, 0), 'bristle'), ((0, 21, 7, 3, 0), 'bristle')]
    for suffix, pal in (('', warm), ('_cold', cold)):
        paint((64, 128), adult, pal, f'strider{suffix}.png')
        paint((32, 32), baby, pal, f'strider{suffix}_baby.png')
    print('strider')


def boat_chest_assets():
    """The chest a chest boat carries (the entity backport:boat_chest rides the boat): Java's ChestModel boxes (a 14x10x14 bottom at 0,19, a 14x5x14 lid at 0,0, a 2x4x1 latch) scaled by the
    clip, a 64x64 own stand-in picture (private builds use Java's entity/chest/normal.png)."""
    geo = {'format_version': '1.12.0', 'minecraft:geometry': [{'description': {'identifier': 'geometry.boat_chest', 'texture_width': 64, 'texture_height': 64}, 'bones': [
        {'name': 'chest', 'pivot': [0, 0, 0], 'cubes': [{'origin': [-7, 0, -7], 'size': [14, 10, 14], 'uv': [0, 19]}, {'origin': [-7, 10, -7], 'size': [14, 5, 14], 'uv': [0, 0]},
                                                       {'origin': [-1, 8, -8], 'size': [2, 4, 1], 'uv': [0, 0]}]}]}]}
    (HERE / 'models' / 'boat_chest.geo.json').write_text(json.dumps(geo, indent=1) + '\n')
    anim = {'format_version': '1.8.0', 'animations': {'animation.boat_chest.fit': {'loop': True, 'bones': {'chest': {'scale': [0.55, 0.55, 0.55], 'position': [0, 0.5, 0]}}}}}
    (HERE / 'animations' / 'boat_chest.animation.json').write_text(json.dumps(anim, indent=1) + '\n')
    im = Image.new('RGBA', (64, 64), (0, 0, 0, 0))
    px = im.load()
    wood, dark, metal = (178, 128, 58), (118, 80, 34), (214, 204, 120)
    for (u, v, w, h, d), kind in (((0, 19, 14, 10, 14), 'body'), ((0, 0, 14, 5, 14), 'lid'), ((0, 0, 2, 4, 1), 'latch')):
        for face, fx, fy, fw, fh in _box_faces(u, v, w, h, d):
            for yy in range(fh):
                for xx in range(fw):
                    base = metal if kind == 'latch' else dark if (xx in (0, fw - 1) or yy in (0, fh - 1)) else wood
                    shade = 0.85 if face == 'bottom' else 1.0
                    if kind != 'latch' and (xx + yy * 3 + fx) % 11 == 0:
                        base = tuple(int(ch * 0.9) for ch in base)
                    px[fx + xx, fy + yy] = tuple(min(255, int(ch * shade)) for ch in base) + (255,)
    im.save(HERE / 'textures' / 'boat_chest.png')
    print('boat chest')


TRIM_PATTERNS = ('sentry', 'dune', 'coast', 'wild', 'ward', 'eye', 'vex', 'tide', 'snout', 'rib', 'spire', 'wayfinder', 'shaper', 'silence', 'raiser', 'host', 'flow', 'bolt')


def trim_art():
    """Armour trim pictures: textures/trim_<pattern>.png (the outer layer) and trim_<pattern>_leggings.png, 64x32 grey patterns drawn over the whole armour UV sheet (only the parts the armour
    model samples are ever seen). The engine tints them with the trim material's colour. Own stand-ins: eighteen different tile patterns; private builds use Java's trims/entity/humanoid[_leggings]."""
    import math
    def lum(name, x, y, legs):
        x += 3 * legs; y += 2 * legs
        if name == 'sentry': return 255 if y % 4 < 2 else 0
        if name == 'dune': return 255 if (x + y) % 6 < 3 else 0
        if name == 'coast': return 255 if int(3 + 2 * math.sin(x / 2.0)) == y % 8 else 120
        if name == 'wild': return 255 if x % 4 == 1 and y % 4 == 1 else 0
        if name == 'ward': return 255 if ((x // 2) + (y // 2)) % 2 == 0 else 100
        if name == 'eye': d = (x % 8 - 3.5) ** 2 + (y % 8 - 3.5) ** 2; return 255 if 4 < d < 10 else 0
        if name == 'vex': return 255 if (x % 8) == abs((y % 8) - 4) else 0
        if name == 'tide': return 255 if int(4 + 3 * math.sin(x / 3.0 + y / 4.0)) % 8 == y % 8 else 90
        if name == 'snout': return 255 if (x % 6 == 2) or (y % 6 == 2) else 0
        if name == 'rib': return 255 if x % 3 == 0 else 0
        if name == 'spire': return 255 if (x % 8) <= (y % 8) and (x % 8) + (y % 8) <= 7 else 60
        if name == 'wayfinder': return 255 if abs(x % 8 - 4) + abs(y % 8 - 4) <= 3 and abs(x % 8 - 4) + abs(y % 8 - 4) >= 2 else 0
        if name == 'shaper': return 255 if x % 4 == 0 or y % 4 == 0 else 70
        if name == 'silence': return 255 if x % 8 == 3 and y % 8 == 3 else 0
        if name == 'raiser': return 255 if (y % 8) == 7 - abs(x % 8 - 4) else 0
        if name == 'host': return 255 if y % 4 == 0 or (x + 4 * ((y // 4) % 2)) % 8 == 0 else 80
        if name == 'flow': d = math.hypot(x % 12 - 5.5, y % 12 - 5.5); return 255 if int(d) % 3 == 0 and d < 6 else 0
        return 255 if (x - 2 * y) % 10 < 2 else 0   # bolt
    for name in TRIM_PATTERNS:
        for legs, suffix in ((0, ''), (1, '_leggings')):
            im = Image.new('RGBA', (64, 32), (0, 0, 0, 0))
            px = im.load()
            for y in range(32):
                for x in range(64):
                    v = lum(name, x, y, legs)
                    if v:
                        g = max(110, v - (y % 3) * 12)
                        px[x, y] = (g, g, g, 255)
            im.save(HERE / 'textures' / f'trim_{name}{suffix}.png')
    geo = {'format_version': '1.12.0', 'minecraft:geometry': [{'description': {'identifier': 'geometry.armor_trims', 'texture_width': 64, 'texture_height': 32},
           'bones': [{'name': 'carrier', 'pivot': [0, 0, 0], 'cubes': [{'origin': [-1, 0, -1], 'size': [2, 2, 2], 'uv': [0, 0]}]}]}]}
    (HERE / 'models' / 'armor_trims.geo.json').write_text(json.dumps(geo, indent=1) + '\n')
    print('trims')


if __name__ == '__main__':
    draw('piglin', PIGLIN[0], post=PIGLIN[1])
    draw('piglin_baby', PIGLIN[0])   # the baby's own boxes (different UV blocks): flat skin fill
    draw('piglin_brute', PIGLIN_BRUTE[0], 'piglin', post=PIGLIN_BRUTE[1])
    for _n, _p in GOLEM.items():
        draw(_n, _p, 'copper_golem')
    draw('bee', BEE)
    draw('goat', GOAT)
    draw('sniffer', SNIFFER)
    draw('camel', CAMEL)
    for _n, _pal, _geo in (('armadillo_baby', ARMADILLO, 'armadillo_baby'), ('axolotl_baby', AXOLOTL['axolotl'], 'axolotl_baby'), ('bee_baby', BEE, 'bee_baby'),
                           ('camel_baby', CAMEL, 'camel_baby'), ('fox_baby', FOX, 'fox_baby'), ('goat_baby', GOAT, 'goat_baby'),
                           ('hoglin_baby', HOGLIN, 'hoglin_baby'), ('zoglin_baby', ZOGLIN, 'hoglin_baby'), ('snifflet', SNIFFER, 'snifflet')):
        draw(_n, _pal, geo=_geo)   # Java's baby geometries (separate UV spaces) in the adult's own-art palette; private builds use Java's baby pictures
    draw('nautilus', NAUTILUS)
    draw('zombie_nautilus_coral', ZOMBIE_NAUTILUS_CORAL, geo='zombie_nautilus_coral_full')
    for _mat, _rgb in NAUTILUS_METAL.items():
        _dark = tuple(int(c * 0.7) for c in _rgb)
        draw(f'nautilus_armor_{_mat}', {'shell': (_rgb, _dark, _rgb, _dark), 'root': (_rgb, _dark, _rgb, None)}, geo='nautilus_armor')
    draw('nautilus_saddle', {'shell': ((120, 80, 52), (92, 60, 40), (120, 80, 52), (70, 46, 30)), 'root': ((120, 80, 52),) * 3 + (None,)}, geo='nautilus_saddle')
    draw('nautilus_baby', NAUTILUS, geo='nautilus_baby')
    for _v in ('wild', 'gold', 'cyan', 'blue'):   # the baby axolotl in every colour
        draw(f'axolotl_{_v}_baby', AXOLOTL[f'axolotl_{_v}'], geo='axolotl_baby')
    draw('fox_snow_baby', FOX_SNOW, geo='fox_baby')
    for _src, _dst in (('fox', 'fox_sleep'), ('fox_snow', 'fox_snow_sleep'), ('fox_baby', 'fox_sleep_baby'), ('fox_snow_baby', 'fox_snow_sleep_baby')):
        copy_texture(_src, _dst)
    draw('zombie_nautilus', ZOMBIE_NAUTILUS, geo='nautilus')
    draw('happy_ghast', HAPPY_GHAST)
    for _name, _rgb in HARNESS.items():   # the harness overlay (Java HappyGhastHarnessModel: a 16 cube over the body, UV block 0,0; goggles at 0,32): straps in the dye colour
        draw_harness(f'happy_ghast_harness_{_name}', _rgb)
    draw('hoglin', HOGLIN)
    draw('fox', FOX)
    for _n, _p in AXOLOTL.items():
        draw(_n, _p, 'axolotl')
    draw('armadillo', ARMADILLO)
    draw('wolf_armor', WOLF_ARMOR)
    wolf_armor_variants()
    draw('frog', FROG)
    draw('glow_squid', GLOW_SQUID)
    draw('allay', ALLAY)
    draw('tadpole', TADPOLE)
    draw('frog_warm', _frog((214, 150, 60), (150, 100, 40), (240, 220, 160)), 'frog')
    draw('frog_cold', _frog((120, 150, 130), (80, 110, 100), (214, 230, 214)), 'frog')
    draw('fox_snow', FOX_SNOW, 'fox')
    draw('zoglin', ZOGLIN)
    bee_variants()
    bee_baby_variants()
    desert_mobs()
    wolf_skins()
    strider_art()
    boat_chest_assets()
    trim_art()
