-- Java 1.16: lodestone (hardness 3.5, blast resistance 3.5, any pickaxe; 8 chiseled stone bricks around an iron ingot).
-- Compass linking (a compass used on it points to it) needs a lodestone compass item and is not here.
local art = require("art.ores")
local D = require("lib.blockdef")
local K = "backport:lodestone"
local C = {item = "minecraft:stonebrick", aux = 3}   -- chiseled stone bricks
return {
  id = "lodestone", update = "nether", java = "1.16", title = "Lodestone", default = true,
  textures = {D.tex(K .. "_side", art.lodestone_side()), D.tex(K .. "_top", art.lodestone_top())},
  blocks = {D.block(K, "Lodestone", {hardness = 3500, resistance = 3500, sound = 4,
                                     texture = {up = K .. "_top", down = K .. "_top", side = K .. "_side"}})},
  recipes = {{key = K, result = K, count = 1, width = 3, height = 3, cells = {C, C, C, C, "minecraft:iron_ingot", C, C, C, C}}},
}
