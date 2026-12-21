-- Java 1.16: netherite armour. Java's numbers: protection 3 / 8 / 6 / 3, toughness 3 per piece, durability 37 x
-- (11, 16, 15, 13) = 407 / 592 / 555 / 481, enchantability 15, repaired with netherite ingots. Like the tools, the
-- upgrade is a shapeless craft (diamond piece + ingot): 1.95's smithing table has no screen yet; the craft keeps enchantments, name, repair cost and wear (lib/smithing.lua).
-- Not yet: knockback resistance 0.1 per piece, the netherite look when worn (1.95 picks the worn texture from a fixed
-- 6-name table; worn netherite shows the diamond layers until that lookup is hooked), fire-proof dropped items.
local art = require("art.items")
local PIECES = {{"helmet", "Helmet", 7, 3, 407}, {"chestplate", "Chestplate", 8, 8, 592}, {"leggings", "Leggings", 9, 6, 555},
                {"boots", "Boots", 10, 3, 481}}
local def = {
  id = "netherite_armor", update = "nether", java = "1.16", title = "Netherite armour", default = true,
  needs = {"netherite_materials"}, textures = {}, items = {}, recipes = {},
}
local armor_art = require("lib.armor_art")
for layer = 1, 2 do   -- worn pictures (Java: equipment/humanoid and humanoid_leggings)
  def.textures[#def.textures + 1] = {key = "backport:netherite_layer_" .. layer, atlas = "armor", rgba = armor_art.layer(0x4a4446, 0x2f2b2c)}
end
for _, p in ipairs(PIECES) do
  local key = "backport:netherite_" .. p[1]
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = art.netherite_ingot}
  def.items[#def.items + 1] = {key = key, name = "Netherite " .. p[2], texture = key, kind = p[3], max_stack = 1, craft_hook = true,
    armor_points = p[4], max_damage = p[5], armor_toughness_milli = 3000, enchantability = 15,
    armor_texture = "backport:netherite_layer_1", armor_texture_legs = "backport:netherite_layer_2", repair_item = "backport:netherite_ingot", creative_tab = "minecraft:combat"}
  def.recipes[#def.recipes + 1] = {key = "backport:upgrade_" .. p[1], result = key, count = 1, shapeless = true,
    cells = {"minecraft:diamond_" .. p[1], "backport:netherite_ingot"}}
end
local recipes = {}
for _, p in ipairs(PIECES) do recipes["backport:upgrade_" .. p[1]] = true end
function def.behaviour(ctx)
  local ids
  require("lib.smithing").install(ctx, recipes, function(id)
    if not ids then ids = {}; for _, p in ipairs(PIECES) do local n = lce.resolve_item("minecraft:diamond_" .. p[1]); if n and n > 0 then ids[n] = true end end end
    return ids[id]
  end)
end
return def
