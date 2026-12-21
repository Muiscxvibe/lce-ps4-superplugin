-- Java 1.19 mangrove wood: mangrove log, stripped log, wood, stripped wood (2 / 2, axe, placed along the clicked face's
-- axis; an axe strips them), planks (2 / 3), stairs, slabs, fence, fence gate (2 / 3), trapdoor (3 / 3), button and
-- pressure plate (0.5) from lib/woodset.lua; mangrove leaves (0.2, hoe), mangrove roots (0.7, axe, burn odds 20) and
-- muddy mangrove roots (0.7, shovel, placed along an axis).
-- Mangrove wood burns (FireBlock odds and furnace fuel as Java, see lib/woodset.lua). Placed leaves never decay (Java:
-- placed leaves are persistent). Roots keep source water on the retail fluid layer. Not yet: propagule (a plant),
-- doors, signs, boats.
local W = require("lib.woodset")
local woods = require("art.wood")
local D = require("lib.blockdef")

local def = {id = "mangrove_wood", update = "wild", java = "1.19", title = "Mangrove wood", default = true,
             textures = {}, blocks = {}, recipes = {}}
local set = W.add(def, {id = "mangrove", name = "Mangrove", log = "log", wood = "wood", burns = true, door = true,
                        stem = 0x4d2a2a, planks = 0x7b3b3b, inner = 0x9a4b4b, seed = {0x5f31, 0x5f32}})
W.leaves(def, "backport:mangrove_leaves", "Mangrove Leaves", 0x4f8f3a, 0x41, true)

local ROOTS, MUDDY = "backport:mangrove_roots", "backport:muddy_mangrove_roots"
for _, t in ipairs({
    D.tex(ROOTS .. "_top", woods.roots(0x5a4330, 3)), D.tex(ROOTS .. "_side", woods.roots(0x5a4330, 7)),
    D.tex(MUDDY .. "_top", woods.roots(0x4a3f33, 5)), D.tex(MUDDY .. "_side", woods.roots(0x4a3f33, 9))}) do
  def.textures[#def.textures + 1] = t
end
local roots = D.block(ROOTS, "Mangrove Roots", {hardness = 700, resistance = 700, tool = "axe", material = 1, sound = 1, transparent = true, waterloggable = true,
                                                  flammability = W.BURN.planks, ignite_odds = W.IGNITE.planks, tab = "minecraft:decorations",
                                                  texture = {up = ROOTS .. "_top", down = ROOTS .. "_top", side = ROOTS .. "_side"}})
local muddy = D.block(MUDDY, "Muddy Mangrove Roots", {hardness = 700, resistance = 700, tool = "shovel", material = 3, sound = 2,
                                                       tab = "minecraft:decorations",
                                                       texture = {up = MUDDY .. "_top", down = MUDDY .. "_top", side = MUDDY .. "_side"}})
muddy.placement = 2
def.blocks[#def.blocks + 1] = roots
def.blocks[#def.blocks + 1] = muddy

def.STRIP, def.SLABS = set.strip, set.slabs

function def.behaviour(ctx)
  require("lib.slabs").behaviour(ctx, set.slabs)
  require("lib.loot").behaviour(ctx, {natural = def.NATURAL})
end

return def
