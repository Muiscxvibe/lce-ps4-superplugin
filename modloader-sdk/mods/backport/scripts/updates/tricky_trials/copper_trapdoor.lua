-- Java 1.21 Tricky Trials: copper trapdoors in each oxidation stage, plain and waxed (Java names, hardness 3, blast
-- resistance 6, any pickaxe of stone tier). The game's TrapDoorBlock (LCE_SHAPE_TRAPDOOR) with the metal material:
-- redstone opens and closes it like the iron trapdoor, and a click opens it by hand (Java BlockSetType.COPPER) - done
-- here, in the click handler, by flipping the open bit of the data value (1.95 data: 0..3 facing, 4 open, 8 top half).
-- Plain trapdoors age like copper on random ticks (ChangeOverTimeBlock: lib/weathering.lua, neighbour rule included), honeycomb waxes (and stops the ageing), an axe takes the wax off or scrapes one stage.
-- Recipe (Java): 4 copper ingots in a 2 x 2 -> 2 trapdoors; a trapdoor and honeycomb -> the waxed one, at every stage.
-- Not yet: Java's own copper sounds (the iron trapdoor's are used), scrape / wax-on particles, shift-clicking to place a block
-- against it (a click always opens it).
local C = require("lib.copper")
local D = require("lib.blockdef")
local BASE = "copper_trapdoor"
local def = {
  id = "copper_trapdoor", update = "tricky_trials", java = "1.21", title = "Copper trapdoors", default = true,
  needs = {"copper", "honeycomb"}, textures = {}, blocks = {}, recipes = {},
}
local KIND = C.kinds({BASE})
for stage = 0, 3 do
  def.textures[#def.textures + 1] = D.tex(C.texture(BASE, stage), C.trapdoor_art(stage))
  for _, waxed in ipairs({false, true}) do
    local b = D.block(C.key(BASE, stage, waxed), C.name("Copper Trapdoor", stage, waxed), {hardness = 3000, resistance = 6000, tier = 2,
      material = 2, sound = 4, texture = C.texture(BASE, stage), tab = "minecraft:redstone"})
    b.shape, b.waterloggable = "trapdoor", true -- Java TrapDoorBlock implements SimpleWaterloggedBlock
    if not waxed and stage < 3 then b.random_tick = true end
    def.blocks[#def.blocks + 1] = b
  end
  def.recipes[#def.recipes + 1] = {key = C.key(BASE, stage, true), result = C.key(BASE, stage, true), count = 1, shapeless = true,
    cells = {C.key(BASE, stage, false), "backport:honeycomb"}}
end
local I = "backport:copper_ingot"
def.recipes[#def.recipes + 1] = {key = "backport:copper_trapdoor", result = "backport:copper_trapdoor", count = 1, width = 2, height = 2, cells = {I, I, I, I}}
def.KIND = KIND

-- TrapDoorBlock.use: flip the open bit and play the open / close sound (iron's: 1.95 has no copper sounds).
function def.toggled(data) return data ~ 4 end
function def.behaviour(ctx)
  C.behaviour(ctx, KIND, function(e, st)
    local opening = (st.data & 4) == 0
    lce.set_block(e.level, e.x, e.y, e.z, st.key, def.toggled(st.data))
    if lce.play_sound then lce.play_sound(e.level, e.x, e.y, e.z, opening and "block.iron_trapdoor.open" or "block.iron_trapdoor.close") end
    return true
  end)
end

return def
