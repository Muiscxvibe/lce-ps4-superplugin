-- Java 1.19: mud brick slabs (1.5 / 3, any pickaxe; 3 mud bricks -> 6 slabs). (The stairs are in mud.)
-- TODO(walls): mud brick walls need blocks agent B's wall shape.
local D = require("lib.blockdef")
local K, MB = "backport:mud_brick_slab", "backport:mud_bricks"
local SLABS = {K}
local def = {id = "mud_slabs", update = "wild", java = "1.19", title = "Mud brick slabs", default = true,
             needs = {"mud"}, blocks = {D.slab(K, "Mud Brick Slab", MB, {hardness = 1500, resistance = 3000})},
             recipes = {D.slab_recipe(K, MB, K)}}
def.SLABS = SLABS
function def.behaviour(ctx) require("lib.slabs").behaviour(ctx, SLABS) end
return def
