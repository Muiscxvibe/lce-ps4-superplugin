"""Evidence for tracking rows that goes beyond the notes: what was run, and what it showed.

ROW_KEYS names, for a row, the registered keys (blocks, items, recipes, smelting) whose Java 26.3 values are compared by
tools/oracle/run_all.py --rows. EVIDENCE gives the status and the text. Only a row whose every registered part was compared with
the Java run may be PC-tested, and its text says what was NOT compared (sounds, models, behaviour). Re-run
`python3 -I mods/backport/tools/oracle/run_all.py --rows` before changing a number here (the test run does it when the jar exists).
"""
ROW_KEYS = {
    'f.nether.block_of_netherite': r'^backport:netherite_(block|ingot)',
    'f.copper_age.copper_nugget_9_nuggets_1_ingot': r'^backport:copper_(nugget|ingot_from_nuggets)',
    'f.chase_the_skies.craftable_saddle_3_leather_1_iron_ingot': r'^backport:saddle$',
    'f.tiny_takeover.name_tag_recipe_paper_any_nugget_shapeless': r'^backport:name_tag',
    'f.caves_cliffs_1.calcite_smooth_basalt': r'^backport:(calcite|smooth_basalt)$',
    'f.caves_cliffs_1.dripstone_block': r'^backport:dripstone_block$',
    'f.nether.soul_soil': r'^backport:soul_soil$',
    'f.caves_cliffs_1.amethyst_shard_block_of_amethyst': r'^backport:amethyst_(shard|block)$',
    'f.caves_cliffs_1.deepslate_family_cobbled_polished_bricks_tiles_chiseled_cracked':
        r'^backport:(cobbled_deepslate|polished_deepslate|deepslate_bricks|deepslate_tiles|chiseled_deepslate|cracked_deepslate_bricks|cracked_deepslate_tiles|deepslate)$',
    'f.tricky_trials.polished_tuff_tuff_bricks_chiseled_tuff_chiseled_tuff_bricks':
        r'^backport:(tuff|polished_tuff|tuff_bricks|chiseled_tuff(_bricks)?(_from_slabs)?)$',
}
ROW_KEYS['f.vp_leftovers.the_13_new_walls'] = r'^backport:(brick|stone_brick|mossy_stone_brick|nether_brick|red_nether_brick|sandstone|red_sandstone|end_stone_brick|prismarine|granite|diorite|andesite)_wall$'
ROW_KEYS['f.vp_leftovers.suspicious_stew'] = r'^backport:suspicious_stew_'
EVIDENCE = {k: ('PC-tested', v) for k, v in {
    'f.nether.block_of_netherite': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 1 block, 1 item, 3 recipes with the game: hardness, blast resistance, light, ignite and burn odds, mining tool and tier; stack size, durability, hunger, enchantability; recipe shape, count and ingredients (block, ingot, block back to ingots), every value equal. Not compared: sounds, models, drops, placement and behaviour. Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.copper_age.copper_nugget_9_nuggets_1_ingot': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 1 item, 2 recipes, 9 smelting rows with the game: stack size, durability, hunger, enchantability; the ingot-to-9-nuggets and 9-nuggets-to-ingot recipes; smelting of copper tools and armour into nuggets (xp), every value equal. Not compared: the picture and sounds. Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.chase_the_skies.craftable_saddle_3_leather_1_iron_ingot': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 1 recipe with the game: recipe shape, count and ingredients, every value equal. Not compared: the saddle item itself is stock. Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.tiny_takeover.name_tag_recipe_paper_any_nugget_shapeless': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 3 recipes with the game: recipe shape (nugget top right, paper bottom left, mirrored allowed), count and ingredients (iron, gold, copper nugget), every value equal. Not compared: the name tag item itself is stock; the row name says shapeless, the Java 26.3 recipe is shaped. Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.caves_cliffs_1.calcite_smooth_basalt': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 2 blocks with the game: hardness, blast resistance, light, ignite and burn odds, mining tool and tier, every value equal. Not compared: sounds, models, drops, placement and behaviour. Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.caves_cliffs_1.dripstone_block': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 1 block with the game: hardness, blast resistance, light, ignite and burn odds, mining tool and tier, every value equal. Not compared: sounds, models, drops, placement and behaviour. Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.nether.soul_soil': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 1 block with the game: hardness, blast resistance, light, ignite and burn odds, mining tool and tier, every value equal. Not compared: sounds, models, drops, placement and behaviour (soul speed and soul fire rules are other rows). Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.caves_cliffs_1.amethyst_shard_block_of_amethyst': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 1 block, 1 item, 1 recipe with the game: hardness, blast resistance, light, ignite and burn odds, mining tool and tier; stack size, durability, hunger, enchantability; recipe (4 shards make the block), every value equal. Not compared: sounds, models, drops, placement and behaviour; the chime sound. Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.caves_cliffs_1.deepslate_family_cobbled_polished_bricks_tiles_chiseled_cracked': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 8 blocks, 4 recipes, 2 smelting rows with the game: hardness, blast resistance, light, ignite and burn odds, mining tool and tier; recipes; smelting (cobbled to deepslate, bricks and tiles to cracked), every value equal. Not compared: sounds, models, drops, placement and behaviour. Host tests also run it with mocks; not run on a PS4 for this row.",
    'f.tricky_trials.polished_tuff_tuff_bricks_chiseled_tuff_chiseled_tuff_bricks': "Java run 2026-12-13: tools/oracle/run_all.py (BlockRef.java boots the 26.3 client jar's own registries on Java 25; the recipe data is the jar's) compared 1 block, 4 recipes with the game: hardness, blast resistance, light, ignite and burn odds, mining tool and tier (also each named data value against its own Java block); recipes (chiseled ones from two slabs, as Java; the older two-block recipe was removed because the oracle showed Java has none), every value equal. Not compared: sounds, models, drops, placement and behaviour. Host tests also run it with mocks; not run on a PS4 for this row.",
}.items()}

MOB_ROWS = (
    'f.nether.hoglin_zoglin_java_models_stats_loot_goals_eggs_only_no_natural_spawns',
    'f.nether.piglin_piglin_brute_1_16_2_bartering_java_model_gold_armour_neutrality',
    'f.caves_cliffs_1.goat_java_model_stats_wheat_milk_offspring_peaks_spawns_no_ram_yet',
    'f.caves_cliffs_1.axolotl_java_model_five_skins_swim_and_bite_egg_only_no_lush_caves_buc',
    'f.caves_cliffs_1.glow_squid_glow_ink_sac_java_model_tentacle_pulse_emissive_full_bright',
    'f.wild.warden_java_model_keyframes_glow_layers_sounds_stats_hearing_anger_son',
    'f.wild.frog_java_model_bite_for_slimes_swamp_spawns_no_tongue_or_jumps',
    'f.wild.tadpole_java_model_tail_wave_grows_into_a_frog_after_24000_ticks_slime',
    'f.wild.allay_java_model_and_flying_animation_hovers_about_takes_an_item_from_',
    'f.armored_paws.armadillo_armadillo_scute_pig_base_scute_shedding_rolling_up_peeking_u',
    'f.trails_tales.sniffer_polar_bear_base_dig_cycle_torchflower_seed_pitcher_pod_no_egg_',
    'f.trails_tales.camel_horse_base_two_seats_sitting_no_dash_no_cactus_breeding_horse_bo',
    'f.mounts_of_mayhem.nautilus_cod_base_swim_panic_no_taming_riding_or_zombie_nautilus',
    'f.chase_the_skies.happy_ghast_and_harnesses_parrot_base_four_seats_ridden_flight_no_gogg',
    'f.tricky_trials.breeze_model_wind_burst_shot_wind_charge_breeze_rod',
    'f.tricky_trials.bogged_java_model_poison_arrows',
    'f.garden_awakens.creaking_the_heart_block_is_another_agent_s',
)
for _rid in MOB_ROWS:
    EVIDENCE[_rid] = ('built', 'code in scripts/updates (FEATURES.md check mark); the host tests run it with mocks, not the game. Java run 2026-12-13: tools/oracle/run_all.py compared '
                      'this mob\'s health, speed, attack damage, follow range, knockback resistance and death loot with the game\'s own entity registry and loot tables: no '
                      'difference except the open cases in PARITY.md (bogged tipped arrow, nautilus shell, breeze attack). Not compared: model, goals, behaviour, sounds, spawning. '
                      'Not run on a PS4 for this row.')

# Enchantments, effects and potions compared with the game (tools/oracle/compare_effects.py); the behaviour is not, so these stay `built`.
for _rid, _what in (
        ('f.nether.soul_speed_enchantment_boots_treasure_java_rule_walk_speed_ability_boo',
         'the enchantment\'s weight, max level, min and max cost (base and step), treasure tag, the speed add 0.0405 + 0.0105 per level, the 4 % boot damage chance and the 0.1 base speed'),
        ('f.wild.swift_sneak_enchantment_leggings_treasure_walk_speed_ability_scaled_wh',
         'the enchantment\'s weight, max level, min and max cost (base and step), treasure tag, the 0.15 per level sneaking speed add and the 0.3 sneaking speed default'),
        ('f.tricky_trials.infested_oozing_and_weaving_effects_potions_and_brewing',
         'the three effects\' colours and category, the three potions\' effect, duration (3600) and amplifier, and the brewing reagents (stone, slime block, cobweb on an awkward potion)')):
    EVIDENCE[_rid] = ('built', 'code in scripts/updates (FEATURES.md check mark); the host tests run it with mocks, not the game. Java run 2026-12-13: tools/oracle/run_all.py compared %s with the '
                      'game\'s own registries and data, no difference (the trial omen colour was off by one and was fixed). Not compared: what the effect or enchantment does in play. '
                      'Not run on a PS4 for this row.' % _what)

EVIDENCE['f.vp_leftovers.the_13_new_walls'] = ('PC-tested', 'Java run 2026-12-13: tools/oracle/run_all.py compared 12 blocks and 12 recipes with the game: hardness, blast resistance, light, ignite and burn odds, mining tool and tier; the 6-blocks-to-6-walls recipes (shape, count, ingredients incl. the stone data values); block drops at Fortune 0-3, every value equal. Not compared: sounds, the wall model and how it joins neighbours, and the base block\'s own blast resistance (the engine copies the stock base\'s numbers: stone is 10, Java 6). Host tests also run it with mocks; not run on a PS4 for this row.')

EVIDENCE['f.vp_leftovers.suspicious_stew'] = ('PC-tested', 'Java run 2026-12-13: tools/oracle/run_all.py compared 9 items (stack 1, hunger 6, saturation 7.2, always edible) and 39 recipes (bowl, two mushrooms of either kind, the flower: shape and ingredients) with the game, and each recipe\'s flower with the effect and duration SuspiciousEffectHolder gives it (saturation 7, night vision 100, fire resistance 60, blindness 220, weakness 140, regeneration 140, jump boost 100, poison 220, wither 140 ticks), every value equal. Not compared: the picture, the bowl coming back and the effect being applied in play (the game applies the food effects). Host tests also run it with mocks; not run on a PS4 for this row.')

EVIDENCE['f.caves_cliffs_1.tinted_glass_blocks_light'] = ('built', 'scripts/updates/caves_cliffs_1/tinted_glass.lua registers a transparent block with blocks_light. Host tests/test_candles_water.lua checks registration and modules/blocks195/tests/test_blocks195.cpp checks attenuation 255 versus 0 on the same translucent model. No live propagation test or Java comparison.')

_RESONANCE = ('built', 'Java 26.3 SculkSensorBlock.tryResonateVibration and vibration_resonators tag compared to the relay. Host tests/test_sculk_resonance.lua covers both sensor types, timing, six-ray wool occlusion, chunk readiness and the four pitched sound variants. Playback range and ticking order use the 1.95 services. Console verification is open.')
EVIDENCE['c01.amethyst_block_resonance_1_20'] = _RESONANCE
EVIDENCE['c06.amethyst_resonance'] = _RESONANCE
