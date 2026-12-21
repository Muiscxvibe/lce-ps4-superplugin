-- Java 1.21 Tricky Trials: copper grate in each oxidation stage, plain and waxed. A see-through cube (Java noOcclusion:
-- you can see and shoot through its holes), hardness 3, blast resistance 6, any pickaxe of stone tier. Ages on random ticks
-- like copper (0.0569 a tick, x0.75 when fresh), honeycomb waxes it, an axe takes the wax off or scrapes a stage.
-- Recipe (Java): 4 blocks of copper of the stage in a diamond shape (" # ", "# #", " # ") -> 4 grates; honeycomb waxes.
-- Ageing is ChangeOverTimeBlock's, neighbour rule included (lib/weathering.lua). Not yet: copper sounds (1.95 has none).
local C = require("lib.copper")
local D = require("lib.blockdef")
local shared = require("shared.blocks")
local BASE = "copper_grate"
local def = {
  id = "copper_grate", update = "tricky_trials", java = "1.21", title = "Copper grates", default = true,
  needs = {"copper", "honeycomb"}, uses = {"copper_palette"}, textures = {}, blocks = {}, recipes = {},
}
local KIND = C.kinds({BASE})
for stage = 0, 3 do
  def.textures[#def.textures + 1] = D.tex(C.texture(BASE, stage), C.grate_art(stage))
  for _, waxed in ipairs({false, true}) do
    local b = D.block(C.key(BASE, stage, waxed), C.name("Copper Grate", stage, waxed), {hardness = 3000, resistance = 6000, tier = 2,
      material = 2, sound = 4, texture = C.texture(BASE, stage), tab = "minecraft:building_blocks"})
    b.transparent, b.waterloggable = true, true -- override the dry glass default even after waxing or ageing
    if not waxed and stage < 3 then b.random_tick = true end
    def.blocks[#def.blocks + 1] = b
  end
  local M = {item = "backport:copper", aux = shared.copper_data(0, stage)}
  def.recipes[#def.recipes + 1] = {key = "backport:" .. C.STAGES[stage + 1] .. "copper_grate", result = C.key(BASE, stage, false), count = 4,
    width = 3, height = 3, cells = {false, M, false, M, false, M, false, M, false}}
  def.recipes[#def.recipes + 1] = {key = C.key(BASE, stage, true), result = C.key(BASE, stage, true), count = 1, shapeless = true,
    cells = {C.key(BASE, stage, false), "backport:honeycomb"}}
end
def.KIND = KIND

function def.behaviour(ctx) C.behaviour(ctx, KIND) end

return def
