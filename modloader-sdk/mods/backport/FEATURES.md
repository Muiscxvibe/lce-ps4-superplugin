# Backport feature matrix (Java Edition 1.14 → 26.x on PS4 LCE 1.95)

Research date: 2026-11-29. Target: Minecraft PlayStation 4 Edition 1.95 (CUSA00265, Legacy Console Edition,
released 2019-09-09; its content update is PS4 1.91 "Village & Pillage", 2019-06-03). SDK baseline:
`modsdk-next` at `7c17a9d` (API-STATUS.md audit of 2026-11-21/28).

This file lists every content-bearing Java release from 1.14 to the newest one, and says for each feature
what the Backport mod can do today and what it waits for. [README.md](README.md) has the opt-in design.

## 1. Java releases covered

48 Java releases exist from 1.14 to 26.3. 19 of them carry content (marked **bold**: 18 named updates or drops,
plus 1.16.2 with the piglin brute); the rest are fix releases. 26.4 is announced and has snapshots and pre-releases, but is not released yet.

| Year | Releases (content drops in bold) | Drop name |
|---|---|---|
| 2019 | **1.14**, 1.14.1, 1.14.2, 1.14.3, 1.14.4 | Village & Pillage (the LCE 1.95 baseline) |
| 2019 | **1.15**, 1.15.1, 1.15.2 | Buzzy Bees |
| 2020 | **1.16**, 1.16.1, **1.16.2**, 1.16.3, 1.16.4, 1.16.5 | Nether Update (1.16.2 adds the piglin brute) |
| 2021 | **1.17**, 1.17.1 | Caves & Cliffs: Part I |
| 2021 | **1.18**, 1.18.1, 1.18.2 | Caves & Cliffs: Part II |
| 2022 | **1.19**, 1.19.1, 1.19.2, 1.19.3, 1.19.4 | The Wild Update |
| 2023 | **1.20**, 1.20.1, 1.20.2, 1.20.3, 1.20.4 | Trails & Tales |
| 2024 | **1.20.5**, 1.20.6 | Armored Paws |
| 2024 | **1.21**, 1.21.1 | Tricky Trials |
| 2024 | **1.21.2**, 1.21.3 | Bundles of Bravery |
| 2024 | **1.21.4** | The Garden Awakens |
| 2025 | **1.21.5** | Spring to Life |
| 2025 | **1.21.6**, 1.21.7 (a music disc and a painting), 1.21.8 | Chase the Skies |
| 2025 | **1.21.9**, 1.21.10 | The Copper Age |
| 2025 | **1.21.11** (2025-12-09) | Mounts of Mayhem |
| 2026 | **26.1** (2026-03-24), 26.1.1, 26.1.2 | Tiny Takeover (first year-numbered release) |
| 2026 | **26.2** (2026-06-16) | Chaos Cubed |
| 2026 | **26.3** (2026-09-15), the latest release | Wilderness Bound |
| 2026 | 26.4, planned for December 2026 (10 snapshots and 2 pre-releases so far) | Deep Freeze (not released) |

Sources (Minecraft Wiki): [Java Edition version history](https://minecraft.wiki/w/Java_Edition_version_history),
[1.14](https://minecraft.wiki/w/Java_Edition_1.14), [1.15](https://minecraft.wiki/w/Java_Edition_1.15),
[1.16](https://minecraft.wiki/w/Java_Edition_1.16), [1.16.2](https://minecraft.wiki/w/Java_Edition_1.16.2),
[1.17](https://minecraft.wiki/w/Java_Edition_1.17), [1.18](https://minecraft.wiki/w/Java_Edition_1.18),
[1.19](https://minecraft.wiki/w/Java_Edition_1.19), [1.20](https://minecraft.wiki/w/Java_Edition_1.20),
[1.20.5](https://minecraft.wiki/w/Java_Edition_1.20.5), [1.21](https://minecraft.wiki/w/Java_Edition_1.21),
[1.21.2](https://minecraft.wiki/w/Java_Edition_1.21.2), [1.21.4](https://minecraft.wiki/w/Java_Edition_1.21.4),
[1.21.5](https://minecraft.wiki/w/Java_Edition_1.21.5), [1.21.6](https://minecraft.wiki/w/Java_Edition_1.21.6),
[1.21.7](https://minecraft.wiki/w/Java_Edition_1.21.7), [1.21.9](https://minecraft.wiki/w/Java_Edition_1.21.9),
[1.21.11](https://minecraft.wiki/w/Java_Edition_1.21.11), [26.1](https://minecraft.wiki/w/Java_Edition_26.1),
[26.1 Snapshot 2](https://minecraft.wiki/w/Java_Edition_26.1_Snapshot_2) (name tag recipe),
[26.2](https://minecraft.wiki/w/Java_Edition_26.2), [26.3](https://minecraft.wiki/w/Java_Edition_26.3),
[26.4](https://minecraft.wiki/w/Java_Edition_26.4) (upcoming), [Saddle](https://minecraft.wiki/w/Saddle)
(1.21.6 recipe), [Name Tag](https://minecraft.wiki/w/Name_Tag). LCE side:
[Legacy Console Edition version history](https://minecraft.wiki/w/Legacy_Console_Edition_version_history),
[PlayStation 4 Edition 1.91](https://minecraft.wiki/w/PlayStation_4_Edition_1.91),
[PlayStation 4 Edition 1.95](https://minecraft.wiki/w/PlayStation_4_Edition_1.95), and the retail image itself
(`tools/data/vanilla_195.json`: 546 item registrations; `modules/entities195/base_mobs195.inc`: 56 cloneable mobs).

## 2. What PS4 1.95 already has, and what it lacks from Java 1.14

The PS4 1.91 update brought Village & Pillage: barrel, bell, blast furnace, campfire, cartography table,
composter, fletching table, grindstone, smithing table (no function, as in Java 1.14), smoker, stonecutter,
sweet berry bush, lantern, scaffolding, bamboo and the bamboo jungle, pillagers, ravagers, wandering traders,
trader llamas, raids, patrols, pillager outposts, Bad Omen and Hero of the Village. The image also registers
pandas, cats, phantoms, drowned, turtles, dolphins, the crossbow, the 1.14 stairs (andesite, diorite, granite,
smooth, mossy, end brick, red nether brick) and the `stone_slab_2..4` slab sets.

Gaps against Java 1.14 (the **Village & Pillage leftovers** group):

| Feature | Evidence | Status | Notes |
|---|---|---|---|
| ✅ Fox | no fox in the 96 EntityIO registrations; Backport: polar bear base, Java goals, model, sweet berries (no stalk, pounce, sleep) | doable now (approx.) | vp_leftovers |
| ✅ Suspicious stew | no `suspicious_stew` item | doable now (approx.) | `vp_leftovers/suspicious_stew`: nine items (one per effect, all named Suspicious Stew; the item limit is no longer 32), 39 recipes for the flowers of 1.14, effects and durations checked against the game |
| Separate black, brown, blue and white dyes | `dye` keeps the 1.12 data values | doable now (low value) | stock recipes match `dye@n`, so new dye items would not work in stock recipes |
| ✅ Cornflower, lily of the valley, wither rose | not in the 1.95 item list (`vp_leftovers/flowers`: cross plants of their own, wither rose hurts) | doable now (approx.) | no worldgen, no blue dye (1.95's is lapis), no suspicious stew |
| ✅ The 13 new walls | only `cobblestone_wall` (and its mossy data value) in the item list | doable now | `vp_leftovers/walls_114`: the other twelve, the game's WallBlock made of the stock block, oracle-checked numbers |
| Jigsaw and structure blocks | absent | not planned | developer blocks |
| 1.14 villager AI (schedules, gossip, job-site claims) | 1.91 lists "revamped trading" only | verify on console | engine work if missing |

## 3. Status legend

| Status | Meaning |
|---|---|
| **doable now** | Faithful with today's SDK APIs (items, tools, food, recipes, smelting, cube or box blocks with variants, scripted effects, potions, brewing, ores and one-chunk structures, events). |
| **doable now (approx.)** | Possible today with a visible or mechanical difference that is written down; such features default OFF or say so in their toggle. |
| **needs entity models** | A new mob model, animation or entity texture (`lce:entity_model`, agent-modsdk-models). |
| **needs block models** | Non-cube render shapes, cross plants, connected shapes, facing/axis placement, transparency kinds (agent-modsdk-blocks). |
| **needs block entities/screens** | Block entities with logic, custom screens, item slots in screens (agent-modsdk-blocks). |
| **needs worldgen** | Multi-chunk structures, cave biomes, Nether biomes, custom tree shapes, 3D biomes. |
| **needs engine work** | Changes to game code the SDK does not reach (world height, terrain noise, rendering, redstone, player input, sounds/discs, stock behaviour). |

Effort: **S** about a day, **M** two to five days, **L** one to three weeks, **XL** an engine project.

Capacity is a cross-cutting limit (§6): every mod together may add 32 items and 19 blocks (each block up to 16
variants), and the ID ledger keeps every key it ever saw. Rows marked doable now still need that capacity.

## 4. Feature matrix

Columns: **Feature** · **Ver** · **Cat** (B block, I item, M mob, W worldgen, X mechanic, E effect/enchantment,
U UI) · **APIs** · **Status** · **Effort** · **Toggle group** (`update.<id>`; the feature file is
`scripts/updates/<group>/<feature>.lua` when it exists). Rows marked ✅ ship in package `backport-1`.

### Village & Pillage leftovers (`vp_leftovers`) — see §2

### Buzzy Bees (`buzzy_bees`, 1.15)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| Bee (pollination, anger, sting, hive return) | 1.15 | M | entity model, AI goals | needs entity models | L | buzzy_bees |
| Bee nest (tree worldgen) and beehive (honey level, bees stored inside) | 1.15 | B | block entity with logic, worldgen on trees | needs block entities/screens | L | buzzy_bees |
| Honeycomb, honey bottle (food, cures poison) | 1.15 | I | register_item food, script | doable now (approx.) | S | buzzy_bees |
| Honey block (slows, no jump, slides, sticks to pistons) | 1.15 | B | register_block, BlockStepOn, set_motion | doable now (approx.) | M | buzzy_bees |
| Honeycomb block | 1.15 | B | register_block | doable now | S | buzzy_bees |
| Iron golem cracks and iron-ingot repair | 1.15 | X | stock mob interaction | needs engine work | M | buzzy_bees |

The honey items have no source without bees and hives, so the group waits for the bee model.
The honey bottle does not return a glass bottle (container items are missing) and drinks in 32 ticks, not 40.

### Nether Update (`nether`, 1.16 and 1.16.2)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Ancient debris, netherite scrap and ingot, debris smelting, Nether ore generation | 1.16 | B I W | register_block (diamond tier), register_item, register_smelting, register_feature (Nether ore) | doable now | S | nether |
| ✅ Block of netherite | 1.16 | B | register_block, recipes | doable now | S | nether |
| ✅ Netherite tools (upgrade in the crafting grid) | 1.16 | I | register_item tools, recipes | doable now (approx.) | S | nether |
| Netherite armour | 1.16 | I | register_item armour | doable now (approx.) | S | nether |
| Netherite items survive lava and fire | 1.16 | X | item entity behaviour | needs engine work | M | nether |
| Smithing-table upgrade screen (keeps enchantments) | 1.16 | U | screens with item slots | needs block entities/screens | M | nether |
| Crimson and warped stems, hyphae, planks, doors, trapdoors, fences, signs, buttons, plates, stairs, slabs | 1.16 | B | axis placement, door/fence models, recipe tags | needs block models | L | nether |
| Crimson and warped nylium, warped wart block, shroomlight | 1.16 | B | register_block | doable now | S | nether |
| Fungi, roots, nether sprouts, weeping and twisting vines | 1.16 | B | cross models | needs block models | M | nether |
| ✅ Soul soil | 1.16 | B | register_block | doable now | S | nether |
| Soul fire, soul torch, soul lantern, soul campfire | 1.16 | B | fire/torch/lantern models | needs block models | M | nether |
| ✅ Basalt, polished basalt (pillars) | 1.16 | B | axis placement | doable now (approx.) | S | nether |
| Blackstone family: blackstone, polished, bricks, cracked, chiseled, gilded | 1.16 | B | register_block variants, Nether ore blobs | doable now | S | nether |
| Blackstone stairs, slabs, walls, button, pressure plate | 1.16 | B | placement, connecting walls, redstone | needs block models | M | nether |
| Crying obsidian (light 10, dripping particles) | 1.16 | B | register_block, BlockTick + particles | doable now | S | nether |
| ✅ Nether gold ore (drops 2–6 nuggets) | 1.16 | B W | register_block drops, Nether ore feature | doable now | S | nether |
| Quartz bricks, chiseled and cracked nether bricks | 1.16 | B | register_block, recipes, smelting | doable now | S | nether |
| Chain | 1.16 | B | model | needs block models | S | nether |
| Respawn anchor | 1.16 | B X | player respawn point in the Nether | needs engine work | M | nether |
| Lodestone and lodestone compass | 1.16 | B X | compass target per item | needs engine work | M | nether |
| Target block | 1.16 | B | redstone output | needs engine work | M | nether |
| ✅ Soul Speed enchantment (boots, treasure; Java rule, walk speed ability, boot wear; no particles or sound) | 1.16 | E | register_enchantment, player state (on_ground, riding, block_below), set_abilities, damage_slot | doable now (approx.) | M | nether |
| ✅ Hoglin, zoglin (Java models, stats, loot, goals; eggs only: no natural spawns, breeding or zombification) | 1.16 | M | register_entity (polar bear base, java:hoglin / java:zoglin), entity model | doable now (approx.) | L | nether |
| ✅ Piglin, piglin brute (1.16.2), bartering (Java model, gold-armour neutrality, hoglin hunting, barter table, Overworld zombification; no crossbow, no bastions) | 1.16 | M | register_entity (zombie pigman base), entity model, Lua AI | doable now (approx.) | L | nether |
| ✅ Strider (pig class, floats on lava by script, Fire Resistance, cold skin out of lava, string drops, script spawns on Nether lava, piglin / baby jockeys, steered by warped fungus on a stick with Java's boost: native java:strider) | 1.16 | M | entity model, lava float script, entities195 strider195.inc | needs engine work | L | nether |
| ✅ Zombified piglin (new model and name: Java's piglin body with zombie arms, stock pigmen replaced by a clone) | 1.16 | M | entity model | needs entity models | M | nether |
| ✅ Warped fungus on a stick (steers a saddled strider, boost 140..980 ticks, 1 durability per boost, becomes a fishing rod when it breaks) | 1.16 | I | strider | needs entity models | S | nether |
| Crimson forest, warped forest, soul sand valley, basalt deltas | 1.16 | W | Nether biomes (refused today) | needs worldgen | XL | nether |
| Bastion remnants | 1.16 | W | multi-chunk jigsaw structures, loot | needs worldgen | L | nether |
| Ruined portals | 1.16 | W | one-chunk structure templates | doable now (approx.) | M | nether |
| Nether fossils | 1.16 | W | Nether structure templates | doable now (approx.) | S | nether |
| Pigstep music disc | 1.16 | I | music discs | needs engine work | M | nether |

Netherite tools: the tier is diamond with netherite durability (2031), speed (9) and +1 attack, which is the
Java netherite tier in LCE's combat. The upgrade is a shapeless craft (diamond tool + netherite ingot) and does not
keep enchantments until the smithing screen exists. Netherite armour can only use a stock armour layer, so it looks
like diamond armour when worn: it ships later behind `feature.netherite_armor`, default OFF.

### Caves & Cliffs: Part I (`caves_cliffs_1`, 1.17)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Copper ore, raw copper, copper ingot, block of copper, cut copper, ore generation, smelting | 1.17 | B I W | register_block variants, register_item, register_feature ore, register_smelting | doable now | S | caves_cliffs_1 |
| ✅ Copper oxidation (exposed, weathered, oxidized) and axe scraping | 1.17 | B X | random BlockTick, BlockUse, lce.player.get_slot, damage_held_item | doable now (approx.) | S | caves_cliffs_1 |
| Waxing with honeycomb | 1.17 | X | honeycomb (bees) | needs entity models | S | caves_cliffs_1 |
| ✅ Cut copper stairs and slabs (four stages, ageing, axe) | 1.17 | B | stair placement | doable now | S | caves_cliffs_1 |
| ✅ Waxed copper blocks: block, cut, chiseled, stairs, slabs (honeycomb, axe wax-off, craft recipes) | 1.17 | B X | waxed twin palette block `waxed_copper`, honeycomb BlockUse | doable now | S | caves_cliffs_1 |
| ✅ Lightning rod (oxidation, waxing, strike power, thunderstorm redirect within 128 blocks) | 1.17 | B X | axis boxes, LCE_BLOCK_REDSTONE_ROD, LightningStrike | needs engine work | M | caves_cliffs_1 |
| ✅ Spyglass (hold right click: zoom x10 and the scope overlay on the player's pane, letting go ends it; the pose is the bow's draw; players on other consoles are zoomed by their own console over a payload) | 1.17 | I U | `lce:player_zoom` 1.0 into the plugin zoom, lce:hud 1.10 `scope` | needs engine work | M | caves_cliffs_1 |
| ✅ Amethyst shard, block of amethyst | 1.17 | B I | register_block, register_item | doable now | S | caves_cliffs_1 |
| ✅ Amethyst buds and clusters, budding amethyst growth | 1.17 | B | cross models turned by the clicked face (LCE_PLACE_FACING_6) | doable now | M | caves_cliffs_1 |
| ✅ Amethyst geodes (one fixed 15-block template, 1 chunk in 24, centre Y 8..30) | 1.17 | W | structure template (one fixed shape, fits a chunk) | doable now (approx.) | M | caves_cliffs_1 |
| ✅ Tinted glass (blocks light) | 1.17 | B | transparent model with `blocks_light` | doable now | S | caves_cliffs_1 |
| ✅ Tuff, with 1.17 blob generation (Y 0–16) | 1.17 | B W | register_block, register_feature ore | doable now | S | caves_cliffs_1 |
| ✅ Calcite, smooth basalt | 1.17 | B | register_block | doable now | S | caves_cliffs_1 |
| ✅ Dripstone block | 1.17 | B | register_block | doable now | S | caves_cliffs_1 |
| Pointed dripstone (growth, falling, cauldron filling) | 1.17 | B X | model, falling block, cauldron | needs block models | L | caves_cliffs_1 |
| ✅ Deepslate family (cobbled, polished, bricks, tiles, chiseled, cracked) | 1.17 | B | register_block variants | doable now | S | caves_cliffs_1 |
| Deepslate layer and deepslate ores | 1.17 | W | replace stone low down | doable now (approx.) | M | caves_cliffs_1 |
| ✅ Raw iron and raw gold drops from stock ores (`lce:harvest_loot` 1.4 on the retail backend: a private vtable for the stock iron and gold ore) | 1.17 | X | harvest rules, blocks195 stock hooks | doable now (approx.) | M | caves_cliffs_1 |
| Moss block, moss carpet, rooted dirt | 1.17 | B | register_block (carpet = box) | doable now | S | caves_cliffs_1 |
| Azalea, flowering azalea, hanging roots, spore blossom, glow lichen | 1.17 | B | plant models | needs block models | M | caves_cliffs_1 |
| Cave vines and glow berries (food, light) | 1.17 | B I | vine model; food item | needs block models | M | caves_cliffs_1 |
| Big and small dripleaf | 1.17 | B | model, tilting | needs block models | M | caves_cliffs_1 |
| Candles and candle cakes | 1.17 | B | models, lighting | needs block models | M | caves_cliffs_1 |
| Powder snow and powder snow bucket, freezing | 1.17 | B X | no-collision block, BlockEntityInside, bucket item | needs engine work | M | caves_cliffs_1 |
| ✅ Goat (Java model, stats, wheat, milk, offspring, peaks spawns; no ram yet) | 1.17 | M | register_entity (cow base, java:goat), entity model | doable now (approx.) | M | caves_cliffs_1 |
| ✅ Axolotl (Java model, five skins, swim and bite; egg only: no lush caves, bucket or playing dead) | 1.17 | M | register_entity (cod base, java:axolotl), entity model | doable now (approx.) | M | caves_cliffs_1 |
| ✅ Glow squid + glow ink sac (Java model, tentacle pulse, emissive full-bright skin, 1-3 sacs; egg only: no cave spawns, no sign glow; the axolotl bucket is in the Axolotl row) | 1.17 | M I | register_entity (squid base), entity model, emissive layer | doable now (approx.) | M | caves_cliffs_1 |
| Glow item frame | 1.17 | I | hanging entity | needs entity models | M | caves_cliffs_1 |
| ✅ Sculk sensor (vibrations, comparator, wool occlusion) | 1.17 | B X | game events from the existing hooks, lib/vibrations.lua | needs engine work | L | wild |
| Light block | 1.17 | B | invisible light source | needs block models | S | caves_cliffs_1 |
| Cauldrons holding lava and powder snow | 1.17 | X | stock cauldron | needs engine work | M | caves_cliffs_1 |

Oxidation follows Java's `ChangeOverTimeBlock` for every copper family (0.0569 outer roll, then the neighbour rule within Manhattan 4: a younger neighbour stops it, odds f*f, ×0.75 for unweathered copper; `lib/weathering.lua`).

### Caves & Cliffs: Part II (`caves_cliffs_2`, 1.18)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| World height −64..320 | 1.18 | W | chunk format, lighting, every height constant | needs engine work | XL | caves_cliffs_2 |
| New terrain generation (3D noise, cheese/spaghetti/noodle caves, aquifers, large ore veins) | 1.18 | W | terrain generator | needs engine work | XL | caves_cliffs_2 |
| Mountain biomes: meadow, grove, snowy slopes, jagged, frozen and stony peaks | 1.18 | W | register_biome with height values | doable now (approx.) | M | caves_cliffs_2 |
| Lush caves and dripstone caves biomes | 1.18 | W | 3D cave biomes | needs worldgen | L | caves_cliffs_2 |
| 1.18 ore distribution | 1.18 | W | stock ore features | needs engine work | M | caves_cliffs_2 |
| Otherside music disc | 1.18 | I | music discs | needs engine work | M | caves_cliffs_2 |
| Simulation distance option | 1.18 | U | options | needs engine work | M | caves_cliffs_2 |

1.18 cannot be ported as such. The LCE chunk is 256 blocks high and starts at 0. Its lighting, saves,
network packets and every height test assume that, so −64..320 would mean rewriting the engine. The closest
optional approximations:

1. **Deepslate layer** (Part I row, `feature.deepslate_layer`, default OFF): large deepslate blobs replace stone
   below Y 16, with deepslate ore variants there. This gives the look of the deep layer, not the extra depth.
2. **1.18-style terrain preset for the Infinite world type**: the Rust terrain engine behind the streaming
   "Infinite" world type (ENGINE-RUST.md) could add a preset with 1.18-like noise caves, aquifers and taller
   mountains inside 0..255. This is engine work and is out of scope for the Lua mod.
3. **Mountain biomes** as new biomes with high `height_base`/`height_variation` (approximate shapes, no peaks).

### The Wild Update (`wild`, 1.19)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| Deep dark biome, ancient city | 1.19 | W | cave biome, very large structure | needs worldgen | XL | wild |
| ✅ Warden (Java model, keyframes, glow layers, sounds, stats, hearing, anger, sonic boom, dig) | 1.19 | M | java_model_geo, entity control, lib/vibrations.lua | needs entity models | XL | wild |
| Sculk block (xp drop), reinforced deepslate | 1.19 | B | register_block | doable now | S | wild |
| ✅ Sculk vein (one face per block), catalyst (xp spreading), shrieker (warning levels, summons the warden) | 1.19 | B | block models, game event bus | needs block entities/screens | L | wild |
| ✅ Echo shard (Creative only: no ancient city) | 1.19 | I | register_item (source: ancient city loot) | doable now | S | wild |
| ✅ Recovery compass (32 needle items swapped in the inventory, last death stored per player) | 1.19 | I | register_item x32, PlayerDeath, lce.store, set_slot | needs engine work | M | wild |
| Disc fragment 5, music disc 5 | 1.19 | I | music discs | needs engine work | M | wild |
| Mangrove swamp biome | 1.19 | W | register_biome; mangrove tree shape | doable now (approx.) | M | wild |
| Mangrove wood set, propagule, roots | 1.19 | B | axis placement, models, recipe tags | needs block models | L | wild |
| Mud (sinks 2 px), packed mud, mud bricks | 1.19 | B | register_block (box), recipes | doable now | S | wild |
| Making mud with a water bottle on dirt | 1.19 | X | stock potion use-on hook | needs engine work | S | wild |
| Mud brick stairs, slabs, walls | 1.19 | B | placement, walls | needs block models | S | wild |
| ✅ Frog (Java model, bite for slimes, swamp spawns; no tongue or jumps) | 1.19 | M | register_entity (rabbit base, java:frog), entity model | doable now (approx.) | M | wild |
| ✅ Tadpole (Java model, tail wave, grows into a frog after 24000 ticks, slimeball speeds it up; egg only, no frogspawn block or tadpole bucket) | 1.19 | M | register_entity (cod base), entity model | doable now (approx.) | M | wild |
| Frogspawn, froglights | 1.19 | B | needs frogs laying eggs | needs block models | M | wild |
| ✅ Allay (Java model and flying animation, hovers about, takes an item from a right click and follows that player; no item collecting, note block or duplication) | 1.19 | M | register_entity (parrot base, java:allay), entity model | doable now (approx.) | L | wild |
| Goat horn variants | 1.19 | I | item + custom audio; source is goats | needs entity models | S | wild |
| Tadpole, frogspawn, froglights | 1.19 | M B | entity models (froglights need frogs) | needs entity models | L | wild |
| Allay | 1.19 | M | entity model | needs entity models | L | wild |
| ✅ Goat horn variants (eight own-synthesised instruments, 7 s cooldown, random instrument on first use; no tooting animation, no screaming variants) | 1.19 | I | item + custom audio; source is goats | needs entity models | S | wild |
| ✅ Boats with chests (six woods; a chest on the boat's back, sneak-click opens 27 slots kept in entity tags; a broken boat leaves a chest block; also the missing spruce to dark oak boats) | 1.19 | I | EntityInteract on stock boats (OBS_BOAT), lce:screens, carrier entity | needs engine work | M | wild |
| ✅ Darkness effect (registered; the dimming is not drawn) | 1.19 | E | register_effect | needs engine work | M | wild |
| ✅ Swift Sneak enchantment (leggings, treasure; walk speed ability scaled while sneaking) | 1.19 | E | register_enchantment, player state, set_abilities | doable now (approx.) | M | wild |

### Trails & Tales (`trails_tales`, 1.20; 1.20.2–1.20.4 were small)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| Cherry grove biome | 1.20 | W | register_biome; cherry tree shape | doable now (approx.) | M | trails_tales |
| Cherry wood set, cherry leaves, pink petals | 1.20 | B | axis placement, leaves, models, recipe tags | needs block models | L | trails_tales |
| ✅ Bamboo block, bamboo planks, bamboo mosaic (with the whole planks set, stairs, slabs, fuel and fire odds) | 1.20 | B | register_block variants (vertical only) | doable now (approx.) | S | trails_tales |
| Bamboo raft | 1.20 | I | boat entity | needs engine work | M | trails_tales |
| Chiseled bookshelf | 1.20 | B | block entity, 6 states | needs block entities/screens | M | trails_tales |
| ✅ Pottery sherds (20) | 1.20 | I | register_item (budget) | doable now | S | trails_tales |
| ✅ Decorated pot | 1.20 | B | model, block entity | needs block entities/screens | M | trails_tales |
| ✅ Suspicious sand and gravel, brush, archaeology | 1.20 | B I X | block entity, brushing | needs block entities/screens | L | trails_tales |
| Trail ruins | 1.20 | W | multi-chunk structure | needs worldgen | L | trails_tales |
| ✅ Sniffer, sniffer egg, torchflower, pitcher plant | 1.20 | M B | entity model, crop models | needs entity models | L | trails_tales |
| ✅ Camel | 1.20 | M | entity model, two riders | needs entity models | L | trails_tales |
| Hanging signs | 1.20 | B | model, sign block entity | needs block entities/screens | M | trails_tales |
| ✅ Smithing templates and armour trims (18 patterns x 11 materials, the pattern drawn over the worn piece by a HumanoidArmorLayer pass; applied at a smithing table from a hotbar row; stored as the item tag LceTrim) | 1.20 | I | engine: armour layer hook (models195), tag read; Lua: hotbar smithing | needs engine work | L | trails_tales |
| New smithing table screen | 1.20 | U | screens with slots | needs block entities/screens | M | trails_tales |
| ✅ Calibrated sculk sensor (frequency filter) | 1.20 | B | lib/vibrations.lua | needs engine work | M | wild |
| Piglin head | 1.20 | B | skull model | needs entity models | S | trails_tales |
| Relic music disc | 1.20 | I | music discs | needs engine work | M | trails_tales |
| Two-sided and waxed signs | 1.20 | X | stock sign | needs engine work | M | trails_tales |

### Armored Paws (`armored_paws`, 1.20.5)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Armadillo, armadillo scute (pig base, scute shedding, rolling up / peeking / unrolling on a hurt; no scare radius) | 1.20.5 | M I | register_entity (java:armadillo), register_item, entity model | doable now (approx.) | M | armored_paws |
| ✅ Brush (feather, copper ingot, stick; brushes a scute off an armadillo; no archaeology blocks in 1.95) | 1.20 | I | register_item, recipe, EntityInteract | doable now (approx.) | M | armored_paws |
| ✅ Sniffer (polar bear base: dig cycle, torchflower seed / pitcher pod; no egg block) | 1.20 | M | register_entity (java:sniffer), entity model | doable now (approx.) | M | trails_tales |
| ✅ Sniffer egg (three crack stages, hatches 24000 / 12000 ticks on moss into a baby sniffer; no egg laying, full cube) | 1.20 | B | register_block, random tick, spawn_entity | doable now (approx.) | M | trails_tales |
| ✅ Camel (horse base: two seats, sitting; no dash, no cactus breeding, horse box) | 1.20 | M | register_entity (java:camel), entity model | doable now (approx.) | M | trails_tales |
| ✅ Nautilus (cod base: swim, panic; no taming, riding or zombie nautilus) | 1.21.11 | M | register_entity (java:nautilus), entity model | doable now (approx.) | M | mounts_of_mayhem |
| ✅ Happy ghast and harnesses (parrot base: four seats, ridden flight; no goggles, leashing or tempting) | 1.21.6 | M I | register_entity (java:happy_ghast), entity model | doable now (approx.) | M | chase_the_skies |
| ✅ Dried ghast (four hydration stages by random tick next to water, hatches a ghastling; a full cube) | 1.21.6 | B | register_block, random tick, spawn_entity | doable now (approx.) | M | chase_the_skies |
| Wolf armour (durability, dyeing, cracks, worn layer; no 0.2 inflation, dye recolour replaces) | 1.20.5 | I | wolf layer rendering | needs entity models | M | armored_paws |
| ✅ Wolf variants (the nine skins by biome: wild, tame and angry pictures through a WolfRenderer::getTextureLocation hook; Java's own pictures; Java's baby wolf model and pictures) | 1.20.5 | M | entity textures, `lce.entity_model_param_id` kind 7 | needs entity models | M | armored_paws |

### Tricky Trials (`tricky_trials`, 1.21)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Infested, Oozing and Weaving effects, potions and brewing | 1.21 | E | register_effect, register_potion, register_brewing, EntityDamage/EntityDeath, lce.nbt | doable now (approx.) | M | tricky_trials |
| Wind Charged effect | 1.21 | E | needs the breeze rod | needs entity models | S | tricky_trials |
| ✅ Polished tuff, tuff bricks, chiseled tuff, chiseled tuff bricks | 1.21 | B | register_block variants, recipes | doable now (approx.) | S | tricky_trials |
| Tuff stairs, slabs, walls | 1.21 | B | placement, walls | needs block models | S | tricky_trials |
| ✅ Chiseled copper (with oxidation) | 1.21 | B | register_block variants, recipes | doable now (approx.) | S | tricky_trials |
| ✅ Copper grate | 1.21 | B | transparent cube | doable now | S | tricky_trials |
| ✅ Copper trapdoor | 1.21 | B | the game's TrapDoorBlock (metal), hand opening by script | doable now | S | tricky_trials |
| ✅ Deepslate walls (cobbled, polished, bricks, tiles) | 1.17 | B | the game's WallBlock made of the block | doable now | S | caves_cliffs_1 |
| ✅ Blackstone, polished blackstone and brick walls | 1.16 | B | the game's WallBlock made of the block | doable now | S | nether |
| ✅ Mud brick wall | 1.19 | B | the game's WallBlock made of the block | doable now | S | wild |
| ✅ Tuff, polished tuff and tuff brick walls | 1.21 | B | the game's WallBlock made of the tuff block (late_blocks) | doable now | S | tricky_trials |
| ✅ Copper door | 1.21 | B | the game's DoorBlock (metal) and DoorItem, hand opening by script | doable now | M | tricky_trials |
| ✅ Crimson and warped doors | 1.16 | B | the game's DoorBlock (wood) and DoorItem | doable now | S | nether |
| ✅ Copper bulb | 1.21 | B | register_block states (4 stages, waxed, lit 15 / 12 / 8 / 4), when_powered / when_unpowered native swap, comparator 15 when lit, Java's toggle sound, waxed-block recipes | doable now | M | tricky_trials |
| Crafter | 1.21 | B | block entity, screen, redstone | needs block entities/screens | L | tricky_trials |
| Trial chambers | 1.21 | W | multi-chunk jigsaw | needs worldgen | XL | tricky_trials |
| ✅ Trial spawner, vault, trial key, ominous trial key (state machines, rewards, persistent per-block data) | 1.21 | B I | lib/block_data.lua, lib/levels.lua | needs engine work | L | tricky_trials |
| ✅ Breeze (model, wind burst shot), wind charge, breeze rod | 1.21 | M I | entity model; projectile model | needs entity models | L | tricky_trials |
| ✅ Bogged (Java model, poison arrows) | 1.21 | M | entity texture | needs entity models | M | tricky_trials |
| ✅ Mace, heavy core (smash attack; no Density, Breach, Wind Burst) | 1.21 | I E | fall distance, player motion, heavy core model; source is vaults | needs block entities/screens | M | tricky_trials |
| ✅ Ominous bottle, Bad Omen, Trial Omen (no Raid Omen) | 1.21 | I E | raid code identity checks | needs engine work | M | tricky_trials |
| Flow and guster sherds, banner patterns, flow and bolt trims | 1.21 | I | items; patterns and trims render | needs engine work | M | tricky_trials |
| Creator and Precipice music discs, new paintings | 1.21 | I | discs, painting list | needs engine work | M | tricky_trials |

The three effects are scripted: Infested spawns 1–2 silverfish with a 10% chance when the entity is hurt,
Oozing spawns two medium slimes on death, Weaving places 2–3 cobwebs on death. Brewing is the Java one:
awkward potion + stone, slime block or cobweb, 3:00, with the automatic splash, lingering and arrow forms. The
effects show the default icon frame (the loader and effects195 disagree on `icon_texture`, so no value loads), and the faster movement through cobwebs that Weaving
gives in Java is not done. Hurt detection for players polls health on the server tick because the SDK has no player
damage event. Chiseled variants are crafted from two blocks stacked (Java uses two slabs; same material cost).

### Bundles of Bravery (`bundles_of_bravery`, 1.21.2)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Bundles (16 colours; contents in the item NBT, click insert / extract in the player's inventory, weight tooltip; no contents grid) | 1.21.2 | I U | InventoryClick, lce.player cursor, lce.nbt | needs block entities/screens | L | bundles_of_bravery |
| Field masoned and bordure indented banner patterns | 1.21.2 | I | banner pattern list | needs engine work | M | bundles_of_bravery |
| Ender pearl chunk loading, faster portal cooldown, slime-block fall rule | 1.21.2 | X | stock behaviour | needs engine work | M | bundles_of_bravery |

### The Garden Awakens (`garden_awakens`, 1.21.4)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| Pale garden biome | 1.21.4 | W | register_biome; dark-oak-shaped pale oak trees | doable now (approx.) | M | garden_awakens |
| Pale oak wood set | 1.21.4 | B | axis placement, models, recipe tags | needs block models | L | garden_awakens |
| Pale moss block and carpet | 1.21.4 | B | register_block (carpet = box) | doable now | S | garden_awakens |
| Pale hanging moss, eyeblossom (opens at night) | 1.21.4 | B | plant models | needs block models | M | garden_awakens |
| ✅ Creaking (the heart block is another agent's) | 1.21.4 | M B | entity model, block entity | needs entity models | L | garden_awakens |
| Resin block, resin bricks, chiseled resin bricks | 1.21.4 | B | register_block variants | doable now | S | garden_awakens |
| Resin clump | 1.21.4 | I | register_item; source is the creaking heart | needs entity models | S | garden_awakens |
| Resin brick stairs, slabs, walls | 1.21.4 | B | placement, walls | needs block models | S | garden_awakens |

### Spring to Life (`spring_to_life`, 1.21.5)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Warm and cold cows, pigs and chickens (clone types with Java's models and pictures; stock animals of cold / warm biomes are replaced) | 1.21.5 | M | entity textures | needs entity models | M | spring_to_life |
| ✅ Blue and brown eggs (laid by cold / warm chickens, thrown, hatch variant chicks) | 1.21.5 | I | throwable items; source is the chicken variants | needs entity models | S | spring_to_life |
| Leaf litter, wildflowers, bush, firefly bush, cactus flower, short and tall dry grass | 1.21.5 | B | plant models | needs block models | M | spring_to_life |
| Fallen trees | 1.21.5 | W | structure templates with sideways logs | doable now (approx.) | S | spring_to_life |
| Wolf sound variants | 1.21.5 | X | per-variant sounds | needs entity models | S | spring_to_life |

### Chase the Skies (`chase_the_skies`, 1.21.6 and 1.21.7)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Craftable saddle (3 leather + 1 iron ingot) | 1.21.6 | X | register_recipe (stock output) | doable now | S | chase_the_skies |
| Happy ghast, ghastling, dried ghast, harnesses | 1.21.6 | M B I | entity model, riding | needs entity models | L | chase_the_skies |
| Player locator bar | 1.21.6 | U | lce.hud, lce.player | doable now (approx.) | M | chase_the_skies |
| Leashing several mobs, shears removing saddles | 1.21.6 | X | stock leash code | needs engine work | M | chase_the_skies |
| Tears and Lava Chicken music discs, Dennis painting | 1.21.6–7 | I | discs, paintings | needs engine work | M | chase_the_skies |

### The Copper Age (`copper_age`, 1.21.9)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Copper tools (sword, pickaxe, axe, shovel, hoe) | 1.21.9 | I | register_item tools, recipes | doable now | S | copper_age |
| ✅ Copper nugget (9 nuggets ↔ 1 ingot) | 1.21.9 | I | register_item, recipes | doable now | S | copper_age |
| ✅ Copper armour | 1.21.9 | I | register_item armour; stock layer look | doable now (approx.) | S | copper_age |
| Copper horse armour | 1.21.9 | I | horse armour layer; armour 4; engine hooks listed in NOTES-copper-age.md | needs engine work | M | copper_age |
| ✅ Copper torch, copper lantern, copper bars, copper chain | 1.21.9 | B | the game's TorchBlock / ThinFenceBlock, block models, four stages and waxed with Java's pictures (torch flame particle open: NOTES-copper-age.md) | doable now | M | copper_age |
| ✅ Copper chest | 1.21.9 | B | 27-slot storage block (cube look), eight names, oxidation keeps the contents | doable now (approx.) | S | copper_age |
| Copper golem, copper golem statue | 1.21.9 | M B | entity model, item sorting | needs entity models | L | copper_age |
| ✅ Shelves (13 woods) | 1.21.9 | B | block models, block_data slots, armour-stand item display, hotbar swap | doable now (approx.) | M | copper_age |
| Mannequin | 1.21.9 | M | player-shaped entity | needs engine work | M | copper_age |

### Mounts of Mayhem (`mounts_of_mayhem`, 1.21.11)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Spears (seven tiers: recipes, Java's pictures, the KineticWeapon charge, the husk's iron spear and SpearUseGoal; the jab, Lunge and the 32 x 32 in-hand picture are open, see PARITY.md) | 1.21.11 | I E | held-use charge input | needs engine work | M | mounts_of_mayhem |
| Nautilus, zombie nautilus, nautilus armour, Breath of the Nautilus | 1.21.11 | M I E | entity model, riding | needs entity models | L | mounts_of_mayhem |
| ✅ Camel husk (the camel clone, no breeding; a 1 in 10 first husk of a natural group rides one with a parched), parched (skeleton variant, Weakness arrows, desert weight 50) | 1.21.11 | M | entity models and textures, EntitySpawn jockey roll | needs entity models | M | mounts_of_mayhem |
| ✅ Zombie horseman (a natural zombie horse in plains / savanna / snowy plains carries a zombie with an iron spear; clone type, rider by script) | 1.21.11 | M | spawn_entity + lce.entity.mount | doable now (approx.) | S | mounts_of_mayhem |
| Netherite horse armour | 1.21.11 | I | horse armour layer | needs engine work | M | mounts_of_mayhem |

### Tiny Takeover (`tiny_takeover`, 26.1)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| ✅ Name tag recipe (paper + any nugget, shapeless) | 26.1 | X | register_recipe (stock output) | doable now | S | tiny_takeover |
| Golden dandelion (freezes baby mob ageing) | 26.1 | B X | cross model; stock mob interaction | needs block models | M | tiny_takeover |
| New baby mob models and sounds | 26.1 | M | entity models | needs entity models | L | tiny_takeover |
| Trade changes (wandering trader name tags, librarian candles) | 26.1 | X | trade tables | needs engine work | M | tiny_takeover |
| Night vision adds light instead of scaling it | 26.1 | X | lighting | needs engine work | M | tiny_takeover |

### Chaos Cubed (`chaos_cubed`, 26.2)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| Cinnabar and sulfur blocks: polished, bricks, chiseled | 26.2 | B | register_block variants | doable now | S | chaos_cubed |
| Cinnabar and sulfur stairs, slabs, walls | 26.2 | B | placement, walls | needs block models | S | chaos_cubed |
| Potent sulfur (geysers, noxious gas), sulfur spike | 26.2 | B X | models, gas particles and damage | needs block models | M | chaos_cubed |
| ✅ Sulfur cube (sizes, absorbed-block archetypes, bucket: Java's model and archetype data, swallow / shear / bucket / TNT fuse / hot contact / knockback / push; pig-class base, hop by script) | 26.2 | M | entity model, lce:entity_control | needs engine work | L | chaos_cubed |
| Sulfur caves biome | 26.2 | W | cave biome | needs worldgen | L | chaos_cubed |
| Sulfur springs | 26.2 | W | structure templates | doable now (approx.) | S | chaos_cubed |
| Bounce music disc | 26.2 | I | music discs | needs engine work | M | chaos_cubed |

### Wilderness Bound (`wilderness_bound`, 26.3)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| Dappled forest biome with poplar trees | 26.3 | W | register_biome, register_feature tree | doable now (approx.) | M | wilderness_bound |
| Poplar wood set and boats | 26.3 | B I | axis placement, recipe tags, boats | needs block models | L | wilderness_bound |
| Red shrub, shelf mushroom (bouncy) | 26.3 | B | plant models | needs block models | M | wilderness_bound |
| Straw bed (single use, skips the night, no spawn point) | 26.3 | B X | box block, BlockUse, lce.world.set_time | doable now (approx.) | S | wilderness_bound |
| Cushions (sittable, 16 colours) | 26.3 | B X | seat entity | needs engine work | M | wilderness_bound |
| Wool and concrete stairs and slabs | 26.3 | B | stair placement; bottom slabs only today | needs block models | S | wilderness_bound |
| Abandoned camp structure | 26.3 | W | one-chunk structure template | doable now (approx.) | S | wilderness_bound |
| Explorer maps for camps and structures | 26.3 | I | map decorations | needs engine work | M | wilderness_bound |

### Deep Freeze (`deep_freeze`, 26.4, not released yet; rows follow the snapshots and may change)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| Calcite family: polished, bricks, pillar; packed ice bricks, chiseled packed ice, snow bricks, chiseled soulshale | 26.4 | B | register_block variants | doable now | S | deep_freeze |
| Their stairs, slabs and walls | 26.4 | B | placement, walls | needs block models | S | deep_freeze |
| Brittle ice (cracks under weight), icicle (falls), ice crystal | 26.4 | B X | models, falling blocks | needs block models | M | deep_freeze |
| Ice caves biome, crevasses | 26.4 | W | cave biome | needs worldgen | L | deep_freeze |
| Frostbite (zombie variant) | 26.4 | M | entity texture | needs entity models | M | deep_freeze |
| Freezing effect, potion and arrow | 26.4 | E | register_effect (slowness clone), register_potion | doable now (approx.) | S | deep_freeze |
| Ice ball | 26.4 | I | throwable (snowball look) | doable now (approx.) | S | deep_freeze |
| Flurry music disc | 26.4 | I | music discs | needs engine work | M | deep_freeze |

### UI and options across versions (`ui`)

| Feature | Ver | Cat | APIs | Status | Effort | Group |
|---|---|---|---|---|---|---|
| Java recipe book behaviour, creative tab reorganisation (1.19.3), bundle tooltips | various | U | stock UI movies | needs engine work | L | ui |
| Accessibility options, narrator, chat drafts, friends list, game-rule screen | various | U | stock UI | needs engine work | L | ui |
| Graphics options (simulation distance, chunk fade, anisotropic filtering) | various | U | renderer | needs engine work | L | ui |

## 5. Counts

Counted over the rows of §4 and the §2 gap table (223 rows; a row can group several Java features):

| Status | Rows |
|---|---:|
| doable now | 47 |
| doable now (approx.) | 49 |
| needs entity models | 29 |
| needs block models | 28 |
| needs block entities/screens | 11 |
| needs worldgen | 8 |
| needs engine work | 49 |
| verify on console / not planned | 2 |

Top 20 doable-now features by player value (✅ = in `backport-1`): netherite materials ✅, netherite tools ✅,
block of netherite ✅, copper ore and blocks ✅, copper tools ✅, copper oxidation ✅, trial potions ✅, name tag
recipe ✅, saddle recipe ✅, copper nugget ✅, tuff and tuff blocks ✅, chiseled copper ✅, nether gold ore,
blackstone family, crying obsidian, amethyst, deepslate family, mud blocks, quartz and nether bricks, ruined
portals (approx.).

`tests/test_features_md.py` recounts these numbers from the tables, so this table cannot drift.

## 6. Cross-cutting engine items (ordered by how much they unblock)

| # | Item | Unblocks |
|---|---|---|
| E1 | **Catalog capacity.** All mods together may add 32 items (the native catalog has 64 entries, Steel/Lucky use the rest) and 19 blocks (the free IDs probed on the console); the ledger never frees a key. A full backport needs several hundred items and blocks. | everything past the first ~30 items |
| E2 | **Placeholders for removed mods** (gap G7). The 1.95 block decoder crashes on an unknown block ID. Until this exists Backport keeps used content registered ("dormant", README §5). | safe uninstall |
| E3 | **Recipe tags**: stock recipes accept mod planks, logs, stone kinds. | every wood set, stone variants in stock recipes |
| E4 | **Facing and axis placement** for mod blocks (logs, pillars, stairs). | wood sets, basalt, froglights, stairs |
| E5 | **Custom armour layers.** | netherite and copper armour look, trims, wolf armour |
| E6 | **Music discs and paintings.** | 11 discs, painting sets |
| E7 | **Redstone power** read/write for mod blocks. | copper bulb, target block, crafter, lightning rod |
| E8 | **Player state reads** (sneaking, fall distance writes, use-hold time). | Swift Sneak, mace, spears |
| E9 | **Per-variant food effects / item variants.** | suspicious stew, potion-like foods |
| E10 | **Nether/End biomes and cave biomes.** | Nether Update biomes, lush/dripstone/deep dark/sulfur/ice caves |
| E11 | **Multi-chunk structures.** | bastions, trial chambers, trail ruins, ancient cities |
| E12 | **Stock item hooks** (water bottle on dirt, honeycomb on stock blocks, stock drop overrides, container return). | mud, raw ores, honey bottle |
| E13 | **World height and terrain** (1.18). | not realistic; see the 1.18 section |

## Resume: blocks A

State at branch `bp/blocks-a-1206` (2026-12-06). The material families were already shipped by the earlier `agent/blocks-a` work (wood sets
mangrove / cherry / bamboo / pale oak, tuff + polished / bricks / chiseled with stairs, slabs, walls, deepslate family, copper palette with
oxidation, mud family, moss, calcite, amethyst and clusters, sculk, reinforced deepslate, resin); several §4 rows above were stale and are fixed
as they are verified. Done this round: waxed copper blocks (`copper_waxing`, twin palette block `waxed_copper`, honeycomb / axe / recipes /
lightning), amethyst geodes (`amethyst_geode`, first use of the new registry kind `structures` -> `lce.register_structure`).
Still open in this area, none doable from Lua: stonecutter recipes (no SDK recipe kind), mud's 2 px collision, wood sounds (no new sound types),
geode cracks and in-hollow clusters, boats, mud from a water bottle (E12),
moss bone meal, mangrove / cherry / pale garden biomes and trees (biomes195, not touched). Next candidate: check `lib/trees.lua` trees against
Java shapes, then the `deep_freeze` calcite family once 26.4 content is confirmed.
## Resume: blocks B (2026-12-06, branch bp/blocks-b-1206)

Done this round: netherite upgrade crafts keep enchantments, name, repair cost and wear (`lib/smithing.lua`, CraftAssemble); Java lantern
placement and support for soul and copper lanterns (`lib/lanterns.lua install_rule`). Host tests: `tests/test_smithing.lua`, `tests/test_lanterns.lua`
(in `tests/run.sh`).

Still open in this area, and what each waits for:
- Real smithing screen with template slot: needs smithing template items (none registered) and a screen that carries item tags (`lce.screen.set`
  takes item/aux/count only, so tags would be lost; the grid craft is the working path).
- Stonecutter recipes: needs an engine recipe kind (no stonecutting list in the SDK).
- Silk-touch-only nest drop, bees kept in the dropped hive: the retail backend does not advertise the harvest-loot extension.
- Candles put out by water or lit by flaming arrows: stock arrows report no block hits; waterlogging does not exist for mod blocks.
- Pitch-based placement uses `lce.player.state().pitch`; not yet run on a PS4 (ties at pitch 0 choose standing).
## Resume: parity

Branch `bp/parity-1206` (head after this note: see git log). Done: mace enchantments restored in `mod.json` (a merge had dropped them), chiseled copper
recipe now Java-only, Swift Sneak (`wild/swift_sneak`, walk speed ability trick, unverified on console), enchantment registration gate
(`R.apply` gate + `backport.ever.ench.<key>` marks; an enchantment cannot be hidden, so it registers only when its feature is or was on), PARITY.md
round 17. Next, in order: (1) console-verify Swift Sneak; if the ability trick works, Soul Speed (boots, soul sand / soul soil, treasure, Java
speed modifier and boot wear) can reuse it; (2) FEATURES.md rows are stale for many shipped files (archaeology, brush, copper armour, hoglin...):
mark them with the checkmark and update the counts (`tests/test_features_md.py` recounts); (3) engine-bound items listed at the end of PARITY.md
round 17 (spyglass zoom, bundle, recovery compass, discs, trims, poses) need the engine items E5/E6/E8 first.
## Resume: redstone B

Branch `bp/redstone-b-1206`. Option: **Java redstone** (`feature.java_redstone`, default off, needs `backport.enabled`); native side `plugin/javaredstone_lce.cpp` + a cell read by every thunk (`page+0x4010`, refreshed by each module's pump). Round 12 (all Unicorn-tested against the retail image with stock-bytes controls, PARITY.md rows updated):
- Note block: entry thunk checks the option, off = displaced prologue + retail body (`run_noteblock_test.sh`).
- Hopper cross-tick cooldown (`0x3658e5`, `hopperfull_lce.cpp`, `run_hopperticked_test.sh`).
- Comparator census (vtable +0x408/+0x410): every Java analog block that exists in 1.95 is covered; Lua BlockAnalog / comparator_output added for beehive, bee nest, respawn anchor, decorated pot (pot updates the comparator late: no neighbour-update API).
- Piston quasi-connectivity: positions asked equal Java's 11; stock's block-entity exception (`0x53595d`) fixed under the option (`run_pistonquasi_test.sh`).
- Round 12b: neighbour-update order proven equal to Java (see PARITY); observer onPlace fixed under the option (`run_observeronplace_test.sh`); `lce.set_block` of an identical state now also runs `Level::updateNeighborsAt` (decorated pot comparator updates). Still open: Java's flags-18 onPlace unpower (we send shape updates), and BUD checks for other blocks (pistons, dispensers, lamps react to neighbour updates exactly as Java: not traced individually).
- Console test: option on: piston beside a trapped chest-powered upper neighbour extends; hopper chains keep Java cooldown parity; note block with option off plays stock instruments; flip live.

## Resume: mobs

Done on bp/mobs-1206: glow squid + glow ink sac, tadpole, allay (see PARITY.md "Mobs round 2"). Next, by impact (engine work and .text patches are allowed, never "impossible"):
1. Allay item collecting: needs a native query for dropped item entities (item id) near the mob, then fly there, pick up, deliver to the liked player; note block liking; amethyst duplication + jukebox dance.
2. Frogspawn block (frog lays it, hatches 3600-12000 ticks into 2-6 tadpoles) + tadpole bucket; froglights drop when a frog eats a magma cube.
3. Natural spawns for glow squid / axolotl (underground water: Lua or native spawn rule with Y < 30 and light 0 in the backport caves).
4. Piglin, piglin brute, strider, zombified piglin, bartering (models via tools/java_model_geo.py; Java classes monster.piglin / animal.strider).
5. Wolf variants (8), warm/cold cow, pig, chicken; baby squid and other new baby models; copper-golem polish; sulfur cube; frostbite; camel husk.
Tips: java_model_geo.py now follows generic parents (AbstractPiglinModel<S>); a model's geometry identifier must be geometry.<id> (copy + rename the .geo.json for a second skin); lib/etags.lua keeps named values in an entity's Tags (saved with the world); lib/noteplays.lua reads the note block queue (lce.world.note_plays, world_access 1.14). Server halves: modhost.patch hunks are hand-appended unified diffs against the live tree (make-modhost-patch.sh lists the files); compile with compile-modhost-tu.py on a cp -a of agent-modsdk-dec05-srv under .tmp.
Method: tools/java_model_geo.py <jar> <class> <id> (squid's loop needs a hand generator, see gen_squid_geo.py), tools/gen_pose_clips.py for code-animated models, tools/draw_entity_art.py for own art, add mod.json entity_models by hand, catalog.lua, tests/test_mobs.lua + mock_lce.lua, native behaviours in modules/entities195/*.inc with a Unicorn-less host test (tests/test_allay195.cpp is the smallest template).
## Resume: redstone A

Branch `bp/redstone-a-1206`. Round 2 done:
- **Thrown-projectile hit hook** (`modules/blocks195/thrown195.h`, armed in `b195_hook_install`): 1.95 dispatches `onHit` of Snowball / ThrownEgg / ThrownEnderpearl / ThrownExpBottle / ThrownPotion
  through the SECONDARY (Projectile, this+0x440) vtable `+0x20` thunks (tick `0x6e26a7`), never the primary `+0x880`; those five thunks are swapped (RELRO, pinned).
  HitResult: BlockPos at +0, type +0xc (1 block), entity +0x20; face and hit location are the entry of the flight segment into the cube (Java clip). A block hit on a target block
  powers it (strength from face + location, **8-tick** reset); `LCE_EV_PROJECTILE_HIT` (block = hit block, as Java's PROJECTILE_LAND at the block pos) reaches the sculk sensor.
  ThrownTrident (`0x8a200006`) sticks via the AbstractArrow tick and now powers target blocks through the arrow route (20 ticks). Also fixes projectiles195's kind hit report
  (it patched the primary slot the tick never calls; the Snowball hook now dispatches through it). Unicorn: `tests/test_unicorn_thrown195.py` (80 checks, real thunks).
- **Honey block carries entities** (Java 1.15 moveStuckEntities): `plugin/stickypiston_lce.cpp` 4th entry (`0x53b150` moveCollidedEntities wrapped, thunk `plugin/pistonstuck195.h`) calls
  `b195_piston_stuck` (blocks195). Unicorn: `tests/retail/emulate_pistonstuck195.py`; host test in test_blocks195.
- **Crafter**: the scheduled craft is saved per dimension on WorldUnload and restored with the ticks left (`crafter:<dim>` store key).
- **Daylight detector**: `updateSignalStrength` traced, same as Java (PARITY).
Round 3 (branch head in git log, merged with integrate/eu-official): 
- **Dedicated server port**: `server/new/Minecraft.World/LceRsaCore.h` (engine-free rules, host test `server/tests/test_rsa_core.cpp`, in `make test`) + `LceModRedstoneA.h` (engine glue) + hooks in `Throwable::tick`, `Arrow::tick`, `PistonPieceEntity::tick`, `PlaceholderTile` (getSignal / isSignalSource / tick) + `LceModHost::projectile_hit` / `register_redstone_a` (plan blocks with TARGET / ROD / sticky+honey_slide). All in `modhost.patch` (regenerate with make-modhost-patch.sh; the copy is /media/codey/Foundry/minecraft-lce-work/bp-redstone-a-srv). TUs compiled with compile-modhost-tu.py: Throwable, Arrow, PistonPieceEntity, LceModHost, Connection. Full link / local server not run.
- **Arrow and trident PROJECTILE_LAND + exact target hits** (console): `plugin/arrowland_lce.cpp` + `arrowland195.h` wrap the AbstractArrow tick 0x183e0; blocks195 `b195_arrow_tick_pre/post` (inGround +0x488, hit = start + motion). Unicorn `tests/retail/emulate_arrowland195.py` (plugin/run_arrowland_test.sh), host checks in test_blocks195. The old entityInside arrow route is switched off once the hook is live.
- **Honey isSupportedBy**: done on the server (exact). Console still x/z clause only.
Open, in order:
1. Lightning rod channeling strike (console): on a trident landing in a rod (arrow hook already sees the landing: `type == 0x8a200006`), when thundering + channeling + canSeeSky(pos.above()) make a bolt: `operator new(0x478)` 0xe70fd0, ctor 0x418840 (this, level, visual=0, x, y+1, z in xmm0..2; its moveTo already reaches `lightning_move`, which powers the rod), shared_ptr via control block + 0x696980, `Level vt +0x1d0` addGlobalEntity (see the natural strike at 0xcf6818..0xcf68c2). Still to find: isThundering, trident channeling enchant read. The server source has no trident. Waterlogging: Blocks B's API is not on integrate yet: leave the rod's two-member family; add a waterlogged pair when it lands.
2. Entity hits of projectiles: `LCE_EV_PROJECTILE_HIT` carries a block position only; Java reports the exact location (needs lce_ev_entity position fields = a new API minor, merge order rule).
3. Honey support clause on the console (needs the entity box offset to port `supporting_cell`).
4. Server: sculk sensor itself and the rods' lightning attraction run only where the server raises BlockPlace / BlockTick / EntityDamage / LightningStrike events (not yet); the rod family powers and resets through the placeholder tile.
1. Target block and sculk sensor ignore stock thrown projectiles (snowball, egg, pearl, potion, trident): needs a native hook on the
   stock thrown classes' hit slot (blocks195 lightning hook pattern: patch_ro8 on the vtable slot). Snowball onHit is `0x637490`, vtable `0x12ca530`
   slot `+0x880`; the HitResult block position/face layout is not yet traced (entity at `+0x20`, null for a block). Target should then use 8 ticks
   (non-arrow) instead of 20.
2. Honey block: entities stuck on it are not carried by a moving piston (PistonMovingBlockEntity.moveStuckEntities); trace the 1.95 piston entity mover.
3. Lightning rod: channeling trident strike in a thunderstorm, waterlogging. Crafter: scheduled craft is in-memory (lost on reload within 4 ticks).
4. Daylight detector stays "same (inferred)" in PARITY.md: trace `updateSignalStrength`.
Done on bp/mobs-1206: glow squid + glow ink sac, tadpole, allay (PARITY.md "Mobs round 2"), then round 3: world_access 1.12 item query, allay collecting + jukebox duplication, frogspawn + frog breeding/laying + tadpole bucket + saved tadpole age, native glow squid / axolotl spawn rules (PARITY.md "Mobs round 3"). Next, by impact (engine work and .text patches are allowed, never "impossible"):
1. DONE round 4 (PARITY.md "Mobs round 4"): note block hook (world_access 1.14), saved allay / frog / tadpole state, dance clip, glow squid raw brightness.
2. Froglights when a frog eats a magma cube; frog tongue animation; allay spin; note block vibration events for sculk sensors (feed `lce.world.note_plays()` into lib/vibrations.lua).
3. DONE d0fc3209: piglin + piglin brute (nether/piglin.lua, Lua AI on a zombie pigman, PARITY.md "Mobs round 4"). Left: strider (AdultStriderModel / BabyStriderModel via java_model_geo.py; lava walking = an engine change of the lava collision / fluid-walk check, saddle + warped fungus on a stick), zombified piglin renamed model, piglin crossbow (needs a ranged goal), dropped-gold pickup, bastion spawns.
4. Wolf variants (8), warm/cold cow, pig, chicken; then goat/camel/sniffer/armadillo/breeze/bogged/warden polish; baby squid; sulfur cube; frostbite; camel husk.
Method: tools/java_model_geo.py <jar> <class> <id> (squid's loop needs a hand generator, see gen_squid_geo.py), tools/gen_pose_clips.py for code-animated models, tools/draw_entity_art.py for own art, add mod.json entity_models by hand, catalog.lua, tests/test_mobs.lua + mock_lce.lua, native behaviours in modules/entities195/*.inc with a Unicorn-less host test (tests/test_allay195.cpp is the smallest template), Lua behaviour sims like tests/test_allay_collect.lua. Image reading helper: ELF segments (0,0x4000),(0x1200000,0x10c8000),(0x1400000,0x1218000), vtable slots are R_X86_64_RELATIVE relocs (see modules/entities195/tests/audit.py). Java jar: ~/.local/share/ModrinthApp/meta/versions/26.3-0.20.1/26.3-0.20.1.jar (javap -c works).
State at branch `bp/blocks-a-1206` (2026-12-06). The material families were shipped earlier (wood sets, tuff, deepslate, copper palette with oxidation and
waxing, mud, moss, calcite, amethyst and clusters, sculk, reinforced deepslate, resin, amethyst geode as a fixed 15^3 template).
Done this round (engine / SDK work, all host-tested, nothing run on a PS4):
- **API 1.32 `sound_type`** (lce_block_desc: `sound_custom` + `lce_block_sound_type`, named stock 1.95 sound events + volume / pitch): blocks195 builds a
  0x30-byte SoundType (volume, pitch, break +8, step +0x10, place +0x18, hit +0x20, fall +0x28; layout read from the stock static init 0x667580) from the base
  `sound` type with the named events (id via events195 `lce195_sound_id`, SoundEvent* from the registry vector at 0x1430570+0xe8). `lib/sound_types.lua`
  assigns copper / deepslate / tuff / amethyst / calcite / mud / moss / cherry / bamboo / roots / sculk by key pattern in `lib/registry.lua`. Lua field
  `sound_type = {break=, step=, place=, hit=, fall=, volume=, pitch=}`. Still open: mod-registered audio events as sound-type slots (audio195 events are
  registered after the block phase; needs a fix-up pass), real new samples.
- **API 1.32 `collision_box`** + `LCE_BLOCK_PHYS_COLLISION_BOX`: a full-cube block with a separate collision AABB (private vtable +0x1b0 ->
  `b195_fixed_collision_dispatch`, then Block +0x1b8). Used by `backport:mud` (14/16).
- **E12 stock-item ItemUseOn** (`lce195_ev_route_stock_use_on`, composite `route_blocks`): bone meal (351) and potion (373) get a private vtable copy whose useOn
  is the events195 thunk, so `ItemUseOn` fires for them (`e.item_id` = stock id, aux from the held stack). Used by `wild/hand_mud` (water bottle -> mud).
- **Moss bone meal** (`caves_cliffs_1/moss_bonemeal`, Java vegetation patch).
Both API 1.32 fields collide in number with Blocks B's 1.32 (waterloggable): renumber one of them when merging (both append to lce_block_desc; keep the
fields, bump this one to 1.33 in `LCE_MOD_API_MINOR` and the comment).
Not started, with the plan:
1. **Stonecutter recipe kind**: retail has `StonecutterBlock` (RTTI) but no recipe list in the SDK; ask Blocks B (a3f8b7a267f91a8cb) what UI they build, then add
   `LCE_RECIPE_STONECUTTING` to lce_recipe_desc and register all Java cutting recipes (the family blocks, stairs, slabs, walls, chiseled, bricks).
2. **Java-exact amethyst geodes** (native, worldgen195): a new feature kind replayed per origin chunk like the mod ores (`lce_wg195_mod_ores_chunk`: 3x3 chunk
   replay, writes clipped to the chunk). Java's GeodeFeature (26.3, javap in the client jar): numPoints UniformInt 3..4, outerWallDistance 4..6 per axis,
   pointOffset 1..2, min/max gen offset -16/16, layers filling 1.7 / inner 2.2 / middle 3.2 / outer 4.2 (each + numPoints / 6 except filling),
   crack base 2.0, crack point offset 2.0, crack chance 0.95, noise NormalNoise(LegacyRandom(seed), -4, 1.0) x 0.05, alternate layer chance 0.083, invalid
   points threshold 1, inner placements = the four bud/cluster blocks placed on the first neighbour that is air or water; placement rarity 1/24, in square,
   height uniform [bottom + 6, 30] (Y -58..30 in tall worlds). The invalid-point check reads terrain that a neighbour chunk replay cannot read: decide it
   from the origin chunk's own cells or document the difference in PARITY.md.
3. **Biomes** (mangrove swamp, cherry grove, pale garden) and **boats** (new entity; Mobs agent a470a808f6ae5370c): not started.

## Resume: blocks B (2026-12-06, branch bp/blocks-b-1206)

Done: netherite upgrade crafts keep enchantments etc. (`lib/smithing.lua`); Java lantern placement and support (`lib/lanterns.lua`); API 1.34 block flags
`waterloggable` / `no_fluid` (vt +0x158, the game's own fluid layer: non-opaque mod blocks already hold water on retail), `lce.world.get_fluid/set_fluid`
(lce:world_access 1.13, retail only; server UNSUPPORTED), `lce.block_info(key).solid_faces[variant+1]` (real face sturdiness; lanterns and candles use it),
candles put out / not lit in water (`tests/test_candles_water.lua`), PARITY.md stale rows cleaned and a "Blocks B round" section added.

Still open, with the work each needs:
- Flaming arrows light candles / arrows put them out: stock arrows report no block hit; needs an Arrow::tick in-ground hook (mod_gate patch + Unicorn test).
- Bee nest keeping its bees: Lua glue written (Silk Touch break removes up to 3 parked bees and tags the dropped item `{BackportHive:{Bees,Honey}}`, placing restores them and the honey level); untested on a console. The nest dropping nothing without Silk Touch is in.
- Smithing screen with template slot and the stonecutter screen: Blocks A has `LCE_RECIPE_FLAG_STONECUTTING` + `lce_recipe_catalog_extension.stonecutting_at` (minor 3); the screen needs a menu / UI (the ContainerMenu for block 360 `stonecutter2`) and a tag-carrying screen API.
- Dedicated server has no fluid layer: mod blocks replace water there.
- Nothing of this was run on a PS4.
Branch `bp/parity-1206`. Done (API 1.32, `lce_player_state` / `lce:player_inventory` 1.6): player state `on_ground`, `riding`, `fall_distance`, `block_below`; `lce.player.damage_slot`,
`get_cursor`, `set_cursor` (retail events195; the dedicated server host has the state fields and `max_stack` / `max_damage` through `server_player_read.h`, but its
`lce:player_inventory` is still version 1.1, so the three calls and the bundle are retail-only there: port them in `LceModHost.cpp` next to `pi_set_slot`), `lce.nbt` slot
`lce.player.SLOT.CURSOR`, item arguments by numeric id (`"#123"`). Features: **Soul Speed** (`nether/soul_speed`, Java 26.3 rule, `lib/walk_speed.lua` is the one owner of the walk
speed ability, Swift Sneak uses it too), **bundles** (`bundles_of_bravery/bundle`, 17 items, Java BundleContents rules), **recovery compass** (`wild/recovery_compass`, 32 needle
items) with echo shards, **goat horn sounds** (`tools/gen_horn_sounds.py`, own audio), FEATURES ticks (archaeology, brush, decorated pot, sniffer family, camel, copper armour, ...).
All verified on the host only (Lua 2596 checks, Unicorn-free; the pins read from the retail ELF: Inventory::getCarried window). Console-unverified: the soul sand speed
compensation (1.95's `entityInside` 0.4 factor assumed), the cursor write, the click flows, `block_below`.
Next, in order: (1) spyglass FOV: GameRenderer::getFov (`fov`/`oFov`/`tFov`, `fovOffset` in `server-copy/Minecraft.Client/GameRenderer.h`) is not located in the retail image; plan:
find it through the `m_fov` setter/`SetFovVal`, write a `.text` thunk reading a per-player zoom byte the plugin sets from `lce.player.set_zoom(p, factor)` (client side, local player only);
use-hold state: add `using_item` to the player state (Player::useItem field) and a 'spyglass' use animation; (2) poses: `Entity::setSize` on the ServerPlayer and the LocalPlayer
(the client predicts its own movement) plus PlayerRenderer::setupRotations for the lying body; (3) trims: needs E5 NBT-keyed armour layers or one item per (piece, pattern, material);
(4) discs: the jukebox patch is blocks-B's; custom WAV audio caps at about 95 s (a disc is 1-3 minutes): needs a streamed sound API; (5) biome kind in registry.lua once
the biome API for ids >= 256 lands (not on integrate/eu-official on 2026-12-06).

## Still missing, by value to a player (2026-12-13, from the tracking table: python3 -I tracking/build.py, rows "not started")

The per-row status columns above are older than the code; the tracking table is checked against the tree (tracking/map_rows.py) and is the truth. 356 rows are built, 11 PC-tested
against the Java 26.3 run; what is left, in the order a player meets it:
1. **Blocks and items that need engine work, not data:** suspicious stew (one item whose effect depends on the flower), the spyglass (zoom), netherite items that survive lava and fire,
   raw iron and raw gold from the stock ores (the stock ore's drop cannot be replaced from a mod), bamboo rafts, smithing templates and armour trims, two-sided and
   waxed signs, cushions (sitting), the glow item frame, music discs (Pigstep, Otherside, 5, Relic, Creator, Precipice, Tears, Lava Chicken, Bounce) and new paintings.
2. **Mobs:** zombified piglin's new model, sulfur cube, zombie horseman, warm and cold farm animals, blue and brown eggs.
3. **World:** the 1.18 terrain (the tall-world agent), the new biomes (mangrove swamp, cherry grove, pale garden, dappled forest, sulfur caves, deep dark with ancient cities, lush and
   dripstone caves), bastions, ruined portals, nether fossils, trail ruins, trial chambers, camps and the mountain biomes. Trees and fallen trees are the next data-only step.
4. **Systems:** the 1.14 villager AI, the recipe book, the player locator bar, several leashes, spears, the Wind Charged effect, ender pearl chunk loading.
Done this session (see PARITY.md): the 1.14 walls (twelve new ones), exact leaves and plant loot with Silk Touch and shears, the parity fixes found by tools/oracle.

## 1:1 to-do (rule of 2026-12-13: every Backport feature must match Java 26.3 exactly; Backport is a private mod, so Java's own art and sounds are imported in every build)

Every difference named below or in the header comments ("Not exact", "Not yet", "Not done") of these feature files is now work to do, not an accepted limit:
- armored_paws/armadillo.lua
- armored_paws/wolf_variants.lua
- bundles_of_bravery/bundle.lua
- buzzy_bees/bee.lua
- buzzy_bees/beehive.lua
- buzzy_bees/honey.lua
- caves_cliffs_1/amethyst_clusters.lua
- caves_cliffs_1/axolotl.lua
- caves_cliffs_1/azalea_leaves.lua
- caves_cliffs_1/candle_cakes.lua
- caves_cliffs_1/candles.lua
- caves_cliffs_1/copper_oxidation.lua
- caves_cliffs_1/copper_waxing.lua
- caves_cliffs_1/deepslate_ores.lua
- caves_cliffs_1/glow_squid.lua
- caves_cliffs_1/goat.lua
- caves_cliffs_1/lightning_rod.lua
- caves_cliffs_1/pointed_dripstone.lua
- caves_cliffs_1/powder_snow_cauldron.lua
- caves_cliffs_2/java_caves.lua
- chaos_cubed/potent_sulfur.lua
- chaos_cubed/sulfur_spike.lua
- chase_the_skies/happy_ghast.lua
- copper_age/copper_armor.lua
- copper_age/copper_bars.lua
- copper_age/copper_golem.lua
- copper_age/copper_torch.lua
- copper_age/shelves.lua
- garden_awakens/creaking.lua
- garden_awakens/pale_oak_wood.lua
- mounts_of_mayhem/camel_husk.lua
- mounts_of_mayhem/nautilus.lua
- mounts_of_mayhem/parched.lua
- nether/hanging_signs.lua
- nether/hoglin.lua
- nether/nether_wood.lua
- nether/netherite_armor.lua
- nether/netherite_materials.lua
- nether/piglin.lua
- nether/soul_speed.lua
- nether/target.lua
- trails_tales/camel.lua
- trails_tales/cherry_wood.lua
- trails_tales/chiseled_bookshelf.lua
- trails_tales/decorated_pot.lua
- trails_tales/sniffer.lua
- trails_tales/wood_signs.lua
- tricky_trials/copper_bulb.lua
- tricky_trials/copper_door.lua
- tricky_trials/copper_grate.lua
- tricky_trials/copper_trapdoor.lua
- tricky_trials/mace.lua
- vp_leftovers/fox.lua
- vp_leftovers/suspicious_stew.lua
- vp_leftovers/walls_114.lua
- wild/allay.lua
- wild/chest_boats.lua
- wild/frog.lua
- wild/frogspawn.lua
- wild/mangrove_wood.lua
- wild/recovery_compass.lua
- wild/sculk_growth.lua
- wild/sculk_sensor.lua
- wild/swift_sneak.lua
- wild/tadpole.lua
- wilderness_bound/poplar_wood.lua

Known engine-side gaps found while building (each needs engine / SDK work, in this order of value):
1. Art and sound: drop the stand-in path. tools/import_java_art.py and tools/import_java_sounds.py must run in every build and the packer must fail when a mapped picture is missing; the mapped list covers every new mob, wolf skin, strider, parched, camel husk, boat chest and the 36 trim pictures.
2. DONE (host-tested; console untested): chest boats keep item NBT through `lce:nbt` LCE_NBT_SCREEN (API 1.41), saved in the boat's tags and in the chest block of a broken boat.
3. DONE (host-tested + Unicorn on the retail pig code; console untested): warped fungus on a stick. The 1.95 pig is steered by Pig::travel / Pig::canBeControlledByRider (0x52e780 / 0x52d4c0, Java's travelRidden spelled out), not by a ControlledByPlayerGoal; native `java:strider` (entities195/strider195.inc, API 1.42 `steer_item`, lce:entity_control 1.11 `boost`) replaces those two slots with Java's Strider.getControllingPassenger / tickRidden / getRiddenSpeed (0.55, 0.35 cold) and ItemBasedSteering (140 + nextInt(841) ticks, 1 + 1.15 sin); the item's use (boost, 1 durability, fishing rod on break) is nether/strider.lua.
4. DONE (host-tested against Java's own model; console untested): baby wolf. models195 replaces WolfModel's render and prepareMobModel slots: a young wolf the mod knows is drawn with Java's BabyWolfModel (boxes from the jar, pose = WolfModel.setupAnim + BabyWolfModel.shakeOffWater / setSittingPose, bit-exact against tools/oracle/WolfBabyRef.java) at natural size, with Java's 27 wolf_*_baby pictures and wolf_collar_baby (entity model backport:wolf_baby).
5. Camel husk riders: DONE for the steering (host-tested; console untested): native `java:camel_husk` (entities195/camelhusk195.inc): a mob that is the camel husk's first passenger answers getNavigation / getMoveControl with the vehicle's (Java Mob.getControlledVehicle; the 1.95 getters are vt +0xd20 / +0xd10, a custom parched carries the slots, a stock husk is swapped to a private vtable copy by lce:entity_control 1.12 ride_control), the camel husk holds its own MOVE / JUMP goals off while a non-player rides first, removeWhenFarAway is true (persistence on player interaction), the husk's dash sounds. STILL OPEN: the husk's iron spear and Java's SpearUseGoal charge (needs the spear item and kinetic / piercing weapon system, which this mod does not have yet).
6. DONE for the parched: native `java:parched` (entities195/parched195.inc) patches the type's canBeAffected slot (+0x978, asked first by LivingEntity::addEffect 0x423400): no Weakness from any source; host-tested.
7. DONE (host-tested): the smithing window (template, piece, material, result) opens when a template is used on a smithing table; the hotbar row stays as the fallback without lce:screens. Opening it needs a template in hand because stock blocks send no use event.
8. DONE (host + Unicorn; console untested): music discs. Ten new discs are the game's RecordItem (items195 API 1.44), the stock jukebox plays them through the levelEvent 1010 path, audio195 streams Java's own Ogg (stb_vorbis, a 4 s ring over Miles) from the SoundEngine +0x30 hook and ticks it from +0x68. See PARITY.md (Music discs) for what is open: comparator output, background music pause, the loot sources.
9. 1.18 terrain and biomes (worldgen195 final_density, GenLayer biome selection).
10. Remaining listed mobs: zombified piglin's new model, sulfur cube, warm and cold farm animals.
