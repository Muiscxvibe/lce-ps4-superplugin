-- Java 1.16: quartz bricks (0.8, 4 quartz blocks -> 4), cracked nether bricks (2/6, smelt nether bricks) and chiseled
-- nether bricks (2/6; two nether brick slabs stacked, as Java).
local art = require("art.blocks")
local D = require("lib.blockdef")
return {
  id = "nether_bricks", update = "nether", java = "1.16", title = "Quartz and nether bricks", default = true,
  textures = {
    D.tex("backport:quartz_bricks", art.bricks(0xe8e2da)),
    D.tex("backport:cracked_nether_bricks", art.bricks(0x3b1d22, true)),
    D.tex("backport:chiseled_nether_bricks", art.chiseled(0x3b1d22)),
  },
  blocks = {
    D.block("backport:quartz_bricks", "Quartz Bricks", {hardness = 800, resistance = 800}),
    D.block("backport:cracked_nether_bricks", "Cracked Nether Bricks", {hardness = 2000}),
    D.block("backport:chiseled_nether_bricks", "Chiseled Nether Bricks", {hardness = 2000}),
  },
  recipes = {D.square("backport:quartz_bricks", "minecraft:quartz_block", "backport:quartz_bricks"),
             -- Java: two nether brick slabs stacked (1.95's nether brick slab is stone slab data 6)
             {key = "backport:chiseled_nether_bricks", result = "backport:chiseled_nether_bricks", count = 1, width = 1, height = 2,
              cells = {{item = "minecraft:stone_slab", aux = 6}, {item = "minecraft:stone_slab", aux = 6}}}},
  smelting = {{key = "backport:cracked_nether_bricks", input = "minecraft:nether_brick", result = "backport:cracked_nether_bricks", count = 1, xp_milli = 100}},
}
