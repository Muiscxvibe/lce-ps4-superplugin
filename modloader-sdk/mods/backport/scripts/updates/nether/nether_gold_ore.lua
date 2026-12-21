-- Java 1.16: nether gold ore (hardness 3, any pickaxe), drops 2-6 gold nuggets; veins of 10, ten per chunk in the
-- Nether, Y 10-117; smelts to a gold ingot (1 xp).
local art = require("art.blocks")
local D = require("lib.blockdef")
local O = "backport:nether_gold_ore"
return {
  id = "nether_gold_ore", update = "nether", java = "1.16", title = "Nether gold ore", default = true,
  textures = {D.tex(O, art.plain(0x9e1d, 0x7a2e26))},
  blocks = {(function()   -- ore_drops: Java apply_bonus ore_drops, Fortune multiplies the nuggets (tools/oracle/compare_loot.py checks it)
    local b = D.block(O, "Nether Gold Ore", {hardness = 3000, resistance = 3000, drop = "minecraft:gold_nugget", drop_min = 2, drop_max = 6})
    b.ore_drops = true
    return b
  end)()},
  smelting = {{key = "backport:gold_ingot_from_nether_gold_ore", input = O, result = "minecraft:gold_ingot", count = 1, xp_milli = 1000}},
  worldgen = {{key = "backport:nether_gold_ore_veins", kind = 1, dimension = 1, block = O, size = 10, per_chunk = 10, min_y = 10, max_y = 117}},
}
