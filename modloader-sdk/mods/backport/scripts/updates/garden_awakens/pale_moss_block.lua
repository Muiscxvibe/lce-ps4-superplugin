-- Java 1.21.4: pale moss block (hardness 0.1, blast resistance 0.1, hoe). Pale moss carpet needs a box block with no
-- bonemeal spreading, so it is not here.
local art = require("art.blocks")
local D = require("lib.blockdef")
return {
  id = "pale_moss_block", update = "garden_awakens", java = "1.21.4", title = "Pale moss block", default = true,
  textures = {D.tex("backport:pale_moss_block", art.plain(0x3077, 0x8a9a84))},
  blocks = {D.block("backport:pale_moss_block", "Pale Moss Block", {hardness = 100, resistance = 100, tool = "hoe", material = 3, sound = 3, flammability = 100, ignite_odds = 5})},
}
