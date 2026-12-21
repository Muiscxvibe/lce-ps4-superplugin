-- Java 1.17: moss carpet (0.1 / 0.1, hoe; 2 moss blocks -> 3). The game's WoolCarpetBlock (1/16 tall, breaks when the block under it goes).
local art = require("art.blocks")
local D = require("lib.blockdef")
local K = "backport:moss_carpet"
local b = D.block(K, "Moss Carpet", {hardness = 100, resistance = 100, tool = "hoe", material = 3, sound = 3,
                                     tab = "minecraft:decorations"})
b.shape = "carpet"   -- the game's WoolCarpetBlock: 1/16 tall, breaks without a block below
return {
  id = "moss_carpet", update = "caves_cliffs_1", java = "1.17", title = "Moss carpet", default = true,
  needs = {"moss"},
  textures = {D.tex(K, art.plain(0x3055, 0x5a7a2c))},
  blocks = {b},
  recipes = {{key = K, result = K, count = 3, width = 2, height = 1, cells = {"backport:moss_block", "backport:moss_block"}}},
}
