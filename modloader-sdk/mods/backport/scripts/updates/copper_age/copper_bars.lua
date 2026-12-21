-- Java 1.21.9 The Copper Age: copper bars in each oxidation stage, plain and waxed (Java names). The game's ThinFenceBlock as iron bars are made
-- (LCE_SHAPE_BARS: they join every bar, pane and solid block, their post and arms are the class's own), strength 5 / 6, mined with any pickaxe (Java: the
-- blocks/mineable/pickaxe tag, correct tool for drops, no needs_stone_tool: a wooden pickaxe drops them), metal sound.
-- They weather and wax like the other copper blocks (lib/copper.lua: the shared ageing and its neighbour rule). Recipe (Java): 6 copper ingots in two rows of three -> 16 bars; a bar and honeycomb -> the waxed one.
-- Java's bars use `copper_bars` for both the bar and its edge, as the iron bars use `iron_bars`.
-- Waterlogging is the engine's own fluid layer for a non-opaque mod block (retail and local worlds; none on the dedicated server). Not done: copper sounds (the game has no copper sound type).
local C = require("lib.copper")
local D = require("lib.blockdef")
local art = require("lib.art")
local BASE = "copper_bars"
local TINT = {{0xa5603f, 0xc8734f}, {0x806655, 0xa58467}, {0x4f7a63, 0x6e9b71}, {0x2f7a68, 0x55a586}}
local function pic(dark, light)   -- a lattice: vertical bars with a cross bar, see-through between
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      local bar = x == 7 or x == 8
      local cross = y == 0 or y == 15
      row[#row + 1] = (bar or cross) and ((x == 7 or y == 0) and "l" or "d") or "."
    end
    rows[#rows + 1] = table.concat(row)
  end
  return art.paint(rows, {l = art.c(light), d = art.c(dark)})
end

local def = {
  id = "copper_bars", update = "copper_age", java = "1.21.9", title = "Copper bars", default = true,
  needs = {"copper", "honeycomb"}, uses = {"copper_palette"}, textures = {}, blocks = {}, recipes = {},
}
local KIND = C.kinds({BASE})
for stage = 0, 3 do
  def.textures[#def.textures + 1] = D.tex(C.texture(BASE, stage), pic(TINT[stage + 1][1], TINT[stage + 1][2]))
  for _, waxed in ipairs({false, true}) do
    local b = D.block(C.key(BASE, stage, waxed), C.name("Copper Bars", stage, waxed), {hardness = 5000, resistance = 6000, tier = 1, material = 2,
      sound = 4, texture = C.texture(BASE, stage), tab = "minecraft:decorations"})
    b.shape = "bars"
    if not waxed and stage < 3 then b.random_tick = true end
    def.blocks[#def.blocks + 1] = b
  end
  def.recipes[#def.recipes + 1] = {key = C.key(BASE, stage, true), result = C.key(BASE, stage, true), count = 1, shapeless = true,
    cells = {C.key(BASE, stage, false), "backport:honeycomb"}}
end
local I = "backport:copper_ingot"
def.recipes[#def.recipes + 1] = {key = "backport:copper_bars", result = "backport:copper_bars", count = 16, width = 3, height = 2, cells = {I, I, I, I, I, I}}
def.KIND = KIND

function def.behaviour(ctx) C.behaviour(ctx, KIND) end

return def
