-- Java 1.21.6 Chase the Skies: saddles are craftable from 3 leather and 1 iron ingot (" L " / "LIL").
-- Produces the stock saddle, so it spends no item slot.
local L, I = "minecraft:leather", "minecraft:iron_ingot"
return {
  id = "saddle_recipe", update = "chase_the_skies", java = "1.21.6", title = "Saddle recipe", default = true,
  recipes = {
    {key = "backport:saddle", result = "minecraft:saddle", count = 1, width = 3, height = 2, cells = {false, L, false, L, I, L}},
  },
}
