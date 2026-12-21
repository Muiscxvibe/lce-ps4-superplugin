-- Java 1.16: basalt and polished basalt (hardness 1.25, blast resistance 4.2, any pickaxe), placed along the clicked
-- face's axis like logs. 4 basalt -> 4 polished basalt (2x2); smelting basalt gives smooth basalt (Java 1.17).
local blocks = require("art.blocks")
local B, P = "backport:basalt", "backport:polished_basalt"
local function pillar(key, name, prefix)
  return {key = key, name = name,
          texture = {up = prefix .. "_top", down = prefix .. "_top", side = prefix .. "_side"},
          hardness_milli = 1250, resistance_milli = 4200, material = 0, sound = 0,
          harvest_tool = "pickaxe", harvest_tier = 1, placement = 2, creative_tab = "minecraft:building_blocks"}
end
return {
  id = "basalt", update = "nether", java = "1.16", title = "Basalt", default = true,
  needs = {"calcite"},
  textures = {
    {key = "backport:basalt_side", atlas = "terrain", art = blocks.basalt_side},
    {key = "backport:basalt_top", atlas = "terrain", art = blocks.basalt_top},
    {key = "backport:polished_basalt_side", atlas = "terrain", art = blocks.polished_basalt_side},
    {key = "backport:polished_basalt_top", atlas = "terrain", art = blocks.polished_basalt_top},
  },
  blocks = {
    pillar(B, "Basalt", "backport:basalt"),
    pillar(P, "Polished Basalt", "backport:polished_basalt"),
  },
  recipes = {
    {key = "backport:polished_basalt", result = P, count = 4, width = 2, height = 2, cells = {B, B, B, B}},
  },
  smelting = {
    {key = "backport:smooth_basalt_from_basalt", input = B, result = "backport:smooth_basalt", count = 1, xp_milli = 100},
  },
}
