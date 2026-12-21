-- Java 1.17 azalea and flowering azalea bushes (hardness 0, drop themselves; Java's AzaleaBlock): the leaf plate on top, a short
-- stem under it and the crossed plant, drawn from Java's own template_azalea model; collision and outline are Java's
-- two boxes (top 16x8x16, stem 4x8x4). They stand on dirt, grass, podzol, coarse dirt, moss, rooted dirt, mud, clay, farmland.
-- Bone meal grows the bush into an azalea tree (lib/trees.lua).
local D = require("lib.blockdef")
local W = require("art.wood")
local plants = require("lib.plants")
local Trees = require("lib.trees")

local MODEL = [[{"textures": {"particle": "%s", "plant": "%s", "top": "%s", "side": "%s"}, "elements": [
 {"from": [0, 16, 0], "to": [16, 16, 16], "faces": {"down": {"uv": [0, 16, 16, 0], "texture": "#top"}, "up": {"uv": [0, 0, 16, 16], "texture": "#top", "cullface": "up"}}},
 {"from": [0, 5, 0], "to": [16, 16, 0.01], "faces": {"north": {"uv": [0, 0, 16, 11], "texture": "#side", "cullface": "north"}, "south": {"uv": [16, 0, 0, 11], "texture": "#side"}}},
 {"from": [0, 5, 15.99], "to": [16, 16, 16], "faces": {"north": {"uv": [16, 0, 0, 11], "texture": "#side"}, "south": {"uv": [0, 0, 16, 11], "texture": "#side", "cullface": "south"}}},
 {"from": [0, 5, 0], "to": [0.01, 16, 16], "faces": {"west": {"uv": [0, 0, 16, 11], "texture": "#side", "cullface": "west"}, "east": {"uv": [16, 0, 0, 11], "texture": "#side"}}},
 {"from": [15.99, 5, 0], "to": [16, 16, 16], "faces": {"west": {"uv": [16, 0, 0, 11], "texture": "#side"}, "east": {"uv": [0, 0, 16, 11], "texture": "#side", "cullface": "east"}}},
 {"from": [0.1, 0, 8], "to": [15.9, 15.9, 8], "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45, "rescale": true},
  "faces": {"north": {"uv": [0, 0, 16, 16], "texture": "#plant"}, "south": {"uv": [0, 0, 16, 16], "texture": "#plant"}}},
 {"from": [8, 0, 0.1], "to": [8, 15.9, 15.9], "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45, "rescale": true},
  "faces": {"west": {"uv": [0, 0, 16, 16], "texture": "#plant"}, "east": {"uv": [0, 0, 16, 16], "texture": "#plant"}}}]}]]

local PLANT = "backport:azalea_plant"
local def = {id = "azalea", update = "caves_cliffs_1", java = "1.17", title = "Azalea", default = true, needs = {"azalea_leaves"},
             textures = {D.tex(PLANT, W.sapling(0x5f8f3c))}, blocks = {}, models = {}}
local SAPLINGS = {}
for i, k in ipairs({{"azalea", "Azalea", 0x5f8f3c}, {"flowering_azalea", "Flowering Azalea", 0x6f9f4c}}) do
  local key = "backport:" .. k[1]
  local top, side = key .. "_top", key .. "_side"
  def.textures[#def.textures + 1] = D.tex(top, W.leaves(0x80 + i, k[3]))
  def.textures[#def.textures + 1] = D.tex(side, W.leaves(0x90 + i, k[3]))
  local b = D.block(key, k[2], {hardness = 0, resistance = 0, tool = false, material = 3, sound = 3, transparent = true,
                                texture = {up = top, down = top, side = side}, tab = "minecraft:decorations", flammability = 60, ignite_odds = 30})
  b.boxes = {{0, 8, 0, 16, 16, 16}, {6, 0, 6, 10, 8, 10}}
  b.harvest_tier = 0
  def.blocks[#def.blocks + 1] = b
  def.models[#def.models + 1] = {block = key, layer = "cutout", json = MODEL:format(PLANT, PLANT, top, side)}
  SAPLINGS[key] = {item = key, soil = "dirt_clay", tree = function(level, x, y, z) return Trees.grow_named(level, x, y, z, "azalea") end}
end
def.SAPLINGS = SAPLINGS
function def.behaviour(ctx) plants.behaviour(ctx, {saplings = SAPLINGS}) end
return def
