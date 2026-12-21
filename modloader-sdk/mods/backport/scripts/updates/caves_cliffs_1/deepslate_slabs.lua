-- Java 1.17: slabs of cobbled deepslate, polished deepslate, deepslate bricks and deepslate tiles (3.5 / 6, any pickaxe;
-- 3 blocks -> 6 slabs), and the Java recipe for chiseled deepslate: two cobbled deepslate slabs, stacked.
-- TODO(walls): the four deepslate walls need blocks agent B's wall shape. (The stairs are in deepslate_family.)
local D = require("lib.blockdef")
local C, P, B, T = "backport:cobbled_deepslate", "backport:polished_deepslate", "backport:deepslate_bricks", "backport:deepslate_tiles"
local SLAB = {hardness = 3500, resistance = 6000}
local list = {
  {"backport:cobbled_deepslate_slab", "Cobbled Deepslate Slab", C},
  {"backport:polished_deepslate_slab", "Polished Deepslate Slab", P},
  {"backport:deepslate_brick_slab", "Deepslate Brick Slab", B},
  {"backport:deepslate_tile_slab", "Deepslate Tile Slab", T},
}
local def = {id = "deepslate_slabs", update = "caves_cliffs_1", java = "1.17", title = "Deepslate slabs", default = true,
             needs = {"deepslate_family"}, blocks = {}, recipes = {}}
local SLABS = {}
for _, e in ipairs(list) do
  def.blocks[#def.blocks + 1] = D.slab(e[1], e[2], e[3], SLAB)
  def.recipes[#def.recipes + 1] = D.slab_recipe(e[1], e[3], e[1])
  SLABS[#SLABS + 1] = e[1]
end
local cs = "backport:cobbled_deepslate_slab"
def.recipes[#def.recipes + 1] = {key = "backport:chiseled_deepslate", result = "backport:chiseled_deepslate", count = 1, width = 1, height = 2, cells = {cs, cs}}
def.SLABS = SLABS
function def.behaviour(ctx) require("lib.slabs").behaviour(ctx, SLABS) end
return def
