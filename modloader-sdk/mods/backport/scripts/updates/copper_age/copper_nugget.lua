-- Java 1.21.9 The Copper Age: copper nugget, 9 nuggets <-> 1 ingot, and smelting a copper tool or armour piece gives a
-- nugget (0.1 xp, Java's copper_nugget_from_smelting). The smelting rows need the copper tools / armour; they are left
-- out without them. Not here: the spear, copper horse and nautilus armour (not in 1.95) and the blast furnace row.
local art = require("art.items")
local I, N = "backport:copper_ingot", "backport:copper_nugget"
local def = {
  id = "copper_nugget", update = "copper_age", java = "1.21.9", title = "Copper nugget", default = true,
  needs = {"copper"},
  textures = {{key = N, atlas = "items", art = art.copper_nugget}},
  items = {{key = N, name = "Copper Nugget", texture = N, creative_tab = "minecraft:materials"}},
  recipes = {
    {key = "backport:copper_ingot_from_nuggets", result = I, count = 1, width = 3, height = 3, cells = {N, N, N, N, N, N, N, N, N}},
    {key = "backport:copper_nuggets", result = N, count = 9, shapeless = true, cells = {I}},
  },
  smelting = {},
}
for _, t in ipairs({"sword", "pickaxe", "axe", "shovel", "hoe"}) do
  def.smelting[#def.smelting + 1] = {key = "backport:copper_nugget_from_" .. t, input = "backport:copper_" .. t,
    result = N, count = 1, xp_milli = 100, when = "copper_tools"}
end
for _, t in ipairs({"helmet", "chestplate", "leggings", "boots"}) do
  def.smelting[#def.smelting + 1] = {key = "backport:copper_nugget_from_" .. t, input = "backport:copper_" .. t,
    result = N, count = 1, xp_milli = 100, when = "copper_armor"}
end
return def
