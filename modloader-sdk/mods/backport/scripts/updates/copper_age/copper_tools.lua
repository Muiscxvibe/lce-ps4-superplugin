-- Java 1.21.9 The Copper Age: copper sword, pickaxe, axe, shovel, hoe. Java's copper tier mines like stone with
-- durability 190, speed 5, enchantability 13 and stone's attack bonus; LCE's stone tier plus those numbers.
local art = require("art.items")
local I = "backport:copper_ingot"
local KIND = {sword = 2, pickaxe = 3, axe = 4, shovel = 5, hoe = 6}
local NAME = {sword = "Sword", pickaxe = "Pickaxe", axe = "Axe", shovel = "Shovel", hoe = "Hoe"}
local S = "minecraft:stick"
local SHAPE = {   -- 3x3 cells, false = empty (Java's tool patterns)
  sword = {false, I, false, false, I, false, false, S, false},
  pickaxe = {I, I, I, false, S, false, false, S, false},
  axe = {I, I, false, I, S, false, false, S, false},
  shovel = {false, I, false, false, S, false, false, S, false},
  hoe = {I, I, false, false, S, false, false, S, false},
}
local def = {
  id = "copper_tools", update = "copper_age", java = "1.21.9", title = "Copper tools", default = true,
  needs = {"copper"}, textures = {}, items = {}, recipes = {}, smelting = {},
}
for _, t in ipairs({"sword", "pickaxe", "axe", "shovel", "hoe"}) do
  local key = "backport:copper_" .. t
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = art["copper_" .. t]}
  def.items[#def.items + 1] = {key = key, name = "Copper " .. NAME[t], texture = key, kind = KIND[t], tier = 2,
    max_stack = 1, max_damage = 190, mining_speed_milli = 5000, enchantability = 13, repair_item = I,
    creative_tab = t == "sword" and "minecraft:combat" or "minecraft:tools"}
  def.recipes[#def.recipes + 1] = {key = "backport:copper_" .. t .. "_recipe", result = key, count = 1, width = 3, height = 3, cells = SHAPE[t]}
end
return def
