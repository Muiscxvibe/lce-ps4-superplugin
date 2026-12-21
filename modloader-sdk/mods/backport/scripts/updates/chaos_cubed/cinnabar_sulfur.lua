-- Java 26.2 cinnabar and sulfur (numbers read from the 26.3 client jar): cinnabar / sulfur, polished, bricks and chiseled,
-- all hardness 1.5, blast resistance 6, any pickaxe; stairs and slabs of the plain, polished and brick blocks. Recipes
-- (the jar's): 4 base -> 4 polished; 4 polished -> 4 bricks; 6 -> 4 stairs; 3 -> 6 slabs; chiseled = two slabs of the base
-- (cinnabar slab / sulfur slab) stacked. Java also cuts them in a stonecutter, which 1.95 does not have.
-- TODO(walls): the walls need blocks agent B's wall shape. Potent sulfur, sulfur spikes and the cube are not here.
local art = require("art.blocks")
local D = require("lib.blockdef")
local def = {id = "cinnabar_sulfur", update = "chaos_cubed", java = "26.2", title = "Cinnabar and sulfur", default = true,
             textures = {}, blocks = {}, recipes = {}}
local SLABS = {}
local MAT = {{"cinnabar", "Cinnabar", 0x9d3029, 0x71}, {"sulfur", "Sulfur", 0xd6c43c, 0x72}}
local N = {hardness = 1500, resistance = 6000}
for _, m in ipairs(MAT) do
  local id, name, rgb, seed = m[1], m[2], m[3], m[4]
  local base, pol, bricks, chis = "backport:" .. id, "backport:polished_" .. id, "backport:" .. id .. "_bricks", "backport:chiseled_" .. id
  def.textures[#def.textures + 1] = D.tex(base, art.plain(0x6c00 + seed, rgb))
  def.textures[#def.textures + 1] = D.tex(pol, art.polished(rgb))
  def.textures[#def.textures + 1] = D.tex(bricks, art.bricks(rgb))
  def.textures[#def.textures + 1] = D.tex(chis, art.chiseled(rgb))
  for _, b in ipairs({{base, name}, {pol, "Polished " .. name}, {bricks, name .. " Bricks"}, {chis, "Chiseled " .. name}}) do
    def.blocks[#def.blocks + 1] = D.block(b[1], b[2], N)
  end
  local steps = {{base, name, id}, {pol, "Polished " .. name, "polished_" .. id}, {bricks, name .. " Brick", id .. "_brick"}}
  for _, s in ipairs(steps) do
    local stairs, slab = "backport:" .. s[3] .. "_stairs", "backport:" .. s[3] .. "_slab"
    def.blocks[#def.blocks + 1] = D.stairs(stairs, s[2] .. " Stairs", s[1], nil, N)
    def.blocks[#def.blocks + 1] = D.slab(slab, s[2] .. " Slab", s[1], N)
    SLABS[#SLABS + 1] = slab
    def.recipes[#def.recipes + 1] = D.stairs_recipe(stairs, s[1], stairs)
    def.recipes[#def.recipes + 1] = D.slab_recipe(slab, s[1], slab)
  end
  def.recipes[#def.recipes + 1] = D.square(pol, base, pol)
  def.recipes[#def.recipes + 1] = D.square(bricks, pol, bricks)
  local slab = "backport:" .. id .. "_slab"
  def.recipes[#def.recipes + 1] = {key = chis, result = chis, count = 1, width = 1, height = 2, cells = {slab, slab}}
end
def.SLABS = SLABS
function def.behaviour(ctx) require("lib.slabs").behaviour(ctx, SLABS) end
return def
