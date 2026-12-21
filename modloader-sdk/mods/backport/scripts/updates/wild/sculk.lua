-- Java 1.19: sculk (0.2, hoe; Java's loot table is empty except the block itself with Silk Touch, and it gives 1 xp without
-- Silk Touch: lib/loot.lua) and reinforced deepslate (hardness 55, blast resistance 1200, drops nothing; Java cannot mine it
-- with a drop, here it needs a diamond pickaxe).
local art = require("art.blocks")
local D = require("lib.blockdef")
local sculk = D.block("backport:sculk", "Sculk", {hardness = 200, resistance = 200, tool = "hoe", material = 3, sound = 6, no_drop = true})
local reinforced = D.block("backport:reinforced_deepslate", "Reinforced Deepslate", {hardness = 55000, resistance = 1200000, tier = 4, no_drop = true,
  texture = {up = "backport:reinforced_deepslate_top", down = "backport:reinforced_deepslate_bottom", side = "backport:reinforced_deepslate_side"}})
return {
  id = "sculk", update = "wild", java = "1.19", title = "Sculk", default = true,
  textures = {D.tex("backport:sculk", art.plain(0x5c01, 0x0d1e24)),
              D.tex("backport:reinforced_deepslate_top", art.chiseled(0x4a4f4a)), D.tex("backport:reinforced_deepslate_side", art.polished(0x50554f))},
  blocks = {sculk, reinforced},
  behaviour = function(ctx) require("lib.loot").behaviour(ctx, {xp = {["backport:sculk"] = {1, 1}}}) end,
}
