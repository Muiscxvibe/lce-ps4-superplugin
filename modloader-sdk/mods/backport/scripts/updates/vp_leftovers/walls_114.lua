-- Java 1.14 walls that the 1.95 image lacks (it has only the cobblestone wall and its mossy variant): brick, stone brick, mossy stone brick, nether brick,
-- red nether brick, sandstone, red sandstone, end stone brick, prismarine, granite, diorite and andesite. The game's WallBlock made of the stock block
-- (taking its hardness, blast resistance, sound and material; the numbers below are Java's, which the oracle checks: tools/oracle). Recipe: 6 of the
-- block -> 6 walls. Where the base takes a data value (stone brick, granite ...) the recipe names it. The pictures are drawn here; a private build swaps
-- in the real ones (tools/java_textures.json). Not done: the stonecutter recipes (1:1) are generated data for blocks that exist (stonecut_data.lua).
local art = require("art.blocks")
local D = require("lib.blockdef")
local W = require("lib.walls")
-- id, name, stock block, data value, picture colour, hardness, resistance
local WALLS = {
  {"brick", "Brick", "minecraft:brick_block", nil, 0x9a5a4a, 2000, 6000},
  {"stone_brick", "Stone Brick", "minecraft:stonebrick", 0, 0x7d7d7d, 1500, 6000},
  {"mossy_stone_brick", "Mossy Stone Brick", "minecraft:stonebrick", 1, 0x6d7d62, 1500, 6000},
  {"nether_brick", "Nether Brick", "minecraft:nether_brick", nil, 0x2e1a1d, 2000, 6000},
  {"red_nether_brick", "Red Nether Brick", "minecraft:red_nether_brick", nil, 0x5a1a1d, 2000, 6000},
  {"sandstone", "Sandstone", "minecraft:sandstone", 0, 0xd9cc9a, 800, 800},
  {"red_sandstone", "Red Sandstone", "minecraft:red_sandstone", 0, 0xb5651d, 800, 800},
  {"end_stone_brick", "End Stone Brick", "minecraft:end_bricks", nil, 0xdbe0a5, 3000, 9000},
  {"prismarine", "Prismarine", "minecraft:prismarine", 0, 0x5a9a8a, 1500, 6000},
  {"granite", "Granite", "minecraft:stone", 1, 0x9a6a58, 1500, 6000},
  {"diorite", "Diorite", "minecraft:stone", 3, 0xbdbdbd, 1500, 6000},
  {"andesite", "Andesite", "minecraft:stone", 5, 0x8a8a8a, 1500, 6000},
}
local def = {id = "walls_114", update = "vp_leftovers", java = "1.14", title = "1.14 walls", default = true, textures = {}, blocks = {}, recipes = {}}
for i, w in ipairs(WALLS) do
  local key, tex = "backport:" .. w[1] .. "_wall", "backport:" .. w[1] .. "_wall_side"
  def.textures[#def.textures + 1] = D.tex(tex, art.plain(0x1140 + i, w[5]))
  def.blocks[#def.blocks + 1] = W.wall(key, w[2] .. " Wall", w[3], tex, w[6], w[7])
  local cell = w[4] and {item = w[3], aux = w[4]} or w[3]
  def.recipes[#def.recipes + 1] = W.recipe(key, cell, key)
end
return def
