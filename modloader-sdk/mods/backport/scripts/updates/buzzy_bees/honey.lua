-- Java 1.15: honey bottle (drink: 6 hunger, saturation 1.2, 2 s = 40 ticks to drink, stacks to 16) and honey block (hardness 0).
-- 4 honey bottles -> 1 honey block; 1 honey block + 4 glass bottles -> 4 honey bottles; 1 honey bottle -> 3 sugar.
-- The honey block is Java's: its model (a see-through shell around an inner cube, translucent), collision box 1,0,1 to
-- 15,15,15, speed factor 0.4, jump factor 0.5, fall damage x0.2 and the wall slide (HoneyBlock.entityInside).
-- The bottle is drunk (drink animation), can be drunk when full (Java startUsingInstantly), cures poison and gives the glass
-- bottle back (HoneyBottleItem.finishUsingItem). Pistons pull honey and what touches it, as slime (not slime itself).
-- Moving honey carries the entities standing on it (Java moveStuckEntities, plugin/stickypiston_lce.cpp). Not yet: honey sounds and particles.
local art = require("art.blocks")
local items = require("art.items")
local D = require("lib.blockdef")
local HB, HK, GB = "backport:honey_bottle", "backport:honey_block", "minecraft:glass_bottle"
-- The world draws the honey block from its model (below); the item is the game's 3D cube with the honey pictures, as
-- Java's honey block item is a cube (model item = "cube").
local block = D.block(HK, "Honey Block", {hardness = 0, resistance = 0, tool = false, material = 5, sound = 6,
  texture = {up = "backport:honey_block_top", down = "backport:honey_block_bottom", side = "backport:honey_block_side"}})
block.transparent = true
block.boxes = {{1, 0, 1, 15, 15, 15}}             -- Java HoneyBlock SHAPE: entities sink 1/16 in and touch the sides
block.speed_factor_milli = 400                   -- Block.Properties.speedFactor(0.4F)
block.jump_factor_milli = 500                    -- .jumpFactor(0.5F)
block.fall_damage_milli = 200                    -- fallOn: causeFallDamage(fallDistance, 0.2F)
block.honey_slide = true                         -- entityInside: isSlidingDown -> doSlideMovement
block.full_outline = true                        -- Java only sets the collision shape: the outline stays the full block
block.piston_sticky = true                       -- PistonStructureResolver.isSticky (honey or slime; they don't stick together)
-- assets/minecraft/models/block/honey_block.json, as in the Java jar (render type translucent).
local MODEL = [[{"textures": {"particle": "backport:honey_block_top", "down": "backport:honey_block_bottom",
  "up": "backport:honey_block_top", "side": "backport:honey_block_side"},
 "elements": [
  {"from": [0, 0, 0], "to": [16, 16, 16], "faces": {
    "down": {"texture": "#down", "cullface": "down"}, "up": {"texture": "#down", "cullface": "up"},
    "north": {"texture": "#down", "cullface": "north"}, "south": {"texture": "#down", "cullface": "south"},
    "west": {"texture": "#down", "cullface": "west"}, "east": {"texture": "#down", "cullface": "east"}}},
  {"from": [1, 1, 1], "to": [15, 15, 15], "faces": {
    "down": {"uv": [1, 1, 15, 15], "texture": "#down"}, "up": {"uv": [1, 1, 15, 15], "texture": "#up"},
    "north": {"uv": [1, 1, 15, 15], "texture": "#side"}, "south": {"uv": [1, 1, 15, 15], "texture": "#side"},
    "west": {"uv": [1, 1, 15, 15], "texture": "#side"}, "east": {"uv": [1, 1, 15, 15], "texture": "#side"}}}
 ]}]]
return {
  id = "honey", update = "buzzy_bees", java = "1.15", title = "Honey", default = true,
  textures = {
    {key = HB, atlas = "items", art = items.honey_bottle},
    D.tex("backport:honey_block_top", art.tiles(0xf3b33a)), D.tex("backport:honey_block_side", art.polished(0xe99f2a)),
    D.tex("backport:honey_block_bottom", art.tiles(0xf3b33a)),
  },
  items = {
    {key = HB, name = "Honey Bottle", texture = HB, kind = 1, max_stack = 16, food_hunger = 6, food_saturation_milli = 100, use_ticks = 40,
     creative_tab = "minecraft:food", drink = true, always_edible = true, food_remainder = GB, food_cures = "minecraft:poison"},
  },
  blocks = {block},
  models = {{block = HK, layer = "translucent", json = MODEL, item = "cube"}},
  recipes = {
    D.square("backport:honey_block", HB, HK, 1),
    {key = "backport:honey_bottle_from_block", result = HB, count = 4, shapeless = true, cells = {HK, GB, GB, GB, GB}},
    {key = "backport:sugar_from_honey_bottle", result = "minecraft:sugar", count = 3, shapeless = true, cells = {HB}},
  },
}
