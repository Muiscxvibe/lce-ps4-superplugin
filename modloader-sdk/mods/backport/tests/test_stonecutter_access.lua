-- The stock workstation block opens for the acting player; both resource names resolve through the block API.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local Stone = require("lib.stonecutter_screen")
local feature = dofile("mods/backport/scripts/updates/vp_leftovers/stonecutting.lua")
local registry = require("lib.registry")
local vanilla = assert(io.open("tools/data/vanilla_195.json", "rb")):read("*a")
local recipe = assert(feature.recipes[1])
assert(recipe.key == "backport:stonecutter" and recipe.result == "minecraft:stonecutter2" and recipe.count == 1)
assert(recipe.width == 3 and recipe.height == 2)
assert(recipe.cells[1] == false and recipe.cells[2] == "minecraft:iron_ingot" and recipe.cells[3] == false)
assert(recipe.cells[4] == "minecraft:stone" and recipe.cells[5] == "minecraft:stone" and recipe.cells[6] == "minecraft:stone")
assert(vanilla:match('"id": 1128,%s*"name": "stonecutter2",%s*"block": 360'), "stonecutter result must use the stock item/block registry row")
assert(vanilla:match('"id": 265,%s*"name": "iron_ingot"'), "iron input must resolve in the stock item registry")
assert(vanilla:match('"id": 1,%s*"name": "stone",%s*"block": 1'), "stone input must resolve in the stock item/block registry")
local registered = false
for _, row in ipairs(registry.work({feature})) do
  if row.kind == "recipe" and row.entry.key == "backport:stonecutter" then registered = true end
end
assert(registered, "the workstation crafting recipe must enter the normal recipe registration list")

local player = {slots = {}, cursor = {item_id = 0, count = 0}}
local opened
local api = {
  -- Model a stock build exposing only the legacy registry name.
  resolve_block = function(key) return key == "minecraft:stonecutter2" and 360 or -1 end,
  resolve_item = function() return -1 end,
  stonecutting_recipes = function() return {}, 0 end,
  stonecutting_take = function() return false, -1 end,
  player = {
    get_slot = function() return {item_id = 0, count = 0}, 0 end,
    set_slot = function() return 0 end,
    clear_slot = function() return 0 end,
    get_cursor = function() return player.cursor, 0 end,
    set_cursor = function() return true, 0 end,
  },
  screen = {
    AREA_SCREEN = 0, AREA_INVENTORY = 1, CLICK_PICKUP = 0, CLICK_QUICK_MOVE = 1,
    open = function(desc) opened = desc; return 4, 0 end,
    get = function() return {item = 0, count = 0, aux = 0}, 0 end,
    set = function() return 0 end,
  },
}
local use
Stone.install({on = function(name, fn) assert(name == "BlockUse"); use = fn end}, api)
assert(use({block = 360, player = player}) == true)
assert(opened and opened.player == player and opened.title == "Stonecutter")
assert(use({block = 999, player = player}) == nil)

-- The SDK's lost-close path passes no player; RETURN_ITEMS therefore cannot issue the preview/control slots to an inventory.
-- The ordinary close callback clears them before RETURN_ITEMS refunds remaining contents (covered in test_stonecutter_screen.lua).
opened.on_close({screen = 4, player = nil, reason = 2})
print("stonecutter access: workstation recipe and stock block path ok")
