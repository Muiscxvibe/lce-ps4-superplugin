-- 1.95 ParticleType ids, read from the image: one static initialiser (0x585000..0x587000) builds each ParticleType object (name
-- string, the id at +0x28), stores the pointer in a bss global (0x142dfe8..0x142e1b0) and another function (0x525e30) inserts the
-- globals into the id -> type map at 0x142e1b8. The names below were read from the string constants of that initialiser (some
-- pieces are partial: those entries are marked `partial`); the ids are the immediates. They differ from the 4J source enum order.
-- `lce.spawn_particles(level, id, x, y, z, count, dx, dy, dz, speed)` takes these ids.
local P = {
  bubble = 0, smoke = 1, note = 2, netherportal = 3, endportal = 4, explode = 5, flame = 6, lava = 7, footstep = 8, splash = 9,
  largesmoke = 10, reddust = 11, snowballpoof = 12, snowshovel = 13, slime = 14, heart = 15, suspended = 16, depthsuspend = 17,
  crit = 18, hugeexplosion = 19, largeexplode = 20, townaura = 21, spell = 22, witchMagic = 23, mobSpell = 24, mobSpellAmbient = 25,
  dripWater = 27, dripLava = 28, ender = 30, angryVillager = 31, happyVillager = 32, fireworksSpark = 33, wake = 34, magicCrit = 35,
  instantSpell = 36, cloud = 37, barrier = 38, dragonbreath = 44,
}
-- ids seen in the initialiser whose names were cut by the string reader (partial): 26 and 29 (enchantment table and one more),
-- 39 iconcrack, 40 blockdust, 41 droplet, 42 take, 43 mobappearance, 45 endRod, 46 damageIndicator, 47 sweepAttack, 48 fallingdust,
-- 49 totem, 51 spit, 52 bubble_pop, 53 current_down, 54 conduit, then 2097152 blockcrack and 3145728.. (chest ref / spell / sneeze /
-- campfire smoke / knockback roar ...: the tile- and item-crack ranges)
P.PARTIAL = {[39] = "iconcrack", [40] = "blockdust", [41] = "droplet", [42] = "take", [43] = "mobappearance", [45] = "endRod",
             [46] = "damageIndicator", [47] = "sweepAttack", [48] = "fallingdust", [49] = "totem", [51] = "spit", [52] = "bubble_pop",
             [53] = "current_down", [54] = "conduit"}
return P
