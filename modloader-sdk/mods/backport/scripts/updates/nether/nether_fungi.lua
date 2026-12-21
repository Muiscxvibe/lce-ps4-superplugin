-- Java 1.16 crimson and warped fungus, crimson and warped roots and nether sprouts (hardness 0, drop themselves, not flammable):
-- cross plants that stand on nylium, soul soil, mycelium and the dirt-like blocks (lib/plants.lua). Huge fungi (bone meal) and
-- the Nether's generation of these plants are not here.
local CrossSet = require("lib.crossset")
local W = require("art.wood")
local def = CrossSet.new{id = "nether_fungi", update = "nether", java = "1.16", title = "Fungi, roots, sprouts", needs = {"nether_plants"}}
def.add("backport:crimson_fungus", "Crimson Fungus", W.flower(0xc03a30, 0xf0b090), {soil = "nether"})
def.add("backport:warped_fungus", "Warped Fungus", W.flower(0x2a9a8a, 0xf08a40), {soil = "nether"})
def.add("backport:crimson_roots", "Crimson Roots", W.grass(0x8a2a3a, 3, 6), {soil = "nether"})
def.add("backport:warped_roots", "Warped Roots", W.grass(0x1a8a7a, 5, 6), {soil = "nether"})
def.add("backport:nether_sprouts", "Nether Sprouts", W.grass(0x2fb0a0, 7, 4), {soil = "nether"})
require("lib.blockdef").loot_rules(def, {["backport:nether_sprouts"] = {"shears_only"}})   -- Java nether_sprouts loot: tool/can_shear
return def
