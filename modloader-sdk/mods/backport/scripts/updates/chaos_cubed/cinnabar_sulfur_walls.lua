-- Java 26.2: the six cinnabar and sulfur walls (1.5 / 6, the game's WallBlock made of the block; 6 blocks -> 6 walls as the jar).
local W = require("lib.walls")
local def = {id = "cinnabar_sulfur_walls", update = "chaos_cubed", java = "26.2", title = "Cinnabar/sulfur walls", default = true,
             needs = {"cinnabar_sulfur"}, blocks = {}, recipes = {}}
for _, id in ipairs({"cinnabar", "sulfur"}) do
  for _, e in ipairs({{id, id}, {"polished_" .. id, "polished_" .. id}, {id .. "_bricks", id .. "_brick"}}) do
    local from, wall = "backport:" .. e[1], "backport:" .. e[2] .. "_wall"
    local name = (e[2]:gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end)) .. " Wall"
    def.blocks[#def.blocks + 1] = W.wall(wall, name, from, from, 1500, 6000)
    def.recipes[#def.recipes + 1] = W.recipe(wall, from, wall)
  end
end
return def
