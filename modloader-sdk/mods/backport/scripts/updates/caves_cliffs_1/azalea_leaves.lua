-- Java 1.17: azalea leaves and flowering azalea leaves (0.2, hoe; burn odds 60 like all leaves). Placed leaves never decay
-- (Java: persistent). Leaf loot: sticks (the azalea itself is not here). Not yet: the azalea plants and trees, and the flowers on the flowering leaves (own art only).
local W = require("lib.woodset")
local def = {id = "azalea_leaves", update = "caves_cliffs_1", java = "1.17", title = "Azalea leaves", default = true,
             textures = {}, blocks = {}}
W.leaves(def, "backport:azalea_leaves", "Azalea Leaves", 0x5f8f3c, 0x71, true, "backport:azalea")   -- the azalea feature needs these leaves, as a sapling feature needs its wood
W.leaves(def, "backport:flowering_azalea_leaves", "Flowering Azalea Leaves", 0x6f9f4c, 0x72, true, "backport:flowering_azalea")
function def.behaviour(ctx) require("lib.loot").behaviour(ctx, {natural = def.NATURAL}) end
return def
