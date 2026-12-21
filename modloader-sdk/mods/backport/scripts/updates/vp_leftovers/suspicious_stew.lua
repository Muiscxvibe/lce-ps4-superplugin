-- Java 1.14 suspicious stew: a bowl, a brown or red mushroom twice (two of either kind) and one flower make a stew that gives the flower's effect
-- when eaten (6 hunger, saturation 7.2, one in a stack, always edible, the bowl comes back). Java keeps the effect in the item; 1.95 items cannot carry it, so there is one
-- item per effect (ten, all named Suspicious Stew, one in the Creative menu). The numbers are Java's own: tools/oracle compares every recipe's flower with the
-- effect and duration the game gives it (SuspiciousEffectHolder). Flowers: the stock dandelion and the nine poppies, and cornflower, lily of the valley and
-- wither rose (flowers.lua). Not done: the golden dandelion, torchflower and eyeblossom recipes (their features are separate), the shelf mushroom, and the
-- eating effect of a stew from a dispenser or a trade (none exist).
local A = require("lib.art")
local c = A.c
-- effect, duration in ticks (Java), the flowers that give it: {item, data}
local STEWS = {
  {"saturation", 7, {{"minecraft:yellow_flower", 0}, {"minecraft:red_flower", 1}}, "Saturation"},
  {"night_vision", 100, {{"minecraft:red_flower", 0}}},
  {"fire_resistance", 60, {{"minecraft:red_flower", 2}}},
  {"blindness", 220, {{"minecraft:red_flower", 3}}},
  {"weakness", 140, {{"minecraft:red_flower", 4}, {"minecraft:red_flower", 5}, {"minecraft:red_flower", 6}, {"minecraft:red_flower", 7}}},
  {"regeneration", 140, {{"minecraft:red_flower", 8}}},
  {"jump_boost", 100, {{"backport:cornflower"}}},
  {"poison", 220, {{"backport:lily_of_the_valley"}}},
  {"wither", 140, {{"backport:wither_rose"}}},
}
local ROWS = {
  "................", "................", "................", "................", "................", "....o..hhh..o...", "...ohmmmmmmmho..", "..ohsssssssssmo.",
  "..ohsssssssssmo.", "...ohhmmmmmhmo..", "....oohhhhhmo...", ".....oommmmoo...", "......oooooo....", "................", "................", "................",
}
local def = {id = "suspicious_stew", update = "vp_leftovers", java = "1.14", title = "Suspicious stew", default = true, needs = {"flowers"},
             textures = {}, items = {}, recipes = {}}
local MUSH = {"minecraft:brown_mushroom", "minecraft:red_mushroom"}
local function slug(item, data) return (item:gsub("^%a+:", "")) .. (data and ("_" .. data) or "") end
for i, s in ipairs(STEWS) do
  local effect, ticks, flowers = s[1], s[2], s[3]
  local key = "backport:suspicious_stew_" .. effect
  local rgb = ({saturation = 0xe0c070, night_vision = 0x7a5ad0, fire_resistance = 0xe08a30, blindness = 0x9aa0a8, weakness = 0x8a8a98, regeneration = 0xe86a8a,
                jump_boost = 0x5ad07a, poison = 0x6ab03a, wither = 0x2a2a2e})[effect]
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = A.paint(ROWS, {o = c(0x2a1f18), h = c(0xc8b090), m = c(0x8a6a4a), s = c(rgb)})}
  def.items[#def.items + 1] = {key = key, name = "Suspicious Stew", texture = key, kind = 1, max_stack = 1, food_hunger = 6, food_saturation_milli = 600, use_ticks = 32,
    always_edible = true, food_remainder = "minecraft:bowl", food_effects = {{effect = "minecraft:" .. effect, duration = ticks, amplifier = 0}}, creative_tab = i == 1 and "minecraft:food" or nil}
  for _, f in ipairs(flowers) do
    local flower = f[2] and {item = f[1], aux = f[2]} or f[1]
    for a = 1, 2 do
      for b = a, 2 do   -- two mushrooms of either kind: brown + brown, brown + red, red + red
        def.recipes[#def.recipes + 1] = {key = ("%s_%s_%s%s"):format(key, slug(f[1], f[2]), a == 1 and "b" or "r", b == 1 and "b" or "r"), result = key, count = 1, shapeless = true,
          cells = {"minecraft:bowl", MUSH[a], MUSH[b], flower}}
      end
    end
  end
end
return def
