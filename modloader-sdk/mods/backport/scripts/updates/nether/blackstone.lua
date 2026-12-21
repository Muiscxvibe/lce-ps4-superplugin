-- Java 1.16: blackstone family. Blackstone 1.5/6, polished blackstone 2/6, polished bricks 1.5/6 (cracked by smelting),
-- chiseled polished blackstone 1.5/6, gilded blackstone 1.5/6 (any pickaxe). Polished = 4 blackstone -> 4; bricks = 4
-- polished -> 4. (Chiseled needs slabs and gilded's nugget drop needs loot chances: both are in the Creative menu.)
local art = require("art.blocks")
local D = require("lib.blockdef")
local BS, P, PB, CPB = "backport:blackstone", "backport:polished_blackstone", "backport:polished_blackstone_bricks", "backport:cracked_polished_blackstone_bricks"
local RGB = 0x2a2328
return {
  id = "blackstone", update = "nether", java = "1.16", title = "Blackstone", default = true,
  textures = {
    D.tex(BS, art.plain(0xb1a5, RGB)), D.tex("backport:blackstone_top", art.plain(0xb1a6, RGB)),
    D.tex(P, art.polished(0x35303a)), D.tex(PB, art.bricks(0x2e2a33)), D.tex(CPB, art.bricks(0x2e2a33, true)),
    D.tex("backport:chiseled_polished_blackstone", art.chiseled(0x35303a)),
    D.tex("backport:gilded_blackstone", art.plain(0x91c1, 0x4a3a2a)),
  },
  blocks = {
    D.block(BS, "Blackstone", {texture = {up = "backport:blackstone_top", down = "backport:blackstone_top", side = BS}}),
    D.block(P, "Polished Blackstone", {hardness = 2000}),
    D.block(PB, "Polished Blackstone Bricks"),
    D.block(CPB, "Cracked Polished Blackstone Bricks"),
    D.block("backport:chiseled_polished_blackstone", "Chiseled Polished Blackstone"),
    (function()   -- Java loot: Silk Touch -> the block; else 2-5 gold nuggets (10 / 14.3 / 25 / 100 % by Fortune), else the block
      local b = D.block("backport:gilded_blackstone", "Gilded Blackstone")
      b.loot = {{item = "backport:gilded_blackstone", when = "silk"},
                {item = "minecraft:gold_nugget", min = 2, max = 5, alt = true, chance_ppm = {100000, 142857, 250000, 1000000}},
                {item = "backport:gilded_blackstone", alt = true}}
      return b
    end)(),
    D.stairs("backport:blackstone_stairs", "Blackstone Stairs", BS, {up = "backport:blackstone_top", down = "backport:blackstone_top", side = BS}),   -- Java: blackstone_top on the top and bottom
    D.stairs("backport:polished_blackstone_stairs", "Polished Blackstone Stairs", P, nil, {hardness = 2000, resistance = 6000}),
    D.stairs("backport:polished_blackstone_brick_stairs", "Polished Blackstone Brick Stairs", PB),
  },
  recipes = {D.square("backport:polished_blackstone", BS, P), D.square("backport:polished_blackstone_bricks", P, PB),
             D.stairs_recipe("backport:blackstone_stairs", BS, "backport:blackstone_stairs"),
             D.stairs_recipe("backport:polished_blackstone_stairs", P, "backport:polished_blackstone_stairs"),
             D.stairs_recipe("backport:polished_blackstone_brick_stairs", PB, "backport:polished_blackstone_brick_stairs")},
  smelting = {{key = "backport:cracked_polished_blackstone_bricks", input = PB, result = CPB, count = 1, xp_milli = 100}},
}
