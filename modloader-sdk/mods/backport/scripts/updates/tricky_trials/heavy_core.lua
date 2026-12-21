-- Java 1.21 heavy core: hardness 10, blast resistance 1200 (the jar), any pickaxe, metal; a 8 x 8 x 8 block of the centre of its cell
-- (Block.box 4,0,4 .. 12,8,12); drops itself. The vault's heavy core reward (trial_chamber.lua) is this block's item.
-- Not here: the mace recipe (mace: not in Backport).
local D = require("lib.blockdef")
local art = require("art.blocks")
local KEY = "backport:heavy_core"
local b = D.block(KEY, "Heavy Core", {hardness = 10000, resistance = 1200000, tool = "pickaxe", tier = 1, material = 2, sound = 4,
  texture = KEY, tab = "minecraft:building_blocks"})
b.box = {4, 0, 4, 12, 8, 12}
return {
  id = "heavy_core", update = "tricky_trials", java = "1.21", title = "Heavy core", default = true,
  textures = {D.tex(KEY, art.plain(0x7101, 0x3a3f46))}, blocks = {b},
}
