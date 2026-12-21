# Waterlogging, water plants and particle ids: where things stand

Written after round 7 of the blocks work. Nothing here was run on a console.

## Particles (verified from the image)

* One static initialiser (text `0x585000..0x587000`) builds every `ParticleType` (a `0x38`-byte object: a name string, the id at
  `+0x28`, flags at `+0x2c`, `+0x30`), stores its pointer in a bss global (`0x142dfe8..0x142e1b0`) and `0x525e30` inserts the
  globals into the id -> type map at `0x142e1b8`. `mods/backport/tools/particle_table.py` reads the ids and the name string
  constants out of an `objdump` of that range; `scripts/lib/particles.lua` is the table (names marked partial where the string
  reader cut them). The ids are NOT the 4J source's enum order: bubble 0, smoke 1, note 2, netherportal 3, endportal 4, explode 5,
  flame 6, lava 7, footstep 8, splash 9, largesmoke 10, reddust 11, snowballpoof 12, snowshovel 13, slime 14, heart 15, suspended 16,
  depthsuspend 17, crit 18, hugeexplosion 19, largeexplode 20, townaura 21, spell 22, witchMagic 23, mobSpell 24, mobSpellAmbient 25,
  dripWater 27, dripLava 28, ender 30, angryVillager 31, happyVillager 32, fireworksSpark 33, wake 34, magicCrit 35, instantSpell 36,
  cloud 37, barrier 38, dragonbreath 44 (and later ones for 1.13 particles: blockdust 40, droplet 41, endRod 45, sweepAttack 47,
  totem 49, spit 51, bubble_pop 52, current_down 53, conduit 54).
* `lib/weathering.lua`'s `SPARK_PARTICLE = 3` is netherportal, not a spark: fireworksSpark is 33.

## Aquatic blocks are stock

The image already has kelp, sea grass, coral blocks, coral, coral fans (and dead ones), dried kelp blocks, sea pickles, turtle eggs and
bubble columns (`KelpBlock`, `SeaGrass`, `CoralBlock`, `CoralFan`, `SeaPickle`, items 1026-1039 and the `waterlogged` state name appear in
`vanilla_195.json` and the string table). `FEATURES.md` was wrong to list them as missing: nothing to add. Waterlogging of *mod* blocks
(a slab or fence of ours holding water) is a different matter: stock blocks carry their own `waterlogged` state, a mod block does not,
and putting such a block into water still replaces the water, as before 1.13.
