-- Java 26.3: stairs and slabs of the 16 wool colours (0.8 / 0.8, no tool, wool sound, burns 30 / 60) and of the 16 concretes (1.8 / 1.8, any
-- pickaxe). Wool and concrete are one palette block each in 1.95 (the colour is the data value), so every stair stands on a hidden
-- item-less base block of its colour (stair_base) and the slabs are plain half slabs. Recipes as the jar: 6 blocks -> 4 stairs, 3 -> 6 slabs
-- (the stonecutter recipes are not added). Pictures: own colours here, Java's wool / concrete pictures in builds with the importer.
local D = require("lib.blockdef")
local art = require("art.blocks")
local COLOURS = {
  {"white", 0xf9fffe}, {"orange", 0xf9801d}, {"magenta", 0xc74ebd}, {"light_blue", 0x3ab3da}, {"yellow", 0xfed83d}, {"lime", 0x80c71f},
  {"pink", 0xf38baa}, {"gray", 0x474f52}, {"light_gray", 0x9d9d97}, {"cyan", 0x169c9c}, {"purple", 0x8932b8}, {"blue", 0x3c44aa},
  {"brown", 0x835432}, {"green", 0x5e7c16}, {"red", 0xb02e26}, {"black", 0x1d1d21},
}
local function title(c) return (c:gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end)) end
local def = {id = "wool_concrete_steps", update = "wilderness_bound", java = "26.3", title = "Wool/concrete steps", default = true,
             textures = {}, blocks = {}, recipes = {}}
local SLABS = {}
local KINDS = {
  {id = "wool", item = "minecraft:wool", t = {hardness = 800, resistance = 800, tool = false, material = 7, sound = 6, flammability = 60, ignite_odds = 30}},   -- Java setFlammable(wool, 30, 60): ignite 30, burn 60
  {id = "concrete", item = "minecraft:concrete", t = {hardness = 1800, resistance = 1800}},
}
for _, kind in ipairs(KINDS) do
  for i, c in ipairs(COLOURS) do
    local colour, rgb = c[1], c[2]
    local tex = ("backport:%s_%s"):format(colour, kind.id)
    local base = ("backport:%s_%s_stairs_base"):format(colour, kind.id)
    local stairs = ("backport:%s_%s_stairs"):format(colour, kind.id)
    local slab = ("backport:%s_%s_slab"):format(colour, kind.id)
    local cell = {item = kind.item, aux = i - 1}
    def.textures[#def.textures + 1] = D.tex(tex, art.plain(0x7000 + (kind.id == "wool" and 0 or 64) + i, rgb))
    def.blocks[#def.blocks + 1] = D.stair_base(base, tex, kind.t)
    local st = D.stairs(stairs, title(colour) .. " " .. title(kind.id) .. " Stairs", base, tex, kind.t)
    if kind.t.tool == false then st.harvest_tool, st.harvest_tier = nil, 0 end
    def.blocks[#def.blocks + 1] = st
    def.blocks[#def.blocks + 1] = D.slab(slab, title(colour) .. " " .. title(kind.id) .. " Slab", tex, kind.t)
    SLABS[#SLABS + 1] = slab
    def.recipes[#def.recipes + 1] = {key = stairs, result = stairs, count = 4, width = 3, height = 3,
                                     cells = {cell, false, false, cell, cell, false, cell, cell, cell}}
    def.recipes[#def.recipes + 1] = {key = slab, result = slab, count = 6, width = 3, height = 1, cells = {cell, cell, cell}}
  end
end
def.SLABS = SLABS
function def.behaviour(ctx) require("lib.slabs").behaviour(ctx, SLABS) end
return def
