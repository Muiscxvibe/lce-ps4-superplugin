-- Java 26.3 poplar wood (numbers read from the 26.3 client jar): poplar log, stripped log, wood, stripped wood (2 / 2, axe,
-- placed along the clicked face's axis; an axe strips them), planks (2 / 3), stairs, slabs, fence, fence gate (2 / 3),
-- trapdoor (3 / 3), button and pressure plate (0.5) from lib/woodset.lua, and red, orange and yellow poplar leaves
-- (0.2, hoe). Burns like every Java wood (FireBlock 5 / 20 planks, 5 / 5 logs, 30 / 60 leaves; fuel 300, slabs 150,
-- buttons 100). Placed leaves never decay (Java: persistent).
-- Leaf loot is the jar's (poplar sapling, sticks). Not yet: doors, signs, hanging signs, shelves, boats.
local W = require("lib.woodset")

local def = {id = "poplar_wood", update = "wilderness_bound", java = "26.3", title = "Poplar wood", default = true,
             textures = {}, blocks = {}, recipes = {}}
local set = W.add(def, {id = "poplar", name = "Poplar", log = "log", wood = "wood", burns = true, door = true,
                        stem = 0x6b5b4a, planks = 0xcaa97a, inner = 0xd3b585, seed = {0x5f51, 0x5f52}})
W.leaves(def, "backport:red_poplar_leaves", "Red Poplar Leaves", 0xb8402c, 0x61, true, "backport:poplar_sapling")
W.leaves(def, "backport:orange_poplar_leaves", "Orange Poplar Leaves", 0xd9762c, 0x62, true, "backport:poplar_sapling")
W.leaves(def, "backport:yellow_poplar_leaves", "Yellow Poplar Leaves", 0xd9bb3c, 0x63, true, "backport:poplar_sapling")
def.STRIP, def.SLABS = set.strip, set.slabs

function def.behaviour(ctx)
  require("lib.slabs").behaviour(ctx, set.slabs)
  require("lib.loot").behaviour(ctx, {natural = def.NATURAL})
end

return def
