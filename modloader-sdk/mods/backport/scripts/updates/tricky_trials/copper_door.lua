-- Java 1.21 Tricky Trials: copper doors in each oxidation stage, plain and waxed (Java names, hardness 3, blast resistance 6,
-- any pickaxe of stone tier). The game's DoorBlock with the metal material and its DoorItem (lib/doors.lua): a door is two
-- blocks tall, the item places both halves; redstone opens and closes it like the iron door, and a click opens it by hand
-- (Java BlockSetType.COPPER), done in the click handler by flipping the lower half's open bit.
-- Plain doors age like copper on random ticks (ChangeOverTimeBlock: lib/weathering.lua, the neighbour rule included; only the lower half
-- ticks, both halves are neighbours of other copper); honeycomb waxes them (and stops the ageing), an axe takes the wax off or scrapes one stage. Both halves always change
-- together (Java DoorBlock.updateShape: a half beside a changed half takes its block).
-- Recipe (Java): 6 copper ingots (2 wide, 3 high) -> 3 doors; a door and honeycomb -> the waxed one, at every stage.
-- Not yet: Java's own copper sounds (the iron door's are used), scrape / wax-on particles.
local C = require("lib.copper")
local Doors = require("lib.doors")
local BASE = "copper_door"
local TINT = {0xc8734f, 0xa58467, 0x6e9b71, 0x55a586}
local def = {
  id = "copper_door", update = "tricky_trials", java = "1.21", title = "Copper doors", default = true,
  needs = {"copper", "honeycomb"}, textures = {}, items = {}, blocks = {}, recipes = {},
}
local KIND = C.kinds({BASE .. "_block"})
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    Doors.add(def, {key = C.key(BASE, stage, waxed), name = C.name("Copper Door", stage, waxed), rgb = TINT[stage + 1], wood = false,
      hardness = 3000, resistance = 6000, tier = 2, texture_key = C.texture(BASE, stage), shared_textures = waxed,
      random_tick = not waxed and stage < 3})
    if waxed then
      def.recipes[#def.recipes + 1] = {key = C.key(BASE, stage, true), result = C.key(BASE, stage, true), count = 1, shapeless = true,
        cells = {C.key(BASE, stage, false), "backport:honeycomb"}}
    end
  end
end
local I = "backport:copper_ingot"
def.recipes[#def.recipes + 1] = {key = "backport:copper_door", result = "backport:copper_door", count = 3, width = 2, height = 3, cells = {I, I, I, I, I, I}}
def.KIND = KIND

function def.behaviour(ctx)
  C.behaviour(ctx, KIND,
    function(e, st) return Doors.toggle(e, st) end,                                          -- DoorBlock.use for the copper set type
    function(e, st, key) Doors.replace(e.level, e.x, e.y, e.z, st, key) end,                  -- both halves change
    function(_, st) return (st.data & 8) == 0 end)   -- WeatheringCopperDoorBlock.randomTick: only the LOWER half runs changeOverTime
end

return def
