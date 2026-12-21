-- Java 26.x shelf models: template_shelf_body (body, bottom plate, top plate) plus the back-panel picture of the state
-- (template_shelf_unpowered / unconnected / left / center / right: one flat north quad at z = 13). Copied from the jar's models;
-- the model is turned by the facing through the entry's `y` (Java's blockstate y = 0 / 90 / 180 / 270 for north / east / south / west).
-- The picture is one 16 x 16 sheet, Java's <wood>_shelf.png (a 32 x 32 sheet there; the importer scales it to 16 x 16).
local M = {}

local BODY = [[
{"from": [0, 0, 13], "to": [16, 16, 16], "faces": {
 "east": {"uv": [8, 0, 9.5, 8], "texture": "#all", "cullface": "east"},
 "south": {"uv": [8, 0, 16, 8], "texture": "#all", "cullface": "south"},
 "west": {"uv": [14.5, 0, 16, 8], "texture": "#all", "cullface": "west"},
 "up": {"uv": [16, 5, 8, 3.5], "texture": "#all", "cullface": "up"},
 "down": {"uv": [16, 6, 8, 4.5], "texture": "#all", "cullface": "down"}}},
{"from": [0, 0, 11], "to": [16, 4, 13], "faces": {
 "north": {"uv": [0, 6, 8, 8], "texture": "#all"},
 "east": {"uv": [1.5, 6, 2.5, 8], "texture": "#all", "cullface": "east"},
 "west": {"uv": [5.5, 6, 6.5, 8], "texture": "#all", "cullface": "west"},
 "up": {"uv": [8, 3.5, 16, 4.5], "texture": "#all"},
 "down": {"uv": [16, 4.5, 8, 3.5], "texture": "#all", "cullface": "down"}}},
{"from": [0, 12, 11], "to": [16, 16, 13], "faces": {
 "north": {"uv": [0, 0, 8, 2], "texture": "#all"},
 "east": {"uv": [1.5, 0, 2.5, 2], "texture": "#all", "cullface": "east"},
 "west": {"uv": [5.5, 0, 6.5, 2], "texture": "#all", "cullface": "west"},
 "up": {"uv": [16, 6, 8, 5], "texture": "#all", "cullface": "up"},
 "down": {"uv": [8, 5, 16, 6], "texture": "#all"}}}]]

-- the back panel picture per code (0 unpowered, 1 powered alone = unconnected, 2 right, 3 center, 4 left): the uv of the north face
local PANEL = {[0] = "0, 2, 8, 6", [1] = "8, 12, 16, 16", [2] = "8, 8, 16, 12", [3] = "0, 12, 8, 16", [4] = "0, 8, 8, 12"}
M.PANEL = PANEL

-- The model of a shelf (facing north) for a state code, textured with `tex`; `particle` is the stripped log's picture (here the sheet itself).
function M.json(tex, code, particle)
  local panel = ('{"from": [0, 4, 13], "to": [16, 12, 13], "faces": {"north": {"uv": [%s], "texture": "#all"}}}'):format(PANEL[code])
  return ('{"textures": {"all": "%s", "particle": "%s"}, "elements": [%s, %s]}'):format(tex, particle or tex, (BODY:gsub("\n", "")), panel)
end

-- template_shelf_inventory: the item in the inventory shows the unpowered front (the body's north face carries uv 0,2,8,6) and a south
-- face on the plates; used for the item's cube picture
return M
