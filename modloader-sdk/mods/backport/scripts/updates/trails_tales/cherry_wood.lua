-- Java 1.20 cherry wood: cherry log, stripped log, wood, stripped wood (2 / 2, axe, placed along the clicked face's axis;
-- an axe strips them), planks (2 / 3), stairs, slabs, fence, fence gate (2 / 3), trapdoor (3 / 3), button and pressure
-- plate (0.5), all from lib/woodset.lua, and cherry leaves (0.2, hoe).
-- Cherry wood burns: FireBlock odds as Java (planks, stairs, slabs, fences, gates 20; logs and wood 5; leaves 60) and
-- furnace fuel as Java (300 ticks; slabs 150, buttons 100). Placed leaves never decay (Java: placed leaves are
-- persistent). With oriented surface-template support, new custom cherry groves grow several baked Java tree shapes. Leaf loot is the jar's: sapling and sticks by Fortune; Silk Touch and shears give the leaves.
-- Not yet: pink petals (a flower-bed shape), doors, signs, hanging signs, boats (need plants, entities or block shapes).
local W = require("lib.woodset")
local NaturalTrees = require("lib.natural_trees")

local def = {id = "cherry_wood", update = "trails_tales", java = "1.20", title = "Cherry wood", default = true,
             textures = {}, blocks = {}, recipes = {}}
-- The Java TreeFeature samples contain horizontal logs. The older structure ABI cannot store
-- palette metadata, so only advertise the natural cherry grove once the host explicitly supports it.
if NaturalTrees.metadata_supported() then
  local BIOME, TREE, FEATURE = "backport:cherry_grove", "backport:cherry_grove_tree", "backport:cherry_grove_tree_generation"
  -- Preserve every old registry key. Each additional Java bake has its
  -- own stream, with two attempts per chunk on average across the pool.
  local full = lce.CHERRY_POPULATION_WINDOW
  local pool = {}
  local function cherry(sample)
    pool[#pool+1] = {tree = "cherry", structure = TREE, feature = FEATURE, sample = sample,
                     rarity = full and 16 or 2, variant = sample ~= 10}
  end
  for _, i in ipairs({10, 3, 14, 2}) do cherry(i) end
  if full then
    for i = 1, #require("lib.tree_data").cherry.samples do
      if i ~= 10 and i ~= 3 and i ~= 14 and i ~= 2 then cherry(i) end
    end
  end
  NaturalTrees.grove(def, {key = BIOME, name = "Cherry Grove", temperature_milli = 500, rainfall_milli = 800,
    -- Legacy terrain is shaped by the selected biome. Use the 1.95 forest hills profile.
    height_base_milli = 450, height_variation_milli = 300,
    top_block = "minecraft:grass", filler_block = "minecraft:dirt", grass_rgb = 0xb6db61, foliage_rgb = 0xb6db61,
    water_rgb = 0x5db7ef, sky_rgb = 0x7ba4ff, weight = 10}, pool)
end
local set = W.add(def, {id = "cherry", name = "Cherry", log = "log", wood = "wood", burns = true, door = true,
                        stem = 0x3b2c33, planks = 0xe3b5a9, inner = 0xe0a99f, seed = {0x5f21, 0x5f22}})
W.leaves(def, "backport:cherry_leaves", "Cherry Leaves", 0xe9a4c4, 0x31, true, "backport:cherry_sapling")
def.STRIP, def.SLABS = set.strip, set.slabs

function def.behaviour(ctx)
  require("lib.slabs").behaviour(ctx, set.slabs)
  require("lib.loot").behaviour(ctx, {natural = def.NATURAL})
end

return def
