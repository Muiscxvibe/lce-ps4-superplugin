-- Java 1.16: block of netherite (hardness 50, blast resistance 1200, diamond pickaxe), 9 ingots <-> 1 block.
local blocks = require("art.blocks")
local I = "backport:netherite_ingot"
return {
  id = "netherite_block", update = "nether", java = "1.16", title = "Block of netherite", default = true,
  needs = {"netherite_materials"},
  textures = {{key = "backport:netherite_block", atlas = "terrain", art = blocks.netherite_block}},
  blocks = {
    {key = "backport:netherite_block", name = "Block of Netherite", texture = "backport:netherite_block",
     hardness_milli = 50000, resistance_milli = 1200000, material = 2, sound = 4,
     harvest_tool = "pickaxe", harvest_tier = 4, creative_tab = "minecraft:building_blocks"},
  },
  recipes = {
    {key = "backport:netherite_block", result = "backport:netherite_block", count = 1, width = 3, height = 3,
     cells = {I, I, I, I, I, I, I, I, I}},
    {key = "backport:netherite_ingot_from_block", result = I, count = 9, shapeless = true, cells = {"backport:netherite_block"}},
  },
}
