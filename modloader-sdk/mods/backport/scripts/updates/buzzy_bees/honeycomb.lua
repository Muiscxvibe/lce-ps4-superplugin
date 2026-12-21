-- Java 1.15: honeycomb and honeycomb block (0.6; 4 honeycomb -> 1 block). Honeycomb comes from bee nests in Java; until
-- bees exist it is in the Creative menu.
local art = require("art.blocks")
local items = require("art.items")
local D = require("lib.blockdef")
local H = "backport:honeycomb"
return {
  id = "honeycomb", update = "buzzy_bees", java = "1.15", title = "Honeycomb block", default = true,
  textures = {{key = H, atlas = "items", art = items.honeycomb}, D.tex("backport:honeycomb_block", art.tiles(0xe59a2c))},
  items = {{key = H, name = "Honeycomb", texture = H, creative_tab = "minecraft:materials"}},
  blocks = {D.block("backport:honeycomb_block", "Honeycomb Block", {hardness = 600, resistance = 600, tool = false, material = 3, sound = 6})},
  recipes = {D.square("backport:honeycomb_block", H, "backport:honeycomb_block", 1)},
}
