-- Java 1.21 ominous bottle and Bad Omen. OminousBottleItem gives Bad Omen for 120000 ticks at the bottle's amplifier (levels I..V =
-- amplifier 0..4; five items here). A trial spawner turns a player's Bad Omen into Trial Omen of 18000 ticks per Bad Omen level
-- (TrialSpawnerStateData.TRIAL_OMEN_PER_BAD_OMEN_LEVEL, level = amplifier + 1; the amplifier is read with lce.player.effect_info and the Bad Omen
-- removed with lce.player.remove_effect) and becomes ominous (trial_chamber.lua does the swap).
-- Bad Omen's raid trigger (BadOmenMobEffect -> Raid Omen in a village) does not exist in 1.95: the effect only waits for a trial spawner.
-- 1.95 food needs at least 1 hunger point, so drinking also restores half a shank (Java: none). Vaults offer levels I..II (normal) and III..V (ominous). The empty glass bottle is returned.
local A = require("lib.art")
local items = require("art.items")
local c = A.c
local def = {
  id = "ominous_bottle", update = "tricky_trials", java = "1.21", title = "Ominous bottle", default = true,
  effects = {{key = "backport:bad_omen", name = "Bad Omen", color_rgb = 0x0b6138, beneficial = false}},
  textures = {}, items = {},
  LEVELS = 5, DURATION = 120000, TRIAL_OMEN_PER_LEVEL = 18000,
}
local PAL = {o = c(0x1f2a24), d = c(0x2f5a3c), m = c(0x4f8a52), l = c(0x86c07a), h = c(0xd8f0c8)}
for n = 1, def.LEVELS do
  local key = "backport:ominous_bottle_" .. n
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = A.paint(items.TEMPLATES.scrap, PAL)}
  def.items[#def.items + 1] = {key = key, name = "Ominous Bottle " .. ({"I", "II", "III", "IV", "V"})[n], texture = key, kind = 1, max_stack = 64,
    food_hunger = 1, food_saturation_milli = 0, use_ticks = 32, always_edible = true, drink = true, food_remainder = "minecraft:glass_bottle",
    food_effects = {{effect = "backport:bad_omen", duration = def.DURATION, amplifier = n - 1}}, creative_tab = "minecraft:brewing"}
end
-- Trial Omen duration for a Bad Omen amplifier
function def.trial_omen_ticks(amplifier) return def.TRIAL_OMEN_PER_LEVEL * ((amplifier or 0) + 1) end
return def
