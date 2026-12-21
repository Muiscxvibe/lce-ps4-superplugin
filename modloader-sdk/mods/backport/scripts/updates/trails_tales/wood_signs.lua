-- Java 1.14+ signs for the woods Backport adds: cherry, mangrove, bamboo, pale oak and poplar (lib/signs.lua): the game's
-- SignItem places the game's standing / wall sign blocks (renamed here: ours), with the stock text screen and SignBlockEntity, so the text saves.
-- Recipe (Java): 6 planks over a stick -> 3 signs.
-- Not done: the board's own picture (Java draws the wood's texture; the game's sign renderer draws every mod sign with its default board),
-- hanging signs, signs on a dye / honeycomb (waxing) - see PARITY.md.
local Signs = require("lib.signs")
local WOODS = {
  {"cherry", "Cherry", 0xe0b8b4}, {"mangrove", "Mangrove", 0x75352e},
  {"bamboo", "Bamboo", 0xc9b362}, {"pale_oak", "Pale Oak", 0xe3dcd2}, {"poplar", "Poplar", 0xcdb27a},
}
local def = {
  id = "wood_signs", update = "trails_tales", java = "1.20", title = "Wood signs", default = true,
  needs = {"cherry_wood", "mangrove_wood", "bamboo_wood", "pale_oak_wood", "poplar_wood"},
  textures = {}, items = {}, blocks = {}, recipes = {},
}
for _, w in ipairs(WOODS) do
  Signs.add(def, {key = "backport:" .. w[1] .. "_sign", name = w[2] .. " Sign", rgb = w[3], planks = "backport:" .. w[1] .. "_planks"})
end
return def
