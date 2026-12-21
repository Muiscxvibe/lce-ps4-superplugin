-- Java 1.17: moss block (0.1, hoe) and rooted dirt (0.5, shovel).
local art = require("art.blocks")
local D = require("lib.blockdef")
return {
  id = "moss", update = "caves_cliffs_1", java = "1.17", title = "Moss, rooted dirt", default = true,
  textures = {D.tex("backport:moss_block", art.plain(0x3055, 0x5a7a2c)), D.tex("backport:rooted_dirt", art.plain(0x3056, 0x8a6142))},
  blocks = {
    D.block("backport:moss_block", "Moss Block", {hardness = 100, resistance = 100, tool = "hoe", material = 3, sound = 3}),
    D.block("backport:rooted_dirt", "Rooted Dirt", {hardness = 500, resistance = 500, tool = "shovel", material = 3, sound = 2}),
  },
}
