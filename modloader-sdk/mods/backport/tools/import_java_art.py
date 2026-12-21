#!/usr/bin/env python3
"""Copy Backport's pictures from your own Java Edition game file into scripts/art/java.lua (PRIVATE builds only).

  python3 -I tools/import_java_art.py <path to a Java Edition client .jar, e.g. 26.3> [--check]

Backport uses these real pictures when scripts/art/java.lua exists and its own drawn art otherwise. java.lua holds
Mojang's textures: it is git-ignored and must never be committed or published. Release tooling refuses a package
that contains it (look for "PRIVATE_JAVA_ART" below). Needs Pillow.
"""
import io
import sys
import zipfile
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))   # java_ref, icon3d (python -I drops the script directory)
OUT = HERE / 'scripts' / 'art' / 'java.lua'
# Mob skins, copied as PNG files into private/ (git-ignored; the packer prefers private/<path> over <path>).
ENTITY = {f'textures/{n}.png': f'entity/bee/{n}' for n in ('bee', 'bee_angry', 'bee_nectar', 'bee_angry_nectar')}
ENTITY['textures/goat.png'] = 'entity/goat/goat'
ENTITY['textures/warden.png'] = 'entity/warden/warden'
ENTITY['textures/armadillo.png'] = 'entity/armadillo/armadillo'
ENTITY['textures/wolf_armor.png'] = 'entity/equipment/wolf_body/armadillo_scute'
ENTITY['textures/wolf_armor_overlay.png'] = 'entity/equipment/wolf_body/armadillo_scute_overlay'
for _c in ('low', 'medium', 'high'):
    ENTITY[f'textures/wolf_armor_crackiness_{_c}.png'] = f'entity/wolf/wolf_armor_crackiness_{_c}'
ENTITY['textures/axolotl.png'] = 'entity/axolotl/axolotl_lucy'
for _v in ('wild', 'gold', 'cyan', 'blue'):
    ENTITY[f'textures/axolotl_{_v}.png'] = f'entity/axolotl/axolotl_{_v}'
ENTITY['textures/frog.png'] = 'entity/frog/frog_temperate'
ENTITY['textures/frog_warm.png'] = 'entity/frog/frog_warm'
ENTITY['textures/frog_cold.png'] = 'entity/frog/frog_cold'
ENTITY['textures/fox.png'] = 'entity/fox/fox'
ENTITY['textures/fox_snow.png'] = 'entity/fox/fox_snow'
ENTITY['textures/hoglin.png'] = 'entity/hoglin/hoglin'
ENTITY['textures/zoglin.png'] = 'entity/hoglin/zoglin'
ENTITY['textures/bogged.png'] = 'entity/skeleton/bogged'
ENTITY['textures/parched.png'] = 'entity/skeleton/parched'
for _c in ('', '_cold'):   # Java's strider pictures (adult and baby, warm and cold)
    ENTITY[f'textures/strider{_c}.png'] = f'entity/strider/strider{_c}'
    ENTITY[f'textures/strider{_c}_baby.png'] = f'entity/strider/strider{_c}_baby'
ENTITY['textures/boat_chest.png'] = 'entity/chest/normal'
for _n in ('sentry', 'dune', 'coast', 'wild', 'ward', 'eye', 'vex', 'tide', 'snout', 'rib', 'spire', 'wayfinder', 'shaper', 'silence', 'raiser', 'host', 'flow', 'bolt'):   # Java's trim pattern pictures (grey, tinted by the engine)
    ENTITY[f'textures/trim_{_n}.png'] = f'trims/entity/humanoid/{_n}'
    ENTITY[f'textures/trim_{_n}_leggings.png'] = f'trims/entity/humanoid_leggings/{_n}'
ENTITY['textures/piglin.png'] = 'entity/piglin/piglin'   # the piglin family had no mapping (flat stand-ins in private builds)
ENTITY['textures/piglin_baby.png'] = 'entity/piglin/piglin_baby'
ENTITY['textures/piglin_brute.png'] = 'entity/piglin/piglin_brute'
for _k in ('cold', 'warm'):   # Java 26.3's farm animal variants (adult and baby pictures)
    for _m in ('cow', 'pig', 'chicken'):
        ENTITY[f'textures/{_k}_{_m}.png'] = f'entity/{_m}/{_m}_{_k}'
        ENTITY[f'textures/{_k}_{_m}_baby.png'] = f'entity/{_m}/{_m}_{_k}_baby'
ENTITY['textures/zombified_piglin.png'] = 'entity/piglin/zombified_piglin'   # Java 26.3's own zombified piglin (the stock pigman keeps the old look)
ENTITY['textures/zombified_piglin_baby.png'] = 'entity/piglin/zombified_piglin_baby'
ENTITY['textures/breeze_wind.png'] = 'entity/breeze/breeze_wind'
ENTITY['textures/camel_husk.png'] = 'entity/camel/camel_husk'
# Java draws the sulfur cube's two layers from two pictures of one UV layout (outer box at (0,0), inner box below it); the model here is one box set, so they are laid over each other
COMPOSE = {'textures/sulfur_cube.png': ('entity/sulfur_cube/sulfur_cube_outer', 'entity/sulfur_cube/sulfur_cube_inner'),
           'textures/sulfur_cube_baby.png': ('entity/sulfur_cube/sulfur_cube_outer_small', 'entity/sulfur_cube/sulfur_cube_inner_small')}
for _n in ('pale', 'spotted', 'snowy', 'black', 'ashen', 'rusty', 'woods', 'chestnut', 'striped'):   # Java 1.20.5 wolf variants (wolf_<name>[_tame|_angry]; the pale one is the old wolf.png)
    for _s in ('', '_tame', '_angry'):
        ENTITY[f'textures/wolf_skin_{_n}{_s}.png'] = f'entity/wolf/wolf{_s}' if _n == 'pale' else f'entity/wolf/wolf_{_n}{_s}'
for _n in ('pale', 'spotted', 'snowy', 'black', 'ashen', 'rusty', 'woods', 'chestnut', 'striped'):   # Java's baby wolf pictures (BabyWolfModel: wolf_baby, wolf_<name>_baby, _tame_baby, _angry_baby)
    for _s in ('', '_tame', '_angry'):
        ENTITY[f'textures/wolf_baby_{_n}{_s}.png'] = f'entity/wolf/wolf{_s}_baby' if _n == 'pale' else f'entity/wolf/wolf_{_n}{_s}_baby'
ENTITY['textures/wolf_baby_collar.png'] = 'entity/wolf/wolf_collar_baby'
ENTITY['textures/breeze.png'] = 'entity/breeze/breeze'
ENTITY['textures/creaking.png'] = 'entity/creaking/creaking'
ENTITY['textures/sniffer.png'] = 'entity/sniffer/sniffer'
ENTITY['textures/camel.png'] = 'entity/camel/camel'
for _w in ('', '_exposed', '_weathered', '_oxidized'):
    ENTITY[f'textures/copper_golem{_w}.png'] = f'entity/copper_golem/copper_golem{_w}'
    ENTITY[f'textures/copper_golem_eyes{_w}.png'] = f'entity/copper_golem/copper_golem_eyes{_w}'
ENTITY['textures/nautilus.png'] = 'entity/nautilus/nautilus'
ENTITY['textures/zombie_nautilus.png'] = 'entity/nautilus/zombie_nautilus'
ENTITY['textures/happy_ghast.png'] = 'entity/ghast/happy_ghast'
for _n in ('bioluminescent_layer', 'heart', 'pulsating_spots_1', 'pulsating_spots_2'):   # the warden's emissive layers
    ENTITY[f'textures/warden_{_n}.png'] = f'entity/warden/warden_{_n}'
ENTITY['textures/warden_tendrils.png'] = 'entity/warden/warden'   # the tendril layer draws the tendril parts with the warden's own picture
ENTITY['textures/creaking_eyes.png'] = 'entity/creaking/creaking_eyes'
ENTITY['textures/breeze_eyes.png'] = 'entity/breeze/breeze_eyes'
ENTITY['textures/bogged_overlay.png'] = 'entity/skeleton/bogged_overlay'
# round 15: the camel, nautilus, happy ghast and every baby skin (Java's names; the own-art stand-ins carry the same file names)
for _n in ('bee_baby', 'bee_angry_baby', 'bee_nectar_baby', 'bee_angry_nectar_baby'):
    ENTITY[f'textures/{_n}.png'] = f'entity/bee/{_n}'
ENTITY['textures/camel.png'] = 'entity/camel/camel'
ENTITY['textures/camel_baby.png'] = 'entity/camel/camel_baby'
ENTITY['textures/nautilus.png'] = 'entity/nautilus/nautilus'
ENTITY['textures/zombie_nautilus.png'] = 'entity/nautilus/zombie_nautilus'
ENTITY['textures/zombie_nautilus_coral.png'] = 'entity/nautilus/zombie_nautilus_coral'
ENTITY['textures/snifflet.png'] = 'entity/sniffer/snifflet'
ENTITY['textures/nautilus_baby.png'] = 'entity/nautilus/nautilus_baby'
ENTITY['textures/nautilus_saddle.png'] = 'entity/equipment/nautilus_saddle/saddle'
for _m in ('copper', 'iron', 'gold', 'diamond', 'netherite'):
    ENTITY[f'textures/nautilus_armor_{_m}.png'] = f'entity/equipment/nautilus_body/{_m}'
ENTITY['textures/armadillo_baby.png'] = 'entity/armadillo/armadillo_baby'
ENTITY['textures/axolotl_baby.png'] = 'entity/axolotl/axolotl_lucy_baby'
for _v in ('wild', 'gold', 'cyan', 'blue'):
    ENTITY[f'textures/axolotl_{_v}_baby.png'] = f'entity/axolotl/axolotl_{_v}_baby'
for _n in ('fox_baby', 'fox_snow_baby', 'fox_sleep', 'fox_sleep_baby', 'fox_snow_sleep', 'fox_snow_sleep_baby'):
    ENTITY[f'textures/{_n}.png'] = f'entity/fox/{_n}'
ENTITY['textures/glow_squid.png'] = 'entity/squid/glow_squid'
ENTITY['textures/allay.png'] = 'entity/allay/allay'
ENTITY['textures/tadpole.png'] = 'entity/tadpole/tadpole'
ENTITY['textures/goat_baby.png'] = 'entity/goat/goat_baby'
ENTITY['textures/hoglin_baby.png'] = 'entity/hoglin/hoglin_baby'
ENTITY['textures/zoglin_baby.png'] = 'entity/hoglin/zoglin_baby'
ENTITY['textures/happy_ghast.png'] = 'entity/ghast/happy_ghast'
for _c in ('white', 'orange', 'magenta', 'light_blue', 'yellow', 'lime', 'pink', 'gray', 'light_gray', 'cyan', 'purple', 'blue', 'brown', 'green', 'red', 'black'):
    ENTITY[f'textures/happy_ghast_harness_{_c}.png'] = f'entity/equipment/happy_ghast_body/{_c}_harness'

ITEMS = {f'backport:{k}': f'item/{k}' for k in (
    'netherite_scrap', 'netherite_ingot', 'raw_copper', 'copper_ingot', 'copper_nugget', 'amethyst_shard', 'honeycomb', 'honey_bottle', 'resin_clump', 'resin_brick', 'raw_iron', 'raw_gold', 'goat_horn', 'armadillo_scute', 'glow_ink_sac', 'breeze_rod', 'wind_charge', 'mace', 'brush', 'powder_snow_bucket')}
ITEMS.update({f'backport:ominous_bottle_{n}': 'item/ominous_bottle' for n in range(1, 6)})
ITEMS['backport:sulfur_cube_bucket'] = 'item/sulfur_cube_bucket'
ITEMS['backport:blue_egg'] = 'item/blue_egg'
ITEMS['backport:brown_egg'] = 'item/brown_egg'
ITEMS['backport:crafter_slot_marker'] = 'gui/sprites/container/crafter/disabled_slot'   # a GUI picture used as an item
for _v in ('lucy', 'wild', 'gold', 'cyan', 'blue'):   # Java has one axolotl bucket picture
    ITEMS[f'backport:axolotl_bucket_{_v}'] = 'item/axolotl_bucket'
ITEMS.update({f'backport:axolotl_bucket_{n}': 'item/axolotl_bucket' for n in ('lucy', 'wild', 'gold', 'cyan', 'blue')})   # Java: one bucket picture for every axolotl
for metal in ('netherite', 'copper'):
    for tool in ('sword', 'pickaxe', 'axe', 'shovel', 'hoe'):
        ITEMS[f'backport:{metal}_{tool}'] = f'item/{metal}_{tool}'
for _m in ('wooden', 'stone', 'copper', 'iron', 'golden', 'diamond', 'netherite'):   # Java's seven spears (the 16 x 16 inventory picture; the 32 x 32 _in_hand picture is not used by the 1.95 item renderer)
    ITEMS[f'backport:{_m}_spear'] = f'item/{_m}_spear'
for metal in ('netherite', 'copper'):   # armour icons
    for piece in ('helmet', 'chestplate', 'leggings', 'boots'):
        ITEMS[f'backport:{metal}_{piece}'] = f'item/{metal}_{piece}'

# 1:1 pass (Backport is a private mod: Java's own pictures everywhere): boats, templates, stew, nautilus armour, bundles, tools and the rest of the items that were drawn stand-ins
for _w, _f in (('oak', 'oak'), ('spruce', 'spruce'), ('birch', 'birch'), ('jungle', 'jungle'), ('acacia', 'acacia'), ('dark_oak', 'dark_oak')):
    ITEMS[f'backport:{_w}_chest_boat'] = f'item/{_f}_chest_boat'
    if _w != 'oak':
        ITEMS[f'backport:{_w}_boat'] = f'item/{_f}_boat'
for _p in ('sentry', 'dune', 'coast', 'wild', 'ward', 'eye', 'vex', 'tide', 'snout', 'rib', 'spire', 'wayfinder', 'shaper', 'silence', 'raiser', 'host', 'flow', 'bolt'):
    ITEMS[f'backport:{_p}_armor_trim_smithing_template'] = f'item/{_p}_armor_trim_smithing_template'
ITEMS['backport:warped_fungus_on_a_stick'] = 'item/warped_fungus_on_a_stick'
ITEMS['backport:spyglass'] = 'item/spyglass'
ITEMS['backport:tadpole_bucket'] = 'item/tadpole_bucket'
ITEMS['backport:frogspawn'] = 'block/frogspawn'
ITEMS['backport:echo_shard'] = 'item/echo_shard'
for _d in ('pigstep', 'otherside', '5', 'relic', 'creator', 'creator_music_box', 'precipice', 'tears', 'lava_chicken', 'bounce'):   # music discs (lib/record_discs.lua)
    ITEMS[f'backport:music_disc_{_d}'] = f'item/music_disc_{_d}'
ITEMS['backport:recovery_compass'] = 'item/recovery_compass_00'
for _e in ('saturation', 'night_vision', 'fire_resistance', 'blindness', 'weakness', 'regeneration', 'jump_boost', 'poison', 'wither'):   # Java: one stew picture
    ITEMS[f'backport:suspicious_stew_{_e}'] = 'item/suspicious_stew'
for _m, _f in (('copper', 'copper'), ('iron', 'iron'), ('gold', 'golden'), ('diamond', 'diamond'), ('netherite', 'netherite')):
    ITEMS[f'backport:{_m}_nautilus_armor'] = f'item/{_f}_nautilus_armor'
ITEMS['backport:bundle'] = 'item/bundle'
for _c in ('white', 'orange', 'magenta', 'light_blue', 'yellow', 'lime', 'pink', 'gray', 'light_gray', 'cyan', 'purple', 'blue', 'brown', 'green', 'red', 'black'):
    ITEMS[f'backport:{_c}_bundle'] = f'item/{_c}_bundle'
ITEMS.update({k: 'item/sniffer_egg' for k in ('backport:sniffer_egg', 'backport:sniffer_egg_1', 'backport:sniffer_egg_2')})
ITEMS.update({k: f'3d:block/dried_ghast_hydration_{n}' for n, k in enumerate(('backport:dried_ghast', 'backport:dried_ghast_1', 'backport:dried_ghast_2', 'backport:dried_ghast_3'))})
ITEMS.update({f'backport:recovery_compass_f{n:02d}': f'item/recovery_compass_{n:02d}' for n in range(1, 32)})

# Worn armour layers (64x32, Java's equipment pictures): body and leggings.
ARMOR = {}
GUI = {'backport:gui_powder_snow_outline': 'misc/powder_snow_outline'}   # full-size screen overlays (lce.hud.register_texture / lce.hud.overlay), stored at their own size
BOARDS = {}   # sign board pictures: Java 26.3 draws signs with a block model on a 16x16 picture; the game's sign model reads a 64x32 sheet
for _w in ('crimson', 'warped', 'cherry', 'mangrove', 'bamboo', 'pale_oak', 'poplar'):
    BOARDS[f'backport:{_w}_sign_board'] = f'block/{_w}_sign'
# Java template_sign_rot_0 face uvs (in 16-unit picture space) -> the game's SignModel sheet rectangles: board cube 24x12x2 at (0,0), post 2x14x2 at (0,14)
BOARD_FACES = [   # (dst x0, y0, x1, y1), (src u0, v0, u1, v1)
    ((2, 0, 26, 2), (0, 0, 12, 1)), ((26, 0, 50, 2), (0, 14, 12, 15)),
    ((0, 2, 2, 14), (12, 8, 13, 14)), ((26, 2, 28, 14), (12, 1, 13, 7)),
    ((2, 2, 26, 14), (0, 1, 12, 7)), ((28, 2, 52, 14), (0, 8, 12, 14)),
    ((2, 14, 4, 16), (14, 15, 15, 16)), ((4, 14, 6, 16), (14, 15, 15, 16)),
    ((0, 16, 2, 30), (15, 8, 16, 15)), ((2, 16, 4, 30), (14, 0, 15, 7)),
    ((4, 16, 6, 30), (15, 0, 16, 7)), ((6, 16, 8, 30), (14, 8, 15, 15)),
]


def board_sheet(im):
    """Java's sign picture is drawn in 16-unit uv space over a picture of any multiple of 16 pixels (26.3's sign pictures are 32x32: the board
    face 12x6 units is 24x12 pixels, the game's sheet rectangle exactly). Sample at the picture's own resolution: shrinking it to 16x16 first
    loses the horizontal plank strokes and the board looks like a plain plank."""
    out = Image.new('RGBA', (64, 32), (0, 0, 0, 0))
    sw, sh = max(1, im.size[0] // 16), max(1, im.size[1] // 16)
    for (x0, y0, x1, y1), (u0, v0, u1, v1) in BOARD_FACES:
        for y in range(y0, y1):
            for x in range(x0, x1):
                sx = min(im.size[0] - 1, u0 * sw + int((x - x0 + 0.5) * (u1 - u0) * sw / (x1 - x0)))
                sy = min(im.size[1] - 1, v0 * sh + int((y - y0 + 0.5) * (v1 - v0) * sh / (y1 - y0)))
                out.putpixel((x, y), im.getpixel((sx, sy)))
    return out
for metal in ('netherite', 'copper'):
    ARMOR[f'backport:{metal}_layer_1'] = f'entity/equipment/humanoid/{metal}'
    ARMOR[f'backport:{metal}_layer_2'] = f'entity/equipment/humanoid_leggings/{metal}'

STAGES = ('', 'exposed_', 'weathered_', 'oxidized_')
TERRAIN = {}
for family in ('copper_block', 'cut_copper', 'chiseled_copper'):
    for stage, prefix in enumerate(STAGES):
        name = 'copper' if family == 'copper_block' and prefix else family   # "exposed_copper", not "exposed_copper_block"
        TERRAIN[f'backport:{family}_{stage}'] = f'block/{prefix}{name}'
for prefix in STAGES:   # copper bulbs: Java's four pictures per stage (block keys match the texture names)
    for suffix in ('', '_lit', '_powered', '_lit_powered'):
        TERRAIN[f'backport:{prefix}copper_bulb{suffix}'] = f'block/{prefix}copper_bulb{suffix}'
for k in ('copper_ore', 'tuff', 'polished_tuff', 'tuff_bricks', 'chiseled_tuff', 'chiseled_tuff_bricks',
          'ancient_debris_side', 'ancient_debris_top', 'netherite_block', 'calcite', 'smooth_basalt',
          'dripstone_block', 'amethyst_block', 'raw_copper_block', 'deepslate', 'deepslate_top', 'cobbled_deepslate',
          'basalt_side', 'basalt_top', 'polished_basalt_side', 'polished_basalt_top',
          'blackstone', 'blackstone_top', 'polished_blackstone', 'polished_blackstone_bricks', 'cracked_polished_blackstone_bricks',
          'chiseled_polished_blackstone', 'gilded_blackstone', 'crying_obsidian', 'nether_gold_ore', 'quartz_bricks',
          'cracked_nether_bricks', 'chiseled_nether_bricks', 'netherrack', 'crimson_nylium', 'crimson_nylium_side', 'warped_nylium',
          'warped_nylium_side', 'warped_wart_block', 'shroomlight', 'soul_soil', 'polished_deepslate', 'deepslate_bricks',
          'cracked_deepslate_bricks', 'deepslate_tiles', 'cracked_deepslate_tiles', 'chiseled_deepslate', 'moss_block', 'rooted_dirt',
          'mud', 'packed_mud', 'mud_bricks', 'sculk', 'reinforced_deepslate_top', 'reinforced_deepslate_side', 'honeycomb_block',
          'bee_nest_front', 'bee_nest_front_honey', 'bee_nest_side', 'bee_nest_top', 'bee_nest_bottom', 'beehive_front',
          'beehive_front_honey', 'beehive_side', 'beehive_end',
          'honey_block_top', 'honey_block_side', 'honey_block_bottom', 'target_side', 'target_top',
          'crimson_stem', 'crimson_stem_top', 'stripped_crimson_stem', 'stripped_crimson_stem_top', 'crimson_planks',
          'warped_stem', 'warped_stem_top', 'stripped_warped_stem', 'stripped_warped_stem_top', 'warped_planks',
          'crimson_trapdoor', 'warped_trapdoor'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'
# Cherry, mangrove and bamboo wood (mangrove leaves are grey in the jar: Java tints them by biome, so Backport keeps its own green)
for k in ('ochre', 'verdant', 'pearlescent'):   # froglights
    TERRAIN[f'backport:{k}_froglight_top'] = f'block/{k}_froglight_top'
    TERRAIN[f'backport:{k}_froglight_side'] = f'block/{k}_froglight_side'
for k in ('pale_moss_block', 'resin_block', 'resin_bricks', 'chiseled_resin_bricks'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'
for k in ('raw_iron_block', 'raw_gold_block', 'tinted_glass', 'lodestone_side', 'lodestone_top', 'pale_moss_carpet',
          'azalea_leaves', 'flowering_azalea_leaves', 'red_poplar_leaves', 'orange_poplar_leaves', 'yellow_poplar_leaves'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'
TERRAIN['backport:moss_carpet'] = 'block/moss_block'   # Java's moss carpet uses the moss block picture
# Plants: saplings and flowers (the cross pictures), pink petals (one picture for the 1..4 petal beds)
for k in ('cherry_sapling', 'pale_oak_sapling', 'poplar_sapling', 'cornflower', 'lily_of_the_valley', 'wither_rose', 'torchflower',
          'golden_dandelion', 'deepslate_lapis_ore', 'iron_chain', 'soul_lantern'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'
for k in ('mangrove_propagule', 'azalea_plant', 'azalea_top', 'azalea_side', 'flowering_azalea_top', 'flowering_azalea_side',
          'pitcher_crop_bottom_stage_1', 'pitcher_crop_bottom_stage_2', 'pitcher_crop_bottom_stage_3', 'pitcher_crop_bottom_stage_4'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'
for k in ('big_dripleaf_top', 'big_dripleaf_side', 'big_dripleaf_stem', 'small_dripleaf_stem_top', 'small_dripleaf_stem_bottom',
          'cave_vines', 'cave_vines_lit', 'cave_vines_plant', 'cave_vines_plant_lit', 'torchflower_crop_stage0', 'torchflower_crop_stage1'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'
for n in range(16):
    TERRAIN[f'backport:light_{n}'] = f'item/light_{n:02d}'
TERRAIN['backport:shelf_mushroom_stage0'] = 'block/shelf_mushroom_stage0'
TERRAIN['backport:shelf_mushroom_stage1'] = 'block/shelf_mushroom_stage1'
TERRAIN['backport:straw_bed_tex'] = 'block/straw_bed'
TERRAIN['backport:heavy_core'] = 'block/heavy_core'
ITEMS['backport:wolf_armor'] = 'item/wolf_armor'
for _c in ('white', 'orange', 'magenta', 'light_blue', 'yellow', 'lime', 'pink', 'gray', 'light_gray', 'cyan', 'purple', 'blue', 'brown', 'green', 'red', 'black'):
    TERRAIN[f'backport:{_c}_wool'] = f'block/{_c}_wool'
    TERRAIN[f'backport:{_c}_concrete'] = f'block/{_c}_concrete'
TERRAIN['backport:respawn_anchor_bottom'] = 'block/respawn_anchor_bottom'
TERRAIN['backport:respawn_anchor_top'] = 'block/respawn_anchor_top'
TERRAIN['backport:respawn_anchor_top_off'] = 'block/respawn_anchor_top_off'
for _n in range(5):
    TERRAIN[f'backport:respawn_anchor_side{_n}'] = f'block/respawn_anchor_side{_n}'
TERRAIN['backport:glow_lichen_face'] = 'block/glow_lichen'
TERRAIN['backport:resin_clump_face'] = 'block/resin_clump'
TERRAIN['backport:creaking_heart'] = 'block/creaking_heart'
TERRAIN['backport:creaking_heart_top'] = 'block/creaking_heart_top'
TERRAIN['backport:creaking_heart_dormant'] = 'block/creaking_heart_dormant'
TERRAIN['backport:creaking_heart_dormant_top'] = 'block/creaking_heart_top_dormant'
TERRAIN['backport:creaking_heart_awake'] = 'block/creaking_heart_awake'
TERRAIN['backport:creaking_heart_awake_top'] = 'block/creaking_heart_top_awake'
ITEMS['backport:glow_lichen'] = 'block/glow_lichen'
for k in ('torchflower_seeds', 'pitcher_pod', 'glow_berries'):
    ITEMS[f'backport:{k}'] = f'item/{k}'
TERRAIN['backport:pitcher_plant'] = 'block/pitcher_crop_bottom_stage_4'
TERRAIN['backport:pitcher_plant_top'] = 'block/pitcher_crop_top_stage_4'
for k in ('crimson_fungus', 'warped_fungus', 'crimson_roots', 'warped_roots', 'nether_sprouts', 'weeping_vines', 'weeping_vines_plant',
          'twisting_vines', 'twisting_vines_plant', 'bush', 'short_dry_grass', 'tall_dry_grass', 'firefly_bush', 'cactus_flower', 'red_shrub',
          'hanging_roots', 'spore_blossom', 'pale_hanging_moss', 'open_eyeblossom', 'closed_eyeblossom',
          'sweet_berry_bush_stage0', 'sweet_berry_bush_stage1', 'sweet_berry_bush_stage2', 'sweet_berry_bush_stage3'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'
TERRAIN['backport:bamboo'] = 'block/bamboo_stalk'
ITEMS['backport:sweet_berries'] = 'item/sweet_berries'
for _c in ('white', 'orange', 'magenta', 'light_blue', 'yellow', 'lime', 'pink', 'gray', 'light_gray', 'cyan', 'purple', 'blue', 'brown', 'green', 'red', 'black'):
    ITEMS[f'backport:{_c}_harness'] = f'item/{_c}_harness'
for n in ('', '_2', '_3', '_4'):
    TERRAIN[f'backport:wildflowers{n}'] = 'block/wildflowers'
    TERRAIN[f'backport:leaf_litter{n}'] = 'block/leaf_litter'
for n in ('', '_2', '_3', '_4'):
    TERRAIN[f'backport:pink_petals{n}'] = 'block/pink_petals'
# Sculk sensors: the top picture stands for the cube (Java draws the tendrils as a model)
for k, src in (('sculk_sensor_idle', 'sculk_sensor_top'), ('sculk_sensor_active', 'sculk_sensor_top'),
               ('calibrated_sculk_sensor_idle', 'calibrated_sculk_sensor_top'), ('calibrated_sculk_sensor_active', 'calibrated_sculk_sensor_top')):
    TERRAIN[f'backport:{k}'] = f'block/{src}'
# Doors: the item picture, and Java's bottom / top pictures for the two halves.
for wood in ('crimson', 'warped', 'copper', 'exposed_copper', 'weathered_copper', 'oxidized_copper', 'cherry', 'mangrove', 'bamboo', 'pale_oak', 'poplar'):
    ITEMS[f'backport:{wood}_door'] = f'item/{wood}_door'
    TERRAIN[f'backport:{wood}_door_lower'] = f'block/{wood}_door_bottom'
    TERRAIN[f'backport:{wood}_door_upper'] = f'block/{wood}_door_top'
for k in ('copper_trapdoor', 'exposed_copper_trapdoor', 'weathered_copper_trapdoor', 'oxidized_copper_trapdoor',
          'copper_grate', 'exposed_copper_grate', 'weathered_copper_grate', 'oxidized_copper_grate',
          'amethyst_cluster', 'large_amethyst_bud', 'medium_amethyst_bud', 'small_amethyst_bud', 'budding_amethyst',
          'iron_chain', 'soul_lantern',
          'lightning_rod', 'lightning_rod_on', 'exposed_lightning_rod', 'weathered_lightning_rod', 'oxidized_lightning_rod',
          'mangrove_leaves', 'pale_oak_leaves'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'
for _c in ('', 'white_', 'orange_', 'magenta_', 'light_blue_', 'yellow_', 'lime_', 'pink_', 'gray_', 'light_gray_', 'cyan_', 'purple_',
           'blue_', 'brown_', 'green_', 'red_', 'black_'):   # candles: Java's unlit and lit pictures
    TERRAIN[f'backport:{_c}candle'] = f'block/{_c}candle'
    TERRAIN[f'backport:{_c}candle_lit'] = f'block/{_c}candle_lit'
for _p in ('', 'exposed_', 'weathered_', 'oxidized_'):   # copper chains and lanterns
    TERRAIN[f'backport:{_p}copper_chain'] = f'block/{_p}copper_chain'
    TERRAIN[f'backport:{_p}copper_lantern'] = f'block/{_p}copper_lantern'
    TERRAIN[f'backport:{_p}copper_bars'] = f'block/{_p}copper_bars'
for _d in ('up', 'down'):   # pointed dripstone: one picture per state
    for _t in ('tip', 'tip_merge', 'frustum', 'middle', 'base'):
        TERRAIN[f'backport:pointed_dripstone_{_d}_{_t}'] = f'block/pointed_dripstone_{_d}_{_t}'
for _w in ('crimson', 'warped', 'cherry', 'mangrove', 'bamboo', 'pale_oak', 'poplar'):   # sign items
    ITEMS[f'backport:{_w}_sign'] = f'item/{_w}_sign'
TERRAIN['backport:copper_torch'] = 'block/copper_torch'
TERRAIN['backport:pot_side_plain'] = 'entity/decorated_pot/decorated_pot_side'
CROPS = {}   # (the pot's clay tiles are packed from decorated_pot_base.png below)
for _s in 'angler archer arms_up blade brewer burn danger explorer flow friend guster heart heartbreak howl miner mourner plenty prize scrape sheaf shelter skull snort'.split():
    TERRAIN[f'backport:pot_side_{_s}'] = f'entity/decorated_pot/{_s}_pottery_pattern'
for _s in 'angler archer arms_up blade brewer burn danger explorer flow friend guster heart heartbreak howl miner mourner plenty prize scrape sheaf shelter skull snort'.split():
    ITEMS[f'backport:{_s}_pottery_sherd'] = f'item/{_s}_pottery_sherd'
for _w in ('oak', 'spruce', 'birch', 'jungle', 'acacia', 'dark_oak', 'crimson', 'warped', 'cherry', 'mangrove', 'bamboo', 'pale_oak', 'poplar'):   # hanging signs
    TERRAIN[f'backport:{_w}_hanging_sign'] = f'block/{_w}_hanging_sign'
    ITEMS[f'backport:{_w}_hanging_sign_item'] = f'item/{_w}_hanging_sign'
for _w in ('oak', 'spruce', 'birch', 'jungle', 'acacia', 'dark_oak', 'crimson', 'warped', 'cherry', 'mangrove', 'bamboo', 'pale_oak', 'poplar'):   # shelves (32 x 32 sheets, scaled to 16 x 16)
    TERRAIN[f'backport:{_w}_shelf'] = f'block/{_w}_shelf'
TERRAIN['backport:powder_snow'] = 'block/powder_snow'
TERRAIN['backport:particle_glow'] = 'particle/glow'          # the mod's own particles (lib/mod_particles.lua): Java's 8 x 8 pictures, drawn on a 16 x 16 tile
TERRAIN['backport:particle_drip_fall'] = 'particle/drip_fall'
for _i in range(8):   # the dust plume's frames (Java dust_plume.json lists generic_7 .. generic_0; the engine picks `<texture>_<i>` by age)
    TERRAIN[f'backport:particle_dust_{_i}'] = f'particle/generic_{7 - _i}'
for _p in ('side', 'inner', 'top', 'bottom'):
    TERRAIN[f'backport:powder_snow_cauldron_{_p}'] = f'block/cauldron_{_p}'
TERRAIN['backport:potent_sulfur'] = 'block/potent_sulfur'
for _d in ('up', 'down'):
    for _t in ('tip', 'tip_merge', 'frustum', 'middle', 'base'):
        TERRAIN[f'backport:sulfur_spike_{_d}_{_t}'] = f'block/sulfur_spike_{_d}_{_t}'
TERRAIN['backport:soul_torch'] = 'block/soul_torch'
for _d in range(4):
    TERRAIN[f'backport:suspicious_sand_{_d}'] = f'block/suspicious_sand_{_d}'
    TERRAIN[f'backport:suspicious_gravel_{_d}'] = f'block/suspicious_gravel_{_d}'
TERRAIN['backport:soul_fire'] = 'block/soul_fire_0'
for _k in ('side', 'top', 'empty', 'occupied'):
    TERRAIN[f'backport:chiseled_bookshelf_{_k}'] = f'block/chiseled_bookshelf_{_k}'
for _k in ('cake_top', 'cake_side', 'cake_bottom'):
    TERRAIN[f'backport:{_k}'] = f'block/{_k}'
# Java tints some pictures in the game (grey in the jar): the fixed colour it multiplies by.
TINT = {'backport:mangrove_leaves': 0x92C648,
        # Java colours leaf litter by the dry foliage colormap, which the game has no colour source for: the plains colour is baked in (grass:
        # bush, petals and wildflowers take the game's own grass BlockColor through the model's tint)
        'backport:icon_bush': 0x7CBD6B}   # items/bush.json tints the item with the grass colormap at temperature 0.5, downfall 1.0
TERRAIN.update({'backport:crafter_top': 'block/crafter_top', 'backport:crafter_bottom': 'block/crafter_bottom', 'backport:crafter_side': 'block/crafter_east', 'backport:crafter_front': 'block/crafter_north', 'backport:crafter_front_on': 'block/crafter_north_crafting'})
TERRAIN.update({'backport:sculk_sensor_idle': 'block/sculk_sensor_side', 'backport:sculk_sensor_active': 'block/sculk_sensor_side',
                'backport:calibrated_sculk_sensor_idle': 'block/calibrated_sculk_sensor_input_side',
                'backport:calibrated_sculk_sensor_active': 'block/calibrated_sculk_sensor_input_side',
                'backport:iron_chain': 'block/iron_chain', 'backport:soul_lantern': 'block/soul_lantern'})
for k in ('coal', 'copper', 'iron', 'gold', 'redstone', 'emerald', 'diamond'):
    TERRAIN[f'backport:deepslate_{k}_ore'] = f'block/deepslate_{k}_ore'
for m in ('cinnabar', 'sulfur'):
    for k in (m, f'polished_{m}', f'{m}_bricks', f'chiseled_{m}'):
        TERRAIN[f'backport:{k}'] = f'block/{k}'
for wood in ('cherry', 'mangrove', 'pale_oak', 'poplar'):
    for k in (f'{wood}_log', f'{wood}_log_top', f'stripped_{wood}_log', f'stripped_{wood}_log_top', f'{wood}_planks', f'{wood}_trapdoor'):
        TERRAIN[f'backport:{k}'] = f'block/{k}'
for k in ('cherry_leaves', 'mangrove_roots_top', 'mangrove_roots_side', 'muddy_mangrove_roots_top', 'muddy_mangrove_roots_side',
          'bamboo_block', 'bamboo_block_top', 'stripped_bamboo_block', 'stripped_bamboo_block_top', 'bamboo_planks', 'bamboo_mosaic',
          'bamboo_trapdoor'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'

# Lightning rods (Java's textures: the plain and the three oxidised ones; the powered picture is shared), sculk sensors, catalyst,
# shrieker and vein. The sculk sensor tendrils are animated strips: the first frame is kept.
for prefix in STAGES:
    TERRAIN[f'backport:{prefix}lightning_rod'] = f'block/{prefix}lightning_rod'
TERRAIN['backport:lightning_rod_on'] = 'block/lightning_rod_on'
ITEMS['backport:trial_key'] = 'item/trial_key'
ITEMS['backport:ominous_trial_key'] = 'item/ominous_trial_key'
for om in ('', '_ominous'):   # trial spawner and vault pictures (animated strips keep the first frame)
    for k in ('trial_spawner_side_inactive', 'trial_spawner_side_active', 'trial_spawner_top_inactive', 'trial_spawner_top_active',
              'trial_spawner_top_ejecting_reward', 'vault_top', 'vault_bottom', 'vault_side_off', 'vault_side_on', 'vault_front_off',
              'vault_front_on', 'vault_front_ejecting', 'vault_top_ejecting'):
        TERRAIN[f'backport:{k}{om}'] = f'block/{k}{om}'
TERRAIN['backport:trial_spawner_bottom'] = 'block/trial_spawner_bottom'
for k in ('sculk_sensor_top', 'sculk_sensor_bottom', 'sculk_sensor_side', 'sculk_sensor_tendril_inactive', 'sculk_sensor_tendril_active',
          'calibrated_sculk_sensor_top', 'calibrated_sculk_sensor_input_side', 'calibrated_sculk_sensor_amethyst',
          'sculk_catalyst_top', 'sculk_catalyst_side', 'sculk_catalyst_bottom', 'sculk_catalyst_top_bloom', 'sculk_catalyst_side_bloom',
          'sculk_shrieker_top', 'sculk_shrieker_side', 'sculk_shrieker_bottom', 'sculk_shrieker_inner_top',
          'sculk_shrieker_can_summon_inner_top', 'sculk_vein'):
    TERRAIN[f'backport:{k}'] = f'block/{k}'


# Pictures of the Java models in scripts/lib/java_models.lua (tools/gen_java_models.py writes the list): key -> Java picture path
import json as _json
TERRAIN.update(_json.loads((HERE / 'tools' / 'java_textures.json').read_text())) if (HERE / 'tools' / 'java_textures.json').exists() else None
for _k, _v in list(TERRAIN.items()):
    if _v.startswith(('block/', 'item/', 'entity/', 'particle/', '3d:', 'colormap/')):
        continue
    TERRAIN[_k] = 'block/' + _v


def strip_frames(jar, entry, names):
    """An animated terrain picture: (rgba of every frame in play order expanded to one uniform frame time, ticks per frame), else None.
    Java's .png.mcmeta lists frames (index or {index, time}) with a default frametime; the game's atlas tick plays equal-length frames, so
    unequal times are expanded (a frame shown for n units appears n times). interpolate is not drawn by 1.95's tick."""
    import json
    from math import gcd
    meta = entry + '.mcmeta'
    im = Image.open(io.BytesIO(jar.read(entry))).convert('RGBA')
    w, h = im.size
    if w == h or meta not in names:
        return None
    anim = json.loads(jar.read(meta)).get('animation', {})
    nframes = h // w
    default = int(anim.get('frametime', 1))
    seq = []
    for f in anim.get('frames') or range(nframes):
        seq.append((f['index'], f.get('time', default)) if isinstance(f, dict) else (f, default))
    unit = 0
    for _, t in seq:
        unit = gcd(unit, t)
    total = sum(t // unit for _, t in seq)
    while total > 64:   # the strip is capped at 64 frames: coarsen the time unit
        unit += 1
        total = sum(max(1, round(t / unit)) for _, t in seq)
    if anim.get('interpolate'):
        # Java blends each frame into the next one (a shader mix by subFrame / time): the strip carries the blended frames, one per time unit,
        # the unit coarsened until the strip fits 64 frames
        def pic(i):
            f = im.crop((0, i * w, w, i * w + w))
            return (f.resize((16, 16), Image.NEAREST) if w != 16 else f).tobytes()
        unit = max(1, -(-sum(t for _, t in seq) // 64))
        while True:
            out = bytearray()
            for n, (idx, t) in enumerate(seq):
                a, b = pic(idx), pic(seq[(n + 1) % len(seq)][0])
                steps = max(1, round(t / unit))
                for k in range(steps):
                    f = k / steps
                    out += bytes(int(round(a[i] * (1 - f) + b[i] * f)) for i in range(1024))
            if len(out) <= 64 * 1024:   # rounding every frame up can overshoot 64: coarsen the unit again
                break
            unit += 1
        return bytes(out), min(unit, 255)   # the SDK's frametime field is one byte (Java's prismarine runs 300)
    out = bytearray()
    for idx, t in seq:
        frame = im.crop((0, idx * w, w, idx * w + w))
        if w != 16:
            frame = frame.resize((16, 16), Image.NEAREST)
        out += frame.tobytes() * max(1, round(t / unit))
    return bytes(out), min(unit, 255)   # the SDK's frametime field is one byte (Java's prismarine runs 300)


def dry_colormap(jar, names):
    """Java's dry_foliage.png (256x256) averaged to 128x128 and laid out as 64 frames of 16x16 (frame f = block (f % 8, f / 8)): the colour
    table the engine's leaf litter tint reads (model195.cpp dry_colour)."""
    im = Image.open(io.BytesIO(jar.read('assets/minecraft/textures/colormap/dry_foliage.png'))).convert('RGBA')
    small = im.resize((128, 128), Image.BOX)
    out = bytearray()
    for f in range(64):
        bx, by = f % 8, f // 8
        out += small.crop((bx * 16, by * 16, bx * 16 + 16, by * 16 + 16)).tobytes()
    return bytes(out)


def rgba16(data):
    im = Image.open(io.BytesIO(data)).convert('RGBA')
    w, h = im.size
    if (w, h) == (18, 18):   # a GUI sprite with a one pixel frame (the crafter's disabled slot): the inner 16x16
        im = im.crop((1, 1, 17, 17))
        w, h = im.size
    if w != h:           # animated strips: keep the first frame
        im = im.crop((0, 0, w, w))
    if im.size != (16, 16):
        im = im.resize((16, 16), Image.NEAREST)
    return im.tobytes()


# Keep the generated modules ASCII and text-only. Hex escapes are fixed-width,
# so a following literal hex digit cannot extend an escape.
_LUA_SHORT_ESCAPE = {7: r'\a', 8: r'\b', 9: r'\t', 10: r'\n', 11: r'\v', 12: r'\f', 13: r'\r',
                     34: r'\"', 92: r'\\'}
_LUA_RGBA_BYTE = tuple(_LUA_SHORT_ESCAPE.get(b, chr(b) if 32 <= b < 127 else f'\\x{b:02x}') for b in range(256))


def lua_rgba_literal(data):
    return '"' + ''.join(_LUA_RGBA_BYTE[b] for b in data) + '"'


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    jar = zipfile.ZipFile(sys.argv[1])
    from java_ref import Jar
    jar3d = Jar(sys.argv[1])
    names = set(jar.namelist())
    version = ''
    if 'version.json' in names:
        import json
        version = json.loads(jar.read('version.json')).get('name', '')
    for dest, path in ENTITY.items():   # mob skins first: they never depend on any other picture being present
        out = HERE / 'private' / dest
        out.parent.mkdir(parents=True, exist_ok=True)
        Image.open(io.BytesIO(jar.read(f'assets/minecraft/textures/{path}.png'))).convert('RGBA').save(out)   # 8-bit RGBA for 1.95
    for dest, (a, b) in COMPOSE.items():
        out = HERE / 'private' / dest
        out.parent.mkdir(parents=True, exist_ok=True)
        ims = [Image.open(io.BytesIO(jar.read(f'assets/minecraft/textures/{n}.png'))).convert('RGBA') for n in (a, b)]
        Image.alpha_composite(ims[0], ims[1]).save(out)
    rows, missing = [], []
    frametimes = {}   # key -> ticks per frame of an animated strip
    for key, path in sorted({**ITEMS, **TERRAIN}.items()):
        if path.startswith('3d:'):   # the inventory icon of a Java block-model item, rendered from the model (tools/icon3d.py)
            import icon3d
            from java_ref import Jar
            data = icon3d.render(jar3d, path[3:])
            rows.append(f'  ["{key}"] = "' + ''.join(f'\\x{b:02x}' for b in data) + '",')
            continue
        entry = f'assets/minecraft/textures/{path}.png'
        if entry not in names:
            missing.append(f'{key} ({entry})')
            continue
        if path.startswith('colormap/'):
            rows.append(f'  ["{key}"] = "' + ''.join(f'\\x{b:02x}' for b in dry_colormap(jar, names)) + '",')
            frametimes[key] = 1
            continue
        if key in CROPS:
            _im = Image.open(io.BytesIO(jar.read(entry))).convert('RGBA').crop(CROPS[key]).resize((16, 16), Image.NEAREST)
            _b = io.BytesIO(); _im.save(_b, 'PNG'); data = rgba16(_b.getvalue())
        else:
            data = rgba16(jar.read(entry))
        assert len(data) == 1024
        strip = strip_frames(jar, entry, names) if key in TERRAIN else None
        if strip:
            data = strip[0]
            frametimes[key] = strip[1]
        tint = TINT.get(key)
        if tint:   # FoliageColor-style multiply, as the game's colour handler does
            tr, tg, tb = (tint >> 16) & 255, (tint >> 8) & 255, tint & 255
            px = bytearray(data)
            for i in range(0, len(px), 4):
                px[i] = px[i] * tr // 255; px[i + 1] = px[i + 1] * tg // 255; px[i + 2] = px[i + 2] * tb // 255
            data = bytes(px)
        rows.append(f'  ["{key}"] = {lua_rgba_literal(data)},')
    # Copper golem statue: the face rectangles of Java's 64 x 64 golem skins packed into 16 x 16 terrain tiles (tools/data/golem_atlas_26_3.json, made by
    # tools/gen_golem_statue_models.py; the model's uvs point into these tiles)
    atlas_file = HERE.parent.parent / 'tools' / 'data' / 'golem_atlas_26_3.json'
    if atlas_file.exists():
        import json as _j
        atlas = _j.loads(atlas_file.read_text())
        for stage, (prefix, skin) in enumerate((('', 'copper_golem'), ('exposed_', 'copper_golem_exposed'), ('weathered_', 'copper_golem_weathered'), ('oxidized_', 'copper_golem_oxidized'))):
            entry = f'assets/minecraft/textures/entity/copper_golem/{skin}.png'
            if entry not in names:
                missing.append(f'copper golem statue tiles of {skin} ({entry})')
                continue
            im = Image.open(io.BytesIO(jar.read(entry))).convert('RGBA')
            for t in range(atlas['tiles']):
                tile = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
                for r in atlas['rects']:
                    if r['tile'] == t:
                        tile.paste(im.crop(tuple(r['src'])), tuple(r['dst']))
                rows.append(f'  ["backport:{prefix}copper_golem_statue_t{t}"] = {lua_rgba_literal(tile.tobytes())},')
                if t == 0:   # the statue's block / item picture (the face the model's first tile shows)
                    rows.append(f'  ["backport:{prefix}copper_golem_statue"] = {lua_rgba_literal(tile.tobytes())},')
    # Decorated pot: Java draws the pot's base (top and bottom plane, neck, rim) from entity/decorated_pot/decorated_pot_base.png (32 x 32). The exact
    # pixel regions are packed 1:1 (no scaling) into three 16 x 16 tiles; the model's uvs point at them. Regions follow ModelPart.Cube's layout
    # (DecoratedPotRenderer.createBaseLayer: neck texOffs 0,0 8x3x8, rim texOffs 0,5 6x1x6, both turned by pi about X, so a face of the box that is
    # "north" in the model is the pot's SOUTH face, and the other way round; planes texOffs -14,13 14x0x14, their upper face = the second region).
    entry = 'assets/minecraft/textures/entity/decorated_pot/decorated_pot_base.png'
    if entry not in names:
        missing.append(f'decorated pot base ({entry})')
    else:
        im = Image.open(io.BytesIO(jar.read(entry))).convert('RGBA')
        def _pot_tile(parts):
            tile = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
            for src, dst in parts:
                tile.paste(im.crop(src), dst)
            return tile
        tiles = {
            'backport:pot_clay': _pot_tile([((14, 13, 28, 27), (1, 1))]),                      # the top plane (bottom plane: the same pixels)
            'backport:pot_neck': _pot_tile([((8, 0, 16, 8), (0, 0)), ((16, 0, 24, 8), (8, 0)),   # top, bottom
                                            ((0, 8, 8, 11), (0, 8)), ((8, 8, 16, 11), (8, 8)),   # west, model-north (pot south)
                                            ((16, 8, 24, 11), (0, 11)), ((24, 8, 32, 11), (8, 11))]),   # east, model-south (pot north)
            'backport:pot_rim': _pot_tile([((6, 5, 12, 11), (0, 0)), ((12, 5, 18, 11), (6, 0)),
                                           ((0, 11, 6, 12), (0, 6)), ((6, 11, 12, 12), (6, 6)),
                                           ((12, 11, 18, 12), (0, 7)), ((18, 11, 24, 12), (6, 7))]),
        }
        for _k, _t in tiles.items():
            rows.append(f'  ["{_k}"] = {lua_rgba_literal(_t.tobytes())},')
    # Copper chest: the block draws its chest sheet's lid and body fronts and the lid top as 16 x 16 faces (Java draws the chest from entity/chest/copper*.png)
    for prefix, sheet in (('', 'copper'), ('exposed_', 'copper_exposed'), ('weathered_', 'copper_weathered'), ('oxidized_', 'copper_oxidized')):
        entry = f'assets/minecraft/textures/entity/chest/{sheet}.png'
        if entry not in names:
            missing.append(f'copper chest {sheet} ({entry})')
            continue
        im = Image.open(io.BytesIO(jar.read(entry))).convert('RGBA')
        top = im.crop((14, 0, 28, 14)).resize((16, 16), Image.NEAREST)
        side = Image.new('RGBA', (14, 15), (0, 0, 0, 0))
        side.paste(im.crop((14, 14, 28, 19)), (0, 0))    # the lid's front
        side.paste(im.crop((14, 33, 28, 43)), (0, 5))    # the body's front
        side = side.resize((16, 16), Image.NEAREST)
        rows.append(f'  ["backport:{prefix}copper_chest_top"] = {lua_rgba_literal(top.tobytes())},')
        rows.append(f'  ["backport:{prefix}copper_chest_side"] = {lua_rgba_literal(side.tobytes())},')
    for key, path in sorted(ARMOR.items()):
        entry = f'assets/minecraft/textures/{path}.png'
        if entry not in names:
            missing.append(f'{key} ({entry})')
            continue
        im = Image.open(io.BytesIO(jar.read(entry))).convert('RGBA')
        if im.size != (64, 32):
            im = im.resize((64, 32), Image.NEAREST)
        data = im.tobytes()
        assert len(data) == 8192
        rows.append(f'  ["{key}"] = {lua_rgba_literal(data)},')
    guisizes = {}
    for key, path in sorted(GUI.items()):
        entry = f'assets/minecraft/textures/{path}.png'
        if entry not in names:
            missing.append(f'{key} ({entry})')
            continue
        im = Image.open(io.BytesIO(jar.read(entry))).convert('RGBA')
        assert im.size[0] <= 4096 and im.size[1] <= 4096
        guisizes[key] = im.size
        rows.append(f'  ["{key}"] = {lua_rgba_literal(im.tobytes())},')
    rows.append('  ["__guisize"] = {' + ', '.join(f'["{k}"] = {{{w}, {h}}}' for k, (w, h) in sorted(guisizes.items())) + '},')
    for key, path in sorted(BOARDS.items()):
        entry = f'assets/minecraft/textures/{path}.png'
        if entry not in names:
            missing.append(f'{key} ({entry})')
            continue
        im = Image.open(io.BytesIO(jar.read(entry))).convert('RGBA')
        data = board_sheet(im).tobytes()
        assert len(data) == 8192
        rows.append(f'  ["{key}"] = {lua_rgba_literal(data)},')
    rows.append('  ["__frametime"] = {' + ', '.join(f'["{k}"] = {v}' for k, v in sorted(frametimes.items())) + '},')
    if missing:   # report, but never let one missing picture leave every other block on the drawn fallback art
        print("WARNING not in this game file (these keep Backport's own art):\n  " + "\n  ".join(missing), file=sys.stderr)
    if '--check' in sys.argv:
        print(f'{len(rows)} pictures found in Java Edition {version or "(unknown version)"}')
        return
    # Split into parts below 512 KiB each (older loaders refuse a script over 1 MiB); java.lua merges them.
    head = ('-- PRIVATE_JAVA_ART: Mojang textures copied from your own Java Edition ' + (version or '') + ' game file by\n'
            '-- tools/import_java_art.py. Git-ignored. Never commit or publish this file or a package that contains it.\n')
    for old in OUT.parent.glob('java_*.lua'):
        old.unlink()
    parts, cur, size = [], [], 0
    for r in rows:
        if cur and size + len(r) > (512 << 10):
            parts.append(cur); cur, size = [], 0
        cur.append(r); size += len(r) + 1
    if cur:
        parts.append(cur)
    for i, part in enumerate(parts, 1):
        (OUT.parent / f'java_{i}.lua').write_text(head + 'return {\n' + '\n'.join(part) + '\n}\n', encoding='ascii')
    OUT.write_text(head + 'local all = {}\nfor i = 1, ' + str(len(parts)) + ' do\n  for k, v in pairs(require("art.java_" .. i)) do all[k] = v end\nend\nreturn all\n',
                   encoding='ascii')
    print(f'{len(rows)} pictures from Java Edition {version or "(unknown version)"} -> {OUT}')


if __name__ == '__main__':
    main()
