-- Java 1.16 Nether Update: ancient debris, netherite scrap and ingot.
-- Ancient debris: hardness 30, blast resistance 1200, diamond pickaxe; smelts to scrap (2.0 xp). Generation follows
-- Java's two Nether features: veins of 3 at Y 8-24 and veins of 2 at Y 8-119, one each per chunk.
-- Not done: netherite items surviving lava and fire (FEATURES.md, engine work).
local items = require("art.items")
local blocks = require("art.blocks")
return {
  id = "netherite_materials", update = "nether", java = "1.16", title = "Netherite materials", default = true,
  textures = {
    {key = "backport:netherite_scrap", atlas = "items", art = items.netherite_scrap},
    {key = "backport:netherite_ingot", atlas = "items", art = items.netherite_ingot},
    {key = "backport:ancient_debris_side", atlas = "terrain", art = blocks.ancient_debris_side},
    {key = "backport:ancient_debris_top", atlas = "terrain", art = blocks.ancient_debris_top},
  },
  items = {
    {key = "backport:netherite_scrap", name = "Netherite Scrap", texture = "backport:netherite_scrap", creative_tab = "minecraft:materials"},
    {key = "backport:netherite_ingot", name = "Netherite Ingot", texture = "backport:netherite_ingot", creative_tab = "minecraft:materials"},
  },
  blocks = {
    {key = "backport:ancient_debris", name = "Ancient Debris",
     texture = {up = "backport:ancient_debris_top", down = "backport:ancient_debris_top", side = "backport:ancient_debris_side"},
     hardness_milli = 30000, resistance_milli = 1200000, material = 0, sound = 0,
     harvest_tool = "pickaxe", harvest_tier = 4, creative_tab = "minecraft:building_blocks"},
  },
  recipes = {
    {key = "backport:netherite_ingot", result = "backport:netherite_ingot", count = 1, shapeless = true,
     cells = {"backport:netherite_scrap", "backport:netherite_scrap", "backport:netherite_scrap", "backport:netherite_scrap",
              "minecraft:gold_ingot", "minecraft:gold_ingot", "minecraft:gold_ingot", "minecraft:gold_ingot"}},
  },
  smelting = {
    {key = "backport:netherite_scrap_from_debris", input = "backport:ancient_debris", result = "backport:netherite_scrap", count = 1, xp_milli = 2000},
  },
  worldgen = {
    {key = "backport:ancient_debris_large", kind = 1, dimension = 1, block = "backport:ancient_debris", size = 3, per_chunk = 1, min_y = 8, max_y = 24, height = "trapezoid"},
    {key = "backport:ancient_debris_small", kind = 1, dimension = 1, block = "backport:ancient_debris", size = 2, per_chunk = 1, min_y = 8, max_y = 119},
  },
}
