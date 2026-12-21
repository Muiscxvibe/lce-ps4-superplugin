-- Java 1.17: dripstone block (hardness 1.5, blast resistance 1, any pickaxe). 4 pointed dripstone -> 1 block once
-- pointed dripstone exists (it needs block models).
local blocks = require("art.blocks")
return {
  id = "dripstone_block", update = "caves_cliffs_1", java = "1.17", title = "Dripstone block", default = true,
  textures = {{key = "backport:dripstone_block", atlas = "terrain", art = blocks.dripstone_block}},
  blocks = {
    {key = "backport:dripstone_block", name = "Dripstone Block", texture = "backport:dripstone_block",
     hardness_milli = 1500, resistance_milli = 1000, material = 0, sound = 0,
     harvest_tool = "pickaxe", harvest_tier = 1, creative_tab = "minecraft:building_blocks"},
  },
}
