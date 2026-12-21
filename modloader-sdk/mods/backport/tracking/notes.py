"""Hand-written notes for the tracking table. build.py joins them to the parsed rows.

Rules: 'checked' says who confirmed the Java version: 'page' = a wiki or official page read for this table,
'features' = the source list of FEATURES.md, 'no' = only the pasted checklist says so (check before building).
A status above 'researched' needs evidence text. Never write a 1.95 state from memory: use a registration name
(REG, looked up in the retail data by build.py) or say 'unknown'."""

W = 'https://minecraft.wiki/w/'
JAVA_TARGET = '26.3'                         # the latest full release on 2026-11-29 (26.4 is not released)

STATUSES = ('not started', 'researched', 'built', 'PC-tested', 'PS4-tested', 'blocked')
STATES = ('has', 'missing', 'differs', 'unknown')

# How a row works in each place. 'server' is never 'tested' until it ran on a real LCE server.
BOTH = ('host thread; same code for every local player', 'every local player sees it; the first pad is not special',
        'missing: SERVER-PORT step 3 or 4, never tested on a real server')
VISUAL = ('client side', 'one view per player; check every pane', 'client side, hidden unless the server declares the mod')

CONTENT = 'restart: registered at boot; any world, once the missing-mods check (Stage 2) is in'
LIVE = 'existing worlds: applies at the next load of the world; nothing is stored'
NEWWORLD = 'new worlds only: it changes terrain or stored data'
P = {   # profile: engine work, toggle, scope, places, tests
    'block': ('raised id limits; state blocks with permanent numbers; models, boxes, sounds, loot, tags',
              'update.<version> + feature.<id>', CONTENT, BOTH, 'every state: place, piston, drop, storage, save and reload; recipes; off = stock'),
    'block_entity': ('block entities that survive a reload with their own tick (blocks195 STATUS 4); screens; safe slot clicks',
              'update.<version> + feature.<id>', CONTENT, BOTH, 'save and reload with items inside; hopper and comparator; break and explode: no item lost or copied'),
    'mob': ('entity models, AI goals, spawning, sounds, loot, save data, mod id for the server',
            'update.<version> + feature.<id>', CONTENT, BOTH, 'spawn, behaviour, breeding, drops, save and reload, 1 to 4 players'),
    'redstone': ('trace the stock code and record what it does first; hooks on pinned functions only',
                 'parity.redstone.<part>, default off', LIVE, BOTH, 'a fixed machine, compared game tick by game tick with Java %s; update order and timing; off = stock' % JAVA_TARGET),
    'comparator': ('comparator read of mod block data; redstone power', 'update.<version>', CONTENT, BOTH, 'every output value, also through a solid block'),
    'dispenser': ('the stock dispenser behaviour table, or a hook after it is traced', 'parity.dispenser.<id>', LIVE, BOTH,
                  'success and failure, item left in the dispenser, sound, entity and block result'),
    'hopper': ('hopper move code and cooldowns; inventory rules', 'parity.hopper.<part>', LIVE, BOTH,
               'transfer timing tick by tick; items counted before and after: none lost or copied'),
    'vibration': ('a game event system (none in 1.95); then sensors', 'update.wild + parity.vibration', CONTENT, BOTH,
                  'every event and distance, wool in the way, cooldowns, chaining, chunk borders, off = no work done'),
    'farm': ('growth and spawning rules, block or mob content, drops', 'update.<version> + feature.<id>', CONTENT, BOTH,
             'growth odds over many ticks, light and block conditions, farm output, off = stock'),
    'wood': ('axis and facing placement, state blocks, doors and gates, recipe tags, fire', 'update.<version>', CONTENT, BOTH,
             'every part and state, recipes, redstone, burning, waterlogging, save and reload'),
    'copper': ('state blocks, oxidation as a shared system, wax items', 'update.caves_cliffs_1 and later', CONTENT, BOTH,
               'every stage and waxed form; odds and neighbour rule against Java; scrape, wax and lightning; observer updates'),
    'ticking': ('trace the tick loop, the scheduled tick lists and the chunk lists; hooks on pinned functions', 'parity.ticking.<part>', LIVE, BOTH,
                'order and timing compared with Java; save and reload with pending ticks; several players and split-screen'),
    'exploit': ('trace the mechanism; only a version that cannot damage saves or crash', 'exploit.<id>, default off, one switch each', LIVE, BOTH,
                'tested alone and off; names the Java version it copies; save checked before and after'),
    'experiment': ('trace stock first; a separate code path', 'experiment.<id>, default off', LIVE, BOTH, 'compared with the Java experiment; off = stock'),
    'engine': ('this row is engine work', 'none (infrastructure): unused when the pack is off', CONTENT, BOTH, 'host tests, real-code tests, limits and bad input, memory measured'),
    'perf': ('only where it gives the same result', 'none if identical; otherwise its own setting, default off', LIVE, BOTH,
             'identical output and order, CPU, memory and frame time with 1 to 4 players; no visual change'),
    'worldgen': ('tall-world agent: needs shared APIs from this branch, see PLAN.md', 'new-world option', NEWWORLD, BOTH, 'owned by the tall-world agent'),
    'visual': ('renderer or client data only', 'update.<version>', CONTENT, VISUAL, 'every pane, texture packs, pixel identical when off'),
    'phase': ('a milestone, not a feature', 'none', 'not applicable', ('see the rows', 'see the rows', 'see the rows'), 'all of its rows are at least PC-tested, and PS4-tested before it is called complete'),
    'rule': ('a rule for other rows', 'none', 'not applicable', ('see the rows', 'see the rows', 'see the rows'), 'checked in every milestone report'),
}

SECTION = {1: 'block', 2: 'redstone', 3: 'comparator', 4: 'dispenser', 5: 'hopper', 6: 'vibration', 7: 'mob', 8: 'farm', 9: 'wood',
           10: 'copper', 11: 'ticking', 12: 'exploit', 13: 'experiment', 14: 'engine', 15: 'perf', 16: 'phase'}
DEPENDS = {'block': 'engine rows; Stage 2 check', 'block_entity': 'block-entity reload fix; screens', 'mob': 'entity registration; Stage 2 check',
           'redstone': 'stock trace; a Java reference run', 'comparator': 'the block; redstone power', 'dispenser': 'the items and blocks it uses',
           'hopper': 'stock trace', 'vibration': 'game events (section 14)', 'farm': 'its blocks or mobs', 'wood': 'state blocks; placement; recipe tags',
           'copper': 'state blocks; wax item (honeycomb)', 'ticking': 'stock trace', 'exploit': 'redstone parity rows', 'experiment': 'redstone parity rows',
           'engine': '-', 'perf': 'redstone parity rows (to compare with)', 'worldgen': 'tall-world agent', 'visual': '-', 'phase': 'its rows', 'rule': '-'}

# The checklist's own version for a section where no row has one (it describes a target, not an addition).
SECTION_JAVA = {2: 'target ' + JAVA_TARGET, 3: 'per block', 4: 'per row', 5: 'target ' + JAVA_TARGET, 6: '1.19 and later', 9: 'per wood type', 10: '1.17 and later',
                11: 'target ' + JAVA_TARGET, 12: 'target ' + JAVA_TARGET, 13: '1.21.2 (experiments)', 14: 'not a Java feature', 15: 'not a Java feature',
                16: 'not a Java feature'}
SECTION_SOURCE = {2: W + 'Redstone_circuits', 3: W + 'Redstone_Comparator', 4: W + 'Dispenser', 5: W + 'Hopper', 6: W + 'Sculk_Sensor',
                  10: W + 'Copper', 11: W + 'Chunk', 12: W + 'Tutorial:Bedrock_breaking', 13: W + 'Java_Edition_1.21.2', 14: '-', 15: '-', 16: '-'}

# A registration name that proves the block or item is absent or present in 1.95 (build.py looks it up).
REG = {
    'c01.honey_block_1_15': 'honey_block', 'c01.target_block_1_16': 'target', 'c01.lightning_rod_1_17': 'lightning_rod',
    'c01.sculk_sensor_1_19': 'sculk_sensor', 'c01.calibrated_sculk_sensor_1_20': 'calibrated_sculk_sensor',
    'c01.chiseled_bookshelf_1_20': 'chiseled_bookshelf', 'c01.amethyst_block_resonance_1_20': 'amethyst_block',
    'c01.decorated_pot_1_20_3': 'decorated_pot', 'c01.crafter': 'crafter', 'c01.copper_bulb': 'copper_bulb',
    'c01.copper_door': 'copper_door', 'c01.copper_trapdoor': 'copper_trapdoor', 'c01.copper_grate': 'copper_grate',
    'c01.creaking_heart': 'creaking_heart', 'c01.dried_ghast': 'dried_ghast', 'c01.copper_chest': 'copper_chest',
    'c01.copper_golem_statue': 'copper_golem_statue', 'c01.shelf': 'shelf', 'c01.potent_sulfur': 'potent_sulfur',
    'c01.oxidized_lightning_rods': 'exposed_lightning_rod',
    'c10.copper_ore': 'copper_ore', 'c10.raw_copper': 'raw_copper', 'c10.copper_ingots': 'copper_ingot', 'c10.copper_nuggets': 'copper_nugget',
    'c10.copper_blocks': 'copper_block', 'c10.cut_copper': 'cut_copper', 'c10.copper_doors': 'copper_door',
    'c10.copper_bulbs': 'copper_bulb', 'c10.lightning_rods': 'lightning_rod',
}
MOBS = ('bee', 'piglin', 'hoglin', 'strider', 'zoglin', 'goat', 'axolotl', 'glow_squid', 'allay', 'frog', 'tadpole', 'warden', 'sniffer',
        'camel', 'armadillo', 'breeze', 'bogged', 'creaking', 'happy_ghast', 'copper_golem', 'nautilus', 'zombie_nautilus', 'camel_husk',
        'parched', 'sulfur_cube')

# Per-row facts. Any column may be given. 'fix' records where the pasted checklist was wrong or incomplete.
ROWS = {
    'c01.decorated_pot_1_20_3': dict(java='1.20 (block), 1.20.3 (storage, hoppers, comparator)', source=W + 'Decorated_Pot', checked='page',
        fix='items go in by player, hopper or dropper (dispensers are not mentioned); a projectile breaks the pot'),
    'c01.creaking_heart': dict(java='1.21.4 (experimental in 1.21.2)', source=W + 'Redstone_Comparator', checked='page'),
    'c01.potent_sulfur': dict(java='26.2', source=W + 'Java_Edition_26.2', checked='page',
        fix='a geyser needs magma below and 1-4 water source blocks above; lava below gives a continuous one'),
    'c01.wool_stairs_and_slabs': dict(java='26.3', source=W + 'Java_Edition_26.3', checked='page', fix='26.3 also adds concrete stairs and slabs (x rows)'),
    'c01.sculk_sensor_1_19': dict(java='1.17 (item and block), 1.19 (generates)', source=W + 'Sculk_Sensor', checked='page',
        fix='active 30 ticks and cooldown 10 since 1.20, not the 1.19 values; vibrations travel 1 block per tick; radius 8'),
    'c01.shelf': dict(source=W + 'Java_Edition_1.21.9', checked='page', fix='1 to 3 connected powered shelves facing the same way swap the hotbar'),
    'c01.copper_golem_statue': dict(source=W + 'Java_Edition_1.21.9', checked='page'),
    'c01.oxidized_lightning_rods': dict(source=W + 'Java_Edition_1.21.9', checked='page'),
    'c01.copper_chest': dict(source=W + 'Java_Edition_1.21.9', checked='page'),
    'c05.full_block_detection_above_hoppers': dict(java='1.20.5', source=W + 'Java_Edition_1.20.5', checked='page',
        fix='no item pickup below a full block, except from beehives and bee nests'),
    'c05.optimized_item_searches': dict(java='1.20.5', source=W + 'Java_Edition_1.20.5', checked='page',
        fix='Java only says "Improved hopper performance": a speed-up here must not change results'),
    'c05.jukebox_interaction': dict(java='1.19.4', source=W + 'Jukebox', checked='page',
        fix='hopper, hopper minecart and dropper; the playing disc powers (locks) the hopper'),
    'c05.decorated_pot_interaction': dict(java='1.20.3', source=W + 'Decorated_Pot', checked='page'),
    'c04.insert_discs_into_jukeboxes': dict(java='1.19.4', source=W + 'Jukebox', checked='page', fix='this is a DROPPER feature; the page does not give it to dispensers'),
    'c04.insert_items_into_decorated_pots': dict(java='1.20.3', source=W + 'Decorated_Pot', checked='page', fix='this is a DROPPER feature; the page does not give it to dispensers'),
    'c04.harvest_honeycombs_using_shears': dict(java='1.15', checked='page'),
    'c04.collect_honey_bottles': dict(java='1.15', checked='page'),
    'c04.collect_water_bottles': dict(java='1.15', checked='page', fix='a full dispenser ejects the filled bottle'),
    'c04.equip_saddles_onto_supported_mobs': dict(java='1.16', checked='page'),
    'c04.equip_horse_armour': dict(java='1.16', checked='page'),
    'c04.equip_llama_carpets': dict(java='1.16', checked='page'),
    'c04.equip_chests_onto_compatible_animals': dict(java='1.16', checked='page'),
    'c04.place_powder_snow': dict(java='1.17', checked='page'),
    'c04.collect_powder_snow': dict(java='1.17', checked='page'),
    'c04.wax_copper_blocks': dict(java='1.17', checked='page'),
    'c04.convert_dirt_into_mud_using_water_bottles': dict(java='1.19', checked='page', fix='dirt, coarse dirt and rooted dirt'),
    'c04.deploy_chest_boats': dict(java='1.19', checked='page'),
    'c04.equip_camel_saddles': dict(java='1.20 (experimental in 1.19.3)', checked='page'),
    'c04.brush_armadillos': dict(java='1.20.5', source=W + 'Java_Edition_1.20.5', checked='page'),
    'c04.equip_nautilus_armour': dict(java='1.21.11', checked='page'),
    'c04.equip_nautilus_saddles': dict(java='1.21.11', checked='page', fix='tamed nautiluses and zombie nautiluses'),
    'c04.spawn_sulfur_cubes_from_buckets': dict(java='26.2', source=W + 'Java_Edition_26.2', checked='page', fix='a dispenser cannot pick the cube up again'),
    'c04.insert_blocks_into_sulfur_cubes': dict(java='26.2', source=W + 'Java_Edition_26.2', checked='page'),
    'c04.remove_sulfur_cube_blocks_using_shears': dict(java='26.2', source=W + 'Java_Edition_26.2', checked='page'),
    'c03.bee_nest': dict(java='1.15', checked='page', fix='the honey level, at most 5'),
    'c03.beehive': dict(java='1.15', checked='page', fix='the honey level, at most 5'),
    'c03.lava_cauldron': dict(java='1.17', checked='page', fix='always 3'),
    'c03.powder_snow_cauldron': dict(java='1.17', checked='page'),
    'c03.respawn_anchor': dict(java='1.16', checked='page', fix='0, 3, 7, 11 or 15'),
    'c03.sculk_sensor': dict(java='1.17 (regrouped in 1.20)', source=W + 'Sculk_Sensor', checked='page', fix='the vibration frequency, not the signal strength'),
    'c03.chiseled_bookshelf': dict(java='1.20 (experimental in 1.19.3)', checked='page', fix='1 to 6 for the last slot used, 0 before that'),
    'c03.decorated_pot': dict(java='1.20.3', checked='page', fix='the container formula with one slot'),
    'c03.crafter': dict(java='1.21', checked='page', fix='the number of occupied or disabled slots'),
    'c03.copper_bulb': dict(java='1.21', checked='page', fix='15 when lit, 0 when not; the oxidation stage does not matter'),
    'c03.copper_chest': dict(java='1.21.9', checked='page', fix='a 27-slot container'),
    'c03.copper_golem_statue': dict(java='1.21.9', checked='page', fix='1 to 4 by pose'),
    'c03.creaking_heart': dict(java='1.21.4 (experimental in 1.21.2)', checked='page', fix='15 - floor(distance / 32 * 15), only while its creaking exists'),
    'c03.jukebox': dict(java='1.4 and later (one value per disc)', checked='page', fix='stock already reads discs; only new discs and their values are missing (trace first)'),
    'c06.vibration_frequencies_1_15': dict(java='1.20 mapping, changed in 26.2', checked='page', fix='26.2 adds bounce (frequency 2)'),
    'c06.vibration_propagation_speed': dict(java='1.17', checked='page', fix='one block per tick'),
    'c06.distance_based_signal_strength': dict(java='1.20', checked='page', fix='max(1, 15 - floor(15 / range * distance))'),
    'c06.sculk_sensor_cooldown': dict(java='1.20', checked='page', fix='10 ticks (1 before 1.20)'),
    'c06.sculk_sensor_activation_phase': dict(java='1.20', checked='page', fix='30 ticks (40 before 1.20)'),
    'c06.amethyst_resonance': dict(java='1.20', checked='page'),
    'c06.waterlogged_sensor_behavior': dict(java='1.17', checked='page', fix='silent, but still detects'),
    'c06.wool_vibration_blocking': dict(java='1.19 (carpet too)', checked='page', fix='a line between the two block centres; wool or carpet on it blocks the vibration'),
    'c06.entity_bouncing_events': dict(java='26.2', source=W + 'Java_Edition_26.2', checked='page', fix='frequency 2'),
    'c06.geyser_eruption_events': dict(java='26.2', source=W + 'Java_Edition_26.2', checked='page', fix='one event at the start and one at the end'),
    'c10.oxidation_dependent_trumpet_note_block_sounds': dict(java='26.1 (news article; confirm on the wiki)', source=W + 'Note_Block', checked='no',
        fix='not part of the 1.17-1.21 copper updates'),
    'c11.rule_important_modern_java_removed_permanent_spawn_chunks_in_1_2': dict(java='1.21.9', checked='page',
        source='https://www.minecraft.net/en-us/article/minecraft-java-edition-1-21-9'),
    'c11.ender_pearl_chunk_loading': dict(java='1.21.2 (FEATURES.md)', source=W + 'Java_Edition_1.21.2', checked='features'),
    'c09.poplar': dict(java='26.3', source=W + 'Java_Edition_26.3', checked='page', fix='also a shelf, sign, hanging sign, boat and chest boat; leaves in red, orange and yellow'),
    'c07.sulfur_cube': dict(java='26.2', source=W + 'Java_Edition_26.2', checked='page', fix='redstone lights absorbed TNT: 6 s; an explosion lights it in 0.75-3 s'),
    'c08.1_21_4_through_26_3.shelf_mushroom_growth': dict(java='26.3', source=W + 'Java_Edition_26.3', checked='page', fix='only bone meal grows it (small to large)'),
    # Owned by the tall-world agent. The row stays here; the work does not.
    'c08.1_18_caves_cliffs_part_ii.expanded_world_height': dict(profile='worldgen'),
    'c08.1_18_caves_cliffs_part_ii.negative_y_coordinates': dict(profile='worldgen'),
    'c08.1_18_caves_cliffs_part_ii.updated_ore_distribution': dict(profile='worldgen'),
    'c14.world_generation_extensions': dict(profile='worldgen', java='not a Java feature'),
    # Section 14 rows that are partly in the tree today.
    'c14.save_format_extensions': dict(status='not started', evidence='design only, and only after the lead agrees; new opt-in worlds only'),
    'c14.chunk_serialization': dict(status='not started', evidence='known save risks: not changed here; blocked parts wait for the paused save agents'),
}
DONE_FEATURES = {   # FEATURES.md rows with code in this branch (backport-1): built, and run by its own host tests.
    'nether': ('ancient_debris', 'block_of_netherite', 'netherite_tools'),
    'caves_cliffs_1': ('copper_ore', 'copper_oxidation', 'tuff_with'),
    'tricky_trials': ('infested', 'polished_tuff', 'chiseled_copper'),
    'copper_age': ('copper_tools', 'copper_nugget'), 'chase_the_skies': ('craftable_saddle',), 'tiny_takeover': ('name_tag_recipe',),
}

# Parts each wood type needs (section 9's list). One row each, so a half-finished set never counts as done.
WOODS = (('crimson', '1.16'), ('warped', '1.16'), ('mangrove', '1.19'), ('bamboo', '1.20'), ('cherry', '1.20'), ('pale_oak', '1.21.4'), ('poplar', '26.3'))
WOOD_PARTS = ('button', 'pressure plate', 'door', 'trapdoor', 'fence gate', 'slab', 'stairs', 'shelf', 'fence', 'sign and hanging sign',
              'boat and chest boat (raft for bamboo)', 'burning, waterlogging and conductivity')
EXTRA = [  # rows the checklist and FEATURES.md do not have: id, name, profile, java, source, checked, note
    ('x.comparator.shelf', 'Comparator output of shelves', 'comparator', '1.21.9', W + 'Redstone_Comparator', 'page', '1, 2 and 4 for the left, middle and right slot, added together (at most 7)'),
    ('x.blocks.concrete_stairs_slabs', 'Concrete stairs and slabs (16 colours)', 'block', '26.3', W + 'Java_Edition_26.3', 'page', 'also cut in a stonecutter'),
    ('x.copper.copper_door_trapdoor_grate_oxidation', 'Copper doors, trapdoors, grates and bulbs: oxidation and waxing', 'copper', '1.21', W + 'Copper', 'no', 'part of every copper stage row'),
    ('x.vibration.geyser', 'Sculk sensors detect geysers', 'vibration', '26.2', W + 'Sculk_Sensor', 'page', 'the frequency is not in the source read; find it first'),
    ('x.vibration.ice_snow_melt', 'Melting ice and snow emits a vibration', 'vibration', '26.3 (pre-release 2)', W + 'Sculk_Sensor', 'page', ''),
    ('x.block_transformer', 'block_transformer component (axe, hoe and shovel use)', 'engine', '26.3', W + 'Java_Edition_26.3', 'page', 'data pack feature: match the results, not the component'),
    ('x.brewing_fuel', 'Brewing, cooking and composting set by item data', 'engine', '26.3', W + 'Java_Edition_26.3', 'page', 'match the results, not the component'),
    ('x.hopper.beehive_pickup', 'Hoppers still collect from beehives under a full block', 'hopper', '1.20.5', W + 'Java_Edition_1.20.5', 'page', ''),
    ('x.setting.legacy_compat', 'Setting: keep LCE-only behaviour (pistons move some containers)', 'redstone', 'LCE (not Java)', '-', 'no', 'default on when parity is off; the parity switch must not remove it silently'),
]
