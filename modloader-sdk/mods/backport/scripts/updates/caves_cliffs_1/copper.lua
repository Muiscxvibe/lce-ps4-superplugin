-- Java 1.17 Caves & Cliffs I: copper ore, raw copper, copper ingot, block of copper and cut copper with their
-- oxidation states (the shared copper palette). Copper ore: hardness 3, stone pickaxe, drops 2-5 raw copper (Java
-- 1.18+); generated like Java 26.3's ore_copper: veins of 10, 16 per chunk, Y 0-112 (Java: trapezoid -16..112 peaking at Y 48; the
-- trapezoid here peaks at Y 56 on 0..112; LCE has nothing below Y 0).
-- Smelting raw copper or the ore gives an ingot (0.7 xp). Cut copper: 4 blocks of the same stage -> 4.
local items = require("art.items")
local blocks = require("art.blocks")
local shared = require("shared.blocks")
local COPPER, INGOT = "backport:copper", "backport:copper_ingot"
local def = {
  id = "copper", update = "caves_cliffs_1", java = "1.17", title = "Copper", default = true,
  uses = {"copper_palette"},
  textures = {
    {key = "backport:raw_copper", atlas = "items", art = items.raw_copper},
    {key = "backport:copper_ingot", atlas = "items", art = items.copper_ingot},
    {key = "backport:copper_ore", atlas = "terrain", art = blocks.copper_ore},
  },
  items = {
    {key = "backport:raw_copper", name = "Raw Copper", texture = "backport:raw_copper", creative_tab = "minecraft:materials"},
    {key = INGOT, name = "Copper Ingot", texture = "backport:copper_ingot", creative_tab = "minecraft:materials"},
  },
  blocks = {
    {key = "backport:copper_ore", name = "Copper Ore", texture = "backport:copper_ore",
     hardness_milli = 3000, resistance_milli = 3000, material = 0, sound = 0, harvest_tool = "pickaxe", harvest_tier = 2,
     drop = "backport:raw_copper", drop_min = 2, drop_max = 5, ore_drops = true, creative_tab = "minecraft:building_blocks"},
  },
  recipes = {
    {key = "backport:copper_block", result = COPPER, count = 1, width = 3, height = 3,
     cells = {INGOT, INGOT, INGOT, INGOT, INGOT, INGOT, INGOT, INGOT, INGOT}},
    {key = "backport:copper_ingot_from_block", result = INGOT, count = 9, shapeless = true, cells = {{item = COPPER, aux = 0}}},
  },
  smelting = {
    {key = "backport:copper_ingot_from_raw", input = "backport:raw_copper", result = INGOT, count = 1, xp_milli = 700},
    {key = "backport:copper_ingot_from_ore", input = "backport:copper_ore", result = INGOT, count = 1, xp_milli = 700},
  },
  worldgen = {
    {key = "backport:copper_ore_veins", kind = 1, dimension = 0, block = "backport:copper_ore", size = 10, per_chunk = 16, min_y = 0, max_y = 112, height = "trapezoid"},
  },
}
for stage = 0, 3 do
  local src = {item = COPPER, aux = shared.copper_data(0, stage)}
  def.recipes[#def.recipes + 1] = {key = "backport:cut_copper_" .. stage, result = COPPER, result_aux = shared.copper_data(1, stage),
    count = 4, width = 2, height = 2, cells = {src, src, src, src}}
end
return def
