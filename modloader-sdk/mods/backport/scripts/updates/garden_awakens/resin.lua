-- Java 1.21.4 resin: resin clump (item), block of resin (hardness 0, blast resistance 0; 9 clumps <-> 1 block), resin brick
-- (item, smelt a clump, 0.1 xp), resin bricks (1.5 / 6, any pickaxe; 4 resin bricks -> 4), resin brick stairs and slabs
-- (3 -> 6 slabs), and chiseled resin bricks (1.5 / 6; two resin brick slabs stacked).
-- In Java the clump comes from a creaking heart (a mob feature Backport does not have): everything is in the Creative menu.
-- TODO(walls): resin brick walls need blocks agent B's wall shape.
local art = require("art.blocks")
local items = require("art.items")
local A = require("lib.art")
local D = require("lib.blockdef")
local c = A.c
local PAL = {o = c(0x5a2208), d = c(0xb04a12), m = c(0xdf6f1d), l = c(0xf49a3c), h = c(0xffc873)}
local CLUMP, BRICK = "backport:resin_clump", "backport:resin_brick"
local BLOCK, BRICKS, CHISELED = "backport:resin_block", "backport:resin_bricks", "backport:chiseled_resin_bricks"
local STAIRS, SLAB = "backport:resin_brick_stairs", "backport:resin_brick_slab"
local RGB = 0xd8651a
local SLABS = {SLAB}
local def = {
  id = "resin", update = "garden_awakens", java = "1.21.4", title = "Resin", default = true,
  textures = {
    {key = CLUMP, atlas = "items", art = A.paint(items.TEMPLATES.scrap, PAL)},
    {key = BRICK, atlas = "items", art = A.paint(items.TEMPLATES.ingot, PAL)},
    D.tex(BLOCK, art.plain(0x6e21, RGB)), D.tex(BRICKS, art.bricks(0xc9581a)), D.tex(CHISELED, art.chiseled(0xc9581a)),
  },
  items = {
    {key = CLUMP, name = "Resin Clump", texture = CLUMP, creative_tab = "minecraft:materials"},
    {key = BRICK, name = "Resin Brick", texture = BRICK, creative_tab = "minecraft:materials"},
  },
  blocks = {
    D.block(BLOCK, "Block of Resin", {hardness = 0, resistance = 0, tool = "hoe"}),
    D.block(BRICKS, "Resin Bricks", {hardness = 1500, resistance = 6000}),
    D.stairs(STAIRS, "Resin Brick Stairs", BRICKS),
    D.slab(SLAB, "Resin Brick Slab", BRICKS, {hardness = 1500, resistance = 6000}),
    D.block(CHISELED, "Chiseled Resin Bricks", {hardness = 1500, resistance = 6000}),
  },
  recipes = {
    {key = BLOCK, result = BLOCK, count = 1, width = 3, height = 3, cells = {CLUMP, CLUMP, CLUMP, CLUMP, CLUMP, CLUMP, CLUMP, CLUMP, CLUMP}},
    {key = "backport:resin_clump_from_block", result = CLUMP, count = 9, shapeless = true, cells = {BLOCK}},
    D.square(BRICKS, BRICK, BRICKS, 1),   -- Java resin_bricks.json: 4 resin bricks -> 1 block (oracle)
    D.stairs_recipe(STAIRS, BRICKS, STAIRS),
    D.slab_recipe(SLAB, BRICKS, SLAB),
    {key = CHISELED, result = CHISELED, count = 1, width = 1, height = 2, cells = {SLAB, SLAB}},
  },
  smelting = {{key = BRICK, input = CLUMP, result = BRICK, count = 1, xp_milli = 100}},
  SLABS = SLABS,
}
function def.behaviour(ctx) require("lib.slabs").behaviour(ctx, SLABS) end
return def
