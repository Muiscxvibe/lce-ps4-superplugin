-- Java 1.21.5 bush, short and tall dry grass, firefly bush (light 2) and cactus flower (hardness 0, drop themselves, burn odds 60 /
-- 100): cross plants. Dry grass stands on sand, hardened clay and the dirt-like blocks; the cactus flower only on a cactus. Not
-- here: the firefly bush's particles and sounds, the plants' generation in deserts and badlands.
local CrossSet = require("lib.crossset")
local W = require("art.wood")
local F = {flammability = 100, ignite_odds = 60}
local function with(t) local o = {flammability = F.flammability, ignite_odds = F.ignite_odds}; for k, v in pairs(t) do o[k] = v end; return o end
local def = CrossSet.new{id = "dry_plants", update = "spring_to_life", java = "1.21.5", title = "Bush and dry grass", needs = {}}
def.add("backport:bush", "Bush", W.sapling(0x6a8a3a), with{})
def.add("backport:short_dry_grass", "Short Dry Grass", W.grass(0xb8a060, 2, 5), with{soil = "dry"})
def.add("backport:tall_dry_grass", "Tall Dry Grass", W.grass(0xc0a868, 4, 7), with{soil = "dry"})
def.add("backport:firefly_bush", "Firefly Bush", W.sapling(0x4a7a3a), with{light = 2})
def.add("backport:cactus_flower", "Cactus Flower", W.flower(0xf08ab8, 0xf8e070), with{soil = "cactus"})
require("lib.blockdef").loot_rules(def, {["backport:bush"] = {"shears_or_silk"}, ["backport:short_dry_grass"] = {"shears_or_silk"}, ["backport:tall_dry_grass"] = {"shears_or_silk"}})   -- Java loot: shears or Silk Touch
return def
