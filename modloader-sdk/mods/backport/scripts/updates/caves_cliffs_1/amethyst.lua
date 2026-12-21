-- Java 1.17: amethyst shard and block of amethyst (hardness 1.5, any pickaxe). 4 shards -> 1 block (Java has no way
-- back). Shards come from geodes in Java; until geodes are generated they are in the Creative menu.
local blocks = require("art.blocks")
local items = require("art.items")
local S = "backport:amethyst_shard"
return {
  id = "amethyst", update = "caves_cliffs_1", java = "1.17", title = "Amethyst", default = true,
  textures = {
    {key = S, atlas = "items", art = items.amethyst_shard},
    {key = "backport:amethyst_block", atlas = "terrain", art = blocks.amethyst_block},
  },
  items = {
    {key = S, name = "Amethyst Shard", texture = S, creative_tab = "minecraft:materials"},
  },
  blocks = {
    {key = "backport:amethyst_block", name = "Block of Amethyst", texture = "backport:amethyst_block",
     hardness_milli = 1500, resistance_milli = 1500, material = 0, sound = 5,
     harvest_tool = "pickaxe", harvest_tier = 1, creative_tab = "minecraft:building_blocks"},
  },
  recipes = {
    {key = "backport:amethyst_block", result = "backport:amethyst_block", count = 1, width = 2, height = 2, cells = {S, S, S, S}},
  },
}
