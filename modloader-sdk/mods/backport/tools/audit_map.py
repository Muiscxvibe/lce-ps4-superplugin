"""Which Java Edition block each Backport block stands for (by registry key), and which Java state it shows."""
import re

COLORS = ('white', 'orange', 'magenta', 'light_blue', 'yellow', 'lime', 'pink', 'gray', 'light_gray', 'cyan', 'purple', 'blue',
          'brown', 'green', 'red', 'black')

# keys whose Java name differs from the registry key (after the backport: prefix)
SPECIAL = {
    'pitcher_plant_top': 'pitcher_plant', 'small_dripleaf_stem_bottom': 'small_dripleaf', 'small_dripleaf_stem_top': 'small_dripleaf',
    'copper': 'copper_block', 'tuff': 'tuff', 'bamboo': 'bamboo', 'bamboo_block': 'bamboo_block',
    'iron_chain': 'iron_chain', 'moss_carpet': 'moss_carpet', 'straw_bed_head': 'straw_bed',
    'tuff_stairs_base': 'tuff', 'polished_tuff_stairs_base': 'polished_tuff', 'tuff_bricks_stairs_base': 'tuff_bricks',
}


def java_name(key):
    """(java block name, note) for a registry key like 'backport:crimson_door_block'."""
    k = key.split(':', 1)[1]
    if re.match(r'^lit_candles_\d(_b)?$', k):
        return 'candle'
    m = re.match(r'^(glow_lichen|sculk_vein)_\d$', k)
    if m:
        return m.group(1)
    m = re.match(r'^respawn_anchor_\d$', k)
    if m:
        return 'respawn_anchor'
    m = re.match(r'^(.*(?:wool|concrete))_stairs_base$', k)
    if m:
        return m.group(1)
    if k in ('creaking_heart_dormant', 'creaking_heart_awake', 'creaking_heart_natural_dormant', 'creaking_heart_natural_awake'):
        return 'creaking_heart'
    if re.match(r'^resin_clump_film_\d$', k):
        return 'resin_clump'
    if re.match(r'^candle_cake(_lit)?(_b)?$', k):
        return 'candle_cake'
    k0 = k
    k = re.sub(r'^waxed_', '', k)
    if k in SPECIAL:
        return SPECIAL[k]
    m = re.match(r'^cut_copper_stairs_base_(\d)$', k)
    if m:
        return ('cut_copper', 'exposed_cut_copper', 'weathered_cut_copper', 'oxidized_cut_copper')[int(m.group(1))]
    k = re.sub(r'_hanging_sign_attached_block$', '_hanging_sign', k)   # attached = true half (lib/hanging_signs.lua)
    k = re.sub(r'^(sniffer_egg|dried_ghast)_\d$', lambda m: m.group(1), k)
    k = re.sub(r'_wall_hanging_sign_block$', '_wall_hanging_sign', k)
    k = re.sub(r'_wall_sign_block$', '_wall_sign', k)
    k = re.sub(r'_sign_block$', '_sign', k)
    k = re.sub(r'_door_block$', '_door', k)
    k = re.sub(r'_natural$', '', k)
    k = re.sub(r'_stage_?\d$', '', k) if re.match(r'.*(sapling|propagule)_stage1$', k) else k
    k = re.sub(r'^chiseled_bookshelf_\d_\d$', 'chiseled_bookshelf', k)
    k = re.sub(r'^(glow_lichen|sculk_vein)_\d+$', lambda m: m.group(1), k)
    k = re.sub(r'^(bee_nest|beehive)_honey_\d$', lambda m: m.group(1), k)
    k = re.sub(r'^target_power_\d+$', 'target', k)
    k = re.sub(r'^light_\d+$', 'light', k)
    k = re.sub(r'^(pink_petals|wildflowers|leaf_litter)_\d$', lambda m: m.group(1), k)
    k = re.sub(r'^(copper_bulb|exposed_copper_bulb|weathered_copper_bulb|oxidized_copper_bulb)(_powered|_lit|_lit_powered)$', lambda m: m.group(1), k)
    k = re.sub(r'^((?:exposed_|weathered_|oxidized_)?lightning_rod)_on$', lambda m: m.group(1), k)
    k = re.sub(r'^((?:(?:' + '|'.join(COLORS) + r')_)?candle)(_[234])?(_lit)?$', lambda m: m.group(1), k)
    k = re.sub(r'^((?:(?:' + '|'.join(COLORS) + r')_)?candle_cake)(_lit)?$', lambda m: m.group(1), k)
    k = re.sub(r'^(calibrated_sculk_sensor|sculk_sensor)(_east|_south|_west)?(_cooldown|_active_\d+)?$', lambda m: m.group(1), k)
    k = re.sub(r'^(sculk_shrieker)(_can_summon)?(_shrieking)?$', lambda m: m.group(1), k)
    k = re.sub(r'^(sculk_catalyst)_bloom$', lambda m: m.group(1), k)
    k = re.sub(r'^(big_dripleaf)_(unstable|partial|full)$', lambda m: m.group(1), k)
    k = re.sub(r'^(cave_vines)(_plant)?(_lit)?$', lambda m: m.group(1) + (m.group(2) or ''), k)
    k = re.sub(r'^sweet_berry_bush_stage\d$', 'sweet_berry_bush', k)
    k = re.sub(r'^(pitcher_crop)_bottom_stage_\d$', r'\1', k)
    k = re.sub(r'^torchflower_crop_stage\d$', 'torchflower_crop', k)
    k = re.sub(r'^shelf_mushroom_\d_(north|east|south|west)$', 'shelf_mushroom', k)
    k = re.sub(r'^(trial_spawner)_.*$', r'\1', k)
    k = re.sub(r'^(vault)_.*$', r'\1', k)
    return k


FACES = ('down', 'up', 'north', 'south', 'west', 'east')


def colour_candle(idx):
    """Colour index 0 = plain candle .. 16 = black -> Java name prefix."""
    return '' if idx == 0 else COLORS[idx - 1] + '_'


def constraint(key, variant):
    """(java block name, required state properties or None) for a mod block and its data value (None = unvaried)."""
    k = key.split(':', 1)[1]
    v = variant if isinstance(variant, int) else 0
    m = re.match(r'^lit_candles_(\d)(_b)?$', k)
    if m:
        return colour_candle((16 if m.group(2) else 0) + v) + 'candle', {'candles': m.group(1), 'lit': 'true'}
    m = re.match(r'^((?:(?:' + '|'.join(COLORS) + r')_)?candle)$', k)
    if m and variant is not None:
        return m.group(1), {'candles': str(v + 1), 'lit': 'false'}
    m = re.match(r'^candle_cake(_lit)?(_b)?$', k)
    if m:
        return colour_candle((16 if m.group(2) else 0) + v) + 'candle_cake', {'lit': 'true' if m.group(1) else 'false'}
    m = re.match(r'^(glow_lichen|sculk_vein|resin_clump_film)_(\d)$', k)
    if m:
        mask = int(m.group(2)) * 16 + v
        name = 'resin_clump' if m.group(1) == 'resin_clump_film' else m.group(1)
        return name, {f: 'true' if mask >> i & 1 else 'false' for i, f in enumerate(FACES)}
    if k == 'copper' and variant is not None:
        fam = ('copper_block', 'cut_copper', 'chiseled_copper')[v // 4]
        stage = ('', 'exposed_', 'weathered_', 'oxidized_')[v % 4]
        return (stage + 'copper' if fam == 'copper_block' and stage else stage + fam), None
    if k == 'tuff' and variant is not None:
        return ('tuff', 'polished_tuff', 'tuff_bricks', 'chiseled_tuff', 'chiseled_tuff_bricks')[v], None
    if k == 'pale_moss_carpet':
        return k, {'bottom': 'true', 'north': 'none', 'south': 'none', 'east': 'none', 'west': 'none'}
    m = re.match(r'^(.*_wall_hanging_sign)_block$', k)
    if m and variant is not None:   # stock wall-sign data 2 north, 3 south, 4 west, 5 east (0 / 1 draw south)
        return m.group(1), {'facing': {2: 'north', 4: 'west', 5: 'east'}.get(v, 'south')}
    m = re.match(r'^(.*_hanging_sign)(_attached)?_block$', k)
    if m and variant is not None:   # data d shows Java rotation (d + 8) & 15 (lib/hanging_signs.lua)
        return m.group(1), {'attached': 'true' if m.group(2) else 'false', 'rotation': str((v + 8) & 15)}
    if k == 'powder_snow_cauldron' and variant is not None:
        return k, {'level': str(v + 1)}
    m = re.match(r'^sniffer_egg(?:_(\d))?$', k)
    if m:
        return 'sniffer_egg', {'hatch': m.group(1) or '0'}
    m = re.match(r'^dried_ghast(?:_(\d))?$', k)
    if m:
        return 'dried_ghast', {'facing': 'north', 'hydration': m.group(1) or '0'}
    m = re.match(r'^light_(\d+)$', k)
    if m:
        return 'light', {'level': m.group(1)}
    F4 = ('north', 'east', 'south', 'west')
    if k == 'soul_fire' and variant is not None:
        return 'soul_fire', {'variant': str(v)}
    if k in ('sculk_catalyst', 'sculk_catalyst_bloom'):
        return 'sculk_catalyst', {'bloom': 'true' if k.endswith('bloom') else 'false'}
    m = re.match(r'^chiseled_bookshelf_(\d)_(\d)$', k)
    if m and variant is not None:
        occ = int(m.group(2)) * 16 + v
        want = {'facing': F4[int(m.group(1))]}
        for i in range(6):
            want[f'slot_{i}_occupied'] = 'true' if occ >> i & 1 else 'false'
        return 'chiseled_bookshelf', want
    m = re.match(r'^(pink_petals|wildflowers|leaf_litter)(?:_(\d))?$', k)
    if m and variant is not None:
        prop = {'pink_petals': 'flower_amount', 'wildflowers': 'flower_amount', 'leaf_litter': 'segment_amount'}[m.group(1)]
        return m.group(1), {'facing': F4[v & 3], prop: m.group(2) or '1'}
    m = re.match(r'^big_dripleaf(?:_(unstable|partial|full))?$', k)
    if m and variant is not None:
        return 'big_dripleaf', {'facing': F4[v & 3], 'tilt': m.group(1) or 'none'}
    if k == 'big_dripleaf_stem' and variant is not None:
        return k, {'facing': F4[v & 3]}
    m = re.match(r'^small_dripleaf_stem_(bottom|top)$', k)
    if m and variant is not None:
        return 'small_dripleaf', {'facing': F4[v & 3], 'half': 'lower' if m.group(1) == 'bottom' else 'upper'}
    m = re.match(r'^straw_bed(_head)?$', k)
    if m and variant is not None:
        return 'straw_bed', {'facing': F4[v & 3], 'part': 'head' if m.group(1) else 'foot'}
    m = re.match(r'^vault_(inactive|active|unlocking|ejecting)(_ominous)?$', k)
    if m and variant is not None:
        return 'vault', {'facing': F4[v & 3], 'ominous': 'true' if m.group(2) else 'false', 'vault_state': m.group(1)}
    m = re.match(r'^respawn_anchor(?:_(\d))?$', k)
    if m:
        return 'respawn_anchor', {'charges': m.group(1) or '0'}
    m = re.match(r'^creaking_heart_(?:natural_)?(dormant|awake)$', k)
    if m:
        return 'creaking_heart', {'creaking_heart_state': m.group(1), 'axis': 'y'}
    m = re.match(r'^(calibrated_)?sculk_sensor(_east|_south|_west)?(_cooldown|_active_\d+)?$', k)
    if m:
        want = {'sculk_sensor_phase': 'inactive' if not m.group(3) else ('cooldown' if m.group(3) == '_cooldown' else 'active')}
        if m.group(1):
            want['facing'] = (m.group(2) or '_north')[1:]
        return ('calibrated_' if m.group(1) else '') + 'sculk_sensor', want
    m = re.match(r'^(small_|medium_|large_)?amethyst_(cluster|bud)$', k)
    if m and variant is not None:
        return k, {'facing': FACES[v]}
    return java_name(key), None
