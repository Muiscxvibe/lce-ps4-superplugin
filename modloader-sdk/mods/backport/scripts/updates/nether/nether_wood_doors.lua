-- Java 1.16: crimson and warped doors (the game's DoorBlock and DoorItem, lib/doors.lua): hardness 3, blast resistance 3, an axe
-- mines them, they open by hand and by redstone. Recipe (Java): 6 planks (2 wide, 3 high) -> 3 doors. Nether wood does not burn.
-- Other wood families add their doors with the same `Doors.add` (cherry, mangrove, bamboo).
local Doors = require("lib.doors")
local WOODS = {
  {id = "crimson", name = "Crimson", rgb = 0x6a344b},
  {id = "warped", name = "Warped", rgb = 0x2b6963},
}
local def = {
  id = "nether_wood_doors", update = "nether", java = "1.16", title = "Crimson, warped doors", default = true,
  needs = {"nether_wood"}, textures = {}, items = {}, blocks = {}, recipes = {},
}
for _, w in ipairs(WOODS) do
  Doors.add(def, {key = "backport:" .. w.id .. "_door", name = w.name .. " Door", rgb = w.rgb, wood = true, hardness = 3000, resistance = 3000,
    planks = "backport:" .. w.id .. "_planks"})
end
return def
