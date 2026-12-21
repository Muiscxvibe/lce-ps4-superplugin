#!/usr/bin/env python3
"""Writes scripts/lib/sulfur_cube_data.lua from Java 26.3's own data (client jar): the twelve sulfur cube archetypes
(data/minecraft/sulfur_cube_archetype/*.json), the item tags that pick them (tags/item/sulfur_cube_archetype/*.json,
sulfur_cube_swallowable, sulfur_cube_food) expanded to item names, the damage types a cube holding a block shrugs off
(tags/damage_type/sulfur_cube_with_block_immune_to.json) and the hot contact damage type.

    cd modloader-sdk
    build/host/backport/lua54 mods/backport/tools/dump_registry.lua mods/backport tools/data/vanilla_195.json > reg.json
    python3 -I mods/backport/tools/gen_sulfur_cube.py <jar> reg.json mods/backport/scripts/lib/sulfur_cube_data.lua

Java item names are mapped to what 1.95 + Backport hold: "<key>|<aux>" ("minecraft:wool|3"). A Java item with no 1.95 / Backport
item is listed in `unmapped` (it cannot be swallowed here until the item exists); the run prints how many.
"""
import json
import re
import sys
import zipfile

jar, regf, out = sys.argv[1:4]
z = zipfile.ZipFile(jar)
reg = json.load(open(regf))
backport_keys = {b['key'] for b in reg['blocks']} | {i['key'] for i in reg['items']}

COLORS = ['white', 'orange', 'magenta', 'light_blue', 'yellow', 'lime', 'pink', 'gray', 'light_gray', 'cyan', 'purple', 'blue', 'brown', 'green', 'red', 'black']
SILVER = {'light_gray': 'silver'}   # 1.95 names the colour silver in item names


def j(path):
    return json.loads(z.read(path))


def tag_items(name, seen=None):
    """Expand an item tag (no '#') to item names, following nested tags."""
    seen = seen if seen is not None else set()
    if name in seen:
        return []
    seen.add(name)
    path = 'data/minecraft/tags/item/%s.json' % name
    if path not in z.namelist():
        raise SystemExit('missing tag ' + path)
    res = []
    for v in j(path)['values']:
        if isinstance(v, dict):
            v = v['id']
        v = v.replace('minecraft:', '')
        if v.startswith('#'):
            res += tag_items(v[1:], seen)
        else:
            res.append(v)
    return res


def damage_tag(name):
    res = []
    for v in j('data/minecraft/tags/damage_type/%s.json' % name)['values']:
        v = v.replace('minecraft:', '')
        res += damage_tag(v[1:]) if v.startswith('#') else [v]
    return res


# stock 1.95 names (key, aux) for Java item names that exist in the retail game; vanilla_195.json lists the retail items
STOCK = {
    'stone': ('minecraft:stone', 0), 'granite': ('minecraft:stone', 1), 'polished_granite': ('minecraft:stone', 2), 'diorite': ('minecraft:stone', 3),
    'polished_diorite': ('minecraft:stone', 4), 'andesite': ('minecraft:stone', 5), 'polished_andesite': ('minecraft:stone', 6),
    'cobblestone': ('minecraft:cobblestone', 0), 'mossy_cobblestone': ('minecraft:mossy_cobblestone', 0), 'obsidian': ('minecraft:obsidian', 0),
    'stone_bricks': ('minecraft:stonebrick', 0), 'mossy_stone_bricks': ('minecraft:stonebrick', 1), 'cracked_stone_bricks': ('minecraft:stonebrick', 2),
    'chiseled_stone_bricks': ('minecraft:stonebrick', 3), 'smooth_stone': ('minecraft:smoothstone', 0),
    'bricks': ('minecraft:brick_block', 0), 'nether_bricks': ('minecraft:nether_brick', 0), 'red_nether_bricks': ('minecraft:red_nether_brick', 0),
    'netherrack': ('minecraft:netherrack', 0), 'end_stone': ('minecraft:end_stone', 0), 'end_stone_bricks': ('minecraft:end_bricks', 0),
    'sandstone': ('minecraft:sandstone', 0), 'chiseled_sandstone': ('minecraft:sandstone', 1), 'cut_sandstone': ('minecraft:sandstone', 2),
    'smooth_sandstone': ('minecraft:sandstone', 3), 'red_sandstone': ('minecraft:red_sandstone', 0), 'chiseled_red_sandstone': ('minecraft:red_sandstone', 1),
    'cut_red_sandstone': ('minecraft:red_sandstone', 2), 'smooth_red_sandstone': ('minecraft:red_sandstone', 3),
    'quartz_block': ('minecraft:quartz_block', 0), 'chiseled_quartz_block': ('minecraft:quartz_block', 1), 'quartz_pillar': ('minecraft:quartz_block', 2),
    'smooth_quartz': ('minecraft:quartz_block', 3), 'nether_quartz_ore': ('minecraft:quartz_ore', 0),
    'purpur_block': ('minecraft:purpur_block', 0), 'purpur_pillar': ('minecraft:purpur_pillar', 0),
    'prismarine': ('minecraft:prismarine', 0), 'prismarine_bricks': ('minecraft:prismarine', 1), 'dark_prismarine': ('minecraft:prismarine', 2),
    'sea_lantern': ('minecraft:sea_lantern', 0), 'glowstone': ('minecraft:glowstone', 0), 'redstone_lamp': ('minecraft:redstone_lamp', 0),
    'observer': ('minecraft:observer', 0), 'lapis_block': ('minecraft:lapis_block', 0), 'diamond_block': ('minecraft:diamond_block', 0),
    'emerald_block': ('minecraft:emerald_block', 0), 'coal_block': ('minecraft:coal_block', 0), 'iron_block': ('minecraft:iron_block', 0),
    'gold_block': ('minecraft:gold_block', 0), 'dirt': ('minecraft:dirt', 0), 'coarse_dirt': ('minecraft:dirt', 1), 'podzol': ('minecraft:dirt', 2),
    'grass_block': ('minecraft:grass', 0), 'clay': ('minecraft:clay', 0), 'bone_block': ('minecraft:bone_block', 0), 'mycelium': ('minecraft:mycelium', 0),
    'soul_sand': ('minecraft:soul_sand', 0), 'magma_block': ('minecraft:magma', 0), 'tnt': ('minecraft:tnt', 0), 'sponge': ('minecraft:sponge', 0),
    'wet_sponge': ('minecraft:sponge', 1), 'hay_block': ('minecraft:hay_block', 0), 'melon': ('minecraft:melon_block', 0), 'pumpkin': ('minecraft:pumpkin', 0),
    'carved_pumpkin': ('minecraft:carved_pumpkin', 0), 'jack_o_lantern': ('minecraft:lit_pumpkin', 0), 'packed_ice': ('minecraft:packed_ice', 0),
    'blue_ice': ('minecraft:blue_ice', 0), 'snow_block': ('minecraft:snow', 0), 'dried_kelp_block': ('minecraft:dried_kelp_block', 0),
    'nether_wart_block': ('minecraft:nether_wart_block', 0), 'brown_mushroom_block': ('minecraft:brown_mushroom_block', 0),
    'red_mushroom_block': ('minecraft:red_mushroom_block', 0), 'mushroom_stem': ('minecraft:brown_mushroom_block', 15),
    'coal_ore': ('minecraft:coal_ore', 0), 'iron_ore': ('minecraft:iron_ore', 0), 'gold_ore': ('minecraft:gold_ore', 0),
    'lapis_ore': ('minecraft:lapis_ore', 0), 'redstone_ore': ('minecraft:redstone_ore', 0), 'diamond_ore': ('minecraft:diamond_ore', 0),
    'emerald_ore': ('minecraft:emerald_ore', 0), 'terracotta': ('minecraft:hardened_clay', 0),
    'oak_planks': ('minecraft:planks', 0), 'spruce_planks': ('minecraft:planks', 1), 'birch_planks': ('minecraft:planks', 2),
    'jungle_planks': ('minecraft:planks', 3), 'acacia_planks': ('minecraft:planks', 4), 'dark_oak_planks': ('minecraft:planks', 5),
    'oak_log': ('minecraft:log', 0), 'spruce_log': ('minecraft:log', 1), 'birch_log': ('minecraft:log', 2), 'jungle_log': ('minecraft:log', 3),
    'acacia_log': ('minecraft:log2', 0), 'dark_oak_log': ('minecraft:log2', 1),
    'oak_wood': ('minecraft:wood', 0), 'spruce_wood': ('minecraft:wood', 1), 'birch_wood': ('minecraft:wood', 2), 'jungle_wood': ('minecraft:wood', 3),
    'acacia_wood': ('minecraft:wood', 4), 'dark_oak_wood': ('minecraft:wood', 5),
    'stripped_oak_log': ('minecraft:stripped_log_oak', 0), 'stripped_spruce_log': ('minecraft:stripped_log_spruce', 0),
    'stripped_birch_log': ('minecraft:stripped_log_birch', 0), 'stripped_jungle_log': ('minecraft:stripped_log_jungle', 0),
    'stripped_acacia_log': ('minecraft:stripped_log_acacia', 0), 'stripped_dark_oak_log': ('minecraft:stripped_log_dark_oak', 0),
}
for i, c in enumerate(COLORS):
    STOCK[c + '_wool'] = ('minecraft:wool', i)
    STOCK[c + '_concrete'] = ('minecraft:concrete', i)
    STOCK[c + '_concrete_powder'] = ('minecraft:concrete_powder', i)
    STOCK[c + '_terracotta'] = ('minecraft:stained_hardened_clay', i)
    STOCK[c + '_glazed_terracotta'] = ('minecraft:%s_glazed_terracotta' % SILVER.get(c, c), 0)
CORAL = ['tube', 'brain', 'bubble', 'fire', 'horn']
for i, c in enumerate(CORAL):
    STOCK['%s_coral_block' % c] = ('minecraft:coral_block', i)
    STOCK['dead_%s_coral_block' % c] = ('minecraft:coral_block', 8 + i)
TUFF = {'tuff': 0, 'polished_tuff': 1, 'tuff_bricks': 2, 'chiseled_tuff': 3, 'chiseled_tuff_bricks': 4}
STAGES = ['', 'exposed_', 'weathered_', 'oxidized_']


def resolve(name):
    """-> 'key|aux', or None when 1.95 + Backport hold no such item."""
    if name in TUFF:
        return 'backport:tuff|%d' % TUFF[name]
    waxed = name.startswith('waxed_')
    base = name[6:] if waxed else name
    for s, pre in enumerate(STAGES):
        if pre and not base.startswith(pre):
            continue
        rest = base[len(pre):]
        if not pre and any(base.startswith(p) for p in STAGES[1:]):
            continue
        fam = {'copper_block': 0, 'cut_copper': 1, 'chiseled_copper': 2}.get(rest)
        if rest == 'copper' and pre:
            fam = 0
        if fam is not None:
            return '%s|%d' % ('backport:waxed_copper' if waxed else 'backport:copper', fam * 4 + s)
    if 'backport:' + name in backport_keys:
        return 'backport:' + name + '|0'
    if name in STOCK:
        k, a = STOCK[name]
        return '%s|%d' % (k, a)
    return None


def num(x):
    return repr(float(x)) if not float(x).is_integer() else '%d.0' % int(x)


archetype_files = sorted(n for n in z.namelist() if re.match(r'data/minecraft/sulfur_cube_archetype/[a-z_]+\.json$', n))
names = [n.rsplit('/', 1)[1][:-5] for n in archetype_files]
items, unmapped, claimed = {}, set(), {}
lines = ['-- Generated by tools/gen_sulfur_cube.py from Java 26.3 (data/minecraft/sulfur_cube_archetype, tags/item/sulfur_cube_*, tags/damage_type/sulfur_cube_with_block_immune_to). Do not edit.',
         '-- archetypes[name]: attributes {attribute, operation, amount}, buoyant, explosion {power, causes_fire, fuse}, contact_damage {damage_type, amount, attribute_to_source},',
         '-- knockback {horizontal, vertical}, sound {hit, push, push_cooldown, push_threshold}; java_items = the item names of its tag, items = "key|aux" -> archetype for what 1.95 + Backport hold.',
         'return {']
lines.append('  default_knockback = {0.33, 0.06},')
lines.append('  default_sound = {hit = "entity.sulfur_cube.regular.hit", push = "entity.sulfur_cube.regular.push", push_cooldown = 0.5, push_threshold = 0.2},')
lines.append('  order = {%s},' % ', '.join('"%s"' % n for n in names))
lines.append('  archetypes = {')
for n, path in zip(names, archetype_files):
    a = j(path)
    tag = a['items'].replace('#minecraft:', '')
    java_items = tag_items(tag)
    for it in java_items:
        claimed.setdefault(it, []).append(n)
        k = resolve(it)
        if k:
            items[k] = n
        else:
            unmapped.add(it)
    lines.append('    %s = {' % n)
    lines.append('      attributes = {%s},' % ', '.join('{"%s", "%s", %s}' % (m['attribute'].replace('minecraft:', ''), m['operation'], num(m['amount'])) for m in a['attribute_modifiers']))
    lines.append('      buoyant = %s,' % ('true' if a.get('buoyant') else 'false'))
    if 'explosion' in a:
        e = a['explosion']
        lines.append('      explosion = {power = %d, causes_fire = %s, fuse = %d},' % (e['power'], 'true' if e['causes_fire'] else 'false', e['fuse']))
    if 'contact_damage' in a:
        c = a['contact_damage']
        lines.append('      contact_damage = {damage_type = "%s", amount = %s, attribute_to_source = %s},' % (c['damage_type'].replace('minecraft:', ''), num(c['amount']), 'true' if c['attribute_to_source'] else 'false'))
    kb = a['knockback_modifiers']
    lines.append('      knockback = {%s, %s},' % (num(kb['horizontal_power']), num(kb['vertical_power'])))
    s = a['sound_settings']
    lines.append('      sound = {hit = "%s", push = "%s", push_cooldown = %s, push_threshold = %s},' % (s['hit_sound'].replace('minecraft:', ''), s['push_sound'].replace('minecraft:', ''), num(s['push_sound_cooldown']), num(s['push_sound_impulse_threshold'])))
    lines.append('      java_items = {%s},' % ', '.join('"%s"' % x for x in java_items))
    lines.append('    },')
lines.append('  },')
swallow = tag_items('sulfur_cube_swallowable')
lines.append('  food = {%s},' % ', '.join('"%s"' % x for x in tag_items('sulfur_cube_food')))
lines.append('  immune_damage = {%s},' % ', '.join('"%s"' % x for x in damage_tag('sulfur_cube_with_block_immune_to')))
lines.append('  items = {')
for k in sorted(items):
    lines.append('    ["%s"] = "%s",' % (k, items[k]))
lines.append('  },')
lines.append('  unmapped = {%s},' % ', '.join('"%s"' % x for x in sorted(unmapped)))
lines.append('}')
open(out, 'w').write('\n'.join(lines) + '\n')
overlap = {k: v for k, v in claimed.items() if len(v) > 1}
print('archetypes %d, java items %d, mapped keys %d, unmapped %d, in several archetypes %s' % (len(names), len(claimed), len(items), len(unmapped), overlap))
print('swallowable tag items not claimed by an archetype:', sorted(set(swallow) - set(claimed)))
print('unmapped:', sorted(unmapped))
