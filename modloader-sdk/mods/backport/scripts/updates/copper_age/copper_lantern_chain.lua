-- Java 1.21.9 The Copper Age: the copper chain and the copper lantern in each oxidation stage, plain and waxed (Java names; they
-- weather and wax like the other copper blocks: lib/copper.lua). Drawn from Java's chain and lantern models (lib/lanterns.lua).
--   copper chain: strength 5 / 6, any pickaxe (Java: correct tool for drops, no needs_stone_tool), placed along the clicked face's axis. Recipe: copper nugget, copper
--                 ingot, copper nugget in a column.
--   copper lantern: strength 3.5, light 15 (Java drops it by hand: lib/lanterns.lua gives it back when no pickaxe broke it), standing or hanging. Java crafts it from a copper torch and 8 copper nuggets (the plain
--                 lantern only; weathering and waxing give the others).
-- Lantern placement and support are Java's (lib/lanterns.lua install_rule); waterlogging is the engine's fluid layer (retail / local); no copper sounds (the game has no copper sound type).
local C = require("lib.copper")
local L = require("lib.lanterns")
local D = require("lib.blockdef")
local TINT = {{0xa5603f, 0xc8734f, 0xe0906a}, {0x806655, 0xa58467, 0xbfa088}, {0x4f7a63, 0x6e9b71, 0x86b794}, {0x2f7a68, 0x55a586, 0x7cc5ae}}
local GLOW = {0xffe9a0, 0xe8dcae, 0xc5e0b4, 0xa6e8d4}

local def = {
  id = "copper_lantern_chain", update = "copper_age", java = "1.21.9", title = "Copper lanterns, chains", default = true,
  needs = {"copper", "honeycomb", "copper_nugget", "copper_torch"}, textures = {}, blocks = {}, models = {}, recipes = {},
}
local KIND = C.kinds({"copper_chain", "copper_lantern"})
for stage = 0, 3 do
  local t = TINT[stage + 1]
  def.textures[#def.textures + 1] = D.tex(C.texture("copper_chain", stage), L.chain_art(t[1], t[2], t[3]))
  def.textures[#def.textures + 1] = D.tex(C.texture("copper_lantern", stage), L.lantern_art(t[2], GLOW[stage + 1]))
  for _, waxed in ipairs({false, true}) do
    local ck, lk = C.key("copper_chain", stage, waxed), C.key("copper_lantern", stage, waxed)
    local chain = D.block(ck, C.name("Copper Chain", stage, waxed), {hardness = 5000, resistance = 6000, tier = 1, material = 2, sound = 4, waterloggable = true,
      texture = C.texture("copper_chain", stage), tab = "minecraft:decorations"})
    chain.placement = 2
    chain.variant_boxes = L.CHAIN_BOXES
    if not waxed and stage < 3 then chain.random_tick = true end
    def.blocks[#def.blocks + 1] = chain
    for v = 0, 2 do
      def.models[#def.models + 1] = {block = ck, layer = "cutout", json = L.chain_json(C.texture("copper_chain", stage)), variant = v,
        x = L.CHAIN_ROT[v + 1].x, y = L.CHAIN_ROT[v + 1].y}
    end
    local lantern = D.block(lk, C.name("Copper Lantern", stage, waxed), {hardness = 3500, resistance = 3500, tier = 1, material = 2, sound = 4, waterloggable = true,
      light = 15, texture = C.texture("copper_lantern", stage), tab = "minecraft:decorations"})
    lantern.placement = 3
    lantern.variants = {{}, {name = C.name("Copper Lantern", stage, waxed)}}
    lantern.variant_boxes = L.LANTERN_BOXES
    if not waxed and stage < 3 then lantern.random_tick = true end
    def.blocks[#def.blocks + 1] = lantern
    def.models[#def.models + 1] = {block = lk, layer = "cutout", json = L.lantern_json(C.texture("copper_lantern", stage), false), variant = 0}
    def.models[#def.models + 1] = {block = lk, layer = "cutout", json = L.lantern_json(C.texture("copper_lantern", stage), true), variant = 1}
    if waxed then
      for _, base in ipairs({"copper_chain", "copper_lantern"}) do
        def.recipes[#def.recipes + 1] = {key = C.key(base, stage, true), result = C.key(base, stage, true), count = 1, shapeless = true,
          cells = {C.key(base, stage, false), "backport:honeycomb"}}
      end
    end
  end
end
def.recipes[#def.recipes + 1] = {key = "backport:copper_chain", result = "backport:copper_chain", count = 1, width = 1, height = 3,
  cells = {"backport:copper_nugget", "backport:copper_ingot", "backport:copper_nugget"}}
do   -- Java: 8 nuggets around a copper torch
  local N, T = "backport:copper_nugget", "backport:copper_torch"
  def.recipes[#def.recipes + 1] = {key = "backport:copper_lantern", result = C.key("copper_lantern", 0, false), count = 1, width = 3, height = 3,
    cells = {N, N, N, N, T, N, N, N, N}}
end
def.KIND = KIND

function def.behaviour(ctx)
  C.behaviour(ctx, KIND)
  L.install_rule(ctx, function(k) return KIND[k] and KIND[k].base == "copper_lantern" end,
    function(k) return k == "backport:iron_chain" or (KIND[k] and KIND[k].base == "copper_chain") end)
end

return def
