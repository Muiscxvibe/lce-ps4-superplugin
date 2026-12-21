-- Java 1.17: calcite (hardness 0.75, any pickaxe) and smooth basalt (hardness 1.25, blast resistance 4.2, any
-- pickaxe). Both are geode shells in Java; here they are building blocks until geodes are generated.
local blocks = require("art.blocks")
return {
  id = "calcite", update = "caves_cliffs_1", java = "1.17", title = "Calcite, smooth basalt", default = true,
  textures = {
    {key = "backport:calcite", atlas = "terrain", art = blocks.calcite},
    {key = "backport:smooth_basalt", atlas = "terrain", art = blocks.smooth_basalt},
  },
  blocks = {
    {key = "backport:calcite", name = "Calcite", texture = "backport:calcite",
     hardness_milli = 750, resistance_milli = 750, material = 0, sound = 0,
     harvest_tool = "pickaxe", harvest_tier = 1, creative_tab = "minecraft:building_blocks"},
    {key = "backport:smooth_basalt", name = "Smooth Basalt", texture = "backport:smooth_basalt",
     hardness_milli = 1250, resistance_milli = 4200, material = 0, sound = 0,
     harvest_tool = "pickaxe", harvest_tier = 1, creative_tab = "minecraft:building_blocks"},
  },
}
