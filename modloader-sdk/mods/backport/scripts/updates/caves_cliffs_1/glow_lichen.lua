-- Java 1.17 glow lichen (hardness 0.2, light 7, burn odds 15 / 100; Java's MultifaceBlock): a film on any of the six faces of a cell,
-- one block per set of faces (lib/multiface.lua, 63 blocks, no item of their own). The item (Java's own picture) is used on a block
-- face to put a film on that face of the cell beside it, or to add a face to a film that is already there. A film whose face has no
-- block behind it loses that face; with no face left it goes. Breaking drops one item per face only with shears or Silk Touch (Java).
-- Bone meal spreads it to a neighbouring cell with a block to hold it (a simple rule, not Java's MultifaceSpreader).
local D = require("lib.blockdef")
local W = require("art.wood")
local MF = require("lib.multiface")
local ITEM, PREFIX = "backport:glow_lichen", "backport:glow_lichen"
local TEX = "backport:glow_lichen_face"
local def = {id = "glow_lichen", update = "caves_cliffs_1", java = "1.17", title = "Glow lichen", default = true,
             textures = {D.tex(TEX, W.grass(0x6aa88a, 3, 9)), {key = ITEM, atlas = "items", art = W.grass(0x6aa88a, 3, 9)}},
             items = {{key = ITEM, name = "Glow Lichen", texture = ITEM, creative_tab = "minecraft:decorations"}}, blocks = {}, models = {}}
local MASK = MF.add(def, {prefix = PREFIX, name = "Glow Lichen", texture = TEX, hardness = 200, light = 7, flammability = 100, ignite_odds = 15, drop = ITEM})
def.MASK, def.ITEM, def.PREFIX = MASK, ITEM, PREFIX

function def.behaviour(ctx) MF.behaviour(ctx, {item = ITEM, prefix = PREFIX, mask = MASK}) end
return def
