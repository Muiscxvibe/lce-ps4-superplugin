-- Java 1.21.4: pale moss carpet (0.1 / 0.1, hoe, burn odds 100; 2 pale moss blocks -> 3). The game's WoolCarpetBlock; Java's tall side pieces (the carpet's side states) are not here.
local art = require("art.blocks")
local D = require("lib.blockdef")
local K = "backport:pale_moss_carpet"
local b = D.block(K, "Pale Moss Carpet", {hardness = 100, resistance = 100, tool = "hoe", material = 3, sound = 3,
                                          flammability = 100, ignite_odds = 5, tab = "minecraft:decorations"})
b.shape = "carpet"   -- the game's WoolCarpetBlock: 1/16 tall, breaks without a block below
return {
  id = "pale_moss_carpet", update = "garden_awakens", java = "1.21.4", title = "Pale moss carpet", default = true,
  needs = {"pale_moss_block"},
  textures = {D.tex(K, art.plain(0x3078, 0x8a9a84))},
  blocks = {b},
  recipes = {{key = K, result = K, count = 3, width = 2, height = 1, cells = {"backport:pale_moss_block", "backport:pale_moss_block"}}},
}
