-- Java 1.21.4 pale oak wood: pale oak log, stripped log, wood, stripped wood (2 / 2, axe, placed along the clicked face's
-- axis; an axe strips them), planks (2 / 3), stairs, slabs, fence, fence gate (2 / 3), trapdoor (3 / 3), button and
-- pressure plate (0.5) from lib/woodset.lua, and pale oak leaves (0.2, hoe). Burns like every Java wood (FireBlock odds
-- planks 20, logs 5, leaves 60; fuel 300, slabs 150, buttons 100). Placed leaves never decay (Java: persistent).
-- Leaf loot is the jar's (pale oak sapling by Fortune, sticks), Silk Touch and shears give the leaves. Not yet: doors, signs, boats, the creaking heart and the pale garden's moss.
local W = require("lib.woodset")

local def = {id = "pale_oak_wood", update = "garden_awakens", java = "1.21.4", title = "Pale oak wood", default = true,
             textures = {}, blocks = {}, recipes = {}}
local set = W.add(def, {id = "pale_oak", name = "Pale Oak", log = "log", wood = "wood", burns = true, door = true,
                        stem = 0x4b4540, planks = 0xe0d6cc, inner = 0xe6ddd3, seed = {0x5f41, 0x5f42}})
W.leaves(def, "backport:pale_oak_leaves", "Pale Oak Leaves", 0xa3b59a, 0x51, true, "backport:pale_oak_sapling")
def.STRIP, def.SLABS = set.strip, set.slabs

function def.behaviour(ctx)
  require("lib.slabs").behaviour(ctx, set.slabs)
  require("lib.loot").behaviour(ctx, {natural = def.NATURAL})
end

return def
