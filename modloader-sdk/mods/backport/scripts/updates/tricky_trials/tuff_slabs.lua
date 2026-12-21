-- Java 1.21: slabs of tuff, polished tuff and tuff bricks (1.5 / 6, any pickaxe; 3 blocks -> 6 slabs), and Java's recipes
-- for chiseled tuff (two tuff slabs) and chiseled tuff bricks (two tuff brick slabs).
-- Stairs: the game's StairBlock takes the default state of its base block, and tuff is one palette block with variants, so
-- each stair stands on a hidden item-less base block of the same look (stair_base) and the three stairs are exact.
-- TODO(walls): tuff, polished tuff and tuff brick walls need blocks agent B's wall shape.
local shared = require("shared.blocks")
local D = require("lib.blockdef")
local T = "backport:tuff"
local TUFF = {hardness = 1500, resistance = 6000}
local list = {
  {"backport:tuff_slab", "Tuff Slab", "backport:tuff", "tuff"},
  {"backport:polished_tuff_slab", "Polished Tuff Slab", "backport:polished_tuff", "polished_tuff"},
  {"backport:tuff_brick_slab", "Tuff Brick Slab", "backport:tuff_bricks", "tuff_bricks"},
}
local def = {id = "tuff_slabs", update = "tricky_trials", java = "1.21", title = "Tuff slabs", default = true,
             needs = {"tuff_blocks"}, uses = {"tuff_palette"}, blocks = {}, recipes = {}}
local function cell(name) return {item = T, aux = shared.tuff_data(name)} end
local SLABS = {}
for _, e in ipairs(list) do
  local base = e[1]:gsub("_slab$", "_stairs_base"):gsub("tuff_brick_", "tuff_bricks_")
  def.blocks[#def.blocks + 1] = D.stair_base(base, e[3], TUFF)
  local sk = e[1]:gsub("_slab$", "_stairs")
  def.blocks[#def.blocks + 1] = D.stairs(sk, e[2]:gsub(" Slab$", " Stairs"), base, e[3], TUFF)
  local sc = cell(e[4])
  def.recipes[#def.recipes + 1] = {key = sk, result = sk, count = 4, width = 3, height = 3, cells = {sc, false, false, sc, sc, false, sc, sc, sc}}

  def.blocks[#def.blocks + 1] = D.slab(e[1], e[2], e[3], TUFF)
  local c = cell(e[4])
  def.recipes[#def.recipes + 1] = {key = e[1], result = e[1], count = 6, width = 3, height = 1, cells = {c, c, c}}
  SLABS[#SLABS + 1] = e[1]
end
for _, r in ipairs({{"chiseled_tuff", "backport:tuff_slab"}, {"chiseled_tuff_bricks", "backport:tuff_brick_slab"}}) do
  def.recipes[#def.recipes + 1] = {key = "backport:" .. r[1] .. "_from_slabs", result = T, result_aux = shared.tuff_data(r[1]), count = 1,
                                   width = 1, height = 2, cells = {r[2], r[2]}}
end
def.SLABS = SLABS
function def.behaviour(ctx) require("lib.slabs").behaviour(ctx, SLABS) end
return def
