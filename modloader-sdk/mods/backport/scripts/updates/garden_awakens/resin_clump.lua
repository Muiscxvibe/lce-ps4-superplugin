-- Java 1.21.4 resin clump as a block (MultifaceBlock, hardness 0, not flammable): a film of resin on any face of a cell, one block
-- per set of faces (lib/multiface.lua, 63 blocks, no item of their own). The resin clump item (garden_awakens/resin) is used on a block
-- face to put a film there, or to add a face to one. Breaking it drops one clump per face with any tool (Java's loot table counts
-- the faces). A creaking heart's hurt creaking spreads clumps over the logs around it (creaking_heart.lua).
local D = require("lib.blockdef")
local W = require("art.wood")
local MF = require("lib.multiface")
local ITEM, PREFIX, TEX = "backport:resin_clump", "backport:resin_clump_film", "backport:resin_clump_face"
local def = {id = "resin_clump", update = "garden_awakens", java = "1.21.4", title = "Resin clump film", default = true, needs = {"resin"},
             textures = {D.tex(TEX, W.grass(0xd8651a, 4, 9))}, blocks = {}, models = {}}
local MASK = MF.add(def, {prefix = PREFIX, name = "Resin Clump", texture = TEX, hardness = 0, drop = ITEM})
def.MASK, def.ITEM, def.PREFIX = MASK, ITEM, PREFIX
function def.behaviour(ctx) MF.behaviour(ctx, {item = ITEM, prefix = PREFIX, mask = MASK, always_drop = true}) end
return def
