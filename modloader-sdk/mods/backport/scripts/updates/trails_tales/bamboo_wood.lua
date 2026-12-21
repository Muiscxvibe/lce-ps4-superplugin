-- Java 1.20 bamboo wood: block of bamboo and block of stripped bamboo (2 / 2, axe, placed along the clicked face's axis;
-- an axe strips it), bamboo planks (2 / 3) with stairs, slabs, fence, fence gate (2 / 3), trapdoor (3 / 3), button and
-- pressure plate (0.5), and bamboo mosaic (2 / 3) with its stairs and slabs, from lib/woodset.lua. A block of bamboo
-- makes 2 planks (Java). Two bamboo slabs stacked make a mosaic; 6 mosaic -> 4 stairs; 3 -> 6 slabs.
-- Everything burns: FireBlock odds 5 (blocks of bamboo) / 20 (planks, mosaic) and fuel as Java (300; slabs 150; buttons 100).
-- The bamboo item and plant (and so the 9 bamboo -> block of bamboo recipe), doors, signs and rafts are not here: bamboo
-- is a plant that needs its own shape; the block is in the Creative menu.
local W = require("lib.woodset")
local woods = require("art.wood")
local D = require("lib.blockdef")

local def = {id = "bamboo_wood", update = "trails_tales", java = "1.20", title = "Bamboo wood", default = true,
             textures = {}, blocks = {}, recipes = {}}
local set = W.add(def, {id = "bamboo", name = "Bamboo", log = "block", burns = true, door = true, planks_per_log = 2,
  names = {log = "Block of Bamboo", stripped = "Block of Stripped Bamboo"},
  stem = 0x7a9a2e, planks = 0xcbbd63, inner = 0xc9b94c,
  art = {log = woods.bamboo_side(0x7a9a2e), log_top = woods.bamboo_top(0xb3b24a), stripped = woods.bamboo_side(0xc9b94c),
         stripped_top = woods.bamboo_top(0xd2c35a), planks = require("art.blocks").bricks(0xcbbd63), trapdoor = require("art.blocks").tiles(0xcbbd63)}})

local M, MS, ML = "backport:bamboo_mosaic", "backport:bamboo_mosaic_stairs", "backport:bamboo_mosaic_slab"
local WOOD = {hardness = 2000, resistance = 3000, tool = "axe", material = 1, sound = 1, flammability = W.BURN.planks, ignite_odds = W.IGNITE.planks}
def.textures[#def.textures + 1] = D.tex(M, woods.mosaic(0xc2b45c))
def.blocks[#def.blocks + 1] = D.block(M, "Bamboo Mosaic", WOOD)
def.blocks[#def.blocks + 1] = D.stairs(MS, "Bamboo Mosaic Stairs", M, nil, WOOD)
def.blocks[#def.blocks + 1] = D.slab(ML, "Bamboo Mosaic Slab", M, WOOD)
def.fuels[#def.fuels + 1] = {item = M, burn_ticks = W.FUEL.planks}
def.fuels[#def.fuels + 1] = {item = MS, burn_ticks = W.FUEL.stairs}
def.fuels[#def.fuels + 1] = {item = ML, burn_ticks = W.FUEL.slab}
local slab = set.slab
def.recipes[#def.recipes + 1] = {key = M, result = M, count = 1, width = 1, height = 2, cells = {slab, slab}}
def.recipes[#def.recipes + 1] = D.stairs_recipe(MS, M, MS)
def.recipes[#def.recipes + 1] = D.slab_recipe(ML, M, ML)

local SLABS = {set.slab, ML}
def.STRIP, def.SLABS = set.strip, SLABS

function def.behaviour(ctx)
  require("lib.slabs").behaviour(ctx, SLABS)
end

return def
