-- Java 1.16: crimson and warped nylium (0.4, any pickaxe, drop netherrack), warped wart block (1.0, hoe), shroomlight
-- (1.0, hoe, light 15) and soul soil (0.5, shovel).
local art = require("art.blocks")
local D = require("lib.blockdef")
local function nylium(kind, rgb, name)
  local k = "backport:" .. kind .. "_nylium"
  return k, D.block(k, name, {hardness = 400, resistance = 400, drop = "minecraft:netherrack",
    texture = {up = k, down = "backport:netherrack", side = k .. "_side"}}),
    {D.tex(k, art.plain(0x4e10 + #kind, rgb)), D.tex(k .. "_side", art.plain(0x4e20 + #kind, 0x6b2b2b))}
end
local ck, cb, ct = nylium("crimson", 0x8b1d1d, "Crimson Nylium")
local wk, wb, wt = nylium("warped", 0x2b7a6e, "Warped Nylium")
local textures = {D.tex("backport:netherrack", art.plain(0x4e01, 0x6b2b2b)),
                  D.tex("backport:warped_wart_block", art.plain(0x4e30, 0x177a73)),
                  D.tex("backport:shroomlight", art.plain(0x4e31, 0xf09a4a)),
                  D.tex("backport:soul_soil", art.plain(0x4e32, 0x4b3a2e))}
for _, t in ipairs(ct) do textures[#textures + 1] = t end
for _, t in ipairs(wt) do textures[#textures + 1] = t end
return {
  id = "nether_plants", update = "nether", java = "1.16", title = "Nylium, wart, soul soil", default = true,
  textures = textures,
  blocks = {
    cb, wb,
    D.block("backport:warped_wart_block", "Warped Wart Block", {hardness = 1000, resistance = 1000, tool = "hoe", material = 3, sound = 3}),
    D.block("backport:shroomlight", "Shroomlight", {hardness = 1000, resistance = 1000, tool = "hoe", light = 15, material = 3, sound = 3}),
    D.block("backport:soul_soil", "Soul Soil", {hardness = 500, resistance = 500, tool = "shovel", material = 3, sound = 7}),
  },
}
