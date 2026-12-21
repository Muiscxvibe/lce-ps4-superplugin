-- Java stonecutter recipes between 1.95's own stone blocks (stone, cobblestone, bricks, sandstone, quartz, prismarine, granite ...) and their
-- stairs, slabs and chiselled forms; the recipes of Backport's blocks sit with their features. Rows: lib/stonecut_data.lua. Listed only (they are not
-- crafting-grid recipes): the stonecutter block's menu reads them from the recipe catalog.
return {id = "stonecutting", update = "vp_leftovers", java = "1.14", title = "Stonecutter recipes", default = true, recipes = {
  -- Java's 1.14 workstation recipe: three stone across the bottom, iron ingot above the center.
  {key = "backport:stonecutter", result = "minecraft:stonecutter2", count = 1, width = 3, height = 2,
   cells = {false, "minecraft:iron_ingot", false, "minecraft:stone", "minecraft:stone", "minecraft:stone"}},
},
  behaviour = function(ctx) require("lib.stonecutter_screen").install(ctx, lce) end}
