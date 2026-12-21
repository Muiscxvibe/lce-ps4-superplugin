-- Java 1.17: block of raw copper (hardness 5, blast resistance 6, stone pickaxe). 9 raw copper <-> 1 block.
local blocks = require("art.blocks")
local R = "backport:raw_copper"
return {
  id = "raw_copper_block", update = "caves_cliffs_1", java = "1.17", title = "Block of raw copper", default = true,
  needs = {"copper"},
  textures = {{key = "backport:raw_copper_block", atlas = "terrain", art = blocks.raw_copper_block}},
  blocks = {
    {key = "backport:raw_copper_block", name = "Block of Raw Copper", texture = "backport:raw_copper_block",
     hardness_milli = 5000, resistance_milli = 6000, material = 0, sound = 0,
     harvest_tool = "pickaxe", harvest_tier = 2, creative_tab = "minecraft:building_blocks"},
  },
  recipes = {
    {key = "backport:raw_copper_block", result = "backport:raw_copper_block", count = 1, width = 3, height = 3,
     cells = {R, R, R, R, R, R, R, R, R}},
    {key = "backport:raw_copper_from_block", result = R, count = 9, shapeless = true, cells = {"backport:raw_copper_block"}},
  },
}
