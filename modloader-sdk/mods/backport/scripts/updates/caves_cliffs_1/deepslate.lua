-- Java 1.17: deepslate (hardness 3, blast resistance 6, any pickaxe; drops cobbled deepslate) and cobbled deepslate
-- (hardness 3.5, blast resistance 6). Smelting cobbled deepslate gives deepslate (0.1 xp). The deep layer itself
-- (stone below Y 0) needs the taller world; until then these are building blocks.
local blocks = require("art.blocks")
local D, C = "backport:deepslate", "backport:cobbled_deepslate"
return {
  id = "deepslate", update = "caves_cliffs_1", java = "1.17", title = "Deepslate", default = true,
  textures = {
    {key = "backport:deepslate", atlas = "terrain", art = blocks.deepslate},
    {key = "backport:deepslate_top", atlas = "terrain", art = blocks.deepslate_top},
    {key = C, atlas = "terrain", art = blocks.cobbled_deepslate},
  },
  blocks = {
    {key = C, name = "Cobbled Deepslate", texture = C,
     hardness_milli = 3500, resistance_milli = 6000, material = 0, sound = 0,
     harvest_tool = "pickaxe", harvest_tier = 1, creative_tab = "minecraft:building_blocks"},
    {key = D, name = "Deepslate",
     texture = {up = "backport:deepslate_top", down = "backport:deepslate_top", side = "backport:deepslate"},
     hardness_milli = 3000, resistance_milli = 6000, material = 0, sound = 0,
     harvest_tool = "pickaxe", harvest_tier = 1, drop = C, creative_tab = "minecraft:building_blocks"},
  },
  smelting = {
    {key = "backport:deepslate_from_cobbled", input = C, result = D, count = 1, xp_milli = 100},
  },
}
