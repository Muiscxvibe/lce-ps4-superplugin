-- Java 1.19: ochre, verdant and pearlescent froglights (hardness 0.3, blast resistance 0.3, light 15, any tool, placed
-- along the clicked face's axis like logs). In Java a frog eating a small magma cube drops one; Backport has no frogs yet,
-- so they are in the Creative menu only.
local art = require("art.blocks")
local D = require("lib.blockdef")
local KINDS = {
  {"ochre", "Ochre", 0xf0d58a},
  {"verdant", "Verdant", 0xa9d9a0},
  {"pearlescent", "Pearlescent", 0xe3c1e6},
}
local def = {id = "froglights", update = "wild", java = "1.19", title = "Froglights", default = true, textures = {}, blocks = {}}
for i, k in ipairs(KINDS) do
  local key = "backport:" .. k[1] .. "_froglight"
  def.textures[#def.textures + 1] = D.tex(key .. "_top", art.chiseled(k[3]))
  def.textures[#def.textures + 1] = D.tex(key .. "_side", art.plain(0x6f10 + i, k[3]))
  local b = D.block(key, k[2] .. " Froglight", {hardness = 300, resistance = 300, tool = "hoe", light = 15, sound = 5,
    texture = {up = key .. "_top", down = key .. "_top", side = key .. "_side"}})
  b.placement = 2
  def.blocks[#def.blocks + 1] = b
end
return def
