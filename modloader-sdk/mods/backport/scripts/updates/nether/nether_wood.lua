-- Java 1.16 Nether Update: crimson and warped wood. Stems, stripped stems, hyphae and stripped hyphae (hardness 2,
-- axe, placed along the clicked face's axis like logs; hyphae are stem bark on every side), planks (2, resistance 3),
-- stairs, slabs and fences of the planks (fences: 2 / 3, the game's FenceBlock: they join every wooden fence), fence
-- gates (2 / 3, the game's FenceGateBlock), trapdoors (3 / 3, the game's TrapDoorBlock: opened by hand), buttons
-- (0.5, the game's WoodButtonBlock) and pressure plates (0.5, the game's PressurePlateBlock: any entity presses it).
-- Nether wood does not burn (no flammability). An axe strips a stem or hyphae (keeping its axis).
-- Recipes (Java): stem / hyphae -> 4 planks; 4 stems -> 3 hyphae (2x2); 6 planks -> 4 stairs; 3 planks -> 6 slabs;
-- planks, stick, planks x2 rows -> 3 fences; stick, planks, stick x2 rows -> 1 gate; 2 rows of 3 planks -> 2 trapdoors.
-- 1 planks -> 1 button; 2 planks in a row -> 1 pressure plate.
-- Not yet: doors and signs (they need their own items), fungi and huge fungi.
local W = require("lib.woodset")
local WOODS = {
  {id = "crimson", name = "Crimson", stem = 0x5c1919, planks = 0x6a344b, inner = 0x8a3a5a},
  {id = "warped", name = "Warped", stem = 0x3a3a4e, planks = 0x2b6963, inner = 0x3a8e86},
}

local def = {id = "nether_wood", update = "nether", java = "1.16", title = "Crimson and warped wood", default = true,
             textures = {}, blocks = {}, recipes = {}}
local STRIP = {}   -- stem / hyphae key -> stripped key
local SLABS = {}
for _, w in ipairs(WOODS) do
  w.log, w.wood = "stem", "hyphae"   -- nether wood does not burn: no flammability, no fuel (Java)
  local set = W.add(def, w)
  for k, v in pairs(set.strip) do STRIP[k] = v end
  for _, k in ipairs(set.slabs) do SLABS[#SLABS + 1] = k end
end
def.STRIP = STRIP
def.SLABS = SLABS

function def.behaviour(ctx)
  require("lib.slabs").behaviour(ctx, SLABS)
end

return def
