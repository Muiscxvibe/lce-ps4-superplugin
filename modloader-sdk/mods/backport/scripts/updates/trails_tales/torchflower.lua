-- Java 1.20 torchflower (hardness 0, drops itself, burn odds 60 / 100) and its seeds. The seeds are an item with Java's own picture;
-- used on farmland they plant a crop that grows through a second stage (random ticks, light 9, 1 in 3) into the torchflower
-- (lib/plants.lua). Java gets seeds from the sniffer, which is not here: the seeds are in the Creative menu, and breaking a crop
-- drops them.
local D = require("lib.blockdef")
local art = require("art.wood")
local plants = require("lib.plants")
local K, SEEDS = "backport:torchflower", "backport:torchflower_seeds"
local S0, S1 = "backport:torchflower_crop_stage0", "backport:torchflower_crop_stage1"
local PLANTS = {[K] = {item = K}}
local SAPLINGS = {[S0] = {item = SEEDS, next = S1, soil = "farmland", chance = 3}, [S1] = {item = SEEDS, next = K, soil = "farmland", chance = 3}}
local crop0 = D.plant(S0, "Torchflower Crop", S0, {random_tick = true, no_item = true, drop = SEEDS})
local crop1 = D.plant(S1, "Torchflower Crop", S1, {random_tick = true, no_item = true, drop = SEEDS})
return {
  id = "torchflower", update = "trails_tales", java = "1.20", title = "Torchflower", default = true,
  textures = {D.tex(K, art.flower(0xf06a1c, 0xffd23a)), D.tex(S0, art.sapling(0x6a7a3a)), D.tex(S1, art.sapling(0x5a8a2a)),
              {key = SEEDS, atlas = "items", art = art.seeds(0x8a7a4a)}},
  items = {{key = SEEDS, name = "Torchflower Seeds", texture = SEEDS, creative_tab = "minecraft:materials"}},
  blocks = {D.plant(K, "Torchflower", K, {flammability = 100, ignite_odds = 60}), crop0, crop1},
  PLANTS = PLANTS, SAPLINGS = SAPLINGS,
  behaviour = function(ctx)
    plants.behaviour(ctx, {plants = PLANTS, saplings = SAPLINGS})
    plants.plant_item(ctx, {item = SEEDS, place = S0, soil = "farmland"})
  end,
}
