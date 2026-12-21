-- Java 1.21.9 The Copper Age: copper armour. Java's numbers: protection 2 / 4 / 3 / 1, durability 11 x (11, 16, 15,
-- 13) = 121 / 176 / 165 / 143, enchantability 8, no toughness, repaired with copper ingots; crafted like iron armour.
-- Not yet: the copper look when worn (1.95's fixed worn-texture table; worn copper shows the iron layers until that
-- lookup is hooked).
local art = require("art.items")
local C = "backport:copper_ingot"
local PIECES = {
  {"helmet", "Helmet", 7, 2, 121, {C, C, C, C, false, C}, 3, 2},
  {"chestplate", "Chestplate", 8, 4, 176, {C, false, C, C, C, C, C, C, C}, 3, 3},
  {"leggings", "Leggings", 9, 3, 165, {C, C, C, C, false, C, C, false, C}, 3, 3},
  {"boots", "Boots", 10, 1, 143, {C, false, C, C, false, C}, 3, 2},
}
local def = {
  id = "copper_armor", update = "copper_age", java = "1.21.9", title = "Copper armour", default = true,
  needs = {"copper"}, textures = {}, items = {}, recipes = {},
}
local armor_art = require("lib.armor_art")
for layer = 1, 2 do   -- worn pictures (Java: equipment/humanoid and humanoid_leggings)
  def.textures[#def.textures + 1] = {key = "backport:copper_layer_" .. layer, atlas = "armor", rgba = armor_art.layer(0xc8714b, 0x8f4a2f)}
end
for _, p in ipairs(PIECES) do
  local key = "backport:copper_" .. p[1]
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = art.copper_ingot}
  def.items[#def.items + 1] = {key = key, name = "Copper " .. p[2], texture = key, kind = p[3], max_stack = 1,
    armor_points = p[4], max_damage = p[5], enchantability = 8, armor_texture = "backport:copper_layer_1", armor_texture_legs = "backport:copper_layer_2", repair_item = C,
    creative_tab = "minecraft:combat"}
  def.recipes[#def.recipes + 1] = {key = key, result = key, count = 1, width = p[7], height = p[8], cells = p[6]}
end
return def
