-- Java 1.17: tinted glass (hardness 0.3, blast resistance 0.3, drops itself; 4 amethyst shards around a glass block ->
-- 2). Keep the transparent model and face culling while blocking sky and block light like a full cube.
local art = require("art.ores")
local D = require("lib.blockdef")
local K = "backport:tinted_glass"
local S, G = "backport:amethyst_shard", "minecraft:glass"
local b = D.block(K, "Tinted Glass", {hardness = 300, resistance = 300, material = 5, sound = 5, transparent = true, blocks_light = true, tool = false})
b.harvest_tool, b.harvest_tier = nil, 0
return {
  id = "tinted_glass", update = "caves_cliffs_1", java = "1.17", title = "Tinted glass", default = true,
  needs = {"amethyst"},
  textures = {D.tex(K, art.tinted_glass())},
  blocks = {b},
  recipes = {{key = K, result = K, count = 2, width = 3, height = 3, cells = {false, S, false, S, G, S, false, S, false}}},
}
