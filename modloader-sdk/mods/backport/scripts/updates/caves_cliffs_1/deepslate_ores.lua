-- Java 1.17: deepslate coal, copper, iron, gold, redstone, lapis, emerald and diamond ores (hardness 4.5, blast resistance 3;
-- tools as the stone ores: coal any pickaxe, copper / iron / lapis stone, gold / redstone / emerald / diamond iron).
-- Loot as the jar's tables, rolled by the game's own drop path (so Fortune and Silk Touch apply): coal, raw iron, raw gold,
-- emerald and diamond 1 with Java's ore_drops bonus; raw copper 2-5 with ore_drops; redstone 4-5 plus up to Fortune more;
-- lapis 4-9 lapis (dye data 4) with ore_drops. Experience (coal 0-2, lapis 2-5, redstone 1-5, emerald and diamond 3-7) is
-- paid to the player on breaking without Silk Touch (lib/loot.lua). Not done: redstone ore glowing when touched. Not
-- generated: 1.95 has no deepslate layer; they are in the Creative menu.
local art = require("art.ores")
local D = require("lib.blockdef")
local Loot = require("lib.loot")
local def = {id = "deepslate_ores", update = "caves_cliffs_1", java = "1.17", title = "Deepslate ores", default = true,
             needs = {"deepslate", "copper", "raw_metals"}, textures = {}, blocks = {}}
-- id, name, ore colour, tool tier (1 any pickaxe, 2 stone, 3 iron), item, min, max, bonus, xp {min, max}, data of the item
local ORES = {
  {"coal", "Coal", 0x16161a, 1, "minecraft:coal", 1, 1, "ore_drops", {0, 2}},
  {"copper", "Copper", 0xc2693f, 2, "backport:raw_copper", 2, 5, "ore_drops"},
  {"iron", "Iron", 0xd2a98b, 2, "backport:raw_iron", 1, 1, "ore_drops"},
  {"gold", "Gold", 0xf1cb3d, 3, "backport:raw_gold", 1, 1, "ore_drops"},
  {"redstone", "Redstone", 0xd01818, 3, "minecraft:redstone", 4, 5, "uniform", {1, 5}},
  {"lapis", "Lapis Lazuli", 0x2f56c8, 2, "minecraft:dye", 4, 9, "ore_drops", {2, 5}, 4},
  {"emerald", "Emerald", 0x2fd05a, 3, "minecraft:emerald", 1, 1, "ore_drops", {3, 7}},
  {"diamond", "Diamond", 0x5eead9, 3, "minecraft:diamond", 1, 1, "ore_drops", {3, 7}},
}
local XP = {}
for i, o in ipairs(ORES) do
  local key = "backport:deepslate_" .. o[1] .. "_ore"
  def.textures[#def.textures + 1] = D.tex(key, art.ore(0x100 + i, o[3]))
  local b = D.block(key, "Deepslate " .. o[2] .. " Ore", {hardness = 4500, resistance = 3000, tier = o[4],
    loot = {{item = o[5], min = o[6], max = o[7], bonus = o[8], bonus_mult = o[8] == "uniform" and 1 or nil}}, drop_aux = o[10]})
  def.blocks[#def.blocks + 1] = b
  if o[9] then XP[key] = o[9] end
end
def.XP = XP
function def.behaviour(ctx) Loot.behaviour(ctx, {xp = XP}) end
return def
