-- Java 1.16 crimson and warped signs (lib/signs.lua): the game's SignItem places the game's standing / wall sign blocks with the stock text screen
-- and SignBlockEntity (the text saves). Recipe (Java): 6 planks over a stick -> 3 signs. Board picture and hanging signs: see PARITY.md.
local Signs = require("lib.signs")
local def = {
  id = "nether_wood_signs", update = "nether", java = "1.16", title = "Crimson, warped signs", default = true,
  needs = {"nether_wood"}, textures = {}, items = {}, blocks = {}, recipes = {},
}
for _, w in ipairs({{"crimson", "Crimson", 0x6a344b}, {"warped", "Warped", 0x2b6963}}) do
  Signs.add(def, {key = "backport:" .. w[1] .. "_sign", name = w[2] .. " Sign", rgb = w[3], planks = "backport:" .. w[1] .. "_planks"})
end
return def
