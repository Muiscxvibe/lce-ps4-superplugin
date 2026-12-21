-- Java 1.16: blackstone, polished blackstone and polished blackstone brick slabs (all 2 / 6; the blocks are 1.5 / 6),
-- any pickaxe, 3 blocks -> 6 slabs; chiseled polished blackstone from two polished blackstone slabs (Java). (The stairs
-- are in blackstone.)
-- TODO(walls): blackstone, polished blackstone and polished brick walls need blocks agent B's wall shape.
-- TODO(stone buttons): the polished blackstone button and pressure plate: the button / plate shapes are the wooden ones
-- (a stone plate reacts to mobs and players only).
local D = require("lib.blockdef")
local BS, P, PB = "backport:blackstone", "backport:polished_blackstone", "backport:polished_blackstone_bricks"
local list = {
  {"backport:blackstone_slab", "Blackstone Slab", BS, {hardness = 2000, resistance = 6000},
    {up = "backport:blackstone_top", down = "backport:blackstone_top", side = BS}},   -- Java: blackstone_top on the top and bottom
  {"backport:polished_blackstone_slab", "Polished Blackstone Slab", P, {hardness = 2000, resistance = 6000}},
  {"backport:polished_blackstone_brick_slab", "Polished Blackstone Brick Slab", PB, {hardness = 2000, resistance = 6000}},
}
local def = {id = "blackstone_slabs", update = "nether", java = "1.16", title = "Blackstone slabs", default = true,
             needs = {"blackstone"}, blocks = {}, recipes = {}}
local SLABS = {}
for _, e in ipairs(list) do
  def.blocks[#def.blocks + 1] = D.slab(e[1], e[2], e[5] or e[3], e[4])
  def.recipes[#def.recipes + 1] = D.slab_recipe(e[1], e[3], e[1])
  SLABS[#SLABS + 1] = e[1]
end
local ps = "backport:polished_blackstone_slab"
def.recipes[#def.recipes + 1] = {key = "backport:chiseled_polished_blackstone", result = "backport:chiseled_polished_blackstone", count = 1,
                                 width = 1, height = 2, cells = {ps, ps}}
def.SLABS = SLABS
function def.behaviour(ctx) require("lib.slabs").behaviour(ctx, SLABS) end
return def
