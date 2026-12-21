-- Java 1.16: netherite sword, pickaxe, axe, shovel, hoe. Java's netherite tier is diamond's mining level with
-- durability 2031, speed 9, enchantability 15 and +1 attack damage; LCE's diamond tier plus those numbers gives the
-- same tools. Approximation: the upgrade is a shapeless craft (diamond tool + ingot) because 1.95's smithing table
-- has no screen yet; the craft keeps enchantments, name, repair cost and wear (lib/smithing.lua).
local art = require("art.items")
local KIND = {sword = 2, pickaxe = 3, axe = 4, shovel = 5, hoe = 6}
local NAME = {sword = "Sword", pickaxe = "Pickaxe", axe = "Axe", shovel = "Shovel", hoe = "Hoe"}
local def = {
  id = "netherite_tools", update = "nether", java = "1.16", title = "Netherite tools", default = true,
  needs = {"netherite_materials"}, textures = {}, items = {}, recipes = {},
}
for _, t in ipairs({"sword", "pickaxe", "axe", "shovel", "hoe"}) do
  local key = "backport:netherite_" .. t
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = art["netherite_" .. t]}
  def.items[#def.items + 1] = {key = key, name = "Netherite " .. NAME[t], texture = key, kind = KIND[t], tier = 4,
    max_stack = 1, craft_hook = true, max_damage = 2031, mining_speed_milli = 9000, attack_bonus_milli = 1000, enchantability = 15,
    repair_item = "backport:netherite_ingot", creative_tab = t == "sword" and "minecraft:combat" or "minecraft:tools"}
  def.recipes[#def.recipes + 1] = {key = "backport:upgrade_" .. t, result = key, count = 1, shapeless = true,
    cells = {"minecraft:diamond_" .. t, "backport:netherite_ingot"}}
end
local recipes = {}
for _, t in ipairs({"sword", "pickaxe", "axe", "shovel", "hoe"}) do recipes["backport:upgrade_" .. t] = true end
function def.behaviour(ctx)
  local ids
  require("lib.smithing").install(ctx, recipes, function(id)
    if not ids then ids = {}; for _, t in ipairs({"sword", "pickaxe", "axe", "shovel", "hoe"}) do local n = lce.resolve_item("minecraft:diamond_" .. t); if n and n > 0 then ids[n] = true end end end
    return ids[id]
  end)
end
return def
