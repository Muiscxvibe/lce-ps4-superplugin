-- Java 1.21.9 The Copper Age: the copper torch. The game's TorchBlock (LCE_SHAPE_TORCH): floor and wall placement by the clicked face, the support
-- rule, no collision and flame particles are the class's own. Instant break (strength 0), light 14, wood sound; one item.
-- Recipe (Java): copper nugget over coal or charcoal over a stick -> 4 torches.
-- Not done: Java's green-blue copper flame particle (the game's own flame is drawn).
local art = require("lib.art")
local D = require("lib.blockdef")
local A = art.c
local ROWS = {   -- a torch: a stick with a flame on top (the importer replaces this with Java's block/copper_torch)
  "................", "................", "................", ".......ff.......", "......fyyf......", "......fyyf......", ".......hh.......", ".......hh.......",
  ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......",
}
local PAL = {f = A(0xe07a3a), y = A(0xffd24a), h = A(0xc8734f), s = A(0x6b4a2c)}
local def = {
  id = "copper_torch", update = "copper_age", java = "1.21.9", title = "Copper torch", default = true,
  needs = {"copper_nugget"},
  textures = {{key = "backport:copper_torch", atlas = "terrain", art = art.paint(ROWS, PAL)}},
  blocks = {}, recipes = {},
}
local b = D.block("backport:copper_torch", "Copper Torch", {hardness = 0, resistance = 0, tool = false, material = 7, sound = 1, light = 14,
  texture = "backport:copper_torch", tab = "minecraft:decorations"})
b.shape = "torch"
def.blocks[1] = b
local N, S = "backport:copper_nugget", "minecraft:stick"
def.recipes[1] = {key = "backport:copper_torch", result = "backport:copper_torch", count = 4, width = 1, height = 3,
  cells = {N, {item = "minecraft:coal", aux = -1}, S}}
return def
