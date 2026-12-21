-- Java 1.16: the iron chain (Java 26.3 name; ChainBlock) and the soul lantern, both drawn from Java's own models through the
-- block-model path (axis placement: one model per axis; half placement: standing / hanging).
--   chain: strength 5 / 6, any pickaxe, chain sound (metal), placed along the clicked face's axis; model
--          block/template_chain turned by the blockstate (y: none, x: x90 y90, z: x90). Recipe: iron nugget, iron ingot, iron nugget
--          in a column.
--   soul lantern: strength 3.5, light 10, lantern sound; standing or hanging (models template_lantern / template_hanging_lantern,
--          Java's two shapes). Recipe (Java): a soul torch in a ring of 8 iron nuggets.
-- Placement is Java's (lib/lanterns.lua install_rule): hanging first when the player looks up, else standing first, the first that has
-- support; it breaks when the support goes. Waterlogging uses the retail fluid layer.
local art = require("lib.art")
local D = require("lib.blockdef")
local A = art.c

local function grid(f)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do row[#row + 1] = f(x, y) end
    rows[#rows + 1] = table.concat(row)
  end
  return rows
end
-- the chain strip is 3 texels wide at u 0..3 (the model maps u 0..3 / 3..0 on the cross planes)
local CHAIN = art.paint(grid(function(x, y)
  if x > 2 then return "." end
  if y % 4 == 3 then return "." end
  return (x == 1) and "h" or ((y % 4 == 0) and "l" or "m")
end), {h = A(0x9aa0aa), l = A(0x7b818c), m = A(0x555a64)})
-- the lantern sheet: body at u 0..6 v 2..9 (sides) and v 9..15 (top / bottom), cap at u 1..5 v 0..2 / 10..14, ring at u 11..14
local function lantern_art(body, glow)
  return art.paint(grid(function(x, y)
    local ring = x >= 11 and x <= 14 and ((y >= 1 and y <= 5) or (y >= 6 and y <= 12))
    if ring then return "i" end
    if x > 6 then return "." end
    if y >= 2 and y < 9 then
      if x == 0 or x == 5 or y == 2 or y == 8 then return "i" end
      return "g"
    end
    if y < 2 then return x >= 1 and x <= 4 and "i" or "." end
    if y >= 9 and y <= 15 then return (x == 0 or x == 5 or y == 9 or y == 14) and "i" or "b" end
    return "."
  end), {i = A(body), g = A(glow), b = A(body)})
end

local CHAIN_KEY, SL = "backport:iron_chain", "backport:soul_lantern"
local def = {
  id = "chain_soul_lantern", update = "nether", java = "1.16", title = "Chain, soul lantern", default = true, needs = {"soul_fire_torch"},
  textures = {D.tex(CHAIN_KEY, CHAIN), D.tex(SL, lantern_art(0x3a3f4a, 0x66d9e8))},
  blocks = {}, models = {}, recipes = {},
}

-- ChainBlock: Y, X, Z (axis blocks list their box sets in that order)
local chain = D.block(CHAIN_KEY, "Iron Chain", {hardness = 5000, resistance = 6000, tier = 1, material = 2, sound = 4, waterloggable = true,
  texture = CHAIN_KEY, tab = "minecraft:decorations"})
chain.placement = 2
chain.variant_boxes = {{{6.5, 0, 6.5, 9.5, 16, 9.5}}, {{0, 6.5, 6.5, 16, 9.5, 9.5}}, {{6.5, 6.5, 0, 9.5, 9.5, 16}}}   -- Java ChainBlock: 6.5 .. 9.5
def.blocks[#def.blocks + 1] = chain
local CHAIN_JSON = [[{"textures": {"all": "]] .. CHAIN_KEY .. [["}, "elements": [
  {"from": [6.5, 0, 8], "to": [9.5, 16, 8], "shade": false, "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45},
   "faces": {"north": {"uv": [3, 0, 0, 16], "texture": "#all"}, "south": {"uv": [0, 0, 3, 16], "texture": "#all"}}},
  {"from": [8, 0, 6.5], "to": [8, 16, 9.5], "shade": false, "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45},
   "faces": {"west": {"uv": [6, 0, 3, 16], "texture": "#all"}, "east": {"uv": [3, 0, 6, 16], "texture": "#all"}}}]}]]
-- blockstates/iron_chain.json: axis y (data 0) none, x (data 4) x 90 y 90, z (data 8) x 90 -> model variants 0, 1, 2
local CHAIN_ROT = {{}, {x = 90, y = 90}, {x = 90}}
for v = 0, 2 do
  def.models[#def.models + 1] = {block = CHAIN_KEY, layer = "cutout", json = CHAIN_JSON, variant = v, x = CHAIN_ROT[v + 1].x, y = CHAIN_ROT[v + 1].y}
end
def.recipes[#def.recipes + 1] = {key = CHAIN_KEY, result = CHAIN_KEY, count = 1, width = 1, height = 3,
  cells = {"minecraft:iron_nugget", "minecraft:iron_ingot", "minecraft:iron_nugget"}}

do
  local N = "minecraft:iron_nugget"
  def.recipes[#def.recipes + 1] = {key = "backport:soul_lantern", result = "backport:soul_lantern", count = 1, width = 3, height = 3,
    cells = {N, N, N, N, "backport:soul_torch", N, N, N, N}}
end
-- LanternBlock (soul lantern): variant 0 standing, 1 hanging (half placement: a hanging one on a block's underside)
local lantern = D.block(SL, "Soul Lantern", {hardness = 3500, resistance = 3500, tier = 1, material = 2, sound = 4, waterloggable = true, light = 10,
  texture = SL, tab = "minecraft:decorations"})
lantern.placement = 3
lantern.variants = {{}, {name = "Soul Lantern"}}
lantern.variant_boxes = {{{5, 0, 5, 11, 7, 11}, {6, 7, 6, 10, 9, 10}}, {{5, 1, 5, 11, 8, 11}, {6, 8, 6, 10, 10, 10}}}
def.blocks[#def.blocks + 1] = lantern
local LAN = require("lib.lanterns")
local function lantern_json(hanging) return LAN.lantern_json(SL, hanging) end
def.models[#def.models + 1] = {block = SL, layer = "cutout", json = lantern_json(false), variant = 0}
def.models[#def.models + 1] = {block = SL, layer = "cutout", json = lantern_json(true), variant = 1}

function def.behaviour(ctx)
  LAN.install_rule(ctx, function(k) return k == SL end, function(k) return k == CHAIN_KEY or k:find("copper_chain$") ~= nil end)
end
return def
