# Backport: Java parity audit (against Java 26.3)

Rule: nothing may behave differently from Java 26.3 unless this file says so and says why.
Reference: the 26.3 client jar (`data/minecraft/recipe`, `loot_table`, `tags`, `worldgen`; class files read with `javap`).
Status words: **same** (compared, no difference), **fixed** (differed, fixed on branch `agent/parity`), **open** (differs,
not fixable from Lua/data today; the reason is the engine limit named), **unverified** (needs a console).

Checked by number against the jar this pass: tool materials, armour materials, every recipe named below, block strength
(`Blocks.class`), the three trial effects (`MobEffects`, `InfestedMobEffect`, `OozingMobEffect`, `WeavingMobEffect`),
`ChangeOverTimeBlock`, the honey bottle food, ancient debris and copper ore placement.

## Spectator mode (vp_leftovers/spectator)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| `Player.tick`: `noPhysics = isSpectator()`, `onGround = false` | 1.95 never set `Entity+0x23c` for a player in SPECTATOR (its `Entity::move` 0x2763f0 skips collision at 0x2765f1 only when it is set). events195 now mirrors the rule: `lce195p_spectator_sync_server` on every ServerPlayer tick and `lce195p_spectator_sync_client` on every local (split-screen) player each UI tick. Pinned reads, CAS byte store, only clears a flag it set | **fixed** (host + Unicorn-pinned; console untested) |
| Always flying, invulnerable, no instabuild | `GameType::updatePlayerAbilities` 0x32e210 sets `mayfly/flying/invulnerable` for SPECTATOR already (retail code) | same (retail) |
| No block break / place / use | `ServerPlayerGameMode` destroy/use paths test `isSpectator` (0xd0f5fc, 0xd0f66d, 0xd0fee3, 0xce96dd, 0xd0d9f1); `MultiPlayerGameMode::isSpectator` 0xbf4cf0 | same (retail), unverified on console |
| Hotbar / hand hidden | `Gui` checks (0x8be3d6 .. 0x8cd3a1) | same (retail) - this is what the user saw |
| Not suffocated inside blocks | `Entity::isInWall` 0x27e410 returns false while noPhysics | same (follows from the fix) |
| Cannot pick items up | retail `Player::aiStep` 0x544c10 guards its pickup loop (`getEntities` 0x3f6d70 + `playerTouch`) with `health > 0 && !isSpectator()` (Player vt +0xe58 call at 0x544f96, jump over the loop at 0x544f9e) | same (retail, traced) |
| Not targeted by mobs | the target predicate 0x294f40 returns false for a spectator target (vt +0xe58 at 0x294fa9) and `Mob::canAttack` 0x281360 returns false when the other is a spectator | same (retail, traced) |
| Not pushable / not pickable by rays and arrows | `Player` vt +0x258 (0x56bb30) is `!isSpectator()` (the Entity slot is 0x27b9e0) and vt +0x4c8 (0x56bb60) consults it too; `Player` vt +0xcd0 (0x540ec0) clears onGround for a spectator | same (retail, traced from the vtable; which Java method each slot is was inferred from its Java rule, console untested) |
| Spectator menu (hotbar of heads): teleport to a chosen player | Touchpad + D-pad Right / Left teleport to the next / previous other player in the same dimension (`spectator.lua`); no hotbar screen | stand-in (a UI screen is not available to the script API) |
| Spectating an entity by attacking it, F3+N cycling from survival | not implemented (chord toggles Creative <-> Spectator only, like Java's cheats rule from Creative) | **open** |

## Netherite

| Feature | Java rule | Ours | Status |
|---|---|---|---|
| Tool material | durability 2031, speed 9.0, attack bonus 4.0, enchantability 15 (diamond 1561 / 8.0 / 3.0 / 10) | diamond tier + 2031 / 9 / +1 / 15 | same |
| Armour | defence boots 3, legs 6, chest 8, helmet 3; durability 37 x (13, 15, 16, 11) = 481 / 555 / 592 / 407; toughness 3.0; knockback resistance 0.1 per piece; enchantability 15 | same except knockback resistance | knockback resistance **open** (no attribute hook on armour) |
| Upgrade | smithing table: template + diamond piece + ingot, keeps enchantments | shapeless craft diamond piece + ingot; `CraftAssemble` (lib/smithing.lua) copies the base's enchantments, name, repair cost and wear onto the result (host-tested; not run on a PS4) | different: crafted in the grid, no template item, no smithing screen |
| Worn look | netherite layers | own layers authored by `armor_art`, set through `armor_texture` / `armor_texture_legs`; see Armour layers | **unverified** |
| Netherite ingot | 4 scrap + 4 gold ingots shapeless | same | same |
| Ancient debris | strength 30 / 1200, diamond pickaxe; smelts to scrap (xp 2.0) | same | same |
| Netherite block | strength 50 / 1200, 9 ingots <-> block | same | same |
| Ancient debris generation | `scattered_ore`, `discard_chance_on_air_exposure` 1.0 (never touches air), large size 3 trapezoid Y 8..24 once per chunk; small size 2 uniform Y 8..118 once per chunk | ordinary ellipsoid vein of the same size; large uses the trapezoid height (`height = "trapezoid"`, Java's `TrapezoidHeight` plateau 0), small uniform; may show to air | height **fixed**; scattered shape and air-exposure discard **open** (the native OreFeature cannot discard per block; stock ores cannot be swapped for Java's distribution because the stock decorator runs first and cannot be partly skipped) |
| Fire / lava proof item | netherite items do not burn | burn like other items | **open** (engine) |

## Copper (1.17 / 1.21 / 1.21.9)

| Feature | Java rule | Ours | Status |
|---|---|---|---|
| Copper tools | tier: durability 190, speed 5.0, attack bonus 1.0, enchantability 13, mines like stone; recipe `#copper_tool_materials` (copper ingot) in the usual shapes | same | same |
| Copper armour | defence boots 1, legs 3, chest 4, helmet 2; durability 11 x (13, 15, 16, 11) = 143 / 165 / 176 / 121; enchantability 8; toughness 0 | same | same |
| Worn look | copper layers | authored layers | **unverified** (see Armour layers) |
| Copper nugget | 1 ingot -> 9 nuggets, 9 -> ingot; smelting copper tools **and armour** gives a nugget (0.1 xp) | tools only | **fixed** (armour rows added; spear / horse armour do not exist in 1.95) |
| Name tag | shaped ` X` / `# `: metal nugget top right, paper bottom left (`#metal_nuggets` = copper, iron, gold nugget); the jar's name_tag.json (the 26.1 snapshot had them stacked) | shaped the same way (3 recipes), checked against the jar by `tools/oracle` | **same** |
| Saddle | `" X " / "X#X"` leather, leather + iron ingot + leather | same | same |
| Copper ore | strength 3 / 3 (any stone pickaxe), drops 2-5 raw copper | same | same |
| Copper ore generation | `ore_copper`: 16 veins of 10 per chunk, trapezoid Y -16..112 (peak 48); `ore_copper_large` size 20 in dripstone caves | 16 veins of 10, trapezoid Y 0..112 (peak 56) | count and shape **fixed**; the -16 start, the peak (48 vs 56) and large veins **open** (world starts at Y 0) |
| Ageing | `ChangeOverTimeBlock`: roll < 0.05688889F, then any younger ageing block within Manhattan 4 stops it, else odds f*f (x0.75 when fresh), f = (older+1)/(older+same+1), all in 32-bit floats; the census is Java's `WeatheringCopper` list: copper block, cut, chiseled, cut slab, cut stairs, door, trapdoor, bars, grate, bulb, lantern, chest, golem statue, lightning rod, chain; waxed blocks are plain blocks and never count | **every** family: one census in `lib/weathering.lua` (`BY_KEY` by block key, the palette by data and through its alias, `register(fn)` for anything else) and one decision (`W.changes`) used by every random tick; float32 constants and odds; doors: only the LOWER half ticks (`WeatheringCopperDoorBlock.randomTick`), both halves are neighbours, both change together; chests: not the RIGHT half of a double chest (the half whose partner is on its counter-clockwise side; the same block with the same facing pairs) and not while a player has it open (tracked from the player's click + `ContainerOpen` / `ContainerClose`, which carry no position); slabs / stairs / statues / rods / bulbs / bars / chain / lantern tick every state once | **fixed**, host-tested for every family as ticker and as neighbour (`tests/test_copper_neighbours.lua`); unloaded chunks read as air, as `Level.getBlockState` does. Open: a chest opened by a way that is not a click on the block (a hopper, a minecart) is not seen as open; chest pairing by geometry assumes the paired chests share a facing (1.95 data 2..5) |
| Copper names | Java's `en_us.json` name of every copper block (`Block of Copper`, `Exposed Copper`, `Waxed Weathered Cut Copper Stairs`, `Exposed Lightning Rod`, `Waxed Oxidized Copper Door`, ...) in all four stages, plain and waxed | every registered block, item and palette variant carries exactly that name | **same**, checked by `tests/test_copper_names.lua` against `tests/data/copper_names_26_3.json` (taken from the 26.3 jar) |
| Copper palette ids | one Java block id per state (`exposed_cut_copper`, `waxed_oxidized_chiseled_copper`, ...) | the palette packs 12 states in `backport:copper` and 12 in `backport:waxed_copper` (data = family * 4 + stage); every state but data 0 has its own key `backport:<java id>` through `lce:block_alias` (API 1.59: `main.lua`, `shared/blocks.lua`; data 0 stays `backport:copper` / `backport:waxed_copper` = `copper_block` / `waxed_copper_block`, a member key cannot be a block key); `lce.block_state` then reports the member key and `shared_key`, so every reader of the palette goes through `shared.palette_cell` / `shared_key or key`; ageing, scraping, waxing, unwaxing and lightning move between the right ids | **same**, `tests/test_copper_aliases.lua` walks all 24 ids through every transition. Not aliased (outside the copper work): the tuff palette |
| Axe scrape / wax | axe removes wax first, else one stage; honeycomb waxes | bulbs: yes; copper block family: scrape and honeycomb waxing (`feature.copper_waxing`, waxed twin block `waxed_copper` with the same 12 variants) | **same** except wax particles and sounds (not drawn) |
| Chiseled copper | two cut copper **slabs** | two cut copper slabs -> 1 (cut_copper_steps), and the older two cut blocks -> 2 recipe stays | **same** plus a Backport-only extra recipe |
| Axe scrape / wax | axe removes wax first, else one stage; honeycomb waxes | bulbs: yes; copper block family: scrape yes, **waxing absent** | waxed copper blocks **open** (shared block slots: every waxed state is its own block) |
| Chiseled copper | two cut copper **slabs** | two cut copper slabs of one stage (`cut_copper_steps`); the old two-block recipe, which Java lacks, is removed | **fixed** (waxed set still **open**) |
| Deepslate copper ore, copper ore -> blasting | exist | not present (no deepslate layer, no blast furnace in 1.95) | **open** |
| Copper bulb | hardness 3, resistance 6; light 15 / 12 / 8 / 4 by stage (lit); comparator 15 when lit; toggles on a rising edge; recipe `" C " / "CBC" / " R "` x4 | same; one block per (stage, wax, lit, powered) | same |
| Copper bulb, waxed recipes | `waxed_<stage>copper_bulb`: the same shape from the waxed block of copper of the stage (4 bulbs), as well as bulb + honeycomb | both (`waxed_copper` palette block, data = stage); checked by the Java oracle (tools/oracle) | same |
| Copper bulb sounds | `block.copper_bulb.turn_on` / `turn_off` (one file `block/copper_bulb/toggle`, turn_off at pitch 0.75, 6-block attenuation) on every toggle, also when placed beside power | Java's file imported privately as `backport:copper_bulb_toggle`; `lce.play_sound(..., {range = 6, pitch = 0.75})` (lce:world_access 1.15 `play_sound_ex`, API 1.63: Java's volume, pitch 0.5..2 and clip distance); played from `BlockNeighbor` just before the engine's own swap, and from onPlace; host-tested, **not heard on a console** | **open** (console check) |
| Copper bulb / copper bars: SoundType (copper bulb / copper sets); chain, lantern, torch: their own sets | Java break, step, place, hit, fall banks per type | bulb and bars take `lib/sound_types.lua` `copper` (the stock stone events at pitch 1.3, the nearest the 1.95 bank has); chain and lantern keep the stock metal set, the torch the wood set (SKIP list) | **open** (engine: custom block sound banks) |
| Copper bars / chain: harvest | correct tool for drops, pickaxe, no `needs_stone_tool`: any pickaxe drops them | harvest tier 1 (any pickaxe) | **fixed** (was stone tier) |
| Copper lantern: harvest | no correct-tool rule: drops by hand, a pickaxe only mines faster | harvest tier 1 plus the hand drop in lib/lanterns.lua | **fixed** (was stone pickaxe) |

## Bees (1.15)

| Feature | Java rule | Ours | Status |
|---|---|---|---|
| Honey bottle | food 6, saturation modifier 0.1 (=1.2), always edible, 2.0 s, stacks 16, returns a glass bottle, cures poison | same | same |
| Honey block | speed 0.4, jump 0.5, fall damage x0.2, wall slide, sticky for pistons, hardness 0 | same | same |
| Recipes | honey block 2x2 bottles; 4 bottles from 1 block + 4 glass bottles; 1 bottle -> 3 sugar; honeycomb block 2x2; beehive `PPP/HHH/PPP` | same | same |
| Nest / hive | strength 0.3 / 0.6, ignited by lava, honey level 0..5, shears -> 3 honeycomb, bottle -> honey bottle, resets to 0; harvesting angers bees within 8 / 6 / 8 | same (each level is a block) | same |
| Hive loot | nest: **only with silk touch** (keeps bees + honey level); hive: always drops itself, silk touch keeps bees + level | always drops itself, no bees kept | **open** (no silk-touch drop condition for authored blocks) |
| Bee behaviour | wander, pollinate (400 successful ticks), return home with nectar / at night / in rain, anger 20..39 s, sting poison 10 s Normal / 18 s Hard, stung bee dies | `java:bee` behaviour (bee195.inc) implements these | same where listed, **unverified** on console |
| Not done | nests on trees, growing crops, breeding / following flowers, nectar and angry looks, stingers in players, natural spawns, bee sounds, campfire smoke | as listed | **open** |

## Nether wood, target (1.16)

| Feature | Java rule | Ours | Status |
|---|---|---|---|
| Stems / hyphae / stripped | strength 2 / 2, axe, 4 stems -> 3 hyphae, any of the four -> 4 planks, axe strips keeping the axis | same | same |
| Planks / stairs / slab / fence / gate / trapdoor / button / plate | strength 2/3, 2/3, 2/3, 2/3, 2/3, 3/3, 0.5, 0.5; recipes as `crimson_*.json` (`W#W` x2 fence, `#W#` x2 gate, 2x3 trapdoor -> 2) | same | same |
| Not flammable, not fuel | yes | yes | same |
| Doors, signs, hanging signs, boats, shelves, fungi | exist | absent | **open** (own items) |
| Slab merging | placing a slab on a slab of the same kind makes a double slab | client use-hook (`lib/slabs.lua`), not the placement code | deviation **open** (works, but is not the block's own `canBeReplaced` rule) |
| Target block | strength 0.5, grass sound; arrow hit signal `max(1, ceil(15 * clamp((0.5 - d)/0.5)))` for 20 ticks (other projectiles 8 ticks); recipe 4 redstone + hay bale | console: arrows / tridents through the AbstractArrow tick wrapper (`plugin/arrowland_lce.cpp`, exact hit = start position + the motion the tick leaves, face from the cube entry) and the five thrown classes (`thrown195.h`), 20 / 8 ticks; dedicated server: `Throwable::tick` / `Arrow::tick` hooks (`new/Minecraft.World/LceModRedstoneA.h`, exact `HitResult` face and position) powering the family member, reset by the tile tick | **same**; entity hits carry the block position only (not the exact location) in `LCE_EV_PROJECTILE_HIT` (open: needs API fields)

## Potions and trial effects (1.21)

| Feature | Java rule | Ours | Status |
|---|---|---|---|
| Colours | infested 0x8C9B8C, oozing 0x99FFA3, weaving 0x78695A | same | same |
| Infested | on hurt, 10 %, 1-2 silverfish (random velocity) | same count / chance | same (velocity not copied) |
| Oozing | on KILLED removal: 2 medium slimes (`setSize(2)`), limited by `maxEntityCramming - nearby slimes` | 2 medium slimes, no cramming limit | **open** (game rule not readable) |
| Weaving | on KILLED removal (mobs only while mobGriefing): 2-3 cobwebs, 15 random cells of the 3x3x3 cube, replaceable cell on a sturdy top face, none above a chosen one | was: any air cell in the cube (webs floated); now the same algorithm | **fixed**; sturdy-top / replaceable are id lists (no engine query), mobGriefing **open** |
| Potion durations / brewing | 3:00; awkward + stone / slime block / cobweb | same | same |
| Effect icon, weaving's cobweb speed, wind charged | exist | icon and web speed absent | **open** |

## Blocks of 1.14-1.19 (hardness / resistance from `Blocks.class`)

Verified same: moss block 0.1, rooted dirt 0.5, deepslate 3/6, cobbled deepslate 3.5/6, calcite 0.75, amethyst block 1.5,
dripstone block 1.5/1.0, raw copper block 5/6, tuff 1.5/6, basalt / polished basalt 1.25/4.2, blackstone 1.5/6, polished
blackstone 2/6, crying obsidian 50/1200 light 10, nether gold ore 3/3 (2-6 nuggets), nether bricks 2/6, quartz bricks 0.8,
shroomlight 1, warped wart 1, soul soil 0.5, mud 0.5, packed mud 1/3, mud bricks 1.5/3, sculk 0.2, reinforced deepslate 55/1200.

| Feature | Java rule | Ours | Status |
|---|---|---|---|
| Tuff generation | `ore_tuff` 2 blobs of 64 per chunk, Y -64..0 (deepslate layer) | 4 blobs of 24, Y 0..16 | **open** (vein size limit 24; no deep layer) |
| Deepslate layer, dripstone / lush caves | generated | building blocks only | **open** (engine) |
| Amethyst geodes (`feature.amethyst_geode`) | `geode`: noise-wobbled shells from 3-4 distribution points, cracks, buds and clusters inside, 1 in 24 chunks, centre Y -58..30, not in water | one fixed 15 x 15 x 15 template (air hollow, amethyst with 8.3% budding, calcite, smooth basalt, radius wobbled by a fixed hash), 1 in 24 chunks, origin Y 1..23, written only inside the chunk (a template cannot cross chunks, so a geode near a chunk edge is cut by the template's own random placement offset, never half-built) | **open**: no cracks, no pre-grown clusters, one shape, no Y below 0, no water check |
| Sounds | per-block sound types (mud, tuff, deepslate, copper, amethyst, moss, cherry, bamboo ...) | one `SoundType` per kind (API 1.32 `sound_type`, `lib/sound_types.lua`): Java's break / step / place / hit / fall split, filled with the nearest stock 1.95 events at a pitch / volume that sets each family apart | **partial**: no new audio (the 1.95 bank has no copper, deepslate, tuff, mud, moss, cherry or bamboo samples), so the timbre is the stock stone / gravel / grass / wood / glass sound |

## Wood sets, slabs and the 26.3 block audit (blocks agent A)

Every Backport block's hardness, blast resistance, light and burn chance was compared with `BuiltInRegistries.BLOCK` and
`FireBlock` of the 26.3 client jar (run headless; 0 mismatches left after this pass: blackstone slabs are 2 / 6 in Java, the
deepslate / mud / polished blackstone stairs declare their base's numbers, and bee nest, beehive, target and pale moss now burn).

| Part | Java 26.3 | Backport | Status |
|---|---|---|---|
| Fire odds (`FireBlock`) | two numbers: ignite (the chance a neighbour's fire spreads to it) and burn: planks 5 / 20, logs 5 / 5, leaves 30 / 60, pale moss 5 / 100 | both: block field `ignite_odds` (API 1.13) next to `flammability` (burn); every Backport block matches the jar (audit script, 0 mismatches) | same |
| Leaf drops | sapling (5, 6.25, 8.33, 10 % by Fortune), sticks 1-2 (2 to 10 %), the block with shears / Silk Touch | the same loot as API 1.13 `loot` entries rolled in the game's own drop path (`getResourceCountForLootBonus` gets the player's Fortune; Silk Touch is the game's rule). Shears: `lib/loot.lua` drops the leaves on BlockBroken, but the sapling / stick roll still happens too (a plain block cannot see the tool) | same except the shears roll (**open**) |
| Leaf decay | non-persistent leaves decay without logs | none; leaves a player places are persistent in Java too, and Backport generates no trees | same for placed leaves |
| Fuel | logs, planks, stairs, fences, gates, trapdoors, plates 300; slabs 150; buttons 100 | the same, as `fuels` rows (`lce.register_fuel`: only on builds with experimental fuel) | same where the host has it |
| Stairs of palette blocks | any block state | the game's StairBlock takes the base block's default state, so tuff and cut copper stairs stand on hidden item-less base blocks (`D.stair_base`) with the same look | same |
| Cut copper stairs / slabs | 4 stages, waxed too | 4 stages (age and scrape like the block, facing kept); waxed stairs/slabs via honeycomb or crafting | **same** except stonecutter recipes (no SDK kind) |
| 1.14 stairs / slabs (andesite, diorite, granite, smooth, mossy, end brick, red nether brick) | exist | 1.95 already has them (`vanilla_195.json`) | nothing to add |
| Saplings, flowers, plants | cross plants, double plants, crops, trees | API 1.13 flag `cross` (FlowerBlock's render shape +0xe8) or a block model; soil rules, popping off, growth stages, bone meal in `lib/plants.lua`. Trees are samples of Java's own TreeFeature output (32 seeds each, 20 for the 2x2 pale oak) baked headless from the 26.3 jar into `lib/tree_data.lua` (`tools/bake_trees`): cherry branching, mangrove roots and vines, azalea, poplar, pale oak 2x2. Leaves have no `distance` (they never decay). Flower beds are one block per count with a fixed arrangement; crops (torchflower, pitcher) are block-item seeds; bamboo has no leaf sizes or random offset; sweet berry bushes slow motion once per tick and use velocity to detect movement, since the host lacks the prior position | **approximate** at the edges listed; tree shapes exact |
| Light block, glow lichen, dripleaf | invisible 16-level block; multiface lichen; tilting leaf | light block: API 1.13 flag `invisible` (JigsawBlock's render shape -1, `0x3c1280`), 16 blocks (hardness / resistance at the API's ceiling, not -1). Glow lichen: 63 face-set blocks (`lib/multiface.lua`) with the item used on a face, a support check, shears / Silk Touch drops and a simple bone meal spread. Dripleaf: 4 tilt blocks with Java's timings on server ticks, a stem, bone meal growth, small dripleaf as two cross blocks | **approximate**: no facing, redstone reset or sounds |
| Particles | spore blossom spores, named particles | the id table was read from the image (`lib/particles.lua`, `docs/aquatic-and-particles.md`); the spore blossom still uses a tinted stock particle | table verified from the initialiser's constants |
| Water plants | kelp, seagrass, corals, sea pickles | **already stock in 1.95** (items 1026-1039): nothing to add; mod blocks hold water in the game's own second fluid layer on the retail client and local worlds (API 1.32, see 'Waterlogging' below) | same |
| Ore experience, Silk Touch, Fortune, lit redstone ore | yes | Fortune and Silk Touch: native (the game's own drop path). Experience: `lib/loot.lua` pays `add_xp` on BlockBroken to a survival player without Silk Touch (read from the held item's `ench` tag), as points, not orbs. Redstone ore does not glow | **open**: no xp orbs, no glow |
| Lapis ore (deepslate) | drops 4-9 lapis (dye 4) | the same: loot entry with `drop_aux = 4` | same |
| Tinted glass | blocks light | `blocks_light` sets full attenuation while the model remains translucent | **host-tested** for the retail block properties. Live sky and block light propagation remain unverified. |
| Stonecutter recipes | all | none: 1.95 does have a StonecutterBlock class (RTTI `16StonecutterBlock`), but the SDK has no stonecutting recipe kind (only grid and furnace); Blocks B owns the block / UI | **open** (needs an engine recipe kind; not started) |
| Sounds | wood / cherry / bamboo / froglight sound types | nearest of the 8 stock types | **open** |

## Java caves (1.18)

| Java rule | Ours | Status |
|---|---|---|
| Overworld noise router (cheese / spaghetti / noodle caves, entrances, pillars) | `worldgen195 jcaves`, bit-exact against the jar's density functions | same (caves) |
| Aquifers: flooded / lava caves, water and lava lakes underground | `worldgen195/jaquifer.cpp` is `Aquifer$NoiseBasedAquifer` ported from the 26.3 bytecode and **bit-exact against Java's own NoiseChunk aquifer** (5 chunks, 3285 queries: air / water / lava / solid decision and the fluid-update flag; harness `jref/AquiferRef`, golden `tests/golden/aquifer_*.txt`). `lce_wg195_cave_apply` asks it for every cave block (air, water, lava or stays solid) instead of the old wall rule | same rules; two terrain inputs are stand-ins (next two rows) |
| Aquifer input `preliminary_surface_level` | Java's `find_top_surface` of its terrain density, a multiple of 8 | the column's solid top (not water) rounded down to a multiple of 8, from the chunk being carved and clamped at its edge (neighbouring chunks do not exist yet when caves are carved) | **open** (approximation: surface levels beyond the chunk edge repeat the edge column) |
| Aquifer input `exclusion` (`min(-0.225 - erosion, max(depth - 0.9, 0))`) | positive only in deep, eroded terrain | 0 (never excluded) | **open** (needs erosion / depth) |
| Aquifer fluid blocks | water / lava placed, fluid update scheduled when `shouldScheduleFluidUpdate` | stationary water (9) / lava (11) in the primer; the cells whose flag was set are remembered per chunk and re-placed as flowing water (8) / lava (10) source blocks at the chunk's decoration, which runs the fluid's own onPlace and schedules its tick | **fixed** (host-tested; the oracle sets the flag in about 1 in 7 water blocks) |
| Terrain density from `final_density` (depth, jaggedness, erosion, continents) | a depth stand-in from the column's surface; 1.95's terrain is a different (old noise) generator, so no faithful `sloped_cheese` can be derived from it | **open** (needs the new terrain generator) |
| Y range -64..320 | 0..255 with Java's Y unchanged | **open**: see modules/worldgen195/docs/tall-worlds.md |
| Tall worlds (Create World depth >= 16): terrain, aquifers, carvers | (rows above are the 0..255 world) the Java 26.3 `final_density`, aquifer with Java's own `preliminary_surface_level`, Java carvers, Y -64..320 | **same** (bit-exact host tests; tall-worlds.md sections 24..41) |
| Biome placement (`MultiNoiseBiomeSource`, overworld preset; `BiomeManager` fuzzy zoom) | NEW tall worlds with Java terrain (marker `biomes=java263`): `worldgen195/jbiome.cpp` searches the game's own `Climate$RTree` (dumped from the jar, 19 children per node) and zooms with `obfuscateSeed`; the plugin (`jbiome195_lce.cpp`) answers the world's RiverMixerLayer (quarts) and VoronoiZoom (blocks) with it. 40005 / 40005 oracle points bit-exact | **same** per 3D point; the 1.95 chunk holds ONE biome per column: Java's biome at the column's preliminary surface Y (cave biomes lush / dripstone / sulfur caves and deep dark are never on the column map: **open**) |
| Surface biomes 1.95 lacks (meadow, grove, snowy slopes, jagged / frozen / stony peaks, mangrove swamp, dappled forest) | registered by `caves_cliffs_2/java_biomes.lua`, weight 0, Java temperature / downfall / colours | climate and colours **same**; surface = the rule's main block (snow block, stone, mud) without its noises (powder snow, packed ice, calcite, steep stone): **open** (material rules); the biomes' own features and mobs: **open** |
| Surface material rules (26.x `material_rule`: surface, badlands bands and eroded pillars, frozen-ocean icebergs, powder snow / packed ice / calcite / gravel patches, sulfur cave bands, large copper / iron ore veins, bedrock floor, deepslate) | NEW Java-biome tall worlds: `worldgen195/jmaterial.cpp` (`MaterialSystem.buildSurface` from the 26.3 bytecode, rule tree generated from the jar by `tools/java_material_c.py`) on the Java column before the 1.95 chunk is built; the stock dressing is undone (`tall195.c restore_main`) | **same**: 204 whole chunks over 4 seeds (20.0M blocks, every surface biome, sulfur caves, ore veins, icebergs) identical to the game's own `doFill` + `buildSurface` (`tests/ChunkRef.java`). Blocks 1.95 / Backport lack (none at present) keep the stone and are logged |
| Aquifer exclusion in tall worlds | `min(-0.225 - erosion, max(depth - 0.9, 0))` | was 0 (flooded deep, eroded caves Java leaves dry); now Java's: **same** |
| Biome ties (`Climate$RTree` per-thread last result) | a chunk's quarts are filled in section, x, y, z order, each search starting from the previous leaf | the same fill order, each chunk starting cold (Java: the worker thread's history; only exact distance ties at a chunk's first quart can differ) |
| Ores at Y 0..255 in tall worlds | 1.95's BiomeDecorator ores; Java heights only below Y 0 (own RNG) | **open** (Java placed features with the decoration seed) |

## Armour layers (netherite, copper)

1.95 chooses the worn texture from a fixed six-name table; the mod supplies its own layer textures (`armor_texture`,
`armor_texture_legs`). Whether the console draws them was not re-tested in this pass: **unverified**.

## Not audited in this pass

Textures / models (art is authored or imported privately), potions of the stock game, the redstone and mob work done by
other branches, and the per-block sound choice.

### Redstone section notes: what stock 1.95 does against Java 26.3

One section per area; each row is `part -> Java rule -> 1.95 -> status`. Statuses:

- `same (RE)` the retail code was read and matches Java.
- `same (inferred)` the 1.95 code is a port of the same Java generation and the rule did not change in Java after it; not
  traced instruction by instruction. Move to `same (RE)` or `differs` when traced.
- `differs` 1.95 and Java 26.3 disagree.
- `missing` the content or the behaviour does not exist in 1.95.
- `mod` handled by the backport mod (the block is ours, so the rule is ours).

Every `differs`/`missing` row that can be fixed becomes an opt-in setting (`parity.<area>.<part>`, default off, off = stock).
No parity setting exists in code yet: the stock redstone code has no mod hook, and a hook must be a data-only vtable swap on
pinned RVAs (README rule), so each needs its own engine item; the "Needs" column says which.

Retail image: `legacy-195-analysis.elf`, sha256 `c675e6ce...16029f`. Addresses are RVAs of that image.

## Redstone

### Dust (rows `c02.redstone_dust.*`)

| Part | Java 26.3 | 1.95 | Status |
|---|---|---|---|
| Dust connects to a block | `RedStoneWireBlock.shouldConnectTo`: wire; repeater only along its axis; observer only on its facing side; otherwise `state.isSignalSource() && direction != null` | `0x5b1060` does exactly this (wire type test, repeater facing compare, observer facing compare, then `state vt +0xa0 isSignalSource` and `direction != 0`) | same (RE) |
| Up / side / none connections, cross and dot shape | blockstate `north/east/south/west = up/side/none`; the dot/cross is only the render of "no/any connection" | `RedStoneWireBlock::ConnectingSide` enum (up, side, none) exists; `getConnectingSide` is `0x5b26b0`: climb over a non-conductor above, descend onto a non-conductor below, same as Java | same (RE) for connection logic; rendering not traced |
| Manual cross/dot toggle | no such feature in Java (the shape follows the connections) | no such feature | same |
| Target block connects | `TargetBlock.isSignalSource()` is `true` at every power | mod target block: was a signal source only while its power was above 0, so dust ignored an idle target | mod, FIXED: `blocks195` marks every `LCE_BLOCK_REDSTONE_TARGET` member as a signal source (test `test_blocks195`) |
| Target block redirects dust | a target is a full opaque block: dust on top of it does not climb it, the target is powered weakly/strongly through `getSignal` | same as every conductor | mod (needs PS4 look) |
| Strong / weak power, attenuation, transparent vs conductive | `getSignal` (weak) / `getDirectSignal` (strong); dust loses 1 per block | stock `Block` slots `+0x318 getSignal`, `+0x330 getDirectSignal`, `+0x320 isSignalSource`; wire overrides `isSignalSource` with its `shouldSignal` flag (`0x5b20b0`) | same (inferred) |
| Update order, propagation | after a strength change, Java collects `pos` and its 6 neighbours into a `HashSet<BlockPos>` and calls `updateNeighborsAt` for each in HashSet iteration order (`BlockPos.hashCode` bucket order) | `0x5b12c0` copies its node set (`this+0x210`/`+0x218`, the game's own hash order) into an array and calls `Level::updateNeighborsAt 0x3e9340` for each in that order; `0x5b1490` computes the target strength like Java 1.12 (`calculateCurrentChanges`) | **differs, FIXED in the plugin**: `plugin/dustorder_lce.cpp` sorts that array into Java's order (see "Dust update order" below); host-, Java-oracle- and Unicorn-tested, not run on the console |
| Neighbour update order (`Level.updateNeighborsAt`) | west, east, down, up, north, south | `0x3e9340` updates the cells `0x1413cf0`, `cf8`, DOWN `bf0`, UP `bf8`, `ce0`, `ce8`. Identified through `AABB::clip` (the one function that tests the faces in axis order): it loads `cf0` / `cf8` after validating y and z (the X faces: min = west, max = east), `bf0` / `bf8` after x and z (Y faces), `ce0` / `ce8` after x and y (Z faces: north, south); `0x200680` treats `cf0` / `cf8` as the two indices past 3 (west 4, east 5) | same (RE): W, E, D, U, N, S, no change needed |
| Quasi-connectivity | `PistonBaseBlock.getNeighborSignal`: the 5 neighbours but the facing, the piston's own cell toward DOWN, then the six neighbours of the cell above but DOWN; dispenser/dropper: `hasNeighborSignal(pos) \|\| hasNeighborSignal(pos.above())` | Unicorn against the real `0x5357d0` (round 12): the set of positions asked is exactly Java's 11 for all six facings (and `DispenserBlock::neighborChanged 0x208b30` asks `0x401bf0` for pos then pos.above, as Java). **One difference in stock**: in the above loop (`0x53595d`) a signalling block that has a block entity (`Block+0x14a`) and push reaction NORMAL makes the whole answer false (`0x5358f2`), so an opened trapped chest, a comparator or a daylight detector next to the piston's upper neighbour never quasi-powers it. **Fixed behind the Java redstone option**: the 9 bytes at `0x53595d` become a thunk that, with the option on, answers true at the hit (Java). Test: `plugin/run_pistonquasi_test.sh` (946 checks, stock control: option off identical to stock for every case). Not run on the console | same (RE) except the block-entity rule, fixed under the option |

### Pistons (`c02.pistons_and_sticky_pistons.*`)

| Part | Java 26.3 | 1.95 | Status |
|---|---|---|---|
| Push limit | 12 blocks | `PistonStructureResolver`-equivalent `addBlockLine 0x53c600`: `cmp r14, 0xc; jbe` at `0x53c6f0` (count + 1 must be at most 12) and `cmp rax, 0xc` at `0x53c7e3`; the mod's replacement resolver (`blocks195` `b195_piston_add_line`) uses the same limit 12 | same (RE) |
| Slime block adhesion | slime pulls neighbours except across honey | slime block exists with sticky flag handling by stock `PistonBaseBlock` | same (inferred) |
| Honey carries standing entities | `moveStuckEntities`: entities with pushReaction NORMAL, on the ground, supported by the moved block or inside its x/z area, moved by the progress step | console: x/z clause only, `isSupportedBy` not tracked in 1.95 (open: needs the entity box offset); dedicated server: both clauses (`LceRsaCore.h supporting_cell` = `findSupportingBlock`: cells under the box shifted 1e-6, nearest centre, ties by y, z, x), pushReaction not read (all entities, as the 1.95 piston) | console **differs** (rare: centre outside the block but feet on it), server **same** (host test) |
| Honey block adhesion and separation | honey sticks, honey and slime do not stick to each other | 1.95 has no honey block; the mod's honey block uses `LCE_BLOCK_PHYS_STICKY` through a host-replaced resolver (see blocks195 sticky test, Java 1.15 resolver on a fake world) | mod |
| Short pulse, zero tick, block dropping | Java 26.3 `checkIfExtend` sends event type 2 (instead of 1) to a retracting piston when its head is still a moving block that is extending and `progress(0) < 0.5`, or was ticked this game tick (`lastTicked`), or the level is handling a tick (`isHandlingTick`: scheduled / random ticks and block events); `triggerEvent` treats 1 and 2 alike for the signal re-check and the retraction, and a sticky piston pulls only for type 1 (otherwise `removeBlock(head)`) | `checkIfExtend 0x535230` always sent type 1 and `triggerEvent 0x535c10` knew only type 1; it had no lastTicked (the moving piston entity has no spare bytes) and no handling flag; the sticky pull (`0x536210..0x5367b8`, read to the end: finalTick of an extending head, air / `isPushable 0x537990` / push reaction == normal or piston / sticky piston, then `moveBlocks 0x5368c0`) did not look at the type | **fixed in the plugin (round 9)**: `plugin/pistonevent_lce.cpp` (Unicorn-tested against the real `0x535230`, 160 combinations; see `docs/piston-events.md`, with the PS4 short-pulse circuit): a type thunk at `0x535431`, a lastTicked table stamped by the entity's tick (vtable `+0x40`), a handling flag set by `ServerLevel::tick` entry / exit thunks, `triggerEvent` wrapped (2 passed as 1, real type kept), the `isPushable` call of the pull gated on type 1 with Java's immediate head removal, and the TileEventPacket carries 1 for a 2. Round 10: the air-two-in-front and push-reaction exits of the pull (`je 0x536613`, `jne 0x53667b`) now remove the head at once too (fail thunks, Unicorn-tested against the real instructions); no residual known; not run on the console |
| Immovable list | obsidian, bedrock, reinforced deepslate, containers keep block entities, etc. | `PistonBaseBlock::isPushable` pushes some containers (LCE-only, `x.setting.legacy_compat`) | **fixed behind the opt-in "Java redstone" setting (`feature.java_redstone`, default off, needs `backport.enabled`; Mods menu > Backport > Settings)**: `isPushable 0x537990` has no block-entity test (every NORMAL/IGNORE reaction ends in `mov al,1` at `0x537bb1`); the 7 bytes at `0x537b3e` become a thunk that, only while the option cell is set, answers false when `Block+0x14a` (hasBlockEntity, set by the BaseEntityBlock constructor) is set, Java's `!state.hasBlockEntity()`; DESTROY keeps its allowDestroy answer. Covers the resolver, the extend path and the sticky pull (all five callers). The plugin monitor thread re-reads the setting once a second, so toggling is live and nothing is stored in worlds. Tests: `plugin/run_pistonentity_test.sh` (real `0x537990` from the reaction compare, 72 combinations, control with stock bytes), `plugin/javaredstone_test.cpp`. Not run on the console |
| Moving block entity serialization | `moving_piston` block entity stores the moved state and NBT | `PistonMovingBlockEntity` exists | same (inferred) |
| Flying machine compatibility | slime flyers work | works if the above are the same | follows from the rows above |

### Observers (`c02.observers.*`)

| Part | Java 26.3 | 1.95 | Status |
|---|---|---|---|
| Pulse | 2-tick delay then 2-tick pulse (`schedule 2` on the update, `schedule 2` after powering) | `ObserverBlock` slots `0x1e0` and `0x1f8` schedule with delay `2` (`mov ecx, 2` at `0x4d57ed`, `0x4d5a10`) | same (RE, delay constants) |
| Detects | updates of the block in front, and shape updates | the stock block reports changes of the observed block through `updateShape` | same (inferred) |
| Placement / piston landing (`ObserverBlock.onPlace`, 26.3 via javap) | `if (!client && POWERED && !hasScheduledTick(pos)) { POWERED = false (flags 18); updateNeighborsInFront }`; nothing is scheduled, so a placed or piston-landed observer does not pulse | `onPlace 0x4d5b10` (vtable `+0x220`) is the 1.12 one: powered -> tick at once even with a tick pending; unpowered -> `scheduleTick(pos, 2)` (a pulse on placement and when a piston lands it). `neighborChanged` (`+0x208`) is a bare `ret`; `updateShape`-style detection (`0x4d5920`: neighbour position == pos + facing, not powered, nothing scheduled -> schedule 2), `tick 0x4d5730` and `onRemove 0x4d5c20` (powered and pending -> notify the front with the unpowered state) match Java | **fixed behind the Java redstone option**: the 6 bytes at `0x4d5b6b` become a thunk (option on: unpowered -> nothing; powered -> nothing when a tick is pending, else the stock tick call; never a schedule). Residual: the stock tick unpowers with setBlock flags 2, Java's onPlace with 18 (no shape updates sent). `plugin/run_observeronplace_test.sh` (20 checks, real `0x4d5b10`, control with stock bytes). Not run on the console |
| Detect crop growth, copper oxidation, new plant/state | these are block state changes: a changed state sends `updateShape` to neighbours | stock blocks trigger it when their data changes; mod blocks that change state with `lce.world.set_block` (flag 3) do too; copper bulb flips send a neighbour update, but copper OXIDATION is the mod's own random tick, which sets a new block with flag 3 | mod (same by construction) |
| Sculk sensor PROJECTILE_LAND | arrow / trident landing in a block and a thrown projectile hit emit PROJECTILE_LAND at the block (entity hits at the exact location) | console: thrown classes + arrows + tridents report `LCE_EV_PROJECTILE_HIT` (block position); server: `Throwable`/`Arrow` hooks raise it | **same** for blocks; entity hits at the projectile block position (open) |
| Sculk sensor | detects a sensor's state | sculk sensor does not exist in 1.95 | missing (see `docs/sculk-sensor.md`) |

### Repeaters and comparators (`c02.repeaters_and_comparators.*`)

| Part | Java 26.3 | 1.95 | Status |
|---|---|---|---|
| Repeater delay 2/4/6/8 ticks, lock, priority | `RepeaterBlock` | stock | same (inferred) |
| Comparator reading | reads `hasAnalogOutputSignal` of the block behind, or of the block behind a conductor if the first signal is below 15, or an item frame; strength is `getAnalogOutputSignal` | the stock comparator calls the block's analog slots (`+0x408 hasAnalog`, `+0x410 getAnalog`, retail slots reached through the BlockState wrapper); the mod block dispatches (`b195_has_analog_dispatch`, `b195_analog_dispatch`) fill them. Mod blocks that use it: copper bulb (lit ? 15 : 0, as `CopperBulbBlock.getAnalogOutputSignal`) | mod, same as Java's contract |
| Mod blocks with comparator output | per block | copper bulb (lit 15), chiseled bookshelf (last slot + 1), crafter (filled slots), shelves, sculk sensor, powder snow cauldron, **beehive / bee nest (honey level 0..5), respawn anchor (floor(charge * 15 / 4): 0 3 7 11 15), decorated pot (1 + floor(14 * count / 64), 0 when empty; the pot's own stack cap is 64)** (round 12); the target block has none in Java either. Census of the 1.95 vtable `+0x408/+0x410` (relocation scan keyed on `Block`-named typeinfo): barrel, blast furnace, furnace, smoker, brewing stand, cake, cauldron, chest (and trapped), command block, composter, detector rail, dispenser, dropper, end portal frame, hopper, jukebox, lectern, shulker box. That is every Java container / analog block that exists in 1.95, so nothing to add natively; the decorated pot wakes its comparators when an item goes in: after the contents change it calls `lce.set_block` with its own key and data, and the world binding (`integration/r72_world_bind195.cpp set_state`) now calls `Level::updateNeighborsAt 0x3e9340` when the cell already holds that state (setBlock would return early), Java's `updateNeighbourForOutputSignal`; any mod block can do the same | same; not run on the console |
| Subtract/compare modes, delays, side inputs | `ComparatorBlock` | stock | same (inferred) |

### Other components (`c02.other_existing_components.*`)

| Part | Java 26.3 | 1.95 | Status |
|---|---|---|---|
| Torch burnout | 8 toggles in 60 ticks, then burns out and relights after 160 ticks | `RedstoneTorchBlock` tick (`0x5af910`) with the toggle counter `0x5af3a0` | same (RE): `isToggledTooFrequently` `0x5af3a0` counts the toggles of this position in the deque and answers true on the eighth (`cmp r13d, 6; jg` before the increment, `0x5af672`), the tick (`0x5af910`) drops entries older than 60 ticks (`cmp rax, 0x3d; jl`, `0x5afaf9`) and relights with delay 160 (`mov ecx, 0xa0`, `0x5afe83`) |
| Torch update delay | 2 ticks | stock | same (inferred) |
| Button duration | wood 30, stone 20 ticks; arrows press wooden buttons | stock buttons | same (inferred) |
| Pressure plates, weighted plates, tripwire | per Java (weighted plate: `min(15, ceil(count/max)))`) | stock | same (inferred) |
| Daylight detector | `DaylightDetectorBlock` with inverted mode: `i = brightness(SKY) - skyDarken`; inverted `15 - i`; else if `i > 0`: `f = sunAngle(1)`, `f += ((f < PI ? 0 : 2PI) - f) * 0.2`, `i = round(i * cos(f))`; clamp 0..15 | `DaylightDetectorBlock::updateSignalStrength` at `0x1f6007..0x1f60c0` traced: `Level vt +0x20 (SKY 15)` minus `getSkyDarken 0x404670`, `getSunAngle 0x3f7500` (1.0), the inverted flag from the state (`+0x208`), constants PI / 2PI / 0.2f at `0xe841b8 / 0xe841b4 / 0xe841bc`, `cos 0x496c40`, `Mth.round = floor(x + 0.5) 0x3c0ea0`, clamp `0x468f10` to 0..15, then the state is set only when the power changed | **same (traced)** |
| Trapped chest | outputs open-count, capped at 15 | stock | same (inferred) |
| Note block | 27 instruments (harp, basedrum, snare, hat, bass, flute, bell, guitar, chime, xylophone, iron xylophone, cow bell, didgeridoo, bit, banjo, pling, 4 copper trumpets, 6 mob heads, custom head), the instrument of the block above when that is a mob head, else of the block below (a head below is harp), played only when the instrument works above or the block above is air; tunable instruments pitch `2^((note-12)/12)` with a note particle, mob head instruments pitch 1 without | `NoteBlockEntity::triggerNote 0x4a1ef0` (RE) picked 10 instruments from two material tests, played only with air above, and `NoteBlock::triggerEvent 0x4d5140` indexed the global sound vector `0x142da30` (10 entries) and always spawned the particle | **fixed in the plugin (round 9)**: `plugin/noteblock_lce.cpp`: triggerNote is replaced (Java rules; instrument of a block from the SDK's table generated from the 26.3 jar, `tools/gen_note_table.py`: 190 stock block ids, mod blocks by the Java block whose path they share; floor skulls by their block entity type, wall heads harp); the vector grows to 27 entries (new instruments play the harp until their mod sound `backport:note_<name>` exists: private Java audio, `tools/import_java_sounds.py`, silent placeholder keeps the id); non-tunable instruments play at note 12 and skip the particle (particle thunk). **Round 12: the Java triggerNote is now behind the Java redstone option**: the entry thunk checks the option cell (`page+0x4010`, kept current by the pump) and, off, runs the displaced prologue (`push rbp; mov rbp,rsp; push r15; push r14`) and continues in the retail body at `0x4a1ef8`; the sound vector and the `triggerEvent` wrapper only add entries / pass the stock instruments through unchanged. Unicorn: the real triggerEvent, 1089 above/below combinations through the patched entry, plus the same 1089 with the option off against the stock bytes (identical events). Not run on the console; a mod block whose key path differs from every Java block name plays harp; the player head custom sound (`note_block_sound`) does not exist in 1.95 (silent) |
| Redstone lamp timing | turns off after 4 ticks | stock | same (inferred) |
| TNT, bell, door/trapdoor sync | see Java | stock | same (inferred) |

### Dispensers (`parity.dispenser.<id>`, rows `c04.*`)

1.95 has a `DispenserBootstrap` with these behaviours (RTTI): Default, Armor, Arrow, Tipped arrow, Spectral arrow, Boat,
Minecart, Shulker box, Dye (bone meal), Egg, Fireball, Fireworks, Snowball, Spawn egg, Exp bottle, Potion, Thrown potion,
Pumpkin, Skull, TNT, Trident, Shears, Empty bucket, Filled bucket, Flint and steel, Optional (base), No-op.
Behaviour objects (vptr = the vtable address `rtti_vt.py` prints; confirmed by running `DispenserBlock::dispenseFrom 0x208780` in Unicorn,
`modules/events195/tests/test_unicorn_dispenser195.py`): vptr +0 and +8 destructors, +0x10 `dispense(sret, this, BlockSource*, stack*)`
(Default `0x1f7d40`, shared), +0x18 `execute` (Default `0x1f7e80`, Armor `0x66d10`), +0x20 `playSound`, +0x28 `playAnimation`.
`getDispenseMethod` is `DispenserBlock` vptr `+0x4e0` (`0x208b10`); `dispenseFrom` is `+0x4d8`. Hooked data-only by `lce:dispense`
(`LCE_EV_DISPENSE`, built): a private copy of the dispenser vtable, so a mod can add any behaviour below.

| Part | Java 26.3 | 1.95 | Status |
|---|---|---|---|
| Boat, minecart, shulker box, arrows, eggs, snowballs, fireworks, fire charge, TNT, bucket fill/empty, flint, shears, bone meal, potions, exp bottles, pumpkin and skull, spawn eggs, armour | all present | present | same (inferred) |
| Chest boats | boat behaviour with a chest | no chest boat item | missing (content) |
| Honeycomb waxing copper | Java dispensers do NOT wax copper (only players do); there is no behaviour to add | n/a | n/a (an earlier version of this table listed it as missing: wrong) |
| Shears on a full beehive | `tryShearBeehive`: 3 honeycomb, level 0, shears -1 durability | no behaviour | FIXED (opt-in setting `dispenser_hive`, `scripts/updates/buzzy_bees/dispenser_hive.lua`, tested host-side; not run on a PS4) |
| Glass bottle on a full hive | honey bottle, level 0, `consumeWithRemainder` | no behaviour | FIXED (same setting; the remainder goes to the first empty slot, else is dispensed) |
| Glass bottle on water | water bottle (consumeWithRemainder) | no behaviour | FIXED (opt-in `dispenser_water_bottle`, host-tested) |
| Water bottle on dirt / coarse dirt | mud, glass bottle back | no behaviour | FIXED (opt-in `dispenser_mud` for dispensers; `hand_mud` for a player: API 1.32 stock-item ItemUseOn route, dirt / coarse dirt / rooted dirt, not the underside, Creative keeps the bottle; host-tested, console untested) |
| Mud collision | 14/16 high collision under a full-cube outline | `collision_box` {0,0,0,16,14,16} on `backport:mud` (API 1.32, `LCE_BLOCK_PHYS_COLLISION_BOX`, block +0x1b0), outline, culling and rendering stay a full cube | **same** (host-tested; console untested) |
| Moss block bone meal | `moss_patch_bonemeal` vegetation patch | `moss_bonemeal`: the same algorithm (xz radius 1..2 + 1, corners skipped, 75 percent edge columns, floor found within 5, moss replaces #moss_replaceable, 60 percent vegetation: flowering azalea 4, azalea 7, moss carpet 25, short grass 50, tall grass 10) | **same** except the level random (math.random), a hard-coded sturdy-block list and no bone meal particles |
| Saddle onto a pig | `EquipmentDispenseItemBehavior`: first alive, not-baby, unsaddled mob in the block in front | no behaviour (the saddle is dropped) | FIXED (opt-in `dispenser_saddle`; native part verified in Unicorn: `test_unicorn_pig_saddle195.py` runs the real `isSaddled 0x52d9c0` / `setSaddled 0x52dae0`) |
| Saddle onto horse / donkey / mule | tame adult, empty saddle slot | no behaviour | FIXED (opt-in `dispenser_horse`; flag getters Unicorn-run, chest write by disassembly) |
| Horse armour, llama carpet | adult, empty body slot | no behaviour | FIXED (same setting) |
| Chests onto animals | n/a in 1.95 (no chested-animal equip by dispenser, no chest slot item rule) | n/a | n/a |
| Armour onto armour stands | `ArmorItem.dispenseArmor` selects `LivingEntity` incl. armour stands | `ArmorDispenseItemBehavior::execute 0x66d10` calls an entity query helper `0x324f0` (selector classes are only reachable through data pointers) | **not traced**: selector class not identified |
| Powder snow bucket, brush, wind charge, camel/nautilus saddle, sulfur cube | Java 1.17-26.3 | none | missing |
| Spawn egg behaviour (Java: any living mob egg) | spawns | stock | same (inferred) |
| Bone meal on new crops | by `BonemealableBlock` | stock dye behaviour only knows the 1.12 crop set | missing for mod blocks |

Design for the behaviour hook: `docs/dispenser-hook.md`.

### Hoppers (`c05.*`, `parity.hopper.<part>`)

| Part | Java 26.3 | 1.95 | Status |
|---|---|---|---|
| Cooldown | 8 game ticks after a transfer; `isOnCustomCooldown` is `cooldown > 8`; decremented once per tick | `HopperBlockEntity`: field `+0xb0`; `0x3664c0` is `cmp [rdi+0xb0], 8; setg al` (cooldown above 8); tick `0x3628c0` does `dec [rbx+0xb0]` then calls vt `+0x208` (on cooldown?) and `+0x200` (move items); the setter `0x3664a0` is called with `esi = 8` at `0x362a8d` and `0x3658f5` | same (RE) |
| Cross-tick cooldown (`tickedGameTime`) | a hopper that receives items from another hopper while empty and not on custom cooldown gets cooldown `8 - k`, `k = 1` only when `target.tickedGameTime >= source.tickedGameTime` | the tick stores the game time at `+0xb8` (`0x3628e6`) like Java, but the transfer (`0x3658aa..0x365907`) used `k = 1` for every hopper source | **fixed behind the Java redstone option**: the 8 bytes at `0x3658e5` (`test rax,rax; setne al; jmp`) become a thunk that, with the option on, also requires `[target+0xb8] >= [source+0xb8]`; `plugin/hopperfull_lce.cpp` (second site), Unicorn `plugin/run_hopperticked_test.sh` (18 checks, stock control). Not run on the console |
| Locking, insertion, extraction | `HopperBlock` powered = locked; hopper takes from the block above (the container above or items) | stock | same (inferred) |
| Full-block detection above | the hopper collects item entities from the space above only; a full block above makes it look at the container, not entities | `x.hopper.beehive_pickup` records that stock hoppers still collect from a beehive under a full block | **needs a trace** (the `x.` row holds the user report) |
| Item entity collection | shape `box(0,11,0,16,32,16)` | stock box | same (inferred) |
| Minecart hopper | picks up like a hopper, at the same rate (8, then `minecart_hopper` 8) | exists (`MinecartHopper`) | same (inferred) |
| Chiseled bookshelf, jukebox, decorated pot, crafter, copper chest | Java blocks | not in 1.95; the mod versions exist for the bookshelf, pot and copper chest (`getContainer` for hoppers: not done); jukebox, crafter missing | partly mod |
| Stacking rules, components, sorting | item data components | 1.95 uses aux values | differs by design (cannot be changed) |

### Ticking (`c11.*`, `parity.ticking.<part>`)

| Part | Java 26.3 | 1.95 | Status |
|---|---|---|---|
| 20 TPS | fixed | 1.95 targets 20 TPS but the host may drop (PS4 at 30 fps) | same (inferred), host timing not changed |
| Scheduled block/fluid ticks, priorities | `TickPriority`, tick list per chunk | 1.95 has `Level::scheduleTick` with a priority (the target block calls it with a delay) | same (inferred) |
| Random ticking | `randomTickSpeed` 3 | stock rule | same (inferred) |
| Simulation distance, chunk tickets, portals, ender pearl chunk loading, forced chunks | Java 1.14+ ticket system | 1.95 has no tickets; chunks follow players | missing: **not feasible as a data-only hook** |
| Pending ticks saved | yes | yes (the 1.95 save format) | same (inferred) |

## Next steps (in order)

1. A native behaviour registry for the dispenser (design in `docs/dispenser-hook.md`): needed by every `missing` row above.
2. Trace `0x4d5730` (observer), `RedStoneWireBlock` update order, `PistonBaseBlock::isPushable`/`PistonStructureResolver` and the
   hopper cooldown; move rows from `same (inferred)` to `same (RE)` or `differs`.
3. Sculk sensor and crafter (design notes in `docs/`).

## Mobs

1.95 already has the panda (base mob id 114), the turtle, dolphin, phantom, cat, parrot and polar bear, so those are
not Backport content.

### Goat (`caves_cliffs_1/goat`, `java:goat`, cow base)

Exact: 10 health, speed 0.2, attack damage 2 (cow-based: attribute only, no melee), wheat food, bucket gives milk, panic
2.0 / breed 1.0 / follow wheat 1.25 / baby follows parent 1.25 / stroll 1.0 / look at player (the cow's own AI is the
goat's idle AI), no drops (empty loot table), offspring of two goats is a goat (`BREED_SAME_TYPE`), Java model
(`GoatModel.createBodyLayer`) and limb / head animation (`QuadrupedModel.setupAnim`), Java skin in private builds.

Not exact:
- Ram attack: implemented natively (`goat195.inc`, host-tested in `test_goat195.cpp`; call sequence pinned in
  `tests/audit.py`): start 4..7 blocks from a visible non-goat living entity, 20 tick wind-up, charge at speed 3.0, hit for 2
  with clamp(speed*1.65, 0.2, 3)*2.5 knockback, cooldown UniformInt(600, 6000) (screaming 100..300, 1 goat in 50). Not exact:
  the target must be the stock target goal's choice (any visible LivingEntity within 16), only that target is hit (Java hits
  the first entity in the goat's box), the head does not lower (needs client entity events 58/59), no ram / horn sounds, no
  babies charge with the adult knockback, the screaming flag and the missing-horn roll are re-rolled when a goat loads.
- Goat horn: `backport:goat_horn` (item, own art; Java's picture in private builds) drops once per horn when a charge's next
  block (or the one above) is a log, stone, packed ice, iron / coal / emerald ore (`snaps_goat_horn`; copper ore and mod logs
  are not in the check); 1 adult in 10 spawns with one horn. Not exact: the horn has no instrument (no custom audio, so it
  cannot be played), the horn models do not disappear, babies drop horns too.
- Long jump: cooldown 600..1200 ticks, 20 random spots within 5 blocks, angles 65-80 degrees, 40 tick wind-up, then the launch
  velocity of LongJumpUtil (host-tested). Not exact: no trajectory collision check, no look-at during the wind-up, no
  jump sound, no honey-block exclusion, any goat on the ground may jump.
- Spawns: Java uses jagged / frozen peaks and snowy slopes (weight 5, groups 1-3). 1.95 has no peaks, so extreme hills,
  extreme hills with trees and ice mountains get the same weight and group.
- Baby: the adult model at half size (Java has `BabyGoatModel`).
- Sounds: the sheep's (1.95 has no goat sounds).
- Experience on death is the cow's.

### Engine

- `BREED_SAME_TYPE` works on pig, cow, sheep, rabbit, ocelot, polar bear, panda, wolf and cat bases (the stock child
  function and its control block vtable are pinned by `tests/audit.py`).
- No cap on custom mob types: types, private vtables, factory stubs, model types and spawn-egg snapshots are sized from the
  plan. Factory addresses are runtime stubs when the host gives executable memory (`le195_options.alloc_exec`,
  `lce195c_bindings.alloc_exec`); without it the compiled thunks cover 64 types and a larger plan is refused with a reason.
  The console binding does not provide `alloc_exec` yet. Entity ids are 150..199 then 201+ (200 is the end crystal);
  the registrar grows its vectors (0xba480 calls the vector grower), host-tested to 200 types.
  Named mobs with spawn eggs still share the strings195 limit of 512 mod names (the strings tables are not part of this work).

### Not started (justified order)

fox, axolotl, frog, camel, armadillo need native AI the 1.95 framework cannot express with stock goals (sleep, pounce,
tongue, dash, rolling), items that do not exist yet (axolotl bucket, scute, glow berries) and per-state model animation
(`models195` has no Lua-driven states). Hoglin and zoglin fit a polar bear base with a replaced goal list (Float,
Melee 1.0, nearest-player target, hurt-by) but need the throw-knockback native and the crimson fungus item.

## Blocks agent B shapes (amethyst, walls, doors, copper trapdoors, grates)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Amethyst cluster loot: 4 shards with a pickaxe (fortune adds), 2 otherwise; buds only with Silk Touch | cluster drops 4 for every tool, no fortune; buds drop nothing | **open** (drop count cannot depend on the tool) |
| Cluster and bud break when the block behind is not sturdy | script on neighbour change, deny-list of vanilla ids | stand-in |
| Budding amethyst: 1 in 5 ticks, random direction, air or same-facing bud grows | same, no water neighbours (no waterlogging); has a Creative item (Java hides it) | stand-in |
| Copper trapdoor and door: sneaking with an item places it instead of opening | same (the click handler checks `sneaking` and the held item) | same |
| Copper sounds | iron trapdoor and door sounds | stand-in |
| Copper ageing neighbour rule | `ChangeOverTimeBlock` for every copper family | the full rule for every family (see the Ageing row in Copper) | **fixed** |
| Honeycomb on one door half | both halves change (Java updateShape) | same |
| WallBlock 14 variants | one picture per wall block | stand-in |
| Signs, hanging signs, candles, lanterns, chains, pointed dripstone, carpets | **superseded**: all of them exist now (signs, hanging signs, candles, candle cakes, lanterns, chains, pointed dripstone, carpets; see their own sections) | done |

## Sweep of the features merged since the first audit (Java 26.3 jar)

Checked against the jar (recipes, `Blocks.class` strengths, `Goat` / `GoatAi` constants):

| Group | Result |
|---|---|
| Walls (blackstone, polished blackstone, brick; cobbled deepslate family; tuff family; mud brick) | recipe `###/###` -> 6 and the base block's strength, **same** |
| Slabs (blackstone 2/6 via `registerSlab(..., 2.0F)`, polished blackstone brick 2/6, deepslate, tuff, mud brick, cut copper) | strengths and 3 -> 6 recipes **same** (the 2.0 override for blackstone slabs is Java's own) |
| Doors (crimson, warped, copper in 4 stages) | 3.0 / 3.0 (copper 3.0 / 6.0), 6 planks / ingots -> 3 doors, **same** |
| Copper trapdoor | Java: 4 ingots (2x2) -> **1** trapdoor; ours made 2 | **fixed** |
| Copper grate, lightning rod, cut copper stairs / slab, tinted glass, moss carpet, pale moss, resin set, lodestone, froglights | strengths (3/6, 3/6, 0.3, 0.1, 3.5, 0.3 ...), recipes and light levels **same** |
| Wood sets (cherry, mangrove, bamboo, pale oak, poplar) | planks per log 4 (bamboo block 2), fence 3, gate 1, trapdoor 2, door 3, button, plate, strengths 2 / 3 **same** (bamboo block from 9 bamboo needs the 1.95-less bamboo item: **open**) |
| Amethyst cluster and buds | strength 1.5, light 5 / 4 / 2 / 1, cluster drops 4 shards **same**; buds drop nothing without silk touch, not modelled (always drop nothing) |
| Deepslate ores | 4.5 / 3.0, tiers coal any / copper, iron stone / gold, redstone, emerald, diamond iron **same**; lapis, experience, fortune, silk touch and generation **open** (no deep layer) |
| Raw metal blocks, cinnabar, sulfur and their bricks | 5/6 and 1.5/6, 2x2 -> 4 polished **same** |
| Goat | 10 health, speed 0.2, attack 2, panic 2.0, ram prepare 1.25, charge 3.0, follow 1.25 **same**; ram knockback force (Java 2.5 adult, 1.0 baby), long jump, horns, head-down charge, sounds not checked / **open** |
| Dispenser hive behaviour | shears at honey level 5 -> 3 honeycomb, bottle -> honey bottle, **same** as `DispenserBlock` behaviours; opt-in setting |
## Chain and soul lantern (nether/chain_soul_lantern)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Chain collision / outline 6.5..9.5 | exact 6.5 .. 9.5 (API 1.14 `boxes_fine`, `variant_boxes` in `chain_soul_lantern.lua`) | **same** (stale row fixed 2026-12-06) |
| Lantern hangs by what can hold it (above sturdy / below not) | `lib/lanterns.lua install_rule` (soul and copper lanterns): BlockPlace tries hanging first when the player looks up (pitch < 0), else standing first, takes the first with support (a non-thin block, or a vertical chain above), else removes the block and returns the item; BlockNeighbor breaks and drops it when the support goes. Host-tested; support for mod blocks is "any", stock blocks use the not-solid id list (as candles) | same except thin mod blocks count as support and stock walls / fences / slabs count by the id list |
| Soul lantern recipe (soul torch + 8 nuggets) | One soul torch surrounded by eight iron nuggets | **host-tested** in `tests/test_lanterns.lua` |
| Lantern emission | Stock lantern 15, copper 15, soul 10. Standing and hanging models share the block descriptor. Water uses a separate layer and leaves emission unchanged. | Host tests verify mod placement and model light with a dark cached sample. Live propagation and underwater appearance remain unverified. |
| Waterlogging | the game's fluid layer: `waterloggable` is the default for every non-opaque mod block, flag `no_fluid` opts out | retail and local worlds: stock rule; dedicated server: none (no fluid layer) |
| Models: template_chain, template_lantern, template_hanging_lantern, iron_chain blockstate | same elements; model path now maps axis (Y X Z) and half variants per state | same |
| Candles, pointed dripstone, carpets from the stock CarpetBlock, signs / hanging signs | **superseded** (round 4 and later): all done, see their sections | done |

### Crafter (round 4)
| Part | Java 1.21 | 1.95 + backport | Status |
|---|---|---|---|
| Crafter block, 3x3 inventory, recipe | iron x5, redstone x2, crafting table, dropper | feature `crafter`: dispenser inventory, same recipe | built (host + Unicorn-tested natives; not run on a PS4) |
| Trigger | rising edge, TRIGGERED, craft after 4 ticks | `BlockNeighbor` + `lce.world.redstone`, 4 server ticks | same |
| Match | recipe manager | `Recipes::getItemFor` through `lce.recipe.match` (stock + mod recipes) | same |
| Output | container in front, else dispensed; remainders likewise; one item taken from every filled slot | `container.add` / `container.drop` / `container.set` | same: `container.add` already reaches every block entity whose `getItem` is the loot-container one (retail vtable scan, round 11: barrel, chest, dispenser, dropper, hopper, shulker box, mod storage blocks); a double chest takes the item into the clicked half only (Java uses the combined container), the rest is dropped as `popResource` at the front block |
| Disabled slots | click an empty slot to disable it, X sprite | clicking an empty slot with an empty cursor puts the Disabled Slot marker item in it (the X is the marker's sprite), clicking a marker removes it, every other click on a marker is swallowed; ignored by the recipe, blocks inserters (`lce:container_click`, the dispenser menu's doClick on the server) | built; host-, Unicorn- and Lua-tested, not run on the console (see `docs/crafter.md`) |
| Comparator | filled + disabled slot count | `comparator_slots` (blocks195 `filled_slots`): the number of slots that hold an item, a marker included | same (host-tested count; the block-entity read is the dispenseFrom lookup) |
| Sounds | 1049 / 1050 level events | none | missing (no API) |
## Candles, pointed dripstone, carpets, copper lanterns / chains (round 4)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Amethyst cluster: 4 shards with a pickaxe + Fortune (ore_drops), 2 without | Fortune bonus done natively (LCE_BLOCK_FLAG_ORE_DROPS: count x (max(nextInt(fortune+2)-1,0)+1)); stone material, so only a pickaxe drops anything (hand / other tools 0 instead of 2) | **open** (the drop slot has no tool) |
| Candles: 17 colours, 1-4, lit, light 3 per lit candle, Java models | one block per (colour, count, lit); same models, light, flint and steel / fire charge lights, empty hand puts out, same-colour candle adds one | same |
| Candles: recolour with a dye, candle cakes, water extinguishing, smoke and ignite sounds | recolour (round 4) and candle cakes done; a lit candle in water (fluid layer) goes out on the next neighbour update and cannot be lit while wet (retail / local); fire.ignite sound only; arrows / snowballs: **open** (stock arrows report no block hit, see 'Blocks B round') | partly **open** |
| Pointed dripstone: tip direction from the looking direction, random horizontal offset, dripping into cauldrons, growth, falling stalactites that hurt, stalagmite fall damage x2 | placement: stands if it can, else hangs; shapes, thickness and support rules as Java; no offset, no dripping / growth / falling / fall damage | **open** |
| Moss and pale moss carpet | the game's WoolCarpetBlock (1/16, support rule); pale moss carpet side pieces not done | same / **open** (side pieces) |
| Copper lantern recipe (copper torch + 8 nuggets) | copper torch exists (`copper_torch.lua`); the recipe is `copper_lantern_chain.lua`'s | see that file; chain boxes exact 6.5 .. 9.5 |
| Signs, hanging signs, copper bars, decorated pot, chiseled bookshelf | **superseded**: all five exist (`wood_signs.lua`, `hanging_signs.lua`, `copper_bars.lua`, `decorated_pot.lua`, `chiseled_bookshelf.lua`) | done (open details in their own rows) |
### Hoglin, zoglin (`nether/hoglin`, `java:hoglin` / `java:zoglin`, polar bear base)
Exact: 40 health, speed 0.3, knockback resistance 0.6, attack 6 (set natively), follow range 32 / 16, Java's models, walk and ear
animation, loot (hoglin: porkchop 2-4 and leather 0-1, zoglin: rotten flesh 1-3, each + 0..1 per Looting level), damage
`attack / 2 + nextInt(attack)` and the throw of `HoglinBase.hurtAndThrowTarget` (host-tested). Goals follow HoglinAi / ZoglinAi
(swim, melee 1.0, follow parent 0.6, stroll 0.4, look, hurt-by with alerting, player / any-living targets; a zoglin never keeps a
zoglin as its target).
Not exact: no natural spawns (Java: crimson forests and bastions, not generated in 1.95), no breeding (crimson fungus), no
repellents, no zombification, no headbutt animation, melee cooldown 20 ticks (Java 40), cooked porkchop when burning is not
dropped, babies hit like adults, pig sounds.
### Fox (`vp_leftovers/fox`, `java:fox`, polar bear base)
Exact: health 10, speed 0.3, attack 2, follow range 32, Java's goal priorities and speeds for float, panic 2.2, breed 1.0, avoid
(players 16, wolves and polar bears 8; 1.6 / 1.4), melee 1.2, follow parent 1.25, leap 0.4, stroll 1.0, look 24, prey targets (chicken,
rabbit; fish at priority 6), sweet berries as food, own-type offspring, empty loot table, taiga / old growth taiga / snowy taiga
spawns (weight 8, groups of 2-4; 1.95 taiga, cold taiga, mega taiga and hills), Java's model and red / snow skins.
Not exact: stalk, pounce, sleep, perch, faceplant, seek shelter, eat berries, item search, defend-trusted goals, held items and
the matching poses are missing; every player is avoided (no trust); the red / snow skin is rolled 1 in 2 instead of following the
biome; no baby-turtle target; ocelot sounds; the polar bear's ice-only spawn rule is replaced by the Animal one.
### Frog (`wild/frog`, `java:frog`, rabbit base)
Exact: 10 health, attack 10, Java's model and temperate skin, swamp spawns (weight 10, groups of 2-5), empty loot table.
Not exact: the AI is a goal approximation of FrogAi (swim, panic 2.0, stroll 1.0, look, slimes and magma cubes as targets at any
size), no tongue, croak, lily-pad leaps or swim animation, the speed is the rabbit's, no cold / warm skins, no tadpoles, frogspawn
or froglights.
### Armadillo (`armored_paws/armadillo`, `java:armadillo`, pig base)
Exact: 12 health, speed 0.14, the shed scute every 6000 + nextInt(6000) ticks (`gameplay/armadillo_shed`), empty death loot, spider
eye to breed and tempt, own-type offspring, savanna and badlands spawns, Java's model with the rolled-up ball hidden.
Not exact: no rolling up (ball pose, scared / peeking states, scare radius), no brushing, pig sounds, babies drop scutes, carrots,
potatoes and beetroots also breed it, no wolf armour.
### Axolotl (`caves_cliffs_1/axolotl`, `java:axolotl`, cod base)
Exact: 14 health, attack 2, idle swim 0.5 and chase 0.6 multipliers, prey list (fish, squid, drowned, guardian), five skins (lucy,
wild, gold, cyan; blue 1 in 1200), empty loot table, Java's model.
Not exact: egg only (no lush caves in 1.95), no playing dead, no regeneration, no land walk speed, no bucket, no breeding, the cod's
speed and sounds, no swim animation beyond a tail and gill sway.
### Round 5: sounds, state driver, fox poses
- Own mob sounds (gap G11 closed): goat, fox, hoglin, zoglin, armadillo, frog, axolotl (hurt/death) use the Java sound files converted by
  `tools/import_java_sounds.py` (22.05 kHz mono WAV, up to 3 variants, git-ignored `private/sounds`, optional in the packer: public builds
  have none and fall back to the vanilla sounds in each descriptor). Pitch/volume are the Java defaults, not per-event values.
- Per-state model driver (`lce.entity.set_state`, clips `state:N`) shared by every mob; Java keyframe import in `tools/java_anim.py`.
- Fox poses: sleep (SleepGoal timing and wake conditions), crouch within 6 blocks of prey, pounce in the air. Approximate: the crouch/pounce
  body offsets are fixed (Java scales them by an eased crouchAmount), sitting and the held item are not done, babies use the adult pose.
- Model state: ONE driver, models195's table (lm195_set_state / lce.entity_model_state); entities195's own state holder publishes into it and
  `lce.entity.set_state` stays as an alias. Warden and fox clips come from the Java keyframes (tools/java_anim.py).
- Hoglin / zoglin: 40 tick melee cooldown (a second swing inside it misses; model state 1 for those 40 ticks). Babies (isBaby = AgableMob::getAge < 0, vtable +0xf18, found in FollowParentGoal::canUse 0x2f2b60) hit for the plain attack and throw nobody.
- Not done this round: frog leap/swim poses beyond croak/jump/tongue clips, armadillo roll and scute brushing, axolotl play-dead and
  bucket, camel and sniffer, biome-gated natural spawns beyond those already listed (hoglin and axolotl have no
  1.95 biome that fits).

### Round 8 / 9: play dead, bucket, rolling, brush, sniffer, API pieces
- **Engine / API.** `lce.spawn_entity(level, key, x, y, z)` returns `status, handle` (the handle of the new entity: the newest entity of that key
  within 1.5 blocks of the spot, read through `lce:world_access` nearby; nil when none is found). `lce.entity.set_variant / get_variant`
  (`lce:entity_control` 1.3) read and write the per-entity skin variant the fox, frog and axolotl skins follow. Entity::isInWater is vt +0x1b8
  (0x2796c0, the byte Entity::updateInWaterState 0x279be0 keeps at +0x254). A mod item can be a BREED / BREED_SAME_TYPE food (the plan resolves
  its id). `canAddPassenger` is vt +0x390 (0x280300: `getPassengers() empty`, getPassengers is +0x708).
- **Axolotl.** Play dead: Java's hurt conditions with the real in-water test, Regeneration 200 ticks, the model pose, holding goal. Bucket: five
  items (one per skin); a water bucket on an axolotl takes it (despawn + bucket of its skin), the bucket places water and the axolotl with its skin.
  Not exact: other mobs still target a playing-dead axolotl, no bucket data tag (the skin is the item), no tropical fish bucket breeding.
- **Frog.** Swim / idle-water clips (FROG_SWIM / FROG_IDLE_WATER, states 4 / 5) and the tongue pulls the prey in (knockback toward the frog from tick 6
  of the tongue state). Not done: the leap onto lily pads (LongJumpToPreferredBlock), eating only size-1 cubes (the cube size slot is not located).
- **Armadillo.** Rolling: ROLLING 10 ticks, SCARED (re-checked every 80), PEEK 50, UNROLLING 30 (ArmadilloState), a hurt by an entity rolls an idle
  armadillo up (not in water), rolled it takes (damage - 1) / 2, a hold goal keeps it still, Java's ROLL_UP / PEEK / ROLL_OUT clips. Not done: the
  scare of sprinting players / undead within 7 x 2 x 7 blocks (only being hurt scares it). Brush: feather / copper ingot / stick, scrapes a scute
  off an armadillo for 16 durability (Armadillo.brushOffScute). 1.95 has no durable generic item, so the brush is a shovel kind with the hand's
  mining speed; no suspicious sand / gravel to brush.
- **Sniffer.** `java:sniffer` on the polar bear class: scenting 40, sniffing 60, a dig spot (grass or dirt within 4 blocks, up to 5 tries), search walk
  (give up 600), digging 160 with the seed at 120 (torchflower seeds or a pitcher pod), rising 60, pause 500..700; breeds with torchflower seeds.
  Java's model and SnifferAnimation clips. Not done: the sniffer egg block (breeding makes a baby directly), the baby model, the happy state, digging
  sound / particles, the explored-spot memory, moss and mud, sniffer sounds.
- **Camel: not built.** Located: `canAddPassenger` (vt +0x390, replaceable to allow two riders) and the passenger vector (+0x28). Not located: the
  slot that places a passenger relative to its vehicle (Java's positionRider / the 1.95 ride tick), so a second rider would sit inside the first,
  and the horse class's saddle / taming path that a camel would reuse could not be checked without the console. Dash (a charged horse jump) and
  sitting also hang on that mount code.

### Round 10: camel, sniffer egg, frog leap, armadillo scare
- **Located (pinned in `modules/entities195/tests/audit.py`).** `canAddPassenger` is vt +0x390 (0x280300: `getPassengers()` +0x708 is empty), `positionRider` is
  vt +0x310 (0x27ea90: the vehicle's pos + getRideHeight +0x328 + the rider's getRidingHeight +0x320, placed through the rider's setPos +0xa0),
  `Slime::getSize` is vt +0xec0, AgableMob `getAge` +0xf18 / `setAge` +0xf30 (0x24000 / 0x24120). New API: `lce.entity.set_age / get_age`
  (`lce:entity_control` 1.4, pinned slots; NOTFOUND on a non-Agable entity).
- **Camel.** `java:camel` on the horse class: two seats (canAddPassenger and positionRider on the type's private vtable: z 0.5 front, -0.7 rear,
  +0.2 for animals riding in a pair, along the facing, +0.7 higher than the horse), Java's sitting (idle 80 ticks, 1 in 1200, sit down 40, sat 300..799, stand up 52, a rider
  stands it up), Java's model and CamelAnimation clips. NOT done: the dash (Camel.executeRidersJump: horizontal 22.2222, vertical 1.4285, 55 tick
  cooldown: the horse jump-bar slots are not verified), cactus breeding (no horse offspring route), the camel's 1.7 x 2.375 box (the horse's), saddle-only riding
  (it is tamed like a horse), camel sounds, a baby model, desert village spawns. Checked on the host with fake memory and the real code's slots pinned
  by the audit; the ride path itself is not run against the real game.
- **Sniffer.** Dug spots are remembered 9600 ticks (up to 20). Sniffer egg (`trails_tales/sniffer_egg.lua`): three block keys (cracked 0, 1, 2), a random tick with 1 in 6
  (1 in 3 on a moss block: BOOSTED_HATCH_TIME 12000 against REGULAR 24000) per step, the third step hatches a sniffer at age -48000 (set_age). Not done: the
  egg is not laid by breeding (the breeding goal still spawns the baby), the egg's smaller box, the happy state (Java sets SNIFFER_HAPPY from the brain on
  tempting, not mapped), mod blocks (moss, mud) as diggable ground, the baby model.
- **Frog.** The long jump (every 100..140 ticks, 4 wide / 2 high, 40 ticks of preparing, lily pads preferred half of the time, LongJumpUtil launch vector) and food only
  of size 1 (Slime::getSize).
- **Armadillo.** Scared by a sprinting player (speed above 0.245 blocks a tick: EntityTick has no sprint flag) or an undead mob inside the 7 x 2 x 7 box, checked every
  80 ticks by armadillo.lua, which tells the native state machine through the variant. Brushing uses archaeology.lua's brush item.
- **Not started: happy ghast, dried ghast, nautilus, copper golem** (see the report: each needs a new model, entity base and, for the ghasts, a
  flying rideable mob; none was reachable after the camel and sniffer work).

### Round 11: camel box and taming, sniffer eggs, nautilus
- **Camel.** Born tamed (the synched flags byte bit 1, located by `test_unicorn_horse195.py`: a saddle is all it needs, as Java's), own box through `Entity::setSize`
  (0x275200: float w xmm0, float h xmm1 stored at +0x1fc / +0x200; 1.7 x 2.375 standing, 1.7 x 0.945 sitting, a baby 0.6 of it), desert spawn (weight 1, groups
  of 1, as `desertSpawns`), own sounds (private builds: Java's camel ambient / hurt / death with the horse's as fallback). NOT done, with the reason:
  * **Dash.** Java's dash is `Camel.executeRidersJump` on the horse jump bar: the client sends its charge in a PlayerCommand RIDING_JUMP packet and the server
    calls the vehicle's jump handlers. The handlers' slots on the 1.95 horse (the `onPlayerJump(int)` / `canJump` / jump-power setters) were not found: the horse
    vtable differs from the pig's at +0xa00, +0xa18, +0xa20, +0xa40, +0xb08, +0xb18, +0xb58 (its travel), +0xb60 and +0xb98, none of which I could name without the
    packet handler, and a Unicorn run needs a ServerPlayer with a connection that cannot be built here.
  * **Cactus breeding.** The horse's offspring route (`getBreedOffspring` +0xf10 at 0x36b494..) builds a horse / donkey / mule from the parents' genes, not
    the `new Class(level)` shape `kOffspringSpecs` handles, and feeding goes through `Horse::mobInteract`'s own food table (no love-mode setter is exposed).
  * **Camel husk, a baby model of its own (a baby is the adult at 0.6 of the size).** Desert villages place their mobs through the structure code, which has no per-structure list.
- **Sniffer.** Breeding lays the egg (the baby spawn at age -24000 is cancelled by `EntitySpawn` and the egg block is placed; a baby sniffer reloaded at exactly that age
  would be taken for a newborn), a happy state (40 ticks after the dig, SnifferAi.FinishedDigging), moss / rooted dirt / mud / muddy mangrove roots / pale moss as
  diggable ground (the plan resolves their ids; the entity compares the block objects in the block table). Own sounds. Not done: the snifflet model (a baby is the adult at
  half size), happy when tempted.
- **Nautilus** (`java:nautilus`, cod base, Java's NautilusModel and swim animation): swim, panic 1.6, swim about 1.0, 15 health, attack 3, knockback resistance 0.3. No taming,
  saddle, riding, dash, armour or zombie nautilus (the jar has `ZombieNautilus` with coral variants; it is a drowned mount that needs the same mount code as the camel's dash),
  no natural spawn.
- **Happy ghast, dried ghast and the harnesses: built in round 12 (below).**

### Round 12: happy ghast, dried ghast, model tool
- **tools/java_model_geo.py** names `PartNames.tentacle(i)` parts (`tentacle0..8`, the `makeConcatWithConstants("tentacle\u0001", i)` helper); the ghast's nine
  tentacles come out exactly. (The models were never in a loop: the 26.3 class unrolls them.) The entity-model texture limit is now 20 (`LM195_MAX_TEXTURES`, `MAX_TEXTURES`) for the 17 skins.
- **Happy ghast** (`java:happy_ghast`, parrot base, `modules/entities195/happyghast195.inc`): Java's model with the tentacle sway (GhastModel.animateTentacles), a 4 x 4 box
  (a ghastling 0.2375 of it), 20 health, flying and movement speed 0.05, four seats while harnessed (the camel's two hooks: +0x390 canAddPassenger, +0x310 positionRider),
  ridden flight (the first passenger's forward input, read from its zza +0x648, and its look steer a wanted position 8 blocks ahead through the bee's Java
  FlyingMoveControl), idle drift (a random point within 8 x 4 blocks every 40..80 ticks), sixteen harness items (`backport:<colour>_harness`: put on with a right
  click, cut off with shears, an empty hand climbs on) and one painted skin per colour as the model variant. Not done: the goggles, leashing other mobs, the home
  area, the snowball tempt and breeding, the healing, the harness as its own overlay model (it is painted into the body skin), recipes for the other 15 colours (a 1.95
  recipe cannot read a wool data value).
- **Dried ghast** (`chase_the_skies/dried_ghast.lua`): hydration 0..3 as four blocks, a random tick with chance 1 in 4 (about DriedGhastBlock's 5000 ticks) with water touching the
  block: + 1, at 3 it becomes water and hatches a ghastling (a baby happy ghast, age -24000); dry it loses a level. A full cube with a drawn face.
- **Still not built**, with the reason after another look: the camel dash (the horse's rider-jump handlers are not among the horse vtable overrides I could name: no
  `cmp esi, 0x5a` (Java's 90 = full charge) in the horse code ranges, so the jump power does not arrive through a 1.6-style `onPlayerJump(int)` there, and the PlayerCommand handler
  is not located); cactus breeding (the love-mode write is inside Animal::mobInteract 0x10ae0 / 0x26b90 behind the `isFood` slot +0xf90 and the horse's own `mobInteract`
  +0xe50: no clean setter to call); the snifflet and baby camel geometries (models195 builds one part set per entity type; a second, baby geometry needs a descriptor field
  and a second part set in `lm195_model_setup`); nautilus taming / saddle / riding and the zombie nautilus (the same rider-control gap as the dash).

## Round 5 findings (blocks agent B)
| Item | Finding | Status |
|---|---|---|
| Tool-aware drops (amethyst 2 shards by hand) | Block drops go through `Block::dropResources` 0x93810 (vtable +0x258: this, level, BlockPos*, BlockState*, chance float, fortune int), which calls getResourceCount (+0x360) and getResource (+0x240); none of them is passed the tool or the player. The player is only reachable from the destroy chain (events195 borrows it from the break frame). Not solved: needs a hook on the caller that computes fortune (the playerDestroy path) to publish the held tool, then a per-block rule | **open** (analysis only) |
| Candle recolour | only the plain candle takes a dye (`candle` + `<colour>_dye`, group dyed_candle; a coloured candle cannot be dyed again) | the 240 recolour-a-coloured-candle recipes were removed: they were a wrong reading ("#candles tag"); found by `tools/oracle/compare_recipes.py` | **fixed** |
| Signs / hanging signs, copper bars, decorated pot, chiseled bookshelf, dripstone drip / growth / falling, candle cakes, copper torch, chain 6.5..9.5 | **superseded**: signs, hanging signs, copper bars, pot, bookshelf, candle cakes, copper torch and exact chain boxes are done; dripstone drip / growth / falling see the pointed dripstone section | partly done |

## Shared engine pieces (redstone-A, 2026-12-02) — reuse, do not rebuild

- **Per-state entity animation (models195).** `lce.entity_model_state(entity, 0..15)` (lce:entity_model 1.1 `set_state`) sets a model state for an
  entity id; clips whose drive is `stateN` (mod.json entity_models `"clips": {"animation.x.emerge": "state1"}`; tools/lce_models.py DRIVES) play while the
  state is N, with their own clock from the first draw that sees the state (`query.state`, `query.state_time` are Molang variables). The renderer learns
  the entity id in the renderer's bind hook, the state table is `lm195_set_state` / `lm195_get_state` (512 entries, 4-way). Works on a console that hosts
  the world (client and server share the id); a remote client sees state 0. Example: `animations/warden.animation.json`, `wild/warden.lua`.
- **EntityDamage damage flags** (`lce_ev_entity.damage_flags`, Lua `e.fire / explosion / projectile / magic / bypass_armor`), the **player sneak flag**
  (`lce.player.state(p).sneaking`, vt +0x420) and **`lce.world.signal_from(x, y, z, face)`** (the signal one side gives a block).
- **Emissive entity layers (done, redstone-A round 8).** mod.json entity_models `"emissive": [{"texture": f, "alpha": "const|pulse|pulse_pi|heart|pulse_event"}]`
  (LCET role 1, Java's LivingEntityEmissiveLayer alpha functions); the layer is the model drawn again with the texture at full lightmap
  (SpiderEyesLayer's GL sequence 0xd2c0c0). `query.pulse` Molang var + `lce.entity_id` / `lce.entity_model_param_id(id, kind, value)` for
  client sync; `lib/model_state.lua` broadcasts state / pulse / aux over a payload channel (see warden.lua).
- **Java keyframes.** `tools/import_java_animation.py <jar> <class> <out.json>` turns a `net.minecraft.client.animation.definitions.*Animation`
  class into clips (catmull-rom channels = LCEA mode 3). Keeps hand-written `.limbs` / `.tendrils` clips.
- **Darkness in the lightmap.** A black viewport tint (`#000000AA`, alpha 0x60 = 0.45) is Java's darkness scale; modules/events195/lightmap195.cpp
  hooks Renderer vt +0x1d0 (the 16x16 lightmap upload) lazily, only while the slot is stock, so shader-pack builds keep the tint.
- **Custom sounds (G11).** Mod sound events work (WAV, audio195) and the mob slots still take vanilla keys only. Warden plays its own events from
  Lua (tools/import_warden_sounds.py: 13 events, first variant each); ambient / hurt / death still come from the zombie slots. The mobs agent can
  reuse `mod.json "sounds"` + `lce.play_sound` the same way; slot-level custom sounds remain open.
- **Custom sounds (G11): not started.** A mod can register WAV sound events and play them (`lce.play_sound`), but the mob sound slots (`sound_hurt` ...)
  accept vanilla keys only; a mob that wants its own sounds must play them from its `EntityDamage` / `EntityDeath` / `EntityTick` handlers until the slot
  path is opened. The warden uses the zombie's slots.
- **Emissive entity layers: not started.** LCET already carries emissive textures (role 1) but nothing draws them. The stock pass is the layer pipeline
  (spider eyes: bind the eyes texture through the renderer's texture manager `+0x48`, then the layer draw `0xd2e680`); the blend / lightmap state it needs
  has not been traced.
## Round 6 (blocks agent B)
| Item | Finding | Status |
|---|---|---|
| Tool-aware drops | `Block::playerDestroy` is vtable +0x340 (0x941b0): (this, level, player sp*, pos, state, blockEntity, tool sp*) with the tool on the stack; it reads Silk Touch / Fortune from the tool (0x24b130), then tail-jumps to +0x250 -> dropResources 0x93810 -> +0x360. blocks195 now wraps +0x340 for blocks with LCE_BLOCK_FLAG_PICKAXE_FULL, publishes the tool, and the count rule gives the full count only to a PickaxeItem (typeinfo check) and half otherwise. The amethyst cluster itself keeps the Lua loot that landed on no-limits | same (engine tested on the host; console untested) |
| Signs | stock SignItem::useOn 0x624f30 places the global stock sign blocks (Blocks:: pointers, not the item's block), so a mod sign needs its own use-on and the edit-screen call; not done | **open** |
| Copper bars, chain collision 6.5..9.5, dripstone drip / growth / falling / fall damage / random offset / look direction, hanging signs, decorated pot, chiseled bookshelf, candle cakes, copper torch | **superseded**: all except the dripstone details are done (pitch is `lce.player.state().pitch` now) | done / dripstone details **open** |
| Pointed dripstone placement | sneaking while placing no longer merges tips (Java isSecondaryUseActive) | same |
## Round 7 (blocks agent B)
| Item | State | Status |
|---|---|---|
| Amethyst cluster drops | native: 4 shards with a pickaxe (+ Fortune ore_drops), 2 with anything else or the hand (material dirt so the hand harvests; Silk Touch gives the block); the Lua BlockBroken count is gone | same (console untested) |
| Chain collision | exact boxes (API 1.14 boxes_fine): 6.5 .. 9.5 | same |
| Dripstone placement | follows the looking direction (player pitch, Entity xRot +0x1a4) and sneaking | same |
| Signs | the stock SignItem::useOn 0x624f30 reads the stock sign globals (standing 0x140ae38, wall 0x140b3b8) for the block it places; plan: swap those two globals around the call from the mod sign item own +0x28; the board is drawn by the tile entity renderer with the oak texture, so a mod wood would still look like oak without a renderer patch | **open** |
| Copper bars, dripstone drip / growth / falling / fall damage / random offset, hanging signs, decorated pot, chiseled bookshelf, candle cakes, copper torch | **superseded**: bars, signs, pot, bookshelf, candle cakes, torch are done; dripstone details see its section | partly done |
| Faces | front / top / side textures, triggered front | `b195_facing_face_slot`: the front on the facing face, the back opposite, `crafter_front_on` while TRIGGERED | built (host-tested mapping; not seen on a PS4) |
| Output into chests | any container incl. double chests | `lce.container` (ChestBlock::getContainer for chests: a CompoundContainer for a double chest) | built (host-tested; not run on a PS4) |
### Dust update order (still differs)
Java's `updatePowerStrength` updates the wire and its six neighbours in `HashSet<BlockPos>` order (bucket `(h ^ h>>>16) & 15` of `h = (y + z*31)*31 + x`
for 7 entries, insertion order inside a bucket); 1.95's `0x5b12c0` copies its insertion-ordered `std::list` to an array `[r14, r12)` of 12-byte BlockPos
and updates them in that order (`0x5b1421..0x5b1447`). A fix is a code patch at that loop that first sorts the array by Java's bucket order: the
plugin's `stickypiston_lce.cpp` shows the byte-verified whole-function jmp pattern (pristine 32 bytes checked, CAS swap, thunk page near the image); here it
would be a 5-byte call at `0x5b1413` into a sorter, with the registers `r14`, `r12` preserved. Not written: it needs a PS4 run to compare machine behaviour tick by tick.
## Signs (round 8)
| Java 26.3 rule | Ours | Status |
|---|---|---|
| Signs of every new wood place with the stock sign screen and text | the game's SignItem (items195) places mod StandingSignBlock / WallSignBlock objects by swapping the two stock block globals (0x140ae38 / 0x140b3b8) around the stock use-on 0x624f30 (one placement at a time, restored after); SignBlockEntity is stock so the text saves | same (console untested) |
| Board picture per wood (Java 26.3 draws signs with a block model on the 16x16 `block/<wood>_sign.png`, not an entity picture) | the stock renderer's 64x32 sign sheet is built from Java's template_sign_rot_0 face rectangles by import_java_art.py (nearest sampling; Java's 16-unit uv space is 1.5x coarser than the game's 24-wide board, so it is resampled, not pixel-for-pixel). In game: private renderer vtable (data only) swaps the oak board's entry of the texture id table (0x1479d60) for the board's GL name around the stock render and restores it, so stock signs are untouched. Poplar has no Java picture (own art) | same, resampled; console untested |
| Sign item picture | Java item/<wood>_sign via the importer | same |
### Dust update order (fixed in the plugin, round 7)
Java 26.3's `DefaultRedstoneWireEvaluator.updatePowerStrength` (confirmed with `javap` on the 26.3 jar) puts the wire and its six neighbours (pos, then
`Direction.values()`: down up north south west east) in a `HashSet<BlockPos>` and calls `updateNeighborsAt` in the set's iteration order (16 buckets,
`(h ^ h>>>16) & 15` of `h = (y + z*31)*31 + x`, insertion order inside a bucket). 1.95's `0x5b12c0` (the 1.12-style `updateSurroundingRedstone`, with
`calculateCurrentChanges` 0x5b1490 adding the same seven positions to a node set at `this+0x210`) copies that set to an array `[r14, r12)` of 12-byte
BlockPos in the node set's own order and updates them in that order (`0x5b1421..0x5b1447`).
`plugin/dustorder_lce.cpp` (+ `dustorder195.h`) installs once, while no world runs, after all 32 pristine bytes at `0x5b1410` match: the aligned word becomes a
`jmp` to a thunk on a page near the image; the thunk saves `xmm0`, calls the sorter on `[r14, r12)`, restores `xmm0`, runs the three displaced instructions
(`cmp r14, r12 / vmovups [r13+0x248], xmm0 / je 0x5b1449`) and continues at `0x5b1421`. The sorter finds the centre among the 7 positions, keys every
position by (Java bucket, Java insertion index) and sorts; anything that is not exactly a centre plus its six distinct face neighbours is left as the game
made it. The word is recorded with mod_gate like the other `.text` patches. No switch: Java's order is the target. Tests (`plugin/run_dustorder_test.sh`):
the sorter against 600 orders produced by Java 26.3 itself (real `BlockPos`/`HashSet`, `tests/dustorder195/`), all 5040 input orders of the hand-computed
origin case, guards for malformed input, and the real `0x5b12c0` in Unicorn with the word and the plugin-built thunk applied (1800 shuffled inputs give
Java's order; the unpatched game differs from Java for most).
Covered: the update *order* of this one loop only (the power calculation is the game's own and not compared here). Needs a PS4 run to confirm on the console (`docs/dust-order.md` has the circuit and Java's predicted outcomes).
## Round 9 (redstone-A): mob slot sounds, creaking, breeze, bogged, omens
- **Mob slot sounds unified.** The warden uses the same `backport:<mob>_<role>#entity.<vanilla>` path as every mob (mobs agent's
  `tools/import_java_sounds.py` + `tools/mob_sounds.json`: warden, creaking, breeze, bogged added). `lce.play_sound` goes through the stock
  `ServerLevel::playSound` broadcast (sound id as varint), so remote clients hear a mod sound only when their sound table has the same ids in the
  same order: every console must carry the same optional sound files (a console with `private/sounds` and one without would shift the ids).
- **Creaking** (`garden_awakens/creaking.lua`): Java model, keyframes (walk / attack / invulnerable / death clips; states 1..3), eye layer in private
  builds. Freezes while a player within 12 blocks looks at it (cone of 60 degrees to body or head, no line-of-sight test). **Creaking heart:
  blocks-A owns the block; the link is open.** Contract for the heart: a creaking spawned by a heart should call
  `lce.entity.set_attribute(creaking, ...)` / use `home` bookkeeping on its side; nothing in creaking.lua reads a heart yet (no home position, no
  tear-down, no invulnerability while bound).
- **Breeze / wind charge** (`tricky_trials/breeze.lua`, `lib/wind.lua`): Java model and keyframes; the shot is a delayed wind burst on the target (no
  projectile entity, no jump, no deflection). Wind charge item = throwable (snowball body), burst radius 1.2; the breeze's is 3.0 (knockback
  `(1 - d / 2r) * 1.22`). Shared helper `lib/wind.lua` for a wind-charged effect or mace later.
- **Bogged**: skeleton look (no BoggedModel through the tools), poison 100 ticks from its arrows. **Ominous bottle I..V** + **Bad Omen**
  (120000 ticks): the trial spawner turns it into Trial Omen of 18000 ticks (level I: the Bad Omen amplifier is unreadable) and Bad Omen stays.

## Pointed dripstone growth (round 10)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| randomTick: a stalactite start under a dripstone block with a water source above it grows (chance 0.011377778 per tick): a tip below, or half the time a stalagmite up to 10 blocks down; tips facing merge | `def.plan_growth` in pointed_dripstone.lua on the random tick; the pieces re-thicken along the column (+-12) by the existing thickness rules | same |
| Water dripping into cauldrons (maybeTransferFluid): chance 0.17578125 per random tick, tip within 11, cauldron within 11 below gets one level | `def.plan_drip` on the random tick; the stock cauldron's data value +1 (0..3) | same (lava: 1.95 has no lava cauldron; mud to clay: not done) |
| A stalactite that loses its support becomes falling blocks (every piece to the tip); the tip hurts max(length,6) per block fallen up to 40; landing drops the item after 2 ticks | `lce.container.spawn_falling_block` (world_access 1.6: the game's FallingBlockEntity `0x639170` + level addEntity vt +0x1d8; damage fields +0x44e/+0x450/+0x454); a landed stalactite is broken on the next random tick, not at once | same, delayed landing clean-up |
| A falling stalagmite tip doubles fall damage; random horizontal offset (XZ model offset up to 0.125) | not done: no per-state fall factor, no damage-amount hook, no per-position model offset in the game | **open** |

## Chiseled bookshelf (round 11)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Copper torch: floor and wall, light 14, instant break, recipe nugget / coal or charcoal / stick for 4; copper lantern = copper torch + 8 nuggets | LCE_SHAPE_TORCH: the game's TorchBlock (ctor 0x6f0670) with our picture, name and drop; placement, survival, no collision and flames are the class's; one block id for floor and wall (data = the face, as the stock torch) | same |
| Green-blue copper flame particle (`copper_fire_flame`, Java's picture; spawned by the torch's animateTick) | the game's own flame particle: the torch is the stock TorchBlock, whose animateTick is native; no mod hook replaces its particle | **open**: needs a TorchBlock animateTick hook + a `flame` preset in particles195 (see NOTES-copper-age.md) |
## Round 10 (redstone-A)

- **Sound ids across consoles.** The packager keeps every optional sound's id: a missing private file becomes a one-sample silent stand-in
  (`silent`, tools/lce_modpack.py) so the numbering is identical with and without `private/` (`tests/test_sound_ids.py`). A mob slot treats a stand-in
  as unregistered and plays its vanilla fallback (composite195 `le195_sound_event`). Sound keys are therefore not needed in payloads.
- **Bad Omen** is read and removed for real: `lce.player.effect_info` / `lce.player.remove_effect` (lce:player_inventory 1.2; LivingEntity vt +0x960
  getEffect, +0x990 removeEffect, MobEffectInstance +8 duration / +0xc amplifier). Trial Omen = 18000 ticks x (amplifier + 1).
- **Trial spawner types**: the 14 Java chamber types (jar data, `def.TYPES` in trial_chamber.lua) with their own numbers (breeze 2 mobs, slow ranged 160
  ticks, ominous spider / cave spider / silverfish 12 mobs ...), weighted mobs (slime sizes 3:1, baby zombie), a type per spawner by position. The ominous
  equipment tables are not applied.
- **Breeze**: charge flight is simulated (a point, 0.7 blocks per tick, Java spread), long jump (inhale 20 ticks, leap at 40..60 degrees),
  projectile deflection, private wind sounds. A real projectile entity needs a native spawn path for a mob-owned snowball clone (shared_ptr control
  block, `ThrownSnowball` ctor, addEntity) that I have not reverse engineered.
- **Bogged** has Java's BoggedModel now (`tools/java_model_geo.py` follows helper methods of other model classes, e.g. HumanoidModel.createMesh;
  `getChild` and replace-by-name are supported).

## Visual parity audit against Java 26.3 (docs/visual-audit.md)

`tools/visual_audit.sh <jar>` regenerates `docs/visual-audit.md`: every registered block, data value and check (model, faces,
geometry, layer, tint, item) is compared with Java 26.3's blockstate -> model -> texture chain. Models are baked to quads the way
FaceBakery does (element and blockstate rotation, uvlock, UV rotation, cull faces, shading, picture hash); the render layer is
taken per quad from the picture's pixels as Java 26.x does (alpha 0 = cutout, 0 < alpha < 255 = translucent). Result: 3191 checks,
0 FAIL. Fixed by the audit: glow lichen / sculk vein / resin film UV mirror, lantern faces and cull faces,
calibrated sculk sensor amethyst planes and the cooldown tendrils, pointed dripstone shading, tinted glass (translucent cube model),
Java's own models for blocks that were drawn as boxes (lightning rods, trial spawners, mangrove roots, pink petals, wildflowers, leaf
litter, bamboo, big and small dripleaf, shelf mushrooms, straw bed, pitcher plants and crops, propagule, firefly bush, spore blossom,
eyeblossoms, vines, bush), blackstone stairs / slabs, chiseled tuff and reinforced deepslate pictures per face, crafter sides, bamboo
fence pictures, and the flat item pictures of candles, chains, lanterns and the plants (`lib/java_parity.lua`, `lib/java_models.lua`
generated by `tools/gen_java_models.py`: geometry only).

Round 2: the vault, the flower beds (pink petals, wildflowers, leaf litter), the big and small dripleaf and the straw bed now
carry Java's facing as data 0..3 (north, east, south, west; `lib/facing4.lua`): the model is turned by Java's blockstate rotation, the
boxes by `rotate_boxes`, and BlockPlace turns a new block to the player (Java: the opposite of the placing direction; the bed faces
the placing direction and lays its head ahead). The vault is Java's 12-quad model in every state. The sign boards (blocks195
`board_texture`) are audited against Java's `<wood>_sign` picture laid on the game's sign sheet (poplar added). Audit: 4012 checks over
778 blocks, 0 FAIL, 0 documented limits.

Round 3: biome tint, 3D item icons, soul fire.

- **Grass tint (bush, pink petals, wildflowers).** A block model's `tint = "grass"` (Lua `register_block_model{tint = ...}`, flag
  `LCE_BLOCK_MODEL_FLAG_TINT_GRASS`) makes `modules/blocks195/model195.cpp` `mesh()` colour every face with a `tintindex >= 0` through the game's
  own BlockColors, the way Java's BlockTintSources do: `Minecraft::getInstance` `0xc34710` -> `getBlockColors` `0xc80660` (`[mc + 0x230]`) ->
  `BlockColors::getColor(this, BlockState*, level, BlockPos*, tint)` `0xb2a550` -> the BlockColor vt+0 of the state's block (`Grass_BlockColor`
  `0xbaf350`: with a level and a position it tail-calls the 3x3 biome blend `0x86bc0` -> `0x86800`; `Leaves1_BlockColor` `0xbaf380`). The state is
  the default state of the block `createDefault` `0xb29df0` registers the colour on (globals `0x1409fb0` grass, `0x1409f90` leaves). The call
  signature is the one the particle code uses (`0xd3b84e`); the result is `0xAARRGGBB`. Evidence: host mesher test (`test_model195.cpp`,
  `test_tint`: the colour call gets the stock state, level, position and the face's tint; no flag = white) and
  `modules/blocks195/tests/test_tint_native195.py` (the real image: vtable slots, the register order of `getColor`, the grass lambda ABI).
  Not yet run on a console: that run decides whether the blend reads the right biome at chunk-compile time.
- **Leaf litter (dry foliage), round 4.** A block model's `tint = "dry_foliage"` (`LCE_BLOCK_MODEL_FLAG_TINT_DRY`) calls the game's 3x3 biome blend
  `0x86800(level, BlockPos*, resolver*)` with a resolver object of the module's own (`vt[0](resolver, biome, pos)` = the colour of one biome; the
  blend's code was read at `0x86800` and run natively with a fake level and resolver in `test_tint_native195.py`). The resolver does what
  `Biome::getGrassColor` `0x85450` does with Java's colormap: temperature from the biome's vt `+0x50`, rainfall at `+0x1c`, both clamped, then
  x = (1 - t) * 255, y = (1 - t * rain) * 255. The colormap is Java's `dry_foliage.png`, imported privately as the texture
  `backport:colormap_dry_foliage` (128x128 by 2x2 average, laid out as a 64-frame strip: it is data in the package, not a block picture;
  `model195.cpp load_dry_map`), so a build without Java art falls back to 0xA37546. Host test `test_tint_dry`.
- **Animated pictures, round 4 (all 197 rows).** A terrain texture may now be a frame strip (`lce_texture_desc` height 16 x frames, `reserved[0]` ticks per
  frame; Lua `register_texture{rgba = <frames x 1024 bytes>, frametime = n}`; the importer reads Java's `.png.mcmeta`: frame order, per-frame
  `time` and `frametime` are expanded to equal frames, at most 64). At terrain bind `b195_sprite_animate` (`sprite_anim195.inc`) fills each animated
  tile's `TextureAtlasSprite` the way `updateAnimation` `0xd556b0` reads it (sprite `+0x60` frame list, `+0x70` {frame, ticks} entries, `+0xb0`
  / `+0xb4` counters, `+0x80` / `+0x84` position; a frame is a mip chain `{+0xc, +0x10, +0x68 + 8 * level -> buffer +0x20}` that `0xd36cb0` copies into the
  atlas) and appends the sprite to the atlas's animated vector (`+0x100/+0x108/+0x110`) that the texture tick `0xd548e0` walks. The real
  `updateAnimation` and frame copy run on a fake sprite and atlas in `modules/blocks195/tests/test_sprite_anim_native195.py` (the layout is filled by
  the shipped C++, compiled by the test): frame order, ticks per frame, wrap and every mip level checked. Interpolation (`interpolate: true`) is not
  drawn.
- **Soul fire, round 4:** Java's floor and four side models (each one of its random alternatives per position, `soul_fire_floor0/1`, `side0/1`,
  `side_alt0/1`) with the two animated fire pictures; the mod has 16 fixed combinations as data values chosen at random when the fire is lit.
- **3D inventory icons.** The four item renderer sites draw a model block only flat or as the cube, and shape 10 in the inventory is the
  game's hard-coded stairs boxes (`0xb2e480`), so the full model cannot be sent through them. Each block whose Java item is a full block
  model (sensors, lightning rods, azalea, dripleaf, shelf mushroom, straw bed, shrieker, trial spawner, vault, heavy core, mangrove roots,
  honey block) now has a flat icon rendered from that model with Java's own `display.gui` transform (`tools/icon3d.py`: x 30 / y 225, scale
  0.625, 16 px per unit, depth buffered, side light), registered as a terrain tile (`backport:icon3d_*`) and used as the block's item picture.
- **Animated pictures.** 1.95 keeps a mod picture as one still terrain tile. Java animates sculk, sculk veins, the catalyst and shrieker
  inner pictures, sculk sensor tendrils, soul fire, soul / copper lanterns, crimson and warped stems, the respawn anchor top and the firefly
  bush: the first frame is used (audit check `animation`, 184 rows). The stock mechanism exists: `TextureAtlasSprite` (vtable `0x13451d0`) has
  an `updateAnimation` slot `+0x78` (`0xd556b0`: frame index `+0xb0`, tick counter `+0xb4`, animation data `+0x70`) that the game's texture tick
  drives for stock fire and lava; feeding it frames for a mod tile needs the sprite's frame list built the way the stock loader does, which I
  did not reverse without a console run.
- **Soul fire:** Java's fire is that animated picture on a floor model plus random side models; the mod keeps the game's flower-cross fire.
## Round 11 (redstone-A)

- **`lce.spawn_projectile(item_key, level, x, y, z, dx, dy, dz [, speed [, inaccuracy]])`** (lce:projectile 1.0, include/lce_projectile_spawn.h): launches the
  stock Snowball with a throwable item's private vtable (modules/projectiles195 `p195_spawn`: operator new 0x4c0, Snowball(level, x, y, z) 0x637280,
  shared_ptr control block as SnowballItem::use builds it, Throwable::shoot(xyz) vt +0x868, Level::addEntity vt +0x1d8, references balanced), owned by
  nobody. The impact is the normal `ProjectileHit` of that item. The breeze fires `backport:breeze_charge` (a hidden throwable item) this way and falls
  back to the simulated flight where the spawn is refused. Pinned in tests/test_image_pins.py; host-tested with fake natives; untested in game.
- **EntityDamage `e.attacker`** is now the entity behind the DamageSource (EntityDamageSource +0x20, IndirectEntityDamageSource owner +0x40); `e.source`
  is the DamageSource object itself, not an entity (the bogged poison used it wrongly before).
- **Verification**: lce.set_motion = Entity::push 0x27b3b0 through vt +0x230 (Zombie and PigZombie), run in Unicorn (tests/retail/emulate_entity_motion195.py:
  x / y lanes; the z lane is pinned by its bytes because Unicorn evaluates the VEX scalar add as a two-operand one); lce.entity.set_attribute is the real
  getAttribute / setBaseValue / getValue in tests/test_unicorn_entity_control195.py.
- **Layer groups**: bones named `g<N>_*` are hidden in the base pass and drawn alone by the emissive / overlay entries marked `"group": N`
  (`"lit": true` = an ordinary lit layer); LCEG flag bits 4..7. A model still has one UV space, so the breeze wind layer (128x128 UVs) is not drawn.
- **Bogged**: bow-aiming arms (state 1), shearing (EntityInteract with shears: 2 mushroom rolls, mushrooms hidden through `query.aux`), clothing overlay
  texture (private) on the same-size model. **Ominous equipment**: the jar's equipment tables as 1.95 NBT (`Equipment`, `DropChances` 0, enchantment ids).

## Round 12 (redstone-A)

- **Model layers with their own geometry / UV space / texture** (`"layers"` in an `entity_models` entry; LCEA v2 trailer, no ABI change): each layer is a
  stock Model built from its own LCEG, drawn after the base with the entity's pose inputs and its own clips, texture scrolling by rolled copies (32) of the
  picture instead of a texture matrix. Breeze wind (Java createBaseMesh / retainPartsAndChildren("wind_body"), 128x128, scroll 0.02 per tick, the wind
  channels of BreezeAnimation) uses it; Mojang's texture is private, so public builds have no layer. Bone groups (`g<N>_*`) remain for same-UV layers.
- **Bogged outer layer**: `HumanoidModel.createMesh(CubeDeformation(0.2), 0)` through `tools/java_model_geo.py ... createMesh deform:0.2,0` (inflate is
  carried by LCEG); the g1_* bones are drawn lit with bogged_overlay.png (private).
- **DamageSource projectile flag**: pinned (tests/retail/check_redstone195.py): the IndirectEntityDamageSource builders store +0x19 (arrow / thrown /
  magic projectile) or +0x18 = 0x0101 (fireball), so `e.projectile` is true for arrows.
- **Persistent entity flags** (`lib/entity_data.lua`): per-UUID keys in the world store (UUIDMost / UUIDLeast through lce.nbt.value); the bogged's sheared
  state uses it.
- **Mace and heavy core** (`tricky_trials/mace.lua`): Java's smash-attack bonus damage and the area knockback; fall distance from `lce.nbt.value(player,
  "FallDistance")`. Density / Breach / Wind Burst enchantments: see Round 14 and 15.

## Round 12 (blocks-A): soul fire / torch, archaeology, what is left
- **Soul torch** (stock TorchBlock via LCE_SHAPE_TORCH, light 10; coal or charcoal over a stick over soul sand or soil -> 4, as the jar's soul_torch.json) and **soul fire** (`nether/soul_fire_torch.lua`):
  a cross-shaped block, flint and steel on soul sand / soil, goes out without that base, sets on fire 8 s and hurts 2 every 10 ticks; no stock fire
  class (no fire sound, no spreading, no Fire Aspect). Soul lantern recipe (8 iron nuggets round a soul torch) added.
- **Archaeology** (`trails_tales/archaeology.lua`): suspicious sand / gravel (data = dusted), `backport:brush` (one item for mobs' armadillo scute brushing: use the key
  `backport:brush`; its picture is a shovel-kind item because the SDK gives durability only to tool kinds), Java's loot tables. A right click is one stroke (no held-use event);
  an unfilled block gets desert_well (sand) or ocean_ruin_cold (gravel) at its first stroke because nothing generates structures; sherds / templates / aux items are left out.
- **Not done this round** (reason): respawn point API (needs RE of the Player respawn position; the anchor therefore does nothing in the Nether), dynamic comparator output
  (the creaking heart formula is `def.signal`), powder snow + cauldron + bucket (sinking needs an entity-movement hook), shelves, copper chest / golem statue, sulfur spike,
  potent sulfur.
## Round 10 (redstone-B)

- **Piston**: the air-two-in-front and push-reaction exits of the sticky pull now remove the head at once (fail thunks at `0x536613` / `0x536678`,
  Unicorn-tested against the real instructions); the earlier residual is gone.
- **Skull block entity**: `SkullBlockEntity::load` (`0x62cf20`) reads `SkullType` into `this+0x40` and `Rot` into `this+0x44` (checked in
  `tests/retail/emulate_noteblock195.py`), so the note block's head instruments read the right field.
- **Crafter sounds**: Java levelEvents 1049 / 1050 play `block.crafter.craft` / `block.crafter.fail`; the crafter now plays `backport:crafter_craft` /
  `backport:crafter_fail` through `lce.play_sound` (private Java audio via `tools/import_java_sounds.py`, optional in `mod.json`, silent without it).
  Round 11: `container.add` already reaches chests, barrels, hoppers, shulker boxes (they share the loot-container slots); only a double chest's other half is not combined.
- **Hopper, full block above (correction, round 11)**: the round-10 text here was wrong. `0x362ab0` is reached from the hopper block entity vtable
  `+0x1c8` (`0x362920`), the eject side (destination container, the `[rax+0x10] > 0` test is an item stack count), not the suck-in; the compare against
  a shape at `0x362ec6..0x362f16` is not a full-block test. The suck-in lives in the `+0x1d8` method (`0x3634a0`, calls `0x363fb0`, `0x363a50`, the
  source lookup `0x365e30`); whether 1.95 stops entity pickup under a full block (and so whether a beehive exception is needed) is still untraced.
- **Minecarts**: Java 26.3 has the toggle (`FeatureFlags.MINECART_IMPROVEMENTS`, `AbstractMinecart.useExperimentalMovement(level)`); it is off unless
  a datapack enables the experimental feature, and the default behaviour is `OldMinecartBehavior`, the lineage 1.95 ports. The experimental
  `NewMinecartBehavior` (interpolated steps) is not implemented and is not the default. Old behaviour constants (max speed 0.4, `-0.4`, 0.0078125 slope
  boost, 0.03 boost) were not compared against `0x` code in 1.95: status `same (inferred)`.
- **Copper golem**: not started in code (see the round report). Shared keys for blocks-A: entity `backport:copper_golem`; statue blocks
  `backport:copper_golem_statue`, `backport:exposed_copper_golem_statue`, `backport:weathered_copper_golem_statue`, `backport:oxidized_copper_golem_statue`
  and the four `waxed_` forms; chests `backport:copper_chest` with the same eight-name pattern; statue data = facing (0..3).

## Round 11 (redstone-B)

- **Minecart constants (traced)**: the 1.95 minecart track code (`0x46d800..0x470400`, literals in `.rodata` `0xe9c7c8..0xe9c990`) uses the same numbers as
  Java 26.3 `OldMinecartBehavior`: max speed 0.4 (`0x46e4e0`), slope boost 0.0078125 (`0x46e76f`, `0x46e787`), powered-rail boost 0.06 (`0x46ef4e`), 0.03, 0.05,
  0.01, 0.001, 0.75, 0.0625, and the slowdown 0.997 stored as the float-rounded double 0.99699998 (`0xe9c870`, `0xe9c940`; Java 0.997d, a relative difference
  of 3e-8). Float-rounded literals are the only difference (0.2 is 0.200000003, as in Java's own `0.20000000298023224d`). 1.95 also has a `0.95` literal
  (`0x46e5b6`) that Java's `OldMinecartBehavior` constant pool does not contain; its use was not traced. Status: same (RE) for the constants, `differs` by
  float rounding only, the order of operations not compared.
- **Hopper suck-in, full block above (traced, round 11)**: `0x362ab0` (hopper vtable `+0x1c8` `0x362920`) is the suck-in: the source container above is
  looked up by `0x365e30` (block entity, `ChestBlock`-style container, container entities); with none, the code at `0x362cdf` first asks the level for a
  special block above (`0x1b4ed0`: `level vt+0x90` compared with the global `0x140baf0`, null for every other block; its non-null branch builds a
  temporary entity and offers it to `0x364ef0`), and otherwise (`je 0x362fe5` at `0x362d10`) queries the item entities in the box above
  (`0x4005b0(level, ItemEntity class, aabb)`) and offers each to `0x364ef0`. **There is no block-state or shape test on that path**: 1.95 collects item
  entities under any block, so Java's rule (`isGridAligned && full collision shape above && not DOES_NOT_BLOCK_HOPPERS` stops entity pickup) is `differs`,
  and the beehive / bee-nest exception does not exist to patch. Fix site: redirect the `je 0x362fe5` (`0x362d10`, 6 bytes) to a thunk calling a C test of
  the block above (collision AABB full and not exempt), jumping to `0x36325e` (`mov r13,[canary]` then the `xor r14d,r14d` "nothing picked up" exit at
  `0x363265`) when it blocks, else on to `0x362fe5`. Not written: the full-collision-shape test needs the block virtuals `+0x178` (getShape AABB* against
  the full-shape global `0x1409f38`) and `+0x1c8` (collision, `0x139170` = none) checked against stock blocks (stone, slab, water, glass) in an emulator first.

## Round 12 (redstone-B): copper chest, statue, golem

| Part | Java 26.3 | 1.95 + backport | Status |
|---|---|---|---|
| Copper chest | 27-slot chest, four oxidation stages, plain and waxed, recipe 8 copper ingots around a chest, honeycomb recipes | `copper_age/copper_chest`: eight `storage_slots = 27` ChestBlocks (cube look with a latch, wood material and sounds, no lid animation); oxidation, wax and scrape keep the contents (cleared, swapped, put back, dropped if refused) | built; host-tested; not run on a console |
| Statue | `CopperGolemStatueBlock`: 4 poses x 4 facings, column 10 x 14, golem model from the block entity renderer, pose turns on a click, axe on a fresh unwaxed statue revives the golem | `copper_age/copper_golem_statue`: eight blocks with 16 data values (facing + pose x 4), element models from Java's own four pose layers (`tools/data/golem_layers_26_3.txt`, `tools/gen_golem_statue_models.py`), faces mapped onto a 16 x 16 tile | built; the 16 x 16 tile is a coarse stand-in for the 64 x 64 skin; rotated arm and leg cubes are one-axis approximations; not run on a console |
| Copper golem | 12 health, speed 0.2, weathering timer 504000..552000, oxidized statue chance 0.0058, honeycomb / axe, built from a carved pumpkin or jack o'lantern on a copper block (the block becomes a copper chest), save fields `weather_state` / `next_weather_age` | `copper_age/copper_golem`: eight entity types (state in the type, saved with the entity), Java's model, 7 animation clips (`tools/import_java_animation.py`), skins (own stand-in, Java's private), building through `ItemUseOn` plus a 2-tick check, weathering on `EntityTick` (timer in memory, redrawn after a reload), waxing and scraping through `EntityInteract` (replaces the entity), statue conversion | built; not run on a console; **item transport (take from a copper chest, walk to a chest with the item, put it in) is not built**: it needs a native `java:copper_golem` behaviour (goals, `nav_move`, container access from the AI thread) that is not written |
| Place prompt for mod items | stock placing items show Place on the tile default (`0x7bab0` default answer when the use-on probe is SUCCESS) | `plugin/placeprompt_lce.cpp`: 0x7bab0 leaves with -1 for every held-item id outside its table (`ja 0x7bca1` at 0x7bb38), so ids from 2560 never reach the default; the jump goes to a thunk that sends only ids above 0x9ff to the default (stock ids unchanged). Needs the item to answer SUCCESS on the test probe (LCE_ITEM_FLAG_USE_ON_PROMPT). Unicorn: real 0x7bab0, patched vs unpatched for stock ids, mod id by probe result and +0x53. Kill switch `/data/lce-mods/placeprompt.off`; the chooser record is logged as `PLACEPROMPT tooltip record`. | built; not run on a console |
| Hopper, full block above | stops entity pickup under a full collision shape | 1.95 has no such test (traced, round 11); fix site `0x362d10` -> thunk -> exit `0x36325e`; **not written**: classifying a block as a full collision shape needs the collision virtuals (`+0x178`, `+0x190`, `+0x1c8` -> state `+0x110`) on real block objects, which a static emulator cannot give (the shape global is built at run time) | open |
| 4 facings x 6 slot booleans as block states | 16 block ids x 16 data values (facing x occupancy/16, data = occupancy & 15); one model per state from Java's body and slot quads rotated by the facing | same |
| Slot from the click point on the front, take / put a book (book, writable, written, enchanted) | BLOCK_USE now carries hit_x/y/z (lce_ev_block API 1.14); Java's getHitSlot; the books are kept per block with lib/block_data.lua; breaking drops them | same |
| Comparator signal = last slot used + 1; book sounds; hopper access | not done (the last slot is not part of the state) | **open** |
## Visual parity audit against Java 26.3 (docs/visual-audit.md)

`tools/visual_audit.sh <jar>` regenerates `docs/visual-audit.md`: every registered block, data value and check (model, faces,
geometry, layer, tint, item) is compared with Java 26.3's blockstate -> model -> texture chain. Models are baked to quads the way
FaceBakery does (element and blockstate rotation, uvlock, UV rotation, cull faces, shading, picture hash); the render layer is
taken per quad from the picture's pixels as Java 26.x does (alpha 0 = cutout, 0 < alpha < 255 = translucent). Result: 3191 checks,
0 FAIL, 72 documented limits. Fixed by the audit: glow lichen / sculk vein / resin film UV mirror, lantern faces and cull faces,
calibrated sculk sensor amethyst planes and the cooldown tendrils, pointed dripstone shading, tinted glass (translucent cube model),
Java's own models for blocks that were drawn as boxes (lightning rods, trial spawners, mangrove roots, pink petals, wildflowers, leaf
litter, bamboo, big and small dripleaf, shelf mushrooms, straw bed, pitcher plants and crops, propagule, firefly bush, spore blossom,
eyeblossoms, vines, bush), blackstone stairs / slabs, chiseled tuff and reinforced deepslate pictures per face, crafter sides, bamboo
fence pictures, and the flat item pictures of candles, chains, lanterns and the plants (`lib/java_parity.lua`, `lib/java_models.lua`
generated by `tools/gen_java_models.py`: geometry only).

Round 1 found 0 FAIL with 72 documented limits (vault facing, biome tint, signs, 3D item icons, animation, facing of the flower beds); rounds 2 to 4 below
removed every one of them: the audit now ends at 0 FAIL and 0 limits.

## Dripstone / bookshelf follow-ups (round 12)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Mud above the stalactite's root drips as water and turns into clay | `plan_drip`: mud above the root becomes `minecraft:clay` (same chance) instead of filling a cauldron | same |
| Chiseled bookshelf book sounds | the game's pop (take) and wood step (put): Java's item.book.* have no 1.95 sound | different sound |

## Round 13 (redstone-B)

| Part | Java 26.3 | 1.95 + backport | Status |
|---|---|---|---|
| Hopper, full block above | `suckInItems` skips the item entities when the block above has a full collision shape (not beehive / bee nest) | `plugin/hopperfull_lce.cpp`: the `je 0x362fe5` at `0x362d10` goes to a thunk that asks the live game (level `getBlockState`, state `getBlock`, the block's `+0x1c8` collision box and `+0x190` box list: full = both are the unit cube, one box) and leaves through `0x36325e` ("nothing picked up") when it blocks; beehive and bee nest (mod blocks) are exempt through `lce_sdk_hopper_exempt`. Unicorn: the real instructions, air / stone / glass / stairs / slab / flower / split list / exempt block. | built; the semantics of the two collision slots are read from the code (`0x93660`, `0xd0d80`, `0x92ef0`), the emulator uses stub blocks: a stock block is not run through its real slot; not run on a console |
| Copper golem transport | `TransportItemsBetweenContainers` (CopperGolemAi): copper chests -> chests / trapped chests holding the item or empty, radius 32 x 8, speed 1.0, 60 ticks at the target, 16 items, visited memory 6000 ticks / 10, idle cooldown 140 | native `java:copper_golem` (`entities195/copper195.inc`, pig base: swim, wander, look; Animal's interaction) + lce:entity_control 1.4 `move_to` / `nav_done` (host-tested, `test_coppergolem195`, `test_entity_control195`) + `lib/golem_brain.lua` (the job, container access on the server tick through `lce.container`, tested on a fake world) + `copper_golem.lua` (hand and weathering timer saved per UUID with `lib/entity_data.lua`; death drops the hand) | built; **not shown**: the carried item in the golem's hand (no hand model for a mod mob); the scan of the search box is spread over ticks (120 columns each) and the walk is `PathNavigation::moveTo` to a cell beside the chest repeated every 20 ticks; chest "queueing" and the unreachable / door rules are simplified; sounds are private Java audio; not run on a console |
| Statue skin | 64 x 64 golem skin on the block entity model | seven 16 x 16 terrain tiles per stage hold every face rectangle of the skin (`tools/gen_golem_statue_models.py`, `tools/data/golem_atlas_26_3.json`), each cube face has its own uv read from the entity polygon (flips and quarter turns included); Java's tiles in private builds (`tools/import_java_art.py`) | built; rotations: the one-axis part of every cube's tilt is exact (not rounded to 22.5 degrees), a second tilt under 5 degrees (body and an arm of the running pose, at most 4.5 degrees) is dropped because a block model element holds one axis; the element rotation sign is derived from the baker, not seen on a console |
| Block model quad pool | - | `B195_MODEL_MAX_QUADS` 16384 -> 65535 (a quad index is 16 bits), the pool grows by doubling | done (the statue family's 128 models needed it) |
## Hanging signs (round 13)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Ceiling and wall hanging signs of every wood, text (4 lines) saved in the block entity, text screen after placing | the game's StandingSign / WallSign classes (block entity and text screen stock; `lce.player.open_sign_editor` opens the screen); 3 blocks per wood, one item | same |
| Java's model (plank + 4 diagonal chains, flat plate when attached, wall version with the beam) | `template_hanging_sign_rot_N`, `template_attached_..._rot_N`, `template_wall_hanging_sign` through the model path, rotations as the blockstate; elements past 45 degrees pre-turned by quarter turns | same |
| Stock board hidden, text placed on Java's board | a fully transparent 64x32 board sheet (assumes the entity pass alpha-tests) and the renderer wrapper moves the text by the board centre difference (down 8.33/16 for ceiling, 3.33/16 and 7/16 along the facing for wall) | **untested on console** |
| Placement (HangingSignItem: nearest looking direction, wall when beams hold it, else ceiling), attached under chains / when sneaking, survival | the item's use-on in script with the same order and survival rules; support = full block or chain (no sturdy-face query in 1.95: not air / liquid / plant) | approximation of "full face" |
| Text on both sides, wax, dye, glow | the game's sign has one side, no wax | **open** |
| Recipe: 2 chains over 6 stripped logs | custom woods use their stripped log; vanilla woods use the plain log (1.95 has no stripped logs) | different ingredient |
| Text on the board is 14 wide in Java (60 px lines) | the stock text size (made for a 24 wide board) | **open** |

## Decorated pot and pottery sherds (round 14)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| 23 pottery sherd items; archaeology tables list them with Java's weights (desert well 2+2, pyramid 4, cold / warm ocean ruins, trail ruins rare) | `pottery_sherds` feature, Java pictures; archaeology.lua tables updated (sherds drop out of a table while the feature is off) | same |
| Decorated pot: 14x16x14 body, rim and neck, a pattern on each side, strength 0, drops itself with its sherds | two block ids hold the 24 patterns (plain + 23) as data values; Java's body / rim / neck sizes through the model path; all FOUR sides show the same pattern | **different: mixed sides open** |
| Crafting: four sherds / bricks, one per side (any mix) | LCE crafts from a recipe LIST (the craft packet names a recipe; there is no 3x3 grid), so a recipe cannot take "any of these" per side: 24 recipes, four of one ingredient in Java's diamond. Mixed sides need an item that carries the sherds (NBT on the craft result, not available: item NBT is only the main-hand stack) and a per-position face map in the model draw | **open (design in the round report)** |
| Contents and comparator use one item stack | Deposits save the held item's stack limit with its ID, auxiliary value and count. The comparator uses that limit after reload. Older entries default to 64 until the next successful deposit. Breaking the pot returns the contents. | Item tags are still unavailable in pot storage. |
| Shatters into its four sherds when a projectile hits it | ProjectileHit (mod throwables only; the game's arrows do not report block hits) breaks it into four of the ingredient and the contents | **arrows open** |
| Wobble animation, hopper access, waterlogging, pot keeps its sherds in the item | waterlogging: retail / local by the engine rule (API 1.34); wobble, hopper access and the item keeping sherds: not done (the item's data value is the pattern) | partly **open** |
| Neck / rim / top picture | Java's top-plane clay region of decorated_pot_base.png cropped to 16x16 for every clay face (the base sheet's own neck regions are not used) | approximation |
## Round 13 (blocks-A): respawn point API, sulfur spike growth, what is still open
- **`lce.player.set_respawn(player, x, y, z, forced = true)` / `get_respawn(player)`** (lce:player_inventory 1.4): the 1.95 ServerPlayer slots +0xde0 getRespawnPosition (0x54cdc0),
  +0xde8 isRespawnForced (0x54cdd0), +0xdf0 setRespawnPosition(BlockPos *owned, bool forced) (0x54cde0, frees the old position through 0xe6cfb0), the position from the
  game allocator 0xe6cfd0 (12 bytes). Verified against the real image in the Unicorn suite (getter, flag, setter run on an emulated player) and by 4 pins. forced = true skips PlayerList::respawn's
  "is there still a bed" check. NOT wired to the respawn anchor: 1.95 respawns a dead player in the Overworld, and an anchor is a Nether block, so forcing its coordinates would put the player
  inside Overworld rock. It needs a cross-dimension primitive; `plugin/local_debug.cpp` already calls the verified `ServerPlayer::changeDimension(ret, player, dim)` (vt slot kSlotChangeDimension,
  the portal route), which could be exported the same way and used from a PlayerRespawn handler (change dimension, take one charge off the anchor, teleport next to it).
- **Sulfur spike growth** (SpeleothemBlock.randomTick with SulfurSpikeBlock: grows on `minecraft:sulfur`, max length 2, chance 0.011377778 per random tick, no water needed).
- **Powder snow**: dispenser placement added. Not possible: Java's (0.9, 1.5, 0.9) stuck multiplier (the stock cobweb path uses the constants (0.25, 0.05, 0.25) inside Entity::move and
  the SDK cannot read an entity's motion), boots walking on top (no per-entity collision), the cauldron (stock class, no way to add a fluid level).
- **Potent sulfur** (PotentSulfurBlock, one picture, state dry / wet / dormant / erupting / continuous): facts read from the jar: water source above (up to 4 blocks) -> wet; magma block below ->
  periodic eruptions (dormant <-> erupting by a countdown), lava below -> continuous; nausea 80 ticks within range 3 every 10 ticks; launch base speed 0.3 / force 0.2 up the column of passable blocks;
  tags causes_periodic_geyser_eruptions = magma_block, causes_continuous_geyser_eruptions = lava. The eruption countdown formula was not recovered, so the geyser is not built.
- **Shelves**: not built. A shelf shows its three items on the front face; mod blocks cannot render held items (no block-entity renderer), so storing items would be invisible.

## Round 14 (blocks-A): engine services built, what stays open
- **`lce.player.change_dimension(player, "overworld"|"nether"|"end")`** (lce:player_inventory 1.4): ServerPlayer::changeDimension (vt +0x5c0 -> 0xd05920, the portal route), dimension int at +0x2b8,
  the returned shared_ptr pair released with the atomic 0xe6ce20 as plugin/local_debug.cpp does. Tested against the real image (slot, pins, emulated calls with a trampoline).
- **Respawn anchor wired**: use in the Nether stores the anchor as the respawn position (set_respawn, not forced); a dead player whose respawn position is an anchor this server has seen is taken
  to the Nether by change_dimension and put on the first safe cell of Java's RESPAWN_OFFSETS (8 horizontal, the same one down, one up, then straight up), the anchor loses one charge. Open:
  the anchors are remembered in memory (a server restart forgets them), DismountHelper's exact test is floor + two free cells, the portal route may create a portal in the Nether, no sounds / chat message.
- **`lce.entity.get_motion(entity)`** (lce:entity_control 1.5): deltaMovement +0x188 / +0x190 / +0x198 (the fields Entity::push adds to).
- **Powder snow**: the y factor 1.5 now applied through get_motion / set_motion after each tick inside (an approximation: Java scales the movement before the move and zeroes the motion afterwards).
  Still open: leather boots walking on top. Block vt +0x1b0 (0x93500: `this, level, ?, pos, box, list` then a tail jump to +0x1b8 addAABB) does not forward an entity in registers; whether a 7th stack argument
  carries Level::getCubes' source entity was not established, so a per-entity collision hook was not built. The frozen overlay (no HUD tint API) and the cauldron (stock class) are open.
- **Potent sulfur geyser built** with the formulas read from the jar's bytecode: waiting countdown (dormant 10 * (h - 1) + 15..30, erupting (h - 1) + 1..2, once a second), nausea 80 ticks every 10 ticks
  within 3 blocks, launch +0.2 while the upward motion < 0.3 + 0.1 h in a 6 * h column. Plumes, sounds and fall-distance reset are open.
- **Shelves**: not built (needs a block-entity item renderer: the sign wrapper draws text, not item models; that is a renderer project of its own).

## Round 15 (blocks-A)
- **Leather boots on powder snow**: Block vt +0x1b0 (0x93500) takes (this, level, getter, pos, box, list) in registers and tail-calls +0x1b8 addAABB: there is NO entity argument (checked in the
  disassembly, the caller sites push at most the block position). A real per-entity collision therefore needs a hook of the gather call site in Level::getCubes / Entity::move recording the moving entity
  in a thread-local, which was not built (a .text patch that the host tests cannot exercise). Stand-in built in Lua (`powder_snow.lua stand_on_top`): a boot wearer whose feet sank into the top 40% of a
  powder snow cell, not sneaking and not rising, is put back on top of the cell with the downward motion cancelled.
- **Anchor**: kept in lce.store (player scope) and in the game's respawn position, arrival handled on PlayerDimensionChange, safer stand-up test, chat line and nearest 1.95 sounds.
- **Fall distance**: lce:entity_control 1.6 set_fall_distance / get_fall_distance (float +0x210, the 8-byte word compare-and-swapped); the geyser resets it, adds bubble and gas particles and sounds.
- **Not built this round**: the frozen overlay (needs a HUD pass hook: no SDK screen-tint API exists and the draw call site was not located), the powder snow cauldron (the stock cauldron class'
  use / tick slots and its water level storage were not traced), shelves (held until redstone-B's item renderer lands).
## Visual parity audit, round 5: interpolation, items, mobs, particles, GUI (docs/visual-audit.md)

- **`interpolate: true` animations.** Java blends each frame into the next (a shader mix by sub-frame / frame time). The importer now writes the blended
  frames into the strip, one per time unit (the unit coarsened until the strip fits 64 frames), so the game's equal-length sprite animation plays the
  blend. Sculk, crimson / warped stems, sculk veins and the shrieker inner pictures use it.
- **Items** (`tools/visual_audit.py run_items`): every mod item's picture against the layer-0 picture of Java's `items/<name>.json` default model,
  its held class (generated = flat, handheld = tool style) against the parent chain, and extra layers / tints. Fixed: the axolotl bucket and the
  crafter's disabled slot (the 18x18 GUI sprite cropped to 16x16) are Java's pictures; the breeze rod is held like a tool (`handheld = true`, Lua
  `register_item{handheld = true}` / `LCE_ITEM_FLAG_HANDHELD`); the brush is a tool in the game but held flat as in Java (`flat = true`,
  new `LCE_ITEM_FLAG_FLAT` clears the hand-equipped byte of a tool item; items195 host test). Java's `handheld_mace` / `handheld_rod` display
  transforms differ from `handheld` in scale and offset (0.85 vs 1.0); the game has one hand-equipped transform, so the mace is held with it.
- **Mobs** (`tools/audit_entities.py`): model geometry is re-read from the Java model classes (`java_model_geo.py`, now also following a class's own
  helper methods: BreezeModel / CreakingModel) and compared bone by bone and cube by cube; every committed skin and emissive layer must be Java's picture
  in a private build (the importer now maps bogged, breeze, creaking, sniffer, the warden's four emissive layers, the creaking / breeze eyes and the
  bogged overlay); the keyframe clips of the Java `*Animation` classes (`import_java_animation.py`, which now reads double scale vectors and takes the
  clip prefix) are compared with the committed clips. Fixed: the armadillo walk is Java's `ARMADILLO_WALK` keyframes (its hand-written leg swing
  is gone). **Open (8 rows):** baby forms. Java draws armadillo, axolotl, bee, fox, goat, hoglin, zoglin and sniffer babies with their own model
  class, skin and clips; the mod has one geometry and the game scales a baby. A second model per entity needs models195 to pick geometry by the
  baby flag.
- **Particles (3 rows) and GUI (1 row), open:** the mod spawns stock particles where Java draws `electric_spark`, `falling_spore_blossom` /
  `spore_blossom_air` and the light block marker, because 1.95 rejects custom particle pictures; the crafter shows the stock dispenser screen, not
  Java's crafter screen.

## Round 14 (redstone-B)

| Part | Java 26.3 | 1.95 + backport | Status |
|---|---|---|---|
| Extension minors | - | `lce:entity_control` walking orders (`move_to`, `nav_done`) now sit at minor 6 (4 = animal age and 5 = motion landed on no-limits first); the quad pool is no-limits' (32-bit index, grows without a cap), my 65535 cap is gone | done |
| Statue tilts | a model part tilted about all three axes | `lce_model_element::tilt` (two int8, 0.1 degree) takes two more turns after the main one (about axis + 1, then axis + 2, no rescale); the record keeps its 192 bytes (two of the five reserved bytes), the Lua / JSON / `tools/lce_block_model.py` / baker paths know it; the statue generator splits every cube into a quarter turn, the main turn (-45..45) and the two tilts (-12.6..12.6) exactly (worst error 0.003 model pixels over all four poses) | done; host- and Unicorn-tested; not run on a console |
| Golem queue | `shouldQueueForTarget`: a mob waits (within 3 blocks) while another mob interacts with the same container | `lib/golem_brain.lua`: a chest in use by another golem is queued for (the golem stops and waits, stale after 400 ticks) | done (fake-world test with two golems) |
| Golem doors | `InteractWithDoor` opens and closes the doors on its path | **not built**: the 1.95 ground navigation treats a closed door as a wall for a mob that was not given the "can open doors" flag, and there is no stock `OpenDoorGoal` construction to call for a mod mob (`OpenDoorGoal`'s vtable `0x1298c80` has no constructor reference in the image I could find: no `lea` of it in `.text`, no relocation cell); a Lua-side door opener cannot help because the path itself does not exist | open: needs the flag and the goal located |
| Golem held item | `ItemInHandLayer` draws the carried stack | **not built**: it needs (a) a client-side layer after the model draw that renders an `ItemInstance` at a bone (the game's item-in-hand renderer, GL state and the bone matrix of the `models195` pass) and (b) the carried stack sent to every client (a payload like `lib/model_state.lua`'s); neither exists, and I would be writing renderer code that cannot be checked off the console | open |
## Round 15 (blocks-A)
- **Leather boots on powder snow**: Block vt +0x1b0 (0x93500) takes (this, level, getter, pos, box, list) in registers and tail-calls +0x1b8 addAABB: there is NO entity argument (checked in the
  disassembly, the caller sites push at most the block position). A real per-entity collision therefore needs a hook of the gather call site in Level::getCubes / Entity::move recording the moving entity
  in a thread-local, which was not built (a .text patch that the host tests cannot exercise). Stand-in built in Lua (`powder_snow.lua stand_on_top`): a boot wearer whose feet sank into the top 40% of a
  powder snow cell, not sneaking and not rising, is put back on top of the cell with the downward motion cancelled.
- **Anchor**: kept in lce.store (player scope) and in the game's respawn position, arrival handled on PlayerDimensionChange, safer stand-up test, chat line and nearest 1.95 sounds.
- **Fall distance**: lce:entity_control 1.6 set_fall_distance / get_fall_distance (float +0x210, the 8-byte word compare-and-swapped); the geyser resets it, adds bubble and gas particles and sounds.
- **Not built this round**: the frozen overlay (needs a HUD pass hook: no SDK screen-tint API exists and the draw call site was not located), the powder snow cauldron (the stock cauldron class'
  use / tick slots and its water level storage were not traced), shelves (held until redstone-B's item renderer lands).

## Round 16 (blocks-A)
- **Powder snow cauldron** (`powder_snow_cauldron.lua`): built as a separate mod block drawn as a cauldron (own geometry: walls, floor, legs, content plane at (6 + 3 * level) / 16; Java's cauldron
  pictures in private builds); the stock cauldron's data is its water level so it cannot hold a second fluid. Powder snow bucket on an empty cauldron -> level 3 (empty bucket back); empty bucket on a
  level-3 snow cauldron -> empty cauldron and a powder snow bucket; breaking drops a cauldron. Open: snowfall filling, freezing of what stands in it.
- **Geyser**: the entity_type tag not_affected_by_geysers (the ender dragon) is honoured. The plume particle shapes are client-side in Java and not recoverable from the server classes.
- **Per-entity collision (leather boots) and the frozen overlay: NOT built, findings for the next attempt.**
  * Collision: the stock Block +0x1b0 (0x93500) has no entity argument, and Entity::move (0x2763f0..) has no direct callee that contains a vcall to +0x1b0 within 0x900 bytes, so the gather is behind
    one more virtual hop (BlockState wrapper or Level::getCubes through a vtable); the 134 vcall / tail-call sites of +0x1b0 in the image were scanned and none is the BlockState wrapper's
    `mov rdi,[state+0x18]` tail call. The patch infrastructure exists (plugin/pistonevent_lce.cpp: windows compared against the retail bytes, CAS words recorded with mod_gate, thunks on a page near the image,
    fail-closed roll back) and would carry a thread-local "moving entity" hook once the gather site is located. The Lua stand-in (stand_on_top) stays.
  * Overlay: the only reference to the string "%blur%misc/pumpkinblur.png" (UTF-16 at 0xf1838e) is the texture-name registry initialiser at 0xd643b4; the draw uses the texture's index, so the
    Gui render path (renderTp / the pumpkin overlay with its tesselator quad) must be found from the index, which was not done.

## Decorated pot: mixed sides (round 15)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Each side of a pot shows its own sherd / brick; a crafted pot keeps them in the item | LCE_BLOCK_FLAG_FACE_MAP + `b195_pos_faces_set` (world_access 1.7 `set_model_faces`): a position table of four tiles, the mesher swaps the side quads of texture slot 0; faces kept in lib/block_data.lua and put back in the table by the pot's random tick after a load (the chunk is re-meshed by flipping the block's data value). **Only this host's own client draws it** (the table is not sent to other clients) | host only |
| Craft four different ingredients into one pot | LCE has a recipe list, not a grid: recipes make uniform pots (24); mixed sides come from sneak + right-click on a side with a sherd / brick (NOT Java), the old one is returned | different |
| Breaking a pot gives the pot with its sherds | a mixed pot has no item (item NBT cannot be written on a craft result or a drop): it drops its four ingredients and contents | different |
| Dynamic craft-list entries from the inventory | not done: the crafting menu builds its list from the recipe registry; no hook was found / built | **open** |
| Arrows shatter the pot, wobble, hopper access, Java's own neck / rim picture regions | not done | **open** |

## Round 15 (redstone-B)

| Part | Java 26.3 | 1.95 + backport | Status |
|---|---|---|---|
| Golem doors | `InteractWithDoor` | found: `Villager::Villager` (0x754d40) calls `getNavigation()` (vt `+0xd20`) then `0x33c420(nav, 1)` = `add rdi, 0x88; jmp 0x4bc150` = byte `[node evaluator + 0x115]` (canOpenDoors); `Villager::registerGoals` (0x7572b0) and the zombie's (0x77ab20) add `new OpenDoorGoal(mob, true)` (0x48 bytes, ctor `0x503990`, base `0x211e30`, vtable `0x1298c80`). `copper195.inc` does both for the golem, with every byte pinned (the call and `lea` displacements masked) | built; host test runs the retail constructor bytes; not run on a console |
| Held item (server) | main hand slot, saved, synced, dropped | `lce.entity.set_held_item / get_held_item` (entity control 1.10): `Mob::setItemSlot` (vt `+0x400`, 0x48c760) / `getItemBySlot` (vt `+0xaf8`, 0x48c650) with the MAINHAND slot object (cell 0x1415470), both slots pinned per mob; the golem keeps its stack there (the game saves, syncs and drops it) | built; host-tested with stand-ins for the stack natives |
| Held item (client) | `ItemInHandLayer` | `models195`: a root bone `held_item` (LCEG flag bit 1) is the anchor; after the model draw the stock `ItemInHandLayer::renderArmWithItem` (0xc20d70) runs with a stand-in layer whose vtable copy has `translateToHand` replaced by a GL translate / rotate to the anchor's pose; the item comes from the mob's equipment through the pinned getter; every new RVA is pinned (all pins verified against the retail image by the models195 Unicorn test) | built for any entity model; **the placement of the golem's anchor (0, 17, -6) and the item's orientation are unverified**: the test agent must look; the anchor follows the bone's animation, not its parents' (use a root bone) |
| Tools follow the backend | - | `tools/lce_modpack.py` and `tests/test_tools.py`: no limit on goals, a mod item key (`modid:name`) is accepted as a breed food | done |
## Chiseled bookshelf comparator, pot item tag, mesher test (round 16)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Chiseled bookshelf comparator = last slot used + 1 | `comparator_callback` + BlockAnalog (API 1.18): block_data field `last`, set when a book goes in or comes out; the comparator updates when the occupancy changes | same |
| A broken decorated pot drops itself with its sherds | a mixed pot drops one pot item whose string tag `faces` holds the four patterns (world_access 1.8 `item_drop_tagged`: the same popResource, the stack's NBT made first); the placed item brings the mixed pot back when the main-hand stack still carries the tag at the place event | **untested on console**; crafting such an item still open (the craft result cannot take a tag) |
| The face map is drawn for every client | the mesher swaps the sides on this host's client only (host test drives the real mesher: set, replace, other position, clear) | host only; remote clients **open** |
## Round 17 (blocks-A)
- **Per-entity collision built (API 1.19)**: Level::getCubes(this, shared_ptr<Entity> *source, AABB *box, ...) is at RVA 0x3f6640 (found as Entity::move's first big callee after the setup; rsi is the
  shared_ptr pair copied by 0x6f590). `plugin/collision_entity_lce.cpp` swaps its first 8 bytes for `jmp thunk` (windows compared against the retail bytes, CAS, mod_gate record, fail-closed:
  nothing changes when the 16-byte window differs); the thunk (`plugin/collision195.h`) stores {fs:0, entity} in a cell and runs the displaced prologue. Unicorn
  (`tests/retail/emulate_collision195.py`, `plugin/run_collision_test.sh`) runs the real prologue through the thunk: registers and stack end exactly as after the original prologue, the cell holds
  the entity, a null rsi stores a null entity. Reader: `b195_entity_collision_dispatch` (Block +0x1b0 of LCE_BLOCK_PHYS_ENTITY_COLLISION blocks) trusts the cell only on the thread that wrote it
  and calls `lce195p_collision_mask` (leather boots in armour slot 0, fall distance > 2.5, sneaking; feet y from the entity's AABB). Java's PowderSnowBlock.getCollisionShape: falling -> 0.9 box,
  falling block -> full, boots above the top and not sneaking -> full, else none. Open: mobs that walk on powder snow (rabbit, fox ...), falling BLOCK entities are not told apart (bit 8 never set),
  the cell is never cleared on exit (a query outside getCubes sees the thread's last entity). Not compiled here: the plugin file itself (needs the orbis toolchain) - its logic is the same
  as pistonevent_lce.cpp's install().
- **Powder snow cauldron**: snowfall (0.1 per random tick while it snows over an open cauldron in a cold biome), extinguishes a burning entity, comparator = level (BlockAnalog). Java's
  entityInside has no freezing (only the powder snow block freezes).
- **Frozen overlay: still open**. Leads: the Gui overlay renderers are at RVAs 0xc0f2d0, 0xc0f520 and 0xc0f800 (each: blendFunc(4, 5), enable 0x1f, Textures::bind(&name) = RVA 0xd623c0 with a global
  wstring name, a z = -90 quad through the tesselator, 4 refs to the -90.0f constant each); which of them binds the pumpkin blur name was not settled (the string's only direct reference, 0xd643b4,
  is a name compare in the texture loader, not the table).
## Visual parity audit, round 6: code-driven animation, particle and screen engine facts (docs/visual-audit.md)

- **Code-driven mob animation audit** (`tools/java_anim_eval.py`, `mods/backport/tools/audit_anim.py`, rows `code animation: ...`). The Java 26.3 model classes
  are run (the constructor binds the parts, `setupAnim` runs on a JVM-subset interpreter over `javap -c`, overloads and super calls resolved on exact
  signatures) for a scenario, and the committed Bedrock clips are evaluated the way `lm195_model_setup` does (rest pose + clip deltas, Bedrock -> Java axes);
  both are sampled over age, walk position / speed, head yaw / pitch and attack progress and every part field is compared. The standing / walking rows of
  fox, goat, hoglin, zoglin and bogged pass, which proves the axis and sign conversion. Fixed: **hoglin / zoglin** headbutt (`animation.<mob>.attack`:
  `HoglinModel.animateHeadbutt`, head xRot lerp 50 -> -20 degrees over the swing, drive `attack`; Java counts 10 ticks, the stock swing runs 6, so the
  shape is exact and the length is the stock swing's); **bee** flying antennae bob (`AdultBeeModel.bobUpAndDown`, 5.4 degrees at 0.18 rad a tick); **bogged**
  the 0.005 rad leg yaw / roll `HumanoidModel` sets, and the bow-aiming arms (Java sets both arms to -90 degrees absolute with yaw +-5.73, ignoring head
  pitch and replacing the walk swing: the aim clip now cancels the swing). **Open (17 rows)**: bee on the ground / angry / rolling / stinger lost, fox
  sleeping / crouching / pouncing / sitting / faceplanted, goat ramming / horn dropped, axolotl swimming / hovering / crawling / lying still / playing dead:
  the mod's mobs never enter those states (the scripts' "Not yet" lists), so no model state selects them, and the axolotl blends five poses from four
  per-frame factors the model state cannot carry. Each row names its reason.
- **Particle engine (RE, not built).** 1.95 already has a provider design: `ParticleEngine` is `new(0x280)` built by `0xcb3e50(this, level, textures)` inside
  `Minecraft::init` (call site `0xc72da0`) and stored at `Minecraft+0x1a8`; an `unordered_map<int, provider*>` (FNV-1a over the id) at `engine+0x228` is
  filled by `0xcb4280` through `0xcb51c0` (operator[]), one 8-byte provider object per ParticleType id whose vtable slot 0 is
  `create(provider, id, level, ?, ?, x, y, z, xa, ya, za) -> Particle*`; `0xcb5650(engine, id, data, count, level, x..za)` looks the provider up, calls it
  and adds the particle with `0xcb5740` (per-class caps 1000 / 400 / 2000, 0x4000 otherwise); `LevelRenderer::addParticleInternal 0xc532b0` calls it at
  `0xc53882` after the particle-setting filter. A `Particle` is 0xf8 bytes (base ctor `0xcb2db0`): age `+0xc4`, lifetime `+0xc8`, colour `+0xb4..+0xbc`, size
  `+0xd4`, sprite `+0xe0`; vtable slots 5 tick, 6 render (distance test, then `0xcb31b0`), 7 render type (0 = the particles.png index sheet, 1 / 2 = a
  `TextureAtlasSprite`, set by slot 8), 9 setMiscTex. The `ParticleType` id is at `+0x28`; the level-particles packet read `0x18d390` resolves it with
  `0x526780`. A custom type therefore needs: a ParticleType object registered in the id map `0x142e1b8`, a provider object inserted into the engine map (the
  engine is reachable at `Minecraft+0x1a8` on the first spawn, so no `.text` patch), and a Particle clone (base ctor, cloned vtable with the mod's tick and
  render type, a terrain-atlas sprite for the mod picture). Not written in this round; the three particle rows stay FAIL with this plan.
- **Crafter screen.** `modules/ui195` only opens stock container screens (chest / dispenser) for `storage_slots` blocks; no Lua-driven menu or custom screen
  exists (`mods/backport/docs/crafter.md`, API-STATUS gap 9), so the disabled-slot toggles and the powered indicator need a new menu / screen engine, not a
  mod change. The row stays FAIL.
- **Mace held transform.** Java's `item/handheld_mace` (parent `handheld`) overrides the display: third person translation [0, 4, 1], scale 1 (handheld:
  [0, 4, 0.5], 0.85); first person translation [0, 3, 0.8], scale 0.9 (handheld: [1.13, 3.2, 1.13], 0.68). 1.95 has one hand-equipped transform for every
  tool (byte `Item+0x30`, read through `Item` vtable slot 0x88, one consumer at `0xc3a3fc`), so a per-item transform needs a patch at the hand renderer;
  not patched. Open.
## Round 13 (redstone-A)

- **Mod enchantments for the mace**: `mod.json "enchantments"` (the existing enchants195 ledger: ids 100..1023): Density (max 5, weight 5), Breach (4, 2), Wind Burst
  (3, 2, treasure), Java's numbers from data/minecraft/enchantment/*.json; the enchanting table, anvil and enchanted books pick them up. They apply to the
  "sword" item kind (the mace's), so swords are offered them too. Effects in `tricky_trials/mace.lua` (enchant levels from the held item's `ench` NBT).
- **Fall-damage waiver** after a smash: FallDistance held at 0 until the attacker is on the ground again (400 ticks at most).
- **Entity flags are scoreboard tags now** (`lib/entity_data.lua`): Entity::saveWithoutId writes "Tags" and Entity::load reads them back (at most 1024), so a flag is
  the tag "backport:<name>". 1.95 saves "UUID" (not UUIDMost / UUIDLeast), so the UUID key of round 12 never worked; the bogged's shearing uses a tag.
- **NBT reads verified statically**: "FallDistance" = putFloat of the float at +0x210 (pinned in tests/retail/check_redstone195.py).
- **Wolf armor: not built.** A vanilla wolf has no interaction event (EntityInteract is for mod entities), the stock wolf renderer has no layer slot our model
  layers can attach to, and the wolf's armor slot needs a save field. It needs an Item::interactEnemy event for mod items, a wolf renderer layer hook and an
  entity-data slot; none exists yet.

## Round 14 (redstone-A)

- **Mace enchantment group**: item flag `mace` (sword-kind items; `LCE_ITEM_FLAG_MACE`, items195 writes a marker word at slot 60 of the item's private
  vtable) + enchantment `applies_to` bit 11 (`"mace"`, `LCE_ENCH_APPLIES_MACE`); enchants195's exact filter gives a marked item the mace group only (never a
  sword), so Density / Breach / Wind Burst are offered for the mace and swords are not (Unicorn-tested with a marked fake item).
- **Table cost curves**: `lce_enchant_desc.min_cost / min_step / max_cost / max_step` (schema, loader, python, Lua); enchants195 installs
  `e195_min_cost / e195_max_cost` in the private vtable (slots +0x20 / +0x28, packed word at vtable[E195_VT_SLOTS + 2]). Density 5 + 8 / 25 + 8, Breach and Wind
  Burst 15 + 9 / 65 + 9 (the jar's enchantment JSON).
- **Not done**: exact Breach (the stock armour-reduction function was not located: no `25` constant or `25 - armour` pattern in LivingEntity's hurt path
  by the scans tried), Java's `setIgnoreFallDamageFromCurrentImpulse` (the 400-tick FallDistance hold stays), wolf armor (needs an item-interact event on stock
  mobs, the stock wolf renderer's layer slot, durability absorb, repair and dyeing).

## Round 15 (redstone-A)

- **Struct growth proven**: tests/test_ext.cpp (an enchantment record packed before the cost fields, an 11-slot and a 10-slot record) and tests/test_loader.cpp
  (a legacy-size `lce_enchant_desc` with a short `struct_size` registers with the cost fields zero).
- **Armour reduction located** (through `getArmorValue`'s callers, not the constant): `LivingEntity::getDamageAfterArmorAbsorb(source, dmg)` is vtable +0xa68
  (0x427500, shared by Zombie, PigZombie, Cow and ServerPlayer). It returns dmg for a bypass-armour source, else hurtArmor (+0xa58), getArmorValue (+0xa50) and
  the toughness attribute (+0xab8) go into `CombatRules::getDamageAfterAbsorb` 0x1a9d80: `dmg * (1 - clamp(armor - dmg / (2 + tough / 4), armor * 0.2, 20) / 25)`
  (the Java 1.9+ formula, not the 1.8 one) with the 0.04 and 25 constants. events195 gives every routed living entity a private-vtable thunk
  (`lce195_ev_armor_thunk`) that scales this hit's reduction by `lce.entity.set_armor_effectiveness(eff)` (lce:entity_control 1.8), cleared when the hurt call
  returns. **Breach is exact now** (`eff = 1 - 0.15 * level`, applied to the smash bonus hit and the stock hit); the attribute-computed extra damage stays as
  the fallback for engines without the hook.
- **Fall impulse**: `Entity::causeFallDamage` is vtable +0x1b0 (LivingEntity 0x427270, ServerPlayer 0x54dc20, called from Block::fallOn 0x94720).
  `lce.entity.ignore_fall_damage(entity)` waives the entity's next landing (routed mobs through the private vtable; the shared ServerPlayer vtable is patched
  once with the RELRO CAS, only while the slot is the stock one). The mace uses it; the 400-tick FallDistance hold remains only as the fallback.
- **Mace and the stock enchantments**: the stock WEAPON category object gets a private vtable that refuses the mace (sharpness, knockback, looting, sweeping
  edge off the mace in the table and on the anvil); stock smite, bane of arthropods and fire aspect (ids 17, 18, 20) get private vtable copies whose canEnchant
  accepts it (Java's weapon tag; not offered by the table, which asks the category directly). Unicorn-tested.
- **Wolf armor** (`armored_paws/wolf_armor.lua`): built: the EntityInteract route on the stock wolf (events195 OBS_WOLF: Wolf vtable 0x12f79e0, +0xe50, routed with
  the EntityDamage subscription), the damage absorb (the armor attribute 11, so the stock absorb above is exact), durability 64 wearing max(1, damage / 4) per hit,
  crack stages, break, scute repair 16, shears take it off, sneaking with a dye dyes it; state in the wolf's Tags. **Not built: the visible layer** (no native
  layer was written without a PS4 test; the plan is a patch of the WolfCollarLayer vtable 0x1347fa8 render slot (0xd810a0: bind, collar colour 0xbf2610, model
  render) that swaps the collar texture id and colour around the stock call), so the armour absorbs but is not drawn. Dyeing by crafting, the break sound and
  particles are not done.

## Round 16 (redstone-A)

- **Mace in the enchanting table (exact)**: smite, bane of arthropods and fire aspect (stock ids 17, 18, 20) each get a private two-word category object
  (`[private vtable, the real WEAPON category]`) whose accept says yes to the mace and otherwise asks the stock WEAPON accept; the real WEAPON category refuses
  the mace (sharpness, knockback, looting, sweeping edge stay off). The table asks the category directly and the anvil goes through canEnchant -> the same category, so
  both routes agree; Unicorn-tested through the retail `getAvailableEnchantmentResults` (a marked sword-class item is offered exactly smite, bane, fire aspect and
  unbreaking, none of sharpness / knockback / looting) and through canEnchant. The earlier canEnchant vtable copies are gone.
- **Wolf armor layer built** (models195): the stock `WolfCollarLayer::render` (vtable 0x1347fa8 slot +0x10, 0xd810a0) is patched (RELRO CAS, only when the image matches
  the pinned collar `lea` and texture id) to `lm195_wolf_layer_render`: the stock collar first, then, for a wolf registered through `lce.entity.set_wolf_armor`
  (lce:entity_control 1.9; refreshed every second for wolves within 48 blocks of a player, lapses after 3 s), the same stock code again with the collar texture
  id (`[[RL + 8]]` in the table 0x1479d60) and the collar's colour floats (the DyeColor object's float[3], `0x791270` -> +0x60) swapped: the armour tinted by its
  dye, the dyed overlay and the crackiness (low / medium / high from 95 % / 50 % / 25 % left). The four textures are variants of the entity model
  `backport:wolf_armor` (models/wolf_armor.geo.json is only their UV carrier; no entity uses it, so `lm195_publish` logs it as not built, which is expected). Private
  builds use Java's `armadillo_scute`, `armadillo_scute_overlay` and `wolf_armor_crackiness_*` (tools/import_java_art.py); public builds draw their own.
  Not Java: no 0.2 inflation (the layer sits flush on the fur like the collar). Not tested on a device.
- **Wolf armor, the rest**: break sound (`random.break`) and a crit sparkle (item-break particles need the item id in the packet); shears give the armour back with
  its wear (`give_item` with the wear as data value); dyeing in the crafting grid: sixteen dyed items (`backport:wolf_armor_<colour>`, 257 shapeless recipes: the
  undyed armour + a dye, and a dyed one + a different dye, which replaces the colour where Java averages dyes), no crafted-result NBT hook was needed (blocks-B has not landed
  one). The wear rides in the item's data value; the items show no durability bar (the engine allows durability only on tool and armour kinds).

## Round 17 (redstone-A)

- **Crafted-result NBT hook** (`LCE_EV_CRAFT_ASSEMBLE`, API 1.19): the engine builds a crafting result in `Recipe::assemble` (vtable +0x18, called by `Recipes::getItemFor 0x5ab990` for the
  matching recipe; the menu preview, the taken result and a shift-click all go through it, so the slot shows the right item, not just the one taken). A recipe whose result item has
  `LCE_ITEM_FLAG_CRAFT_HOOK` (Lua item field `craft_hook = true`) gets a private recipe vtable (data only): the stock assemble runs, then the loader dispatches `CraftAssemble` on
  the server thread with the recipe key, the width x height grid (item, aux, count per cell) and the result. The handler writes the result's NBT through `lce.nbt` on
  `{slot = lce.player.SLOT.CRAFT_RESULT}` (a grid cell's tag: `SLOT.CRAFT_GRID + i`; services_nbt195 resolves these slot codes to the grid / result stacks while the hook runs, no
  frame or player needed) and sets `e.out_aux` (data value / damage) and `e.out_count`. blocks-B's decorated pot can use the same event. Not hooked: a client-only menu preview (the server
  slot update replaces it).
- **Dye grid** (`LCE_ITEM_FLAG_DYE_MIX`, Lua `dye_mix = true`): for a shapeless recipe `[item, minecraft:dye]` the private vtable's `matches` (+0x10) is replaced by a native matcher:
  exactly one stack of the item and 1..8 stacks of dye (any colour), nothing else (Java's ArmorDyeRecipe grid, which a fixed ingredient list cannot express). 
- **Durability on a generic item**: `max_damage` with `max_stack <= 1` is accepted on the generic kind (Item::setMaxDamage, +0x1c), so the stock damage bar draws.
- **Wolf armor is one item** (`backport:wolf_armor`, 64 durability, craft_hook + dye_mix): the 16 dyed items and 257 recipes are gone. `CraftAssemble` for `backport:wolf_armor_dye` mixes the
  dyes' and the armour's own colour exactly as `DyeableLeatherItem.dyeArmor` (average of the colours, scaled to the average of their brightest channels) into `display.color`, and keeps the
  armour's wear. The colour travels with the item (put on a wolf, taken off with shears, put on again) and the wolf layer tints with it. The item icon is not tinted (Java tints layer 0).
- **Entity-control minors**: 1.8 = set_armor_effectiveness, ignore_fall_damage; 1.9 = set_wolf_armor (after no-limits' 1.4..1.6 and redstone-B's walking orders at 1.7).
- Flags moved: `LCE_ITEM_FLAG_MACE` is bit 9 (bit 8 is `FLAT`), `CRAFT_HOOK` bit 10, `DYE_MIX` bit 11; tools/lce_modpack.py writes the same bits.
### Round 14: no caps, rider control, baby models, cactus breeding
- **No caps (models195 / entities195).** The entity model's texture, clip, layer, bone-group and pose lists are sized by the blob at configure; only the LCEG format ceilings
  (8192 bones, 65535 cubes) and the byte-sized variant number (255 variants) remain. entities195's goals, drops and display name are sized by the descriptor.
- **Rider control (found).** The jump key reaches the server as `ServerboundPlayerCommandPacket` (typeinfo 0x12c0f90, vtable 0x12bb938; `handle` vt +0x28 calls the listener's vt +0x370 with
  the shared pointer; action +0x2c, data +0x30). `ServerGamePacketListenerImpl` (vtable 0x13408c8) slot +0x370 = 0xceb6b0 switches on the action through a 13-entry jump table (0xf0ddd8):
  5 START_RIDING_JUMP (vehicle type mask exactly Horse: vt +0x1040 canJump, then vt +0x1058), 6 STOP_RIDING_JUMP (any horse-family mask: vt +0x1038 onPlayerJump(power 0..100) then
  +0x1060), 7 open the horse inventory. `AbstractHorse` +0x1038 (0x14a60) writes the jumping flag +0xbd8 and the jump scale +0xbd4 = 0.4 + 0.4 * power / 90 (1.0 from 90). Pinned in
  `modules/events195/tests/test_unicorn_rider195.py` (the real natives on a fake saddled horse). Only horse-family vehicles receive the jump, which is why the dash is the camel's alone.
- **Camel dash.** The camel's vt +0x1040 / +0x1058: canJump = saddled, no cooldown, on the ground, not sitting; the dash adds the look direction times 22.2222 * scale * effective movement speed and
  1.4285 * scale * 0.42 up to the motion, starts the 55 tick cooldown and plays the dash clip (state 4) for at least 5 ticks (Camel.executeRidersJump / DASH_MINIMUM_DURATION_TICKS).
  The dash and ready sounds play. Remaining gaps include the cooldown HUD, lava landing, surface speed factors and jump effects.
- **Nautilus.** Taming (a right click with fish; Java: a pufferfish only, one try in three), the saddle (right click with a saddle once tamed), one seat at Java's attachment
  (0, 1.1375, 0), the 0.875 x 0.95 box, and ridden swimming along the rider's look at 2.95 times the swim speed (RIDDEN_SPEED_MODIFIER_IN_WATER over IN_WATER_SPEED_MODIFIER). The
  tamed / saddled bits are the model variant. The **zombie nautilus** is the same behaviour and model in its own colours (rotten flesh 0-3 on a player kill). Not done: the nautilus dash
  (no jump reaches a non-horse vehicle and the player's jump flag is not located), armour, the inventory, breeding, the coral variant, a baby (the cod class has no age), natural spawns.
- **Camel cactus breeding.** The horse's isFood (+0xf90) and child slot (+0xf10, 0x36b480: new Horse 0xc58 with owner block 0x1273088) are now BREED hook targets: a camel's BREED_SAME_TYPE
  goal with `minecraft:cactus` hooks isFood to the cactus and makes the child a camel; its mobInteract (+0xe50) sends a cactus down the stock `Animal::mobInteract` 0x10ae0 (feed, love mode,
  baby growth) and everything else to the horse's. Pinned in tests/audit.py.
- **Baby models.** A mod.json layer with `"baby": true` is Java's separate baby geometry (and texture) for the mob: it is drawn INSTEAD of the base model while the young flag is set
  (LCEA layer flag bit 1; models195 `baby_pass`), plays the base's animations minus the bones it lacks, and is skipped for adults. Nine mobs have one, generated from the jar with
  `tools/java_model_geo.py`: armadillo, axolotl, bee, camel, fox, goat, hoglin, zoglin (the hoglin's geometry) and the sniffer (SniffletModel). Own-art skins in the adult palettes (private
  builds use Java's baby pictures). Proved: the retail geometry reader builds all eight baby geometries in `test_unicorn_models195.py`; the host test checks adult / young draw order,
  texture and scale. Not done: baby variants of the bee (angry / nectar) and fox (snow, sleeping), the baby sniffer's own clips (it plays the sniffer's).
- **Happy ghast** seats are Java's four passenger attachment points; the harness is an overlay layer per colour (`"variant"` gates a layer to one model variant).

### Round 15: nautilus complete, camel sound, baby variants, behaviour signals for the poses
- **Nautilus taming** is the pufferfish only (the held slot's item data: raw fish aux 3). **Nautilus dash** found without the horse mask: the server player's jumping byte (+0x628, written by
  `ServerGamePacketListenerImpl` 0xce6c50 from the player input packet: xxa +0x640, zza +0x648, the packet's jump flag, sneak via vt +0x428) is read each tick, and the charge / release
  maths of `LocalPlayer::aiStep` (jumpRidingTicks +0xc60, jumpRidingScale +0xc64) is replayed on the server: the dash adds look * (1.2 water / 0.5 land) * scale * speed, cooldown 40.
  Giving the cod class the horse mask was rejected: every Horse cast (inventory +0xbb8, jump +0xbd4) would then run on a Fish object.
- **Camel dash** is on `handleStartJump` (vt +0x1058): `LocalPlayer` sends START_RIDING_JUMP (action 5) with (int)(scale * 100); the old +0x1038 hook was the wrong slot. The horse's own client-side
  `onPlayerJump` (the secondary vtable) leaves a jump scale / flag that the camel's tick clears so it never hops. Dash / ready sounds: `backport:camel_dash_1..3` / `camel_dash_ready_1..3`
  (private builds; ServerLevel::playSound). Not done: the jump bar showing the cooldown (the bar is client-side `LocalPlayer` state; the camel runs on the server level).
- **Nautilus age, babies, breeding.** The cod class has no age slot: the state holder keeps one (`lce.entity.get_age / set_age` use it), `isBaby` (vt +0x8b0, the slot MobRenderer reads for the model's young
  flag) reads it, a baby has half the box and cannot be ridden, grows to 0, the breeding cooldown counts down. Fish put an adult into love; two in love within 8 blocks make a baby at once.
  The baby uses the adult model at half size and skin (Java's nautilus_baby.png is a different picture on the same model; not packed).
- **Armour** (copper 4, iron 5, gold 7, diamond 11, netherite 19 body armour; netherite from diamond + netherite ingot): put on with a right click, shears take it off; damage * (1 - armour / 25). Not drawn
  (NautilusArmorModel layer), no toughness. **Spawns**: Java's water_creature spawner (weight 5 in the ocean, deep ocean, lukewarm, deep lukewarm, warm ocean; the weight-2 cold and frozen oceans are left out:
  one weight per descriptor). **Coral zombie nautilus**: texture variant 1 when spawned in the warm ocean (the jar's `spawns_coral_variant_zombie_nautilus` is `#warm_ocean` only); the coral decoration model
  (`ZombieNautilusCoralModel`, a mesh edit of NautilusModel) is not converted. **Not done**: the inventory screen, Breath of the Nautilus on the rider, and the persistence of tame / saddle / armour / age
  across a save (no custom entity data is written: the holder is rebuilt when the entity loads, which also drops the happy ghast's harness and every earlier variant bit; the Entity save / load slots and
  a CompoundTag writer are the next thing to find).
- **Baby variants**: the baby layers are gated by the texture variant: bee (angry, nectar, both), fox (snow, sleeping, snow sleeping) and axolotl (five colours). The fox sleeping skins are adult and baby texture
  variants picked by the sleep state (own-art copies: Java's have closed eyes). The snifflet plays the sniffer's clips plus Java's static baby transform (`BABY_TRANSFORM`: head scale 1.2, shifted).
- **Model signals for the poses** (state numbers match `mods/backport/mod.json` clips where one exists, else these are the numbers to bind; `query.aux` is readable in clip expressions):
  fox: 0 walking, 1 sleeping, 2 crouching, 3 pouncing, **4 sitting** (PerchAndSearchGoal, 1 tick in 50, 2..4 looks of 80..99 ticks), **5 faceplant** (a pounce landing in a snow layer, 40 ticks);
  goat: **state 1 = ramming** (phase 2..3: head down), **aux = lost horns** (bit 0 left, bit 1 right; the horn drop on logs / stone was already native); bee: **state 0 flying, 1 on the ground, 2 rolling**
  (angry and still holding its stinger), **aux 1 = the stinger is gone** (has stung).

## Round 15 (blocks-A)
- **Leather boots on powder snow**: Block vt +0x1b0 (0x93500) takes (this, level, getter, pos, box, list) in registers and tail-calls +0x1b8 addAABB: there is NO entity argument (checked in the
  disassembly, the caller sites push at most the block position). A real per-entity collision therefore needs a hook of the gather call site in Level::getCubes / Entity::move recording the moving entity
  in a thread-local, which was not built (a .text patch that the host tests cannot exercise). Stand-in built in Lua (`powder_snow.lua stand_on_top`): a boot wearer whose feet sank into the top 40% of a
  powder snow cell, not sneaking and not rising, is put back on top of the cell with the downward motion cancelled.
- **Anchor**: kept in lce.store (player scope) and in the game's respawn position, arrival handled on PlayerDimensionChange, safer stand-up test, chat line and nearest 1.95 sounds.
- **Fall distance**: lce:entity_control 1.6 set_fall_distance / get_fall_distance (float +0x210, the 8-byte word compare-and-swapped); the geyser resets it, adds bubble and gas particles and sounds.
- **Not built this round**: the frozen overlay (needs a HUD pass hook: no SDK screen-tint API exists and the draw call site was not located), the powder snow cauldron (the stock cauldron class'
  use / tick slots and its water level storage were not traced), shelves (held until redstone-B's item renderer lands).

## Round 16 (blocks-A)
- **Powder snow cauldron** (`powder_snow_cauldron.lua`): built as a separate mod block drawn as a cauldron (own geometry: walls, floor, legs, content plane at (6 + 3 * level) / 16; Java's cauldron
  pictures in private builds); the stock cauldron's data is its water level so it cannot hold a second fluid. Powder snow bucket on an empty cauldron -> level 3 (empty bucket back); empty bucket on a
  level-3 snow cauldron -> empty cauldron and a powder snow bucket; breaking drops a cauldron. Open: snowfall filling, freezing of what stands in it.
- **Geyser**: the entity_type tag not_affected_by_geysers (the ender dragon) is honoured. The plume particle shapes are client-side in Java and not recoverable from the server classes.
- **Per-entity collision (leather boots) and the frozen overlay: NOT built, findings for the next attempt.**
  * Collision: the stock Block +0x1b0 (0x93500) has no entity argument, and Entity::move (0x2763f0..) has no direct callee that contains a vcall to +0x1b0 within 0x900 bytes, so the gather is behind
    one more virtual hop (BlockState wrapper or Level::getCubes through a vtable); the 134 vcall / tail-call sites of +0x1b0 in the image were scanned and none is the BlockState wrapper's
    `mov rdi,[state+0x18]` tail call. The patch infrastructure exists (plugin/pistonevent_lce.cpp: windows compared against the retail bytes, CAS words recorded with mod_gate, thunks on a page near the image,
    fail-closed roll back) and would carry a thread-local "moving entity" hook once the gather site is located. The Lua stand-in (stand_on_top) stays.
  * Overlay: the only reference to the string "%blur%misc/pumpkinblur.png" (UTF-16 at 0xf1838e) is the texture-name registry initialiser at 0xd643b4; the draw uses the texture's index, so the
    Gui render path (renderTp / the pumpkin overlay with its tesselator quad) must be found from the index, which was not done.

## Decorated pot: mixed sides (round 15)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Each side of a pot shows its own sherd / brick; a crafted pot keeps them in the item | LCE_BLOCK_FLAG_FACE_MAP + `b195_pos_faces_set` (world_access 1.7 `set_model_faces`): a position table of four tiles, the mesher swaps the side quads of texture slot 0; faces kept in lib/block_data.lua and put back in the table by the pot's random tick after a load (the chunk is re-meshed by flipping the block's data value). **Only this host's own client draws it** (the table is not sent to other clients) | host only |
| Craft four different ingredients into one pot | LCE has a recipe list, not a grid: recipes make uniform pots (24); mixed sides come from sneak + right-click on a side with a sherd / brick (NOT Java), the old one is returned | different |
| Breaking a pot gives the pot with its sherds | a mixed pot has no item (item NBT cannot be written on a craft result or a drop): it drops its four ingredients and contents | different |
| Dynamic craft-list entries from the inventory | not done: the crafting menu builds its list from the recipe registry; no hook was found / built | **open** |
| Arrows shatter the pot, wobble, hopper access, Java's own neck / rim picture regions | not done | **open** |

## Round 18 (blocks-A)
- **Collision hook closed**: Level::getCubes has exactly one epilogue (`pop r14; pop r15; pop rbp; ret` at 0x3f6d58, no branch into it), so the hook now also patches that: the entry thunk records the
  entity in an 8-slot table keyed by the thread's fs:0 (own slot, else first free, else slot 0) and the exit thunk zeroes this thread's entity (only r10 / r11 used: rax, the return value, untouched).
  Readers find their slot by their own fs:0, so the server and client threads never see each other's entity and a query outside getCubes sees nothing. Install order: epilogue word first, then the
  prologue word; the second failing puts the first back. Unicorn (`plugin/run_collision_test.sh`, 15 checks): the real prologue and epilogue run through the thunks with identical registers, stack and
  return value; table behaviour for 2, 8 and 9 threads; exit clears only its own entity.
- **Entity-type rule**: Java's powder_snow_walkable_mobs (rabbit, endermite, silverfish, fox) walk on it (the entity's encode id is read in the collision mask), a falling block entity always meets the full
  block (bit 8 from the encode id "FallingSand"), players need leather boots.
- **Gui overlay: renderers identified, API not built.** In Gui::render (RVA 0xc00250..0xc006xx): the call at 0xc0031d is `renderPumpkin(Gui *this = r15, w = [rbp-0xe0], h = [rbp-0xdc])` = 0xc0f2d0, made only
  when `armor slot 3 item == the pumpkin item` (the compare of 0x35a110 against 0x372f50(*0x140f210)) and `*0xe58` (vt call on the player) is false; the call at 0xc00382 is `renderTp` (the portal blend,
  xmm0 = timeInPortal blend from player +0xbe8 / +0xbec) = 0xc0f520, guarded by hasEffect(confusion) (vt +0x958 with the MobEffect at 0x141d640); the call at 0xc0058c = 0xc0f800 is a third overlay.
  All three: blendFunc(4, 5), enable 0x1f, Textures::bind(&global wstring) (0xd623c0), a z = -90 quad. A hook site exists that always runs: the 6-byte `call *0x958(%rax)` at 0xc00337 (a `call thunk` +
  pad, thunk = the original indirect call, then a call into the overlay code with r15 / [rbp-0xe0] / [rbp-0xdc]). What is missing is a way to draw Java's powder_snow_outline: the three renderers bind
  fixed texture names, and a mod cannot register a GUI texture name yet (only terrain / item tiles), so a textured overlay needs a GUI-texture registration first.

## Round 19 (blocks-A): GUI texture registration / overlay: findings, not built
- **Tag confirmed**: the jar's entity_type/powder_snow_walkable_mobs is exactly rabbit, endermite, silverfish, fox (the list the collision mask uses).
- **Texture binding** (RVAs): `Textures::bind(Textures *this, TextureName *name)` = 0xd623c0. A name object is either PRELOADED (byte at name+0x68 = 1; `0xcdec70` gives the index) -> `0xd622f0(this, index)`
  returns the GL id from an int table (VA 0x1479d60, indexed by the TN_* number; 0x142 / 0x143 are the two special cases) -> `glBindTexture` wrapper 0xc101c0; or a path name -> `0xd601d0(this, 0x144, wstring)`
  = loadTexture: it parses the "%blur%" / "%clamp%" prefixes with a long chain of memcmp (0xe6d100) and reads the image through 0xc74670 / 0x6b840 / 0x6ba10. The "%blur%misc/pumpkinblur.png" string's only
  reference is in that chain.
- **Overlay renderers** (A = 0xc0f2d0 pumpkin, B = 0xc0f520 portal, C = 0xc0f800; callers in Gui::render at 0xc0031d / 0xc00382 / 0xc0058c, always-running hook site: the 6-byte `call *0x958(%rax)` at
  0xc00337 with rdi = the local player, r15 = Gui, [rbp-0xe0] / [rbp-0xdc] = w / h): A is, in order: cached-state disable of the depth cap (cache struct at VA 0x1461560 -> +4 = 0, call 0xc0bbf0(cap)),
  blend off (RenderManager vt +0x230), blendFunc(4, 5) (vt +0x240, cache at 0x1461558), color cache vector at 0x1461600 = 1,1,1,1 and vt +0x218 colour4f(1,1,1,1), the alpha-test cache at 0x14614f8,
  `0xaff530(0x1f)` (a stub that only returns), Textures::bind(this+0x138 -> +0x1f0, &name at 0x14616e8), `0xaff530(0)`, the Tesselator (TLS 0xd20d70 / 0xd20db0, begin 0xb27490, four vertexUV
  0xb27580 with z = -90.0f at 0xefe3ac, end 0xb276d0) and then the same states put back (enable 0xc0baf0). Everything but the texture is reproducible natively; the missing parts are (1) a GL texture id
  for mod art (the game makes them from BufferedImage objects through the loader above; the BufferedImage layout and the GL upload wrapper were not traced) and (2) whether binding id 0 gives a white
  texture on the PS4 renderer. No lce.hud / lce.register_gui_texture API was built: a blind native drawing routine that cannot be exercised past a recording stub would not be fail-closed in any useful sense.

## Round 20 (blocks-A): frozen overlay delivered through lce:hud; GUI texture registration still open
- **Frozen overlay (done, approximated)**: the plugin already has an overlay path for mods, `lce:hud` (plugin/mod_hud.cpp, chat_overlay.cpp): per-local-player pane, clipped, solid rectangles with alpha, 8x8 text.
  `powder_snow.lua` draws a frost frame with it while the console's own (host) player is frozen: four nested layers of four strips (thickness 40 / 90 / 150 / 230 px, frost colour 0xcfe9ff, per-layer
  alpha = the frozen fraction ticks / 140 in 32 steps times 0.55 / 0.35 / 0.25 / 0.15). Java draws the powder_snow_outline PICTURE at that alpha; the strips are a stand-in with the same strength curve. Only the host
  player (lce.player.state(p).is_host) is covered: the HUD is drawn by the console for its own local players, there is no player -> pad mapping for the other split-screen players, and a remote client cannot be
  drawn on from the server.
- **Textured overlays need one of two things, neither built**: (1) the overlay sink (`menu_render::DirectSink`, a library outside this tree) only offers solid rectangles and the 8x8 font; a textured blit there
  would be the shortest route (the font atlas shows the sink can already bind a texture); (2) a GL texture for the game's own `Textures::bind`: the 1.95 renderer has no GL constants (no 0x1908 / 0xde1 immediates
  anywhere in the image): textures are made through the RenderManager object at VA 0x147cb60 (vtable calls; `0xc101c0` is its bind wrapper), so the primitive is "RenderManager TextureCreate + TextureData from a
  BufferedImage-shaped buffer", reached from `Textures::getTexture(BufferedImage)` (the skin / map texture path), whose RVA and the slot numbers were not traced. The texture-pack client (plugin/dyn_textures.cpp)
  only registers whole signed packs (TexturePack.pck, x16Data.pck, media.arc) through the Java-port content path; it creates no single texture from RGBA.
## Visual parity audit, round 9: particle engine RE (verified against the image), mace transform lead

Particle engine, facts read from the retail image (all addresses are image RVAs; the module must byte-check each before use, fail closed):
- **ParticleType** (`new(0x38)` at every registration in the static initialiser at `0x585000`): a 2-byte-char string at `+8` (SSO buffer `+8`, length `+0x18`,
  capacity `+0x20`, filled by `0x67840` / `0x67a10`), `int id +0x28` (`getId 0x526750`), `byte flag +0x2c`, `int +0x30` (`0x526760`). `+0` is unused.
  The id -> type map is the one `0x526780` (byId) walks through `0x5267d0(map = 0x142e1b8, &id)`, which is operator[] (inserts null on a miss) and returns
  the slot address, so a mod type is: allocate 0x38, zero it, empty string (length 0, capacity 7), write the id, store the pointer in the slot. The packet
  read `0x18d390` resolves the id with `0x526780` and falls back to a default type when the slot is null.
- **Provider table**: 54 providers, built by `0xcb4280` (`ParticleEngine` ctor tail) with `0xcb51c0(engine + 0x228, &id)` (operator[]) storing an 8-byte
  object whose vtable slot 0 is `create(provider, id, level, data*, ndata, x, y, z, xa, ya, za) -> Particle*`; `0xcb5650` is the lookup and `0xcb5740` the add.
  A mod provider is therefore one 8-byte object with a private vtable (slot 0 = the mod's create function), inserted the same way. The engine is
  `*(Minecraft::getInstance() 0xc34710 + 0x1a8)`; insertion belongs in the client tick (`LCE_EV_CLIENT_TICK`), not in a text patch.
- **Particle** (0xf8 bytes, base ctor `0xcb2db0(this, level, x, y, z, xa, ya, za)`, base vtable `0x133d9b0`, **19 primary slots** (the 20th word is 0, then
  the typeinfo `0x1342500` and a secondary table): 0 dtor, 3 `0xcb2fc0`, 4 scale `0xcb3000`, **5 tick `0xcb30e0`**, **6 render `0xcb31b0`**, **7 render
  type `0xcb3810` (returns 0)**, **8 setSprite `0xcb3820`** (stores `+0xe0` only when the type is 1 or 2), 9 setMiscTex `0xcb3850`, 14 move (`+0x70`,
  used by tick), 17 multiplyVelocity `0xcb3920`. Fields: previous position `+0x20..0x30`, position `+0x38..0x48`, velocity `+0x50 / 0x58 / 0x60`, on-ground
  `+0x68`, removed `+0x6b`, red / green / blue `+0xb4 / 0xb8 / 0xbc`, alpha `+0xc0`, age `+0xc4`, lifetime `+0xc8`, size `+0xd4`, gravity `+0xd8`, sprite
  `+0xe0`, roll `+0xe8` / previous roll `+0xec`; render reads the sprite's four UV getters into `+0x98..0xa4` and draws the full region. Base tick: age + 1,
  removed when age reaches lifetime, `yd += gravity * constant`, move, velocity * 0.98 (0.7 on the ground).
- **Render types** (`ParticleEngine::render 0xcb5d30`): five groups, bound by `0xd623c0`: 0 and 4 = the particles sheet, **1 = the terrain atlas, 2 = the items
  atlas** (the globals at `0x1479c60` / `0x1479cd0`); types 1 and 2 draw the sprite stored at `+0xe0`. A mod particle is a base Particle whose vtable is a
  19-slot clone with slot 7 returning 1 (terrain atlas, where `register_texture` pictures live: `blocks195` keeps one `TextureAtlasSprite` per tile and
  generation) and slot 5 / 17 replaced by the mod's Java behaviour (GlowParticle for electric_spark: friction 0.96, no physics, lifetime 2..3 ticks).
- **Level particles packet**: id read by `0x18d390`; `LevelRenderer::addParticleInternal 0xc532b0` filters by the particle setting for ids
  other than the stock set (`cmp r14d, 0x2c` / bit mask / `0x300000`), so a mod id above 0x1000 only meets the settings filter. `services195` already walks
  the same map for `spawn_particles`, so a registered type is found by the existing service.
- Not written: the module itself, the sprite accessor from `blocks195` (terrain sprite of a registered texture key for the current atlas generation) and the
  per-frame provider insertion. Those three are the remaining work; all addresses above are checked against the image.

Mace / hand transforms: the image contains a Java-style `ItemTransform` loader (the clamp helper `0x49e800` is called with translation limits +-5 and scale
limits +-4 around `0xc3a2e0`), so the item display transforms may come from model JSON rather than code; the hand renderer's own constants were not found.
Open.

| Decorated pot crafted from four different sherds / bricks (round 17) | Java: DecoratedPotRecipe, back/left/right/front into the item | Engine matcher `LCE_RECIPE_FLAG_MIX` (cells 1,3,5,7 of the 3x3 grid, each an ingredient of a `mix_member` recipe) plus CraftAssemble writing the item's string tag "faces". Not Java: the placed pot has no facing, so the item's front is always north (front = north, back = south, left = west, right = east) instead of turning with the player; the 2x2 inventory grid never matches (Java needs 3x3 too). |

| Decorated pot: remote clients, arrows (round 17) | Java: the pot's sherds are in the block entity (synced by the game); an arrow breaks it (breaks_decorated_pots) | The per-position side pictures are sent over the payload channel "backport:pot_faces" when set / forgotten and to each console on join (the client re-meshes on the next block-update packet the host sends after it; a chunk already meshed before the payload keeps the old picture until then). Arrows: BlockEntityInside plus world_access 1.9 entity_class (arrow family 0x8a02), so any arrow touching the pot cell shatters it, not only a hit seen by a projectile event. NOT done: the wobble animation (Java's block-entity wobble on a failed insert) and hopper access (the pot has no tile entity here). |
### Round 16: persistence, nautilus armour / saddle / coral / baby layers, per-biome spawn entries
- **Persistence of the native state holders.** `Entity::saveWithoutId` (0x27bc70) calls the vtable's addAdditionalSaveData at +0x2b8 and `Entity::load` (0x27cc90) readAdditionalSaveData at +0x2b0 (found through the
  UTF-16 key literals: "InLove" / "Age" / "ForcedAge" are written by Animal 0x14000 / AgableMob 0x24250 through `CompoundTag::putInt` 0x1b25e0 and read back with getInt 0x1b2770, which returns 0 when the key is absent).
  Every custom type's private vtable now wraps both slots (fail-closed: both natives pinned to the retail prologues and both slots must hold image code, else the types stay unwrapped and the log says so): the stock
  function runs first, then `bpvar` (the holder's variant + 1; 0 = nothing saved, so an old entity keeps what its attach chose) and `bpage` (the side-table age) are written / read. That carries tame, saddle, armour, love,
  the coral skin, the happy ghast's harness colour and the fox / frog / axolotl skins across saves and chunk reloads. Not saved: the model state (derived each tick) and timers (love lasts 600 ticks from the reload).
  Tested with fake CompoundTags (round trip, absent key, stock functions chained) and in Unicorn on the real putInt / getInt (`tests/test_unicorn_persist195.py`: round trip, negative values, replacement, absent = 0,
  Animal's save / read call the same two natives, the save / read slots of cow, pig, fish, horse, polar bear and rabbit are functions of the image). Script-side data (redstone-B's lib/entity_data.lua) is separate.
- **Nautilus armour and saddle are drawn**: Java's NautilusArmorModel / NautilusSaddleModel (`createBodyLayer` / `createSaddleLayer`) as layers gated by a bit mask (`"variant_mask"`: the mob's `le195_layer_variant`, armour
  material one-hot bits 0..4, saddled adult bit 5), clips lenient (they only have `root` and `shell`). **Coral decoration**: the converter now follows mesh edits (a model whose layer method edits its parent's
  `createBodyMesh`, `getRoot().getChild(..)`, replaced parts take their descendants with them; the superclass chain is searched for inherited static methods), which converts `ZombieNautilusCoralModel` (its corals tree is
  a layer drawn for the coral variant) and also `NautilusModel.createBabyBodyLayer`: the baby nautilus now has Java's baby model and skin.
- **Spawn entries per biome** with no ABI change: a `spawn_biomes` entry is `"biome[#weight[.min.max]]"` (`minecraft:cold_ocean#2`), each biome gets its own weight and group size (default the descriptor's). The nautilus uses
  Java's 5 in the ocean, deep ocean, lukewarm, deep lukewarm and warm oceans and 2 in the cold, deep cold, frozen and deep frozen ones.
- **Bee states**: 0 flying, 1 on the ground, 2 rolling (Bee.aiStep: angry, not stung, a target within 2 blocks), 3 angry (anger time, or a target while not stung), aux 1 = the stinger is gone.
## Round 21

- `lce:hud` element list: no cap (growing table in `hud_state.cpp`, plugin frame buffer follows the count). Frost is drawn for every local split-screen
  player (`local_player` in the player state maps a player to its pad).
- `lce:hud` 1.5 adds `register_texture` / `set_overlay` (Lua `lce.hud.register_texture`, `lce.hud.overlay`): state, validation and Lua are done and
  tested; **nothing draws yet** (the overlay hook is not installed, so the calls succeed and are inert). The frost stays the rect stand-in.
- GUI texture RE (VA = objdump address - 0x4000): `Textures::getTexture(BufferedImage*, format, mipmap)` = `0xd62f90` -> `0xd62500` creates the GL
  texture through the RenderManager (global `0x147cb60`) slots `0x1b8` (create), `0x1c8` (upload, with mip levels at `0x1d0`), `0x198` (bind, via
  `0xc0c1c0`, which stores the id in the cache first). The image is read through getters `0xb820d0` (width, `+0x50`) / `0xb820e0` (height, `+0x54`) and
  `0xb820f0` (pixels); the layout of a runtime BufferedImage is not confirmed, so building one by hand was not done. The pumpkin blur is
  `Gui::renderPumpkin` at `0xc0f2d0`: depth off, blend off then (4,5), colour 1,1,1,1 (slot `0x218`), alpha test off, `Textures::bind(0x14616e8 name)`,
  one quad at z=-90. The hook site is the `call *0x958(%rax)` at `0xc00337`. Remaining: confirm BufferedImage layout, thunk, Unicorn call-sequence test.

## Round 22

- BufferedImage: the retail image has no (w, h) constructor; `getSubimage` (0xb7e2d0) builds one inline with the game's operator new (0x60 bytes, 0xe6cfd0) and
  operator new[] (w*h*4, 0xe6d1f0): +0 int *pixels (ARGB), +8..+0x4f zero, +0x50 width, +0x54 height, +0x58 zero. `plugin/gui_overlay195.h::make_image` lays out the
  same fields with the same allocators; `tests/retail/emulate_gui_overlay195.py` (plugin/run_gui_overlay_test.sh, 35 checks) runs the game's getters 0xb7e0d0/e0/f0 on it
  and the game's own getSubimage and compares the layouts. `Textures::getTexture(Textures*, image, 0, false)` = 0xd62f90 makes the texture (Textures = Minecraft+0x1f0,
  Minecraft = Gui+0x138); the returned id is bound with 0xc0c1c0.
- Hook: `plugin/gui_overlay_lce.cpp` swaps the two aligned words around the 6-byte `call *0x958(%rax)` at 0xc00337 (`call thunk; nop`), pins the first bytes of 16 game functions,
  installs only while no world runs, rolls back on any failure. The thunk keeps the effect result and calls the pumpkin sequence copy (`draw_overlay`) with the pad found by
  matching the player to Minecraft+0x80+24k. `lce.hud.overlay_ready()` reports the hook state.
- Powder snow: Java's `misc/powder_snow_outline` (imported into the private art as `backport:gui_powder_snow_outline` plus `__guisize`) at alpha frozen/140; the rect frost is
  kept when the art is missing or the hook refused. Not verified on a console yet.
## Shelves (round 16, redstone-B)

Java 26.3 ShelfBlock / SideChainPartBlock / ShelfBlockEntity / ShelfRenderer, read from the jar (javap). Feature `copper_age/shelves`, 13 woods.

| Java 26.3 rule | Ours | Status |
|---|---|---|
| Strength 2 / 3, axe, flammable 30 / 20 (not crimson / warped), recipe `###`, gap row, `###` of the wood's stripped log -> 6 | same (vanilla woods use the plain log: 1.95 has no stripped logs) | same |
| 32 states: facing 4 x powered x side_chain part 4 x waterlogged | 20 visible states (facing x {unpowered, alone, right, centre, left}) in 3 blocks per wood (`<w>_shelf`, an identical twin `_b`, `_left`); waterlogging none | waterlogging **open** |
| Shapes: body 0,0,13..16,16,16, bottom 0,0,11..16,4,13, top 0,12,11..16,16,13, turned by the facing | the same boxes per facing | same |
| Models and pictures: template_shelf_body + unpowered / unconnected / left / center / right back panel, y turn per facing | the same elements and uvs (lib/shelf_models.lua); picture = Java `<wood>_shelf.png` scaled to 16 x 16 by tools/import_java_art.py (own stand-in art otherwise) | same (picture scaled) |
| Placement: facing = opposite of the player's horizontal look, powered = hasNeighborSignal | BlockPlace turns the placed block and reads the power | same |
| neighborChanged: powered flips, unpowering resets the part, onPlace -> updateSelfAndNeighborsOnPoweringUp / updateNeighborsAfterPoweringDown (chain of up to 3, left = clockwise of the facing) | `lib/shelf_rules.lua` ports the four SideChainPart tables, getAllBlocksConnectedTo, canConnect, isBeingUpdatedByNeighbor; BlockNeighbor drives it | same |
| Click on the front, unpowered: swapSingleItem (whole stacks, creative keeps its copy); sounds place / take / single swap | `R.swap_single`; slot = getHitSlot (left to right as the player sees it) | same (stacks with NBT refused, below) |
| Click, powered: swapHotbar over the chain, hotbar index 9 - (n - i) * 3 + j | `R.hotbar_slot`, the same loop | same |
| Comparator: bit i = slot i filled, only read from the front (direction check) | `BlockAnalog`, 0..7; the 1.95 event has no direction, so any side reads it; a change of contents swaps to the identical twin block so comparators get a neighbour update | side check **open** |
| Break: contents dropped (Containers.dropContents), neighbours disconnect | BlockBroken for players; a scan every 2 s (within 24 blocks of a player, in the tick frame's dimension) drops the contents of a shelf whose block vanished (piston, explosion, command) | drop is up to 2 s late; no BlockRemoved event exists |
| Item draw per slot (ShelfRenderer: 0.25 scale at (slot - 1) * 0.3125, 0.25 towards the back wall, centred or on the floor) | **Not a block-entity render pass.** The game has no per-block renderer for a Lua block and the slots live on the server, so each stack is shown by the game's own ArmorStand (small, invisible, marker = no hit box, no gravity, stack in the hand, tagged `bp_shelf:x:y:z:slot`): saved with the chunk, tracked to every client by the game, drawn by its item layer (lib/shelf_display.lua, geometry table `M.HAND`). Reconciled every 10 s around players (Overworld) | transform **unverified on a console** |
| Stacks keep NBT (names, enchantments) | round 17: the tag moves through `lce.nbt` (`{player, slot}` get / merge), is kept as SNBT in block_data (<= 1200 bytes, larger refused), shown on the stand and merged onto the dropped item entity | same (console unverified) |
| Waterlogged shelves, align_items_to_bottom | align honoured from block_data `ab` (Java sets it from data only); waterlogging needs a second block (water) in the same cell, which 1.95 blocks cannot hold | waterlogging **open: engine** |
| Java sounds (shelf place / take / swap / activate) | wood step / pop / click stand in | **open** |

Found while testing: `trial_chamber.lua`'s BlockBroken removed the block_data of EVERY broken block (so chiseled bookshelf books were lost before their own handler ran); it now removes only a spawner's or vault's own entry. Also fixed: the copper golem spawn passed float coordinates to `lce.spawn_entity` (integer cells only) and took the status for the handle; it now spawns in the cell, teleports to the exact spot and uses the returned handle.
## Visual parity audit, round 10: mod particles (modules/particles195, lce:particle 1.0)

- **API** (`include/lce_particle.h`, Lua in `modules/script/lce_script.c`): `lce.register_particle_type{key, texture, preset = "electric_spark" | "falling_spore_blossom" |
  "spore_blossom_air" | "block_marker" | "custom", ...}` -> id (0x1000 + n; register in the same order on every side), `lce.particle_id(key)`, and
  `lce.spawn_particle(level, key, x, y, z[, dx, dy, dz[, count[, speed]]])` -> status (the server's particle packet; count 0 = one particle with the velocity
  (dx, dy, dz) * speed). Custom fields: `life` / `life_rand` / `life_mode`, `size` / `size_random` / `size_mode`, `gravity` / `gravity_mode`, `friction`, `physics`,
  `remove_on_ground`, `speed_up_blocked`, `emissive`, `velocity_scale`, `r g b alpha` (see the header). `texture` is a terrain texture key a block face also uses.
- **Engine side** (no `.text` write; every address byte-pinned, fail closed): ParticleType objects in the id map `0x142e1b8` (installed once stock id 0 exists), one
  8-byte provider (private 1-slot vtable) in the particle engine's provider map at each client tick for a new engine, and Particle objects that are the base class
  (ctor `0xcb2db0`) with a private copy of its 19-slot vtable (slot 0 / 1 / 2 class tag and destructors of a stock subclass, 5 tick, 7 render type 1 = terrain atlas
  sprite, 15 light). A picture that is not in the atlas yet makes no particle (never a missing-texture quad). `b195_sprite_for_texture` is the key -> sprite path.
- **Tests**: `modules/particles195/test.sh`: fake-image unit test (pins, fail-closed install, types, provider insertion per engine, create, tick, light), the pinned
  bytes / vtable / constants against the real image, and the **real** `Particle::tick 0xcb30e0` executed natively (age, lifetime, removal, gravity, move call, friction
  0.98, ground 0.7). The base constructor `0xcb2db0` is not run natively (it builds an Entity with a Level); its argument order is taken from its callers.
- **Backport**: `lib/mod_particles.lua` (electric_spark, falling_spore_blossom, spore_blossom_air, 16 light markers) and `particle_sprites.lua` (never-placed block that
  gives glow / drip_fall their atlas tiles). `lib/weathering.lua` (level event 3002: 3..5 sparks on each face), the spore blossom (1 falling spore + 14 air tries, on
  random ticks) and the light block marker (the light item's picture, 80 ticks, 0.5) use them and keep the old stock particle when `lce:particle` is absent.
  Audit rows `particle:*` compare the presets with the Java classes' constants (javap).
- **PS4 steps for the test agent**: (1) lightning rod or waxed / weathered copper: scrape a copper block with an axe: white-pink glow sparks fly out of the six faces for
  about 2-3 ticks (a flash), not firework stars; (2) place a spore blossom: slow green drops fall from it (they vanish on the ground) and faint green specks hang
  and sink in the air below within 10 blocks; (3) hold a light block (any level): a small picture of that light item appears at each light block within 4 blocks, for
  4 seconds; (4) the log shows no "particles195:" refusal; (5) join a server with the mod from a second console: the same particles show.

## Visual parity audit, round 11: axolotl blend, babies, hand-transform and chest findings

- **Axolotl** (`mods/backport/tools/gen_pose_clips.py`, `tools/java_anim_eval.py` symbolic mode): Java's `AdultAxolotlModel.setupAnim` is compiled with the four
  BinaryAnimator factors as Molang variables, one always-on clip `animation.axolotl.blend`; the five steady poses and a mixed-factor sample pass the audit.
  Engine side: the per-entity model state carries four blend factors (`lce.entity_model_param_id(id, 3..6, 0..255)` = `query.factor0..3`, `lib/model_state.lua`
  `M.factor`, synced like the state; `models195` slot + vars), and the Molang machine takes programs up to 255 ops / 24 stack (it was 48 / 8): the blend needs it.
  `axolotl.lua` ticks the four animators (10 ticks, IN_OUT_SINE; playing dead / in water / on ground / moving) and sends them; factor 0 (playing dead) has no source yet.
- **Baby rows**: the baby audit now reads the entity's baby layer in mod.json and compares its geometry with Java's `Baby*Model.createBodyLayer` (armadillo, axolotl, bee, fox,
  goat, hoglin and zoglin match; the snifflet is a mesh transform of the adult body layer with no class of its own, so only its presence is checked).
- **Hand transforms (mace), not patched**: the image has no display-transform data (no `thirdperson` / `handheld` strings). The third-person layer is `ItemInHandLayer`
  (RTTI `15ItemInHandLayer`, vtable `0x1336770`, render `0xbe7170`): after glPushMatrix it reads `Item+0x30` (`0xbe7243`, the hand-equipped byte) and, when set, calls the
  GL-state wrappers translate (0, 0.75, 0) and scale (0.5, 0.5, 0.5) (`0xbe6fb0` / `0xbe6ff0`, RenderManager slots +0x30 / +0x40). First person is the ItemInHandRenderer
  cluster `0xc36000..0xc38600` (about 30 translate / scale calls). A per-item override needs a `.text` detour at `0xbe7243` (and the first-person sites) that tests the
  item pointer; the values to apply cannot be checked without the console, so nothing was patched. Open.
- **Copper chest / golem statue**: Java draws the chest with `CopperChestRenderer` (ChestModel with the opening lid over `entity/chest/copper*.png`) and the statue with
  `CopperGolemStatueRenderer`; the mod chest is the stock ChestBlock cube. A block model cannot animate the lid, and the stock chest renderer binds one texture, so Java's
  look needs a texture-bind hook (.text) or a mod renderer. The audit rows now say so.

## Blocks B round (2026-12-06): fluid layer, sturdiness, candles in water

| Item | Java | Here | Status |
|---|---|---|---|
| Waterlogging of mod blocks | `waterlogged` state on slabs, stairs, lanterns, candles, chains, ... | Retail 1.95 already has a two-layer cell (`LevelChunk::setBlockState` 0x40a520 keeps source water of the replaced cell in layer 2 when the new block's vt +0x158 is true, i.e. non-opaque). Mod blocks get that rule from their private vtable: shape / box / no-collision blocks are non-opaque and hold water by default. API 1.34 flags: `waterloggable` (hold even when `transparent`) and `no_fluid` (never hold, copies GlassBlock's slot). Backport passes these flags to the SDK. Copper grates, mangrove roots and big dripleaf (including the stem and all tilt states) override the dry transparent default. Lanterns, chains and candles explicitly keep source water. Slabs and stairs inherit the non-opaque default. | retail + local worlds: built, host-tested, **not run on a PS4**. Dedicated server: **open** (its Level has one layer: mod blocks replace water). |
| Reading / writing the layer | block state's fluid | `lce.world.get_fluid(x, y, z)` / `set_fluid(x, y, z, block, data)` (lce:world_access 1.13): LevelChunk vt +0xe8 (0x409f80) read, Level vt +0x160 with layer 1 write; water 8/9, lava 10/11, air. Server answers UNSUPPORTED. | retail only |
| Water puts out candles | `CandleBlock` WATERLOGGED => lit false | `candles.lua`: BlockNeighbor puts a lit candle out when the layer holds water; lighting is refused when wet. Server: no layer, so candles in water are removed with the water. | retail + local, not run on a PS4 |
| Waterlogged items (water-level drips, flow around) | fluid ticks the waterlogged block | the stock layer logic ticks it; mod blocks rely on it | unverified |
| Face sturdiness for mod blocks | `isFaceSturdy` (collision covers the face) | `lce.block_info(key).solid_faces[variant + 1]` bit mask (0 down, 1 up, 2 N, 3 S, 4 W, 5 E): full cubes (glass too) all six, box and multi-box blocks by one box covering the face, non-colliding none; stairs, walls, fences, doors, signs report none (conservative). `lanterns.lua` and `candles.lua` use it for support instead of "any mod block is solid". | retail + local + server (same data) |
| Flaming arrows light candles; arrows put out candles | `Arrow` hit => `CandleBlock` | stock arrows report no block hit to mods: needs an Arrow::tick in-ground hook (mod_gate record + Unicorn test) | **open** |
| Bee nest drops nothing without Silk Touch, keeps bees | loot table `silk_touch` + `copy_state` / bees NBT | the SDK's `no_drop` flag already means "nothing, Silk Touch gives the block"; the honey-level blocks (`no_item`) have no item for Silk Touch's `getSilkTouchItem` (+0x350) to give, and the bees (entities195 records) are not stored in the item. Needs a per-block silk item mapping and an item-tag round trip. | **open** |
| Smithing table screen with template slot; stonecutter screen | 3-slot / recipe-list screens | the grid-craft path (netherite upgrade keeps enchantments) remains; a template slot needs template items (none registered) and a screen API that carries item tags (`lce.screen.set` takes item / aux / count only) | **open** |

## Round 17 (parity branch bp/parity-1206): audit and Swift Sneak

- **Audit finding, fixed:** the Density, Breach and Wind Burst enchantment declarations had been dropped from `mod.json` by a merge
  (`052d332e`), so the mace's enchantments did not exist. Restored; `tests/test_features_md.py` now fails if they go missing again.
- **Chiseled copper recipe, fixed:** only Java's two-cut-copper-slabs recipe remains (the old two-block recipe is removed).
- **Enchantments are not hidden by the master switch.** The SDK has no switch for enchantments (Creative lists every registered book), so an
  enchantment declared by a feature file (`enchantments = {...}`, registered through `lce.register_enchantment`) registers only at a boot where its
  feature is on, or was on at an earlier boot (global store mark `backport.ever.ench.<key>`). Master off since install: nothing registered, nothing
  written. Density / Breach / Wind Burst stay in `mod.json` because they apply to the mace only (`applies_to mace`), which is hidden while off.
- **Swift Sneak** (`wild/swift_sneak`): Java 26.3 `swift_sneak`: leggings, max level 3, weight 1, treasure, cost 25 + 25 per level above the first
  (maximum 75 + 25 per level above the first), speed `sneaking_speed` 0.3 + 0.15 per level (max 1.0) in place of 0.3.
  Ours: same registration; the speed is the `walk_speed` ability times (0.3 + 0.15 level) / 0.3 while sneaking, restored on release. Status:
  **unverified** on console (whether 1.95 reads `walk_speed` for a sneaking local player decides it); not multiplied by Java's sneaking FOV/camera
  rules; the ability is saved with the player, so a value left by a crash is detected (0.15 / 0.2 / 0.25) and reset on the next tick.
- **Still engine-bound from this agent's list** (no SDK hook exists; each needs the named engine item in FEATURES.md section 6): spyglass zoom and
  scoping overlay (a view-FOV write), bundle contents screen and tooltip (cursor writes in `InventoryClick`), recovery compass needle and echo
  shards (no ancient city), goat horn and music disc playback (record streams, E6), smithing templates and armour trims (E5 worn-armour layers and a
  smithing screen), crawling / swimming poses (player pose state), Soul Speed (speed attribute; the Swift Sneak ability trick would also cover it).
## Mobs round 2 (bp/mobs-1206): glow squid, tadpole, allay

- **Glow squid** (`caves_cliffs_1/glow_squid.lua`). Geometry is Java's SquidModel.createBodyLayer written by `tools/gen_squid_geo.py` (java_model_geo.py cannot run its
  tentacle loop), lowered 11.2 px for SquidRenderer's (0, 0.5, 0) and (0, -1.2, 0) translations instead of the stock 1.501 drop. The tentacle pulse is a clip
  (max(0, sin(0.15 t)) * 45 degrees) standing in for Squid.aiStep's tentacleMovement (speed rerolled randomly in Java). The skin is drawn again as an emissive
  const layer (GlowSquidRenderer light 15). Differences: no dark flash when hurt (darkTicksRemaining), no glow ink particles, no sign dyeing with the sac, no glow
  item frame, no baby squid, no natural spawn (Java: underground water below Y 30 in lush / dripstone caves: neither is in 1.95), squid sounds in public builds.
- **Tadpole** (`wild/tadpole.lua`). Java TadpoleModel and tail wave; grows up at 24000 ticks into a frog (the frog's attach picks the skin by biome); a slimeball
  gives 10% of the remaining time. The age is per running world (not saved). No frogspawn, no tadpole bucket, no flee-from-players, cod sounds.
- **Allay** (`wild/allay.lua`, `modules/entities195/allay195.inc`). Parrot class with the bee's flying move control, 0.35 x 0.6 box, 20 health, speed 0.1; the flying
  animation is compiled from AllayModel.setupAnim (wings, body lean, arms up with `query.factor0` while holding). It takes one item from a right click and follows
  the player (take it back with an empty hand; only the keys in `def.key_of` map back). Not done: collecting matching dropped items (no way to identify an
  item entity's item), note block liking, duplication with amethyst, dancing, spinning, root hover bob, cage spawns.

## Mobs round 3 (bp/mobs-1206): item query, allay collecting, frogspawn, cave spawns

- **Dropped-item query** (`lce:world_access` 1.12, retail and dedicated server): `item_entity_get` (item id, aux, count of an ItemEntity found with `nearby_entities`) and
  `item_entity_take` (the whole stack is taken and the entity removed). Lua: `lce.world.item_info(entity)`, `lce.world.item_take(entity)`. Host test: `test_player_world195.cpp`
  (null / foreign handles refused); the retail read goes through the same synched-data path as the item pickup event.
- **Allay collecting** (`wild/allay.lua`): the held item decides what it wants (same item and aux, 32 blocks / 16 vertically, speed 1.75, the stack is taken from within the box
  inflated by 1 / 0.5 / 1); collected items are kept as the count of its hand (1 + collected, so they are saved with the entity; cap 64 here, Java: the item's max stack), then
  it flies to the liked player at 2.25 and throws them (pop out at the allay, not thrown at the player) with a 60 tick pickup cooldown. Duplication: dancing (a playing
  jukebox within 3.46 blocks, found by reading the blocks every 20 ticks) + amethyst shard, 6000 tick cooldown (not saved), the copy holds nothing. Differences: no note block
  liking (a stock note block has no hook; needs a native hook on NoteBlockTile::triggerEvent), no dance / spin animation, dancing does not need the disc's start to have been
  heard within 16 blocks, the liked player / cooldowns are not saved (after a reload an allay holding an item likes the nearest player), the take-back drops the collected items.
- **Frogspawn** (`wild/frogspawn.lua`): block 1.5/16 tall, instant break, no drop, creative item, survives only on a water source (gone when it changes); hatches into 2-6
  tadpoles in the water below after a saved deadline of 3600..11999 ticks. Random ticks discover old blocks. **Frog breeding** (slimeball, love 600 ticks, two frogs within 8 blocks, 6000 tick cooldown, one pregnant, it lays on the nearest water
  source with air above within 8 blocks). Love and pregnancy are saved in entity tags. No heart particles or sounds. **Tadpole bucket**: water bucket on a tadpole / bucket on a
  block puts water and a tadpole; the bucket carries the age. **Tadpole age** is saved (tag `bp_tpage=<ticks>` on feeding, release and every 600 ticks).
- **Natural spawns** (`modules/entities195/cavespawn195.inc`, native canSpawn): glow squid weight 10, groups 4-6 in the squid's biomes at Y <= sea level - 33 in water (tall
  worlds: the Java caves below 0 qualify); no raw-brightness-0 test yet, and Java only spawns it in lush / dripstone caves (no such biomes in 1.95). Axolotl weight 10, groups
  4-6 in the cod's biomes on clay (Java: lush caves only; here clay on a lake / ocean floor also counts). Host test: `test_axolotl195.cpp` (stock slot pinned, build refused if it differs).


## Round 18 (parity)

- **Soul Speed** (`nether/soul_speed`): Java 26.3 `soul_speed.json`: boots, max level 3, weight 1, treasure, anvil cost 8, cost 10 + 10 per level above the first (max 25 + 10); on a
  block position change: the movement_speed add 0.0405 + 0.0105 per level above the first (x1.405 / x1.51 / x1.615 of the 0.1 base) and movement_efficiency +1, when not riding and either
  (active, not flying, over soul sand / soul soil or airborne) or (inactive, not flying, over a soul block); the boots lose 1 durability with chance 0.04 x level per block change on
  the ground over a soul block. Ours: the walk speed ability (`lib/walk_speed.lua`), the requirement term as a pure function; over soul sand the ability is scaled by the ratio of the
  two steady speeds (1.95's soul sand multiplies the motion by 0.4 before the 0.546 friction: 1.7216x). Differences: the soul particles and the soul_escape sound that tick every 5 ticks are
  missing; piglin bartering of soul speed boots; `block_below` is only readable for players in the host's level (a second player in another dimension gets no boost); the
  ability is the whole walking speed (a speed potion stacks, as the attribute does in Java).
- **Bundles** (`bundles_of_bravery/bundle`): the plain bundle and 16 dyed ones (the dyeing keeps the contents: a `CraftAssemble` copy of the tag). `BundleContents` rules from the jar:
  weight 1/maxStack, a nested bundle 1/16 + contents, the insert count is floor((1 - weight) / item weight), matching stacks merge and move to the front, `removeOne` takes the first stack;
  clicks as `BundleItem.overrideStackedOnOther` / `overrideOtherStackedOnMe` (PICKUP only). Differences: the selected-stack hover is missing, the tooltip is `Fullness: n/64` plus the item
  count (item names are not readable from the id), no fullness bar, no sounds, the world use drops everything at once, slots of a chest (not the player's inventory) are not reachable.
- **Recovery compass** (`wild/recovery_compass`) and **echo shard** (Creative only): Java's needle angle, 32 hidden needle items replaced in the inventory every 4 ticks; spins in other
  dimensions; the death is stored per player (`lce.store.player_set`). No smoothing, a dropped compass keeps its needle.
- **Goat horn** sounds: own synthesised motifs (the Java recordings are Mojang's); instrument chosen at the first use; no use animation, no screaming variants.
- **Engine items found**: `Inventory::getCarried` 0x380cd0 (window pinned and read from the ELF: the carried pair is Inventory +0x120 / +0x128), item max stack +0x18 / max damage +0x1c.
- **Not built (design only)**: spyglass FOV and use animation, crawl / swim poses, armour trims, music discs (see FEATURES.md "Resume: parity").

## Mobs round 4 (bp/mobs-1206): note block liking, saved mob state, dance, raw-brightness squid
- **Note block hook** (`lce:world_access` 1.14 (API 1.37) `note_plays`, Lua `lce.world.note_plays()`): the plugin's existing `NoteBlock::triggerEvent` wrapper (`plugin/noteblock195.h`, no second patch: it
  already runs for every note, Java redstone option on or off) calls the weak `lce_sdk_note_played(x, y, z, instrument, note)` (`events195/services_world195.cpp`, a 64 entry queue);
  the dedicated server's `NoteBlockTile::triggerEvent` calls `LceModHost::note_played` (`modhost.patch` hunk, `new/Minecraft.Client/LceModHost.cpp`). The queue is drained by the
  script (`lib/noteplays.lua`, once per game tick). Host test: `test_player_world195.cpp` (order, cap, refused null out); server TU compiled with `compile-modhost-tu.py`.
  Allay (`wild/allay.lua`): an allay that likes a player hears a note within 16 blocks, remembers the block for 600 ticks (`LIKED_NOTEBLOCK_COOLDOWN_TICKS`) and delivers its items there.
  Differences: Java's allay also needs the note block to be within the `hearNoteblock` path length / not occluded (here: straight distance only); a note block played by a mod instrument counts.
- **Saved state** (`lib/etags.lua`, entity Tags `name=value`): allay liked player (by name; a reload re-finds the player) and the pickup / duplication cooldowns (remaining ticks), frog love
  (remaining ticks) and pregnancy, tadpole age (`bp_tpage`; the old `backport:tpage` tag of round 3 is not read). **Tadpole bucket** keeps the age as the item's aux value (ticks lived, 0..24000)
  and the tadpole put back adopts it (`lib/tadpole_age.lua`; the spawn handle receives its tag immediately, with a 20-tick same-level proximity fallback if the host provides no handle).
- **Allay**: thrown items drop at the liked player's block (or the liked note block) instead of flying there (the 1.95 drop service has no velocity); the **dance** is Java's `isDancing`
  head sway compiled into `animation.allay.pose_dance` (model state 2, shown while a jukebox plays within 3.46 blocks); the duplication spin is not driven. On successful duplication both allays receive the 6000 tick cooldown when the host returns the new handle. The child is marked persistent. Duplication timers save remaining ticks every 100 ticks, so a reload can add up to five seconds.
- **Glow squid** natural spawn now also needs `Level::getRawBrightness(pos) == 0` (0x3f1a90 with a BlockPos from 0x7e010, the pair `Animal::canSpawn` 0x26a50 uses; audited in `tests/audit.py`).
  Java passes adjustedSkyDarken 0; the stock getter subtracts the night sky darkening, which differs only where sky light reaches, never at y <= sea level - 33 under water.
- **Piglin, piglin brute** (`nether/piglin.lua`, a zombie pigman underneath like the warden; Java models from `AdultPiglinModel` / `BabyPiglinModel`, limb swing + ear wiggle compiled by hand in `animations/piglin.animation.json`,
  own-drawn skins; Java's piglin / piglin_brute / piglin_baby pictures in private builds through `tools/import_java_art.py`, which did not map them before, so a private console build drew the flat stand-in;
  round 16: 4 wide right arm, 0.25 grown sleeves / pants, ears no longer rotated twice, sleeves / pants no longer swung twice, `held_item` anchor on the right arm for the golden sword / axe;
  `tests/test_piglin_look.py`, `tools/render_geo.py` renders a model with a skin): stats 16 / 50 health, speed 0.35, attack 5 / 7. Every 20 ticks: hostile on sight to survival / adventure players within 16 blocks unless they wear any golden armour piece (brute: always); a hit makes it hostile
  to whoever hit it; hunts the nearest adult hoglin within 8 blocks; a gold ingot on an adult piglin starts a 120 tick admire then drops one roll of `gameplay/piglin_bartering` (26.3 weights/counts; the Soul Speed book, dried ghast
  and spectral arrow have no 1.95 item and are left out, so the other weights are relatively likelier); outside the Nether it becomes a stock zombie pigman after 300 ticks. Natural spawn: Nether wastes, groups of 4, weight 15.
  Not exact: no crossbow (50% of Java piglins), no admire / dance / celebrate animations, no pickup of dropped gold, no anger for chest opening / gold mining, no group alert, barter loot drops at the piglin (Java throws toward
  the player), babies hit like adults, pigman sounds, no bastions (so no brute spawns); **zombified piglin** keeps the stock pigman model and name (a renamed model would need a stock-mob renderer swap); **strider** and warped fungus
  on a stick: see the strider section below (steering is exact).

## Java oracle pass (2026-12-13)

`tools/oracle/run_all.py` boots Java 26.3's own registries (`BlockRef.java`, Java 25, the 26.3 client jar, read only) and compares them with everything
Backport registers: 899 blocks (2838 entries with their named data values), 180 items, 482 crafting recipes, 22 smelting rows. 266 recipes have no Java
crafting recipe by design: the 9 netherite grid upgrades (Java uses a smithing table), the nautilus armour upgrade, and 256 bundle dye combinations (Java:
`crafting_dye`). It runs in `tests/run.sh` (skipped when the jar or Java 25 is missing). What it found and what changed:

| Item | Java 26.3 (from the jar) | Was | Now |
|---|---|---|---|
| Wool stairs and slabs fire odds | ignite 30, burn 60 | ignite 60, burn 30 | same |
| Shelves fire odds | ignite 30, burn 20 | ignite 20, burn 30 | same |
| Chiseled bookshelf | not flammable (0 / 0) | ignite 20, burn 30 | same |
| Dried ghast strength | 0 / 0 | 0.5 / 0.5 | same |
| Crafter | needs a stone pickaxe | any pickaxe | same |
| Vault light | inactive 6, active / unlocking / ejecting 12 | 0 inactive, 6 otherwise | same |
| Signs and hanging signs stack | 16 | 64 | same |
| Sweet and glow berries saturation | 0.4 (modifier 0.1 x 2 hunger x 2) | 1.6 (modifier given as 0.4) | same |
| Candle dyeing | plain candle + dye only | 240 extra recolour recipes | removed |
| Name tag | ` X` / `# ` | nugget above paper | same |
| Chiseled tuff / bricks | two slabs -> 1 | also two blocks -> 2 | extra recipes removed |
| Resin bricks | 4 resin bricks -> 1 | -> 4 | same |
| Soul torch | coal, stick, soul sand / soil from the top | coal, soul block, stick | same |
| Harness | 3 leather over glass, wool, glass (2 rows) | a third row of leather | same |
| Wolf armour | `X  ` / `XXX` / `X X` (6 scutes) | 7 scutes, `X X` / `XXX` / `X X` | same |
| Shelf and hanging sign recipes | stripped logs | plain logs ("1.95 has no stripped logs": it has `stripped_log_<wood>`) | same |

Differences left open on purpose (listed in `KNOWN` in the compare scripts, each with its reason): copper chests are a wood-material storage block (a 27-slot
block must be wood), so no stone-pickaxe tier; vault, trial spawner and reinforced deepslate take the default pickaxe (Java: no tool mines them faster); the
recovery compass stays at stack 1 (32 needle frames are 32 items); the brush has enchantability 1 (0 means "tier default" in the SDK); decorated pots can
only be crafted from one kind of sherd four times (Java: any mix of four bricks and sherds).

### Mobs against the Java 26.3 registry and loot tables (2026-12-13)

`tools/oracle/MobRef.java` reads every living entity type's default attributes from the game, `compare_mobs.py` compares our 30 mob registrations (health,
speed, attack, follow range, knockback resistance) and their death loot with the jar's `loot_table/entities`. All 30 now match except the listed open cases.
Found and fixed: bee follow range 16 (was 48), hoglin follow range 16 (was 32), piglin brute follow range 12 (was 16), creaking speed 0.4 (was 0.3),
copper golem loot is affected by Looting. **Stock loot leaked:** a mob with no `drops` keeps its base mob's loot (MODDING.md), so the bee dropped a parrot's
feathers, the piglins and the creaking a zombie pigman's loot, the tadpole a cod's (its `drops = {}` has no entries, so nothing replaced it), and the warden
dropped none of its sculk catalyst. They now say what Java says: nothing (a `0..0` entry replaces the stock loot) or, for the warden, one sculk catalyst.
Open (in `KNOWN`, with the reason): the bogged lacks the tipped poison arrow (it inherits the skeleton's arrows and bones); the nautilus shell (5% when a
player kills a nautilus) does not exist in 1.95; the breeze keeps attack damage 0 (Java 3.0, used only by its wind charges). Not covered: stats left to the base
mob (attack of bee, fox, frog, allay, goat, axolotl, hoglin, zoglin, nautilus, bogged), sizes, goals and behaviour.
Block loot: gilded blackstone drops only itself (Java: 2-5 nuggets with chance 10 / 14 / 25 / 100% by Fortune, else the block): open, the 1.95 `loot` entries
are independent rolls and cannot express "nuggets or else the block".

### Block drops against the Java 26.3 loot tables (2026-12-13)

`tools/oracle/compare_loot.py` evaluates the jar's `loot_table/blocks/*.json` as an expectation (alternatives, table_bonus by Fortune level, set_count,
ore_drops / uniform / binomial bonus, block-state conditions for slabs, petals, leaf litter and doors) at Fortune 0 to 3, with Silk Touch and with shears, and compares it
with what our block registers (`loot` entries with their `when` / `alt` conditions, `drop` + `drop_min` / `drop_max` with the `ore_drops` flag, `no_drop`, or the block
itself). 749 blocks match, 48 differ in ways listed in `KNOWN` of that file with their reasons, 86 are skipped (tables with a block state we do not model, `limit_count`,
the deepslate ores whose items need a data value, wall signs). **New in SDK API 1.39:** a `loot` entry can require Silk Touch or shears (read from the breaking tool with the
game's own enchantment lookup) and can be a Java `alternatives` branch; the stock Silk Touch path is off for a block that has such an entry, so a state block with no item
of its own drops its family's. **Fixed with it:** sculk sensors (all states, calibrated too), sculk catalyst, sculk shrieker, bee nest and chiseled bookshelf drop only with
Silk Touch; nether sprouts, hanging roots and small dripleaf drop only when sheared; bush, dry grass and pale hanging moss drop with shears or Silk Touch; weeping and
twisting vines drop with Silk Touch or shears, else 33 / 55 / 77 / 100 % by Fortune; gilded blackstone drops 2-5 nuggets (10 / 14.3 / 25 / 100 %) or else itself, itself with
Silk Touch; copper ore and nether gold ore apply Fortune's ore_drops. Leaves (all five woods and azalea) now use the entries for Java's exact table: Silk Touch or shears give the leaves, else the sapling by Fortune (azalea leaves name the
azalea and the flowering azalea, as a sapling feature needs its wood), sticks with neither; leaf decay (no tool) skips the Silk Touch and shears entries (lib/leafdecay.lua).
A trial spawner and a vault now drop nothing even with Silk Touch (new block flag `no_silk_touch`, API 1.39). The bee nest keeps its bees in the item through Lua glue (BlockBroken with Silk Touch removes the parked bees, `lce.nbt.merge` tags the dropped item entity a tick later, BlockPlace puts the bees and the honey level back): host-tested for the tag, **needs a console** for the drop-entity merge. **Needs a console:** Silk
Touch through the new entries on a state block (an active sculk sensor), the shears check on a plant, and that a placed spawner or vault can no longer be picked up in survival.

### Enchantments, effects, potions and brewing against the Java 26.3 data (2026-12-13)

`tools/oracle/compare_effects.py` reads `data/minecraft/enchantment/*.json`, the enchantment treasure tag, the attribute registry, `BuiltInRegistries.MOB_EFFECT` and `POTION`, and the
brewing recipes. Soul Speed and Swift Sneak (weight, max level, min / max cost with their steps, treasure, the speed adds, the 4 % boot damage, the sneaking speed default), the six
effects (colour, category), the three potions (effect, 3600 ticks, amplifier 0) and the three brewing mixes (stone, slime block, cobweb on an awkward potion) all equal Java. **Fixed:** the Trial
Omen colour was 0x16a5a5 (Java 0x16a6a6). Not compared: what the effects and enchantments do in play, the ominous bottle's Bad Omen, potion variants (long and strong forms do not exist).

### 1.14 walls (2026-12-13)

`vp_leftovers/walls_114`: the twelve walls 1.95 lacks (brick, stone brick, mossy stone brick, nether brick, red nether brick, sandstone, red sandstone, end stone brick, prismarine, granite,
diorite, andesite), each the game's WallBlock made of the stock block, with a 6-block recipe. The oracle compares their numbers, recipes and drops with Java: equal. The engine copies the stock
base block's hardness and blast resistance; stone's setExplodable(10) reads back as Java's 6, so the copy is right (an earlier note here saying 10 against 6 was wrong).

### Raw iron and raw gold from the stock ores (2026-12-13)

The stock iron and gold ores now drop raw iron and raw gold with Fortune's ore_drops, as Java's loot tables say (the oracle compares the rules with the jar: equal). It uses the SDK's
`lce:harvest_loot` extension, raised to 1.4 (`bonus`) and implemented on the retail backend by blocks195 (a private vtable for each stock block a rule names): see API-STATUS.md. Silk Touch still gives the ore. The
stock ore's own smelting still works. Limits: data value 0 outputs only; the rule needs the host to have the extension (a host without it keeps 1.95's drop); not yet seen on a console.

### Blast resistance was 40 % too low on every Backport block (2026-12-13)

The SDK's `resistance` is the game's `setExplodable` argument: stored x 3, read back / 5 (blocks195 0x92580 multiplies by 3; Java 1.8 and LCE use `explosionResistance / 5` in explosions), so stone is
10 in 1.95 and reads as Java's 6. Backport gave Java's modern value (6), which the game read as 3.6. `lib/registry.lua` now registers every non-wall, non-stairs block with the value x 5 / 3
(10 for 6), and the oracle compares the value x 3 / 5 with Java. Walls and stairs take their base block's number from the game, which was already right.

## Strider steering (2026-12-13, native java:strider)
- Striders follow warped fungus or warped fungus on a stick at speed 1.4 (goal priority 3, after breeding at priority 2). The pig base can still add its own goals.
- Java source: `Strider.getControllingPassenger` (saddled, first passenger a Player holding warped fungus on a stick in either hand), `tickRidden` (rotation from the rider: yRot, xRot * 0.5, head and body = yRot; `ItemBasedSteering.tickBoost`), `getRiddenInput` (0, 0, 1),
  `getRiddenSpeed` = movement speed * (suffocating 0.35 else 0.55) * `boostFactor` (1 + 1.15 * `Mth.sin(boostTime / total * pi)`, the 65536 entry sine table), `LivingEntity.getFlyingSpeed` (speed * 0.1 with a Player at the helm, else 0.02), `FoodOnAStickItem.use` (boost only while none runs, 1 durability, `hurtAndConvertOnBreak` to a fishing rod, nothing in creative),
  `ItemBasedSteering.boost` (140 + nextInt(841) ticks, boostTime counted in ticks).
- 1.95: the pig is steered by `Pig::travel` (0x52e780) and `Pig::canBeControlledByRider` (0x52d4c0), which already are Java's travelRidden in 4J's form (read from the image, pinned in tests/audit.py, proved with Unicorn in events195/tests/test_unicorn_pig_steer195.py); the pig counts its boost in wall-clock seconds and uses factor 1 + 2 sin and step height 1.0.
  The strider replaces exactly those two slots on its private vtable: same steps, Java's values (tick-counted boost, 1.15, 0.55 / 0.35, step height 0.6, flying speed read after setSpeed). Host test: entities195/tests/test_strider195.cpp (includes losing the saddle while ridden).
- Not exact: the stock step height of every other 1.95 mob stays 0.5; a remote client (not the host) does not run the private slots (custom mobs are local-only, entities195 STATUS "Client / server sync"); lce:entity_control is 1.1 on the dedicated server host, so the boost is retail-only for now.
- Console: untested (PC only).

## Baby wolf (2026-12-13, models195)
- When the feature is enabled, a wolf receives its saved or inherited skin on spawn. Periodic scans also recognize legacy `Wolf` names. The host does not identify breeding pairs, so the two closest confirmed adults within eight blocks stand in for parents.
- Java source: `BabyWolfModel.createBodyLayer` (ten parts: head with ears, body, four legs, tail with tail_r1; 32 x 32 picture), `WolfModel.setupAnim` / `setSittingPose` / `shakeOffWater` with the baby's overrides, `WolfRenderer` (baby model for `isBaby`), the pictures
  `wolf_baby`, `wolf_<skin>_baby`, `_tame_baby`, `_angry_baby`, `wolf_collar_baby`; `LivingEntity.getAgeScale` 0.5 for a baby (sitting offsets), the renderer scale 1.
- 1.95: the stock wolf draws a baby as the adult WolfModel at half size (young flag +0x30 of the model). The WolfModel vtable slots +0x20 (prepareMobModel, keeps the partial tick) and +0x10 (render) are replaced: a young wolf that the mod knows (a skin entry, so with the feature off nothing changes) is posed with
  `lm195_wolf_baby_pose` and drawn from a Model built with the stock geometry reader from Java's boxes; WolfRenderer::getTextureLocation answers the baby picture of the wolf's skin and the collar layer swaps in the baby collar. The stock getters give the body roll, head roll, angry and sitting states.
- Checked: `tests/data/wolf_baby_java.tsv` (Java's own BabyWolfModel.setupAnim for six states: walking, angry, sitting, shaking, head turn) is reproduced bit for bit by `lm195_wolf_baby_pose`; the stock slots and getters are pinned by `tests/test_wolf_baby_pins195.py`.
- Not exact: the adult wolf's own model is still the stock 1.95 one; a baby wolf takes no armour pass (Java's baby takes no wolf armour); babies from before the feature was switched on appear stock until the script gives them a skin (within a second); console untested.

## Camel husk rider control (2026-12-13, native java:camel_husk)
- Java source: `Mob.getControllingPassenger` (the first passenger when it is a Mob, the vehicle not NoAI), `Mob.getControlledVehicle`, `Mob.getNavigation` / `getMoveControl` (the controlled vehicle's), `Mob.updateControlFlags` (the vehicle's MOVE / JUMP goal flags off while a Mob controls it), `CamelHusk.removeWhenFarAway` (true), `CamelHusk.interact` (persistence), `CamelHusk.isMobControlled`.
- 1.95: the controls are plain virtual getters (vt +0xd10 0x487ba0, +0xd20 0x487bc0) and every goal asks them through the vtable, so a rider whose slots are replaced runs its goals on the camel husk. Pinned in tests/audit.py; behaviour in entities195/tests/test_camelhusk195.cpp (26 checks).
- Not exact: NoAI on the vehicle is not checked; the leash block (`canBeLeashed` false while mob controlled) and the rabbit foot feeding are not done; a husk reloaded riding a camel husk gets its controls back 40 ticks after it appears; the iron spear and SpearUseGoal are in the Spears section; console untested.

## Spears (Java 1.21.11 / 26.3: wooden, stone, copper, iron, golden, diamond, netherite; KineticWeapon; SpearUseGoal; the husk's iron spear) (2026-12-14, API 1.50)
- Java source: the seven items' default components (`KINETIC_WEAPON`, `ATTACK_RANGE`, `ATTACK_ANIMATION`, `USE_EFFECTS`, durability, enchantability, repair material) read from the 26.3 registry by `tools/oracle/SpearRef.java` and compared by `tests/test_spear_oracle.py`;
  `KineticWeapon.damageEntities` / `Condition.test` / `computeDamageUseDuration`; `ProjectileUtil.getHitEntitiesAlong` (AttackRange 2 .. 4.5 blocks, 2 .. 6.5 in creative, margin 0.125, lengthened by the forward movement); `LivingEntity.wasRecentlyStabbed` / `rememberStabbedEntity` (contact cooldown 10 ticks, remembered before the conditions are tested);
  `SpearUseGoal(mob, 1.0, 1.0, 10.0, 2.0)` at priority 2 in `Zombie.addBehaviourGoals`; `Husk.finalizeSpawn` (the same 10% roll that makes the camel husk jockey gives the husk the iron spear).
- Recipes are Java's (`  X` / ` # ` / `#  `: material, stick, stick; wooden planks, stone cobblestone, copper / iron / gold ingot, diamond; the netherite spear is the smithing upgrade of the diamond spear, here the shapeless craft of `lib/smithing.lua` like the other netherite tools). Pictures are Java's own `item/<m>_spear.png`; sounds are Java's own files (`item.spear.use` / `.hit` / `.attack` / `.lunge_1..3`, wood: `item.spear_wood.*`; `spear_*` in mod.json, private audio): the use sound plays once when a player starts using a spear (`Item.use` -> `KineticWeapon.makeSound`), the hit sound on each stab.
- 1.95: `LCE_ITEM_FLAG_SPEAR` (API 1.50) gives a sword-kind item the trident's use, spear use animation and 72000 tick hold; `lce:entity_control` 1.13 reads and starts / stops the using state of any living entity (the real `isUsingItem` flag and use-item fields), which is what the charge reads for players and what the husk's goal starts and stops.
  The charge runs every server tick for each player or goal-driven husk that is using a spear (`updates/mounts_of_mayhem/spears.lua`); the rules are `lib/spear_rules.lua`, tested with hand-worked numbers in `tests/test_spears.lua`.
- Open work, with the Java facts read from the 26.3 jar (2026-12-14): (1) the jab is `PiercingWeapon` (`dealsKnockback` true, `dismounts` false, sound `item.spear[_wood].attack`, hitSound `item.spear[_wood].hit`) with `minimum_attack_charge` 1.0 and the attack speed modifiers (base 4 + wooden -2.4615, stone .., iron -2.9474, netherite -3.1304) on the attack key; it needs a client attack-press hook in the 1.95 `Minecraft` input path (nothing in the SDK sees a swing that hits nothing) and a server stab along the AttackRange ray. (2) Lunge (`data/minecraft/enchantment/lunge.json`: max level 3, weight 5, cost 5 / 25 + 8 per level, slot hand, items `#minecraft:enchantable/lunge`) is the effect `post_piercing_attack` of that jab: 1 item damage, exhaustion 4 per level, impulse 0.458 x level along the look (x and z only), a lunge sound `item.spear.lunge_1..3` (imported as `spear_lunge_1..3`), only when not riding, not fall flying, not in water and (a survival player) food level 7 or more. (3) the in-hand picture: `items/<m>_spear.json` selects `item/<m>_spear_in_hand` (a 32 x 32 picture, parent `item/spear_in_hand`, firstperson / thirdperson display transforms rotation / translation / scale 1.36 x 1.36 x 0.68) for every display context except gui / ground / fixed / shelf; the 1.95 item renderer draws the 16 x 16 inventory picture and needs a per-item hand picture at full resolution.
- Not exact: the jab attack (Java's attack key with a spear) and the Lunge enchantment; the 32 x 32 `_in_hand` picture with its own display transforms and Java's arm animation (`SpearAnimations`; the held spear uses the 16 x 16 picture and the trident's pose); the hit sound is played at the attacker for everyone near (Java plays it locally for the attacking player only, `makeLocalHitSound`) and a husk's charge makes no use sound (Java: only `Item.use` does); entity boxes come from a size table for the stock mobs (0.6 x 1.8 for the rest) because there is no box read; the block test along the ray treats every non-air non-fluid block as solid (Java: the collider shape); the spear advancement; sprinting on foot while charging (Java's `UseEffects.canSprint`) needs a LocalPlayer patch; no Husk `HuskGroupData` spear for a husk that is not part of the jockey roll (Java gives none either); console untested.


## Music discs (Java 1.16 .. 26.2: pigstep, otherside, 5, relic, creator, creator music box, precipice, tears, lava chicken, bounce)

| Java 26.3 rule | Ours | Status |
|---|---|---|
| One item per disc, name "Music Disc", description line "Artist - Title" (`jukebox_song.minecraft.*` of `en_us.json`), stack 1 | `backport:music_disc_<name>` generic items built by items195 as the game's own `RecordItem` (API 1.44 `record_sound` / `record_name` / `record_analog`, ctor `0x5ac9a0`): the stock jukebox use, name overlay and tooltip run unchanged; the text is a strings195 id | same in what the player sees (host + Unicorn on the real ctor; console untested) |
| Picture | Java's `item/music_disc_<name>.png` (private import, `tools/java_icons.json`); an own drawn dark disc with a label colour stands in without it | same with the private art |
| Sound | Java's own Ogg (`private/sounds/record_<name>.ogg`, never committed), streamed and decoded while it plays (audio195, see its STATUS), jukebox volume 4.0, 64 block linear fade, panned (the jar's discs are mono) | same audio data; the mixing is Miles, not OpenAL; console untested |
| The song ends by itself after `length_in_seconds` and the jukebox stops (`JukeboxSongPlayer`) | the stream ends when the file has been played; the stock jukebox keeps its disc and never marks itself not playing | partly: audible end is the same, the jukebox state is stock |
| Comparator output 8..15 per disc | the stock jukebox derives the output from the item id; `record_analog` is stored in the descriptor only | **open** (needs the JukeboxBlock comparator hook) |
| Background music pauses while a disc plays | the stock engine's streaming flag is not set (it would pick stock track 0) | **open** |
| Where the discs come from: bastion chests (pigstep), dungeons (otherside), 9 disc fragments from ancient cities (5), archaeology (relic), trial vaults (creator, precipice, creator music box), loot / mobs for the 1.21.6+ discs, creepers killed by skeletons (the 12 old discs only) | Relic drops from rare trail archaeology, Precipice and Creator from vaults. Lava Chicken drops on a baby zombie riding a chicken after player damage within 100 ticks. The script uses pre-damage attribution and cannot see cancellation, wolf-owner credit or the mob loot rule. Other new sources remain open | partial |
| Disc fragment 5, Flurry (26.4: not in the 26.3 jar) | not built | **open** |

## Entity model clip drives (2026-12-14, PS4 P4-91: the camel husk drawn as fragments)

- The pose lines from the console (`entity_model_pose`, body y 43.8 against rest 4.0, legs 42 against 1.0) are exactly twice the sit pose (-19.9 / -20.6 px, rotation -90 degrees on the legs): `tools/lce_models.py compile_model` read the clip drives only from `animations: {"file", "clips"}`, but mod.json's `entity_models[]` entries (bee, goat, fox, frog, armadillo, sniffer, camel, nautilus, allay, parched, camel husk, strider, ...) carry `"clips"` beside `"animations"`, so every state clip compiled as `always` and all of sit_down, sit_pose, stand_up and dash played at once. Fixed in the compiler (beside-clips are used; a layer that inherits the animations inherits the clips); the compiled blob of the camel husk is checked against `lm195_animate` (state 0 = rest pose for the body and the four legs, state 2 = Java's CAMEL_SIT_POSE once). **Every model listed above changes with this fix** (their state clips now play only in their state).
- Java's camel idle (`Camel.setupAnimationStates`): the 4 s idle clip is applied always (additive), restarted every `80 + nextInt(40)` ticks; it is not weighted by the walk speed and does not stay on its last key for ever. New clip drive `idle_restart` (LCEA drive 20, `LM195_DRIVE_RESTART`, per-entity timer from a per-entity generator, Java's own is unseeded): camel and camel husk use it. Not exact: the restart lengths come from our generator, not Java's.

## Decorated pot and pottery sherds: Java 26.3 pass (branch backport/sherds)

Read from the 26.3 jar's own classes (`DecoratedPotBlock`, `DecoratedPotBlockEntity`, `DecoratedPotRenderer`, `ModelPart$Cube`), loot table, recipes and tags. Supersedes the pot rows of rounds 14, 15, 16 and 17 where they differ.

| Java 26.3 rule | Ours | Status |
|---|---|---|
| 23 sherd items (the 20 of 1.20 plus flow, guster, scrape), Java's item pictures | `pottery_sherds`, pictures from the jar (`item/<name>_pottery_sherd`) | same |
| Archaeology loot (desert well, desert pyramid, cold / warm ocean ruin, trail ruins rare) lists the sherds with the jar's weights | `archaeology.lua`; `tools/oracle/compare_loot.py` compares them with the jar | same. Flow, guster and scrape are in no loot table of the jar |
| Recipe `decorated_pot_simple`: four bricks in a diamond | 24 shaped recipes (four of one ingredient) | same |
| Recipe `crafting_decorated_pot`: back = top, left, right, front = bottom of the diamond, any brick / sherd (`#decorated_pot_ingredients`) in any mix | engine matcher `LCE_RECIPE_FLAG_MIX`; the result carries the string tag `faces` = "front,back,left,right" | same |
| The placed pot faces the placer (`getHorizontalDirection`); the renderer puts the front on the side toward the placer, back opposite, left / right on the placer's own sides | placing a tagged item turns the four sides by the placer's yaw (`Direction.fromYRot`); breaking returns them in the item's order (the facing is kept in block_data) | same for the four patterns |
| Breaking (`playerWillDestroy` + loot): a sword, axe, pickaxe, shovel, hoe, trident or mace without Silk Touch cracks the pot and it drops its four bricks / sherds (the `sherds` dynamic drop); otherwise the pot item with its sherds; creative drops nothing; the contents always fall out | the stock drop gives the pot item with its pattern for every break (explosion, piston, water, player); for a player break BlockBroken reads the held tool and Silk Touch (`lib/loot.lua held`) and, when a tool cracks the pot, cancels the stock drop with `lce.container.suppress_drops` (world_access 1.16, API 1.64: the next drop count of that block id is 0, cleared by the next tick / BlockBroken) and drops the sherds. The mixed pot (no item of its own) is `no_drop` and drops its tagged item in the script | same for player breaks; non-player breaks keep the stock pot drop. **A mixed pot destroyed without a player drops nothing** |
| An impact projectile (arrows, snowball, egg, fireball, small fireball, dragon fireball, wither skull, trident, firework rocket, wind charge) cracks and destroys it | the entity's class code (`Entity::getType`, read from the 1.95 classes: arrows 0x8a02xxxx, Snowball 0x8a200001, ThrownEgg 0x8a200002, ThrownTrident 0x8a200006, fireballs / skulls 0x8a40xxxx, firework rocket 0x88000005) while it is in the pot's cell (`BlockEntityInside`), and mod projectiles (the wind charges, `ProjectileHit`) | same; **only the arrow case was ever seen in the cell on a console: the others are untested** |
| Insert: the held item goes in one at a time when the pot is empty or holds the same item (same damage and components) with room, up to the item's own stack size (`ItemStack.getMaxStackSize`); the sound is `decorated_pot.insert` at pitch 0.7 + 0.5 * fill, volume 0.9 | the stack size is read from the held slot (`max_stack`) and kept in block_data; same item + same damage + same tag (the SNBT of the stack's tag, up to 1024 bytes; a bigger tag is refused) and it is given back with `lce.container.drop_nbt` (world_access 1.17: the fresh stack takes the tag through the lce:nbt item path); the insert sound is Java's, 4 files, pitch in 6 fixed steps (0.7 .. 1.2) | pitch quantised (the copper-age helper adds a pitch argument to `play_sound`: switch then); NBT drop-back **untested on a console** |
| Any other click (a different item, a full pot, an empty hand) plays `decorated_pot.insert_fail` (volume 0.9, 5 files) and wobbles the pot | the sound plays, the click is used up | wobble **open** |
| Comparator: `1 + floor(14 * count / the item's stack size)` | same (the stack size of the stored item, not a fixed 64) | same |
| Shatter sound when cracked (and not the break sound) | Java's `decorated_pot.shatter` (5 files) on top of the stock break sound | **open: SDK need 4** (the block's sound type takes stock sound names only, one volume for all five events) |
| Neck, rim, top plane pictures | the exact pixel regions of `decorated_pot_base.png` (`ModelPart$Cube` layout, the pi turn about X applied), packed 1:1 into the tiles `pot_clay`, `pot_neck`, `pot_rim`; the plane at (1,1) of its tile so the model's 14 x 14 uv is exact | same, except the neck's one differing side picture is fixed to a facing of north (it does not turn with the pot) |
| Sneak + right-click a side with a sherd swaps that side (not Java) | **removed** (mixed sides now come only from crafting, as in Java) | same |
| Wobble animation (`DecoratedPotBlockEntity.wobble`: 7 ticks after an insert, 10 after the fail click; numbers in NOTES-sherds.md) | not possible: block models cannot be animated per position | **open: SDK need 1** |
| Hopper / dropper insertion and extraction (`ContainerSingleItem`, one slot) | the pot is a one-slot container block (`storage_slots` 1, API 1.69): its stack lives in the block entity (saved with the chunk, hoppers / droppers / comparators use it, the game drops it when the pot goes; the stack size and the mixed pot's sides stay in block_data); a stack an older build kept in block_data moves into the entity on first use | same; **untested on a console** (hopper checks in NOTES-sherds.md) |
| `dust_plume` particles (7, at y + 1.2) on insert | lce:particle preset `dust_plume` (API 1.69; Java's 8 frames, decay, ramp), 7 puffs per insert | same; **untested on a console** |
| Waterlogging, `cracked` blockstate | waterlogging per the engine's rule; cracked is not a state (the pot is destroyed in the same tick) | same visible behaviour |
- The camel and camel husk now limit their base head turn as in Java 26.3 `CamelModel.applyHeadRotation` (pitch −25° to 45°, yaw ±30°). The look is applied to the head before adding pose offsets. The model inputs lack the remaining jump cooldown, so the extra pitch during cooldown is still missing. The baby camel inherits the look limits and still uses the adult movement clips.

## Lantern block light

The stock 1.95 lantern (block 349) emits level 15. Backport registers the soul lantern at level 10 for both standing and hanging models. The retail BlockState light getter routes both to the same Block emission field. An optional Unicorn host fixture, `modules/blocks195/tests/test_unicorn_lantern_light195.py`, runs the retail flood and chunk light reads against the Backport registry. It covers both variants, immediate and two-block samples, a loaded chunk boundary, restored fixture light data, and light removal. The fixture supplies block lookup and storage. Console rendering and the retail world-save decoder remain unverified.

The light probe logs placement and removal for both stock and Backport lanterns, including the saved block light left after removal.

## Lantern and chain drops

Java 26.3 marks chains as requiring the right tool and lists both chains and lanterns in the pickaxe tag without a stone tier requirement. Backport keeps the native metal mining path with any pickaxe. Survival players breaking soul and copper lanterns with an empty hand also get the base item once removal succeeds. Losing support drops the lantern only after the block is removed. Unknown support reads leave it in place.

The empty-hand supplement needs paired BlockBreak and BlockBroken events. It does not cover a non-pickaxe item in the selected slot, and the metal material still determines mining speed. Stock lanterns use the original game rules. These changes have host coverage only.

## Amethyst vibration resonance

Java 26.3's `SculkSensorBlock.tryResonateVibration` checks all six face neighbors on activation. The jar's `vibration_resonators` tag contains only amethyst blocks. Both Backport sensor types now emit `resonate_1` through `resonate_15` from each adjacent amethyst block's center, preserving the source and frequency. The existing vibration bus applies travel time, wool occlusion and calibrated input to each relay.

The vibration bus follows Java's selector: the closest event on the first eligible tick wins, with higher frequency breaking equal-distance ties. It advances one in-flight vibration per listener and uses the source block's distance for redstone strength. Wool blocks a vibration only if all six offset center-to-center voxel rays meet it. Delivery waits for all nine neighboring chunks when the host reports load state. The SDK exposes loaded chunks, while Java also tests whether those chunks tick. Event hooks and the shared server tick approximate Java's per-block-entity tick order.

Each resonating block plays one of Java's four private samples using the 15 pitches from `SculkSensorBlock.RESONANCE_PITCH_BEND`, rounded to the sound descriptor's thousandth. The stock sound service controls playback range and mixing. Java's sound asset declares a 48-block attenuation distance, and the 1.95 service passes a fixed 16-block range. Console verification remains open.

The host test covers both sensor types, a receiver outside the original event's range, calibrated filtering, candidate order and ties, travel time versus power distance, blocked and grazing rays, chunk readiness, older snapshots, and the sound keys chosen at each resonator.

## Sulfur cube (Java 26.2 / 26.3, chaos_cubed/sulfur_cube.lua, 2026-12-19)

Source of truth: `SulfurCube`, `AbstractCubeMob`, `SulfurCubeArchetype(s)`, `LivingEntity.travelInAir`, `Entity.restituteMovementAfterCollisions`, the twelve `data/minecraft/sulfur_cube_archetype/*.json`, the item tags `sulfur_cube_archetype/*`, `sulfur_cube_swallowable`, `sulfur_cube_food`, damage tag `sulfur_cube_with_block_immune_to`, `SulfurCubeRenderer` / `SulfurCubeModel` / `SmallSulfurCubeModel` and the sounds of the asset index (all from the 26.3 jar).
Exact (host-tested; `tests/test_sulfur_cube.lua` 445 checks, `tests/test_sulfur_cube_oracle.py` runs the game's own private methods on 289 cases: the three knockback steps, `computeModifiedFriction`, the real `AttributeInstance` values of all 12 archetypes, the short fuse bounds, the swell / flash): sizes (adult 2: box 0.98, 8 health, speed 0.4; baby 1: 0.49, 4 health, 0.3; 24000 ticks to grow; slime balls speed it up by `getSpeedUpSecondsWhenFeeding`), the 12 archetypes (attribute modifiers with the attributes' clamps, buoyant, TNT 120-tick fuse / power 3 / no fire, magma block contact damage 1, knockback modifiers, hit / push sounds with threshold and cooldown), 333 of the 339 Java items of the tags mapped to 1.95 / Backport items (`tools/gen_sulfur_cube.py`; the six unmapped are the stripped *_wood items, which 1.95 does not have), `SulfurCube.knockback` and `playerPush` formulas, `primeTime` / `tickFuse` / redstone priming, shear, swallow / swap, bucket pick-up and release, the split into two babies (none when primed), the hop (jump delay 10..29, random direction every 40..99 ticks, Java's first-tick push), the squish (`AbstractCubeMob.tick`, `applySizeAndSquish`; sent to the model as factor 0 = ss + 0.5), the model boxes and where `SulfurCubeRenderer.scale` puts them, pictures (outer and inner composed into one picture by `import_java_art.py`), 107 sound files (hurt, death, jump, squish, bounce, absorb, eject, bucket, 12 x hit / push, small-cube hurt / death / eat / jump / squish).
Open, each with the work it needs: (1) the base is the **pig class** (`java:` behaviour: none): box 0.9 / 0.45 instead of 0.98 / 0.49, stock panic / tempt goals run under speed 0, no cube class exists in 1.95. A native `java:sulfur_cube` on the slime class (slots `remove` +0x88, `isDealsDamage` +0xec8, `setSize` +0xeb8 and the peaceful removal in `Slime::tick`) would give the exact box and the size sync; it needs RE pins and a host test like `entities195/tests/test_parched195.cpp`. (2) No natural spawn: Java spawns it only in the sulfur caves biome (weight 100, groups 2..4), which is not in the game; the spawn rule is in this file's header, add it with the biome. (3) The picture of the block inside is one picture (Java draws the block's own model): per-block inner pictures need entity-model variants (limit 255, 333 items), then `lce.entity.set_variant` from `set_item`. (4) Movement physics are Java's formulas applied on top of the engine's tick (script correction from the motion before / after, collisions inferred from the position change; friction by the block below is the 0.6 default, slime / ice / blue ice friction and the block bounce table `Block.bounceRestitution` (slime 1.0, beds / shelf mushroom 0.75) are not read): not oracle-checked because `Entity.move` needs a level; console-untested. (5) Items lying on the ground are not walked to or picked up (needs item entities in `lce.world.nearby`); right click / hold the item out works. (6) No fuse swell and flash (model state clip), no yaw snap to 90 degrees with a block inside, no dispenser equip, no leash, no `sulfur_cube_goo` particle, the spawn egg has the pig's colours (egg colours are an engine enum), no baby / adult hurt sound difference (one sound set per entity), no 0.999 downscale, Java's bounce sound (`SULFUR_CUBE_BOUNCE`) while it holds a block is not played on landing. (7) `PotentSulfur`, sulfur spikes and the sulfur caves biome are other features.

## Zombie horseman (Java 1.21.11 / 26.3, mounts_of_mayhem/zombie_horseman.lua, 2026-12-19)

Source: `ZombieHorse.finalizeSpawn` (NATURAL spawn only: a zombie with an iron spear in the main hand rides it) and the biome files (`zombie_horse` in the monster list, weight 5, group 1, of plains, sunflower plains, snowy plains, savanna, savanna plateau, windswept savanna). Exact (host-tested, `tests/test_zombie_horseman.lua`): the six biomes (1.95 names plains, sunflower_plains, ice_plains, savanna, savanna_plateau, savanna_mutated, savanna_plateau_mutated), monster category, weight 5, group 1, the loot (rotten flesh 2..3 + Looting; compared with Java's table by `tools/oracle/run_all.py`), stats of the stock zombie horse (health / speed oracle: 0 differ), the zombie, its iron spear (`backport:iron_spear`, only while spears.lua is on, and its SpearUseGoal), one roll per horse (saved as an entity tag). The natural spawn is a clone type `backport:zombie_horse` (the egg of the stock zombie horse still makes an empty horse, as Java's egg does). Open: no console test; the zombie's baby roll / random equipment come from the game's own spawn path (Java's `Zombie.finalizeSpawn` runs with the same defaults); the clone competes in the monster list as one more monster entry (1.95 lists no zombie horse itself); the rider does not steer (Java neither: not saddled and not tamed).

## Zombified piglin's new model (Java 1.16 / 26.3, nether/zombified_piglin.lua, 2026-12-19)

Source: `ZombifiedPiglinRenderer`, `AdultZombifiedPiglinModel` / `BabyZombifiedPiglinModel` (the piglin body layers, ear angle 30 / 5 degrees), `ZombifiedPiglinModel.setupAttackAnimation` (`AnimationUtils.animateZombieArms`), `HumanoidModel.setupAnim` (arm bob), the pictures `entity/piglin/zombified_piglin[_baby].png` and `data/minecraft/loot_table/entities/zombified_piglin.json`. Exact (host-tested, `tests/test_zombified_piglin.lua`; the mob oracle compares health 20 / speed 0.23 / attack 5 / loot: 0 differ): the geometry (the piglin's, copied as models/zombified_piglin.geo.json with its own identifier; the baby layer is piglin_baby), the pictures (private import; a green stand-in is drawn otherwise), the arm pose (animations/zombified_piglin.animation.json: x = -80 - 40 x aggressive degrees + (1.2 sin(swing x pi) - 0.4 sin((1 - (1 - swing)^2) x pi)) x 57.2958, y = +-(0.1 - 0.6 sin(swing x pi)), the bob 0.05 cos(0.09 t) + 0.05 on z and 0.05 sin(0.067 t) on x, signs for the right / left arm and the Java -> Bedrock axis flips), the ears (the piglin's ear animation, bind angle from the geometry), the stats and the name. The 1.95 pigman stays in the game; every stock `zombie_pigman` that spawns or loads is replaced two ticks later by the clone `backport:zombified_piglin` (position, age, held item kept; the egg of the stock pigman works the same way). Open: the replacement drops the anger / health the stock mob had (a fresh pigman has neither; a reloaded angry one calms down once), the gold ingot chance is 3 % (Java 2.5 % + looting 1 % per level: `lce_drop.chance_percent` is whole percents), babies with a sword use the raised pose (Java lowers it), the stock pigman's armour pieces do not render on the clone, not run on a console (check the arms and the baby model).

### Sulfur cube on the slime class (2026-12-19, native java:sulfur_cube; replaces open items 1, 4 (hop) and part of 6 above)
The cube is now a clone of the 1.95 slime with the native behaviour `java:sulfur_cube` (modules/entities195/sulfurcube195.inc, host test `entities195/tests/test_sulfurcube195.cpp` 23 checks, image pins `tests/test_sulfurcube_pins195.py`, all pins read from the real 1.95 image): the private vtable replaces `remove` (+0x88: the generic Entity remove, no split into stock slimes; the script spawns Java's two babies), `setSize(float, float)` (+0x98: the stock 0.6 x size request becomes 0.49 x size, so 0.98 / 0.49 on the server and the client), `tick` (+0xa8: Slime::tick's Peaceful removal is undone for a living cube), `jump` (+0xb30: skipped while the movement speed is 0, Java's setSpeed(0) with a block), `isDealsDamage` (+0xef8: false), `setTarget` (+0xd38: no-op, the cube has no targeting goals), `isBaby` (+0x8b0: size 1, so the model's baby layer shows). The hop (random direction, jump delay, move control) is the game's own slime AI; the script no longer hops. No API minor (the behaviour is selected by name; LCE_MOD_API_MINOR stays 61). Still open: the stock slime's attack / look-at-player goals run but cannot hurt or target; particles are the slime's; the stock slime hop is the 1.95 SlimeMoveControl, not Java's AbstractCubeMob.CubeMobMoveControl (same delays 10..29, direction every 40..99 ticks only when verified on a console).

### Zombified piglin follow-up (2026-12-19)
Done (host-tested, `tests/test_zombified_piglin.lua` 13 checks): the replacement now carries the stock pigman's health, anger time (NBT `Anger`), target, baby flag (`IsBaby`) and held item; the gold ingot is rolled by the script with Java's exact chance (killed by a player, 2.5 %, Looting I 3.5 %, +1 % per further level; the drop list keeps rotten flesh and the nugget); a baby with a weapon lowers its arms (model factor 2, `AnimationUtils.animateZombieArms` raiseArms = !isBaby || empty hand). Still open: ARMOUR on the clone. The custom entity model has no armour layer (models195 draws a bare MobRenderer); Java armour on a humanoid needs a models195 mode that builds the base mob's own stock humanoid renderer (with its armour layers) and swaps only the main Model, as the SKIN mode does for the slime (`build_skin`, ctor 0xd29ee0): the zombie pigman renderer's ctor and its armour-model fields have to be pinned first. Worn armour is also not copied to the clone.

## Warm / cold cows, pigs, chickens and blue / brown eggs (Java 1.21.5 / 26.3, spring_to_life/farm_variants.lua, 2026-12-19)
Source: `data/minecraft/{cow,pig,chicken}_variant/*.json`, tags `worldgen/biome/spawns_{cold,warm}_variant_farm_animals`, `ColdCowModel` / `WarmCowModel` / `BabyCowModel`, `PigModel` / `ColdPigModel` / `BabyPigModel`, `AdultChickenModel` / `ColdChickenModel` / `BabyChickenModel`, `loot_table/gameplay/chicken_lay.json`, `ThrownEgg.onHit`, `Chicken.aiStep` (`tools/gen_farm_variants.py`; `tools/java_model_geo.py` gained root-aware part replacement so it reads PigModel's two-method mesh; the pig adult boxes are spelled out in the generator from the decompiled class). Exact (host-tested, `tests/test_farm_variants.lua` 26 checks): the biome sets (the two tags expanded, 1.95 biomes answer through `lce.biome_info` Java keys), the models and the 12 pictures (private import; drawn stand-ins otherwise), the walk (QuadrupedModel legs / head), the egg of each variant (warm brown, cold blue), egg timer 6000 + nextInt(6000) not as a baby, thrown egg hatch 1 in 8, four chicks 1 in 32, baby chicks of the egg's variant, egg stack 16 and throw. Each variant is a clone type of the stock mob; stock animals that spawn or load in a cold / warm biome are replaced two ticks later (health, age, saddle kept). Open: a stock egg that hatches in a cold / warm biome gives that biome's variant (Java: temperate), the chicken's wing flap is static (the engine gives no flap state), the egg timer is not saved, a leash / custom name / armour of a replaced animal is lost, babies are chosen by biome not by parents, ThrownEgg's hurt(0) knockback is the stock projectile's, the 1.95 models that Java gave new baby models (temperate cow / pig / chicken) are not touched, console-untested.

### Farm variants follow-up (2026-12-19)
Done (`tests/test_farm_variants.lua` 32 checks): a replaced animal keeps its custom name (and visibility) and a fence-knot leash (NBT Leash X/Y/Z) besides health, age, saddle; the chicken's egg timer is saved with the chicken (entity tag `egg_t`, every 200 ticks) and read back after a reload; a baby takes the variant of one of its two nearest grown parents at random (Chicken / Cow / Pig.getBreedOffspring: `nextBoolean ? this : partner`; temperate when the pick is temperate); a stock egg's chick stays temperate (a stock chick appearing within 6 ticks and 2 blocks of a stock egg hit is left alone); the chicken wings flap exactly as `Chicken.aiStep` / `ChickenModel.setupAnim` ((sin(flap) + 1) x flapSpeed, flap state stepped by the script, sent as model factor 0, wing clip in animations/farm_chicken.animation.json). Still open: a leash held by a mob or player is saved by UUID and cannot be read (lost); cows, pigs and chickens carry no armour in Java (nothing to copy); the flap is stepped per server tick without Java's partial-tick lerp; the parents are found by distance (no love-mode state is readable).

### Sulfur cube follow-up: item pickup and the move control (2026-12-19)
Done (host-tested, `tests/test_sulfur_cube.lua` 445 checks): a free adult (not a baby, not within 100 ticks of a shear) looks every 5 ticks for dropped swallowable items within 8 blocks (SulfurCubeSearchForItemsGoal radius; the item's id / damage / count / pickup delay are read from its NBT `Item/id`, `Item/Damage`, `Item/Count`, `PickupDelay`), walks to the nearest with `lce.entity.move_to` and takes ONE item from the stack when it touches it (Mob pickup box, 1 block grown horizontally), setting speed 0 and the absorb sound. Not verified in the game: whether `lce.world.nearby` reports item entities with the key `minecraft:item` (the script also accepts `item`) and whether `lce.entity.move_to` steers a slime; if either is wrong the cube still takes items it is next to by right click. The move control: the 1.95 slime's goals (random direction every 40..99 ticks, jump delay `nextInt(20) + 10` read at 0x630800, a third of that when it has a target) are the code Java's AbstractCubeMob.CubeMobMoveControl / CubeMobRandomDirectionGoal / CubeMobKeepOnJumpingGoal were renamed from, so the native behaviour keeps the slime's own; the target is never set, so the aggressive third never applies (Java: the same, `isAggressive` is only set by the search / tempt goals toward an item or player: the item search above does not shorten the delay yet). Not changed: the water float goal (80 % jump chance, speed 1.2) is the slime's own, which is the same rule.
