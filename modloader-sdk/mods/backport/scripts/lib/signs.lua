-- Signs (Java StandingSignBlock / WallSignBlock + SignItem): the game's sign classes (LCE_SHAPE_SIGN_STANDING / SIGN_WALL) and its SignItem.
-- A sign is three things here: the item "<wood>_sign" (the game's SignItem: the text screen, standing vs wall by the face clicked, 16 rotations from
-- the player's yaw - all the stock use-on), and two blocks "<wood>_sign_block" / "<wood>_wall_sign_block" with no item that drop it. The text is the
-- stock SignBlockEntity, so it saves with the chunk. Java: strength 1, an axe, wood sound; recipe 6 planks + 1 stick -> 3 signs.
local A = require("lib.art")
local D = require("lib.blockdef")

local M = {}
local function shades(rgb)
  local function mix(c, k)
    local r, g, b = (c >> 16) & 255, (c >> 8) & 255, c & 255
    return A.c((math.floor(math.min(255, r * k)) << 16) | (math.floor(math.min(255, g * k)) << 8) | math.floor(math.min(255, b * k)))
  end
  return {o = mix(rgb, 0.45), d = mix(rgb, 0.75), m = mix(rgb, 1.0), l = mix(rgb, 1.2), s = A.c(0x5a4630)}
end
local function grid(f)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do row[#row + 1] = f(x, y) end
    rows[#rows + 1] = table.concat(row)
  end
  return rows
end
function M.item_art(rgb)   -- a board on a post
  return A.paint(grid(function(x, y)
    if y >= 2 and y <= 9 and x >= 1 and x <= 14 then
      if y == 2 or y == 9 or x == 1 or x == 14 then return "o" end
      return (y + x) % 4 == 0 and "l" or "m"
    end
    if y >= 10 and x >= 7 and x <= 8 then return "s" end
    return "."
  end), shades(rgb))
end

-- The board sheet the game's sign model reads (64x32: the board cube 24x12x2 at (0,0), the post 2x14x2 at (0,14)): Java's face rectangles of
-- template_sign_rot_0 are laid on it by tools/import_java_art.py; this is the drawn fallback (wood grain, a darker edge).
local RECTS = {{2, 0, 26, 2}, {26, 0, 50, 2}, {0, 2, 2, 14}, {26, 2, 28, 14}, {2, 2, 26, 14}, {28, 2, 52, 14}, {2, 14, 4, 16}, {4, 14, 6, 16},
               {0, 16, 2, 30}, {2, 16, 4, 30}, {4, 16, 6, 30}, {6, 16, 8, 30}}
function M.board_art(rgb)
  local px = {}
  for i = 1, 64 * 32 do px[i] = "\0\0\0\0" end
  local function col(k)
    local r, g, b = (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255
    return string.char(math.floor(math.min(255, r * k)), math.floor(math.min(255, g * k)), math.floor(math.min(255, b * k)), 255)
  end
  for _, r in ipairs(RECTS) do
    for y = r[2], r[4] - 1 do
      for x = r[1], r[3] - 1 do
        local edge = x == r[1] or x == r[3] - 1 or y == r[2] or y == r[4] - 1
        px[y * 64 + x + 1] = col(edge and 0.8 or ((x + 2 * y) % 5 == 0 and 1.1 or 1.0))
      end
    end
  end
  return table.concat(px)
end

-- spec = {key = "backport:cherry_sign", name = "Cherry Sign", rgb, planks = "backport:cherry_planks", sound = 1}
function M.add(def, spec)
  local key = spec.key
  local standing, wall = key .. "_block", key:gsub("_sign$", "_wall_sign") .. "_block"
  def.textures, def.items, def.blocks, def.recipes = def.textures or {}, def.items or {}, def.blocks or {}, def.recipes or {}
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = M.item_art(spec.rgb)}
  local board = key:gsub("_sign$", "_sign_board")
  def.textures[#def.textures + 1] = {key = board, atlas = "armor", rgba = M.board_art(spec.rgb)}
  def.items[#def.items + 1] = {key = key, name = spec.name, texture = key, place_block = standing, sign = true, max_stack = 16, creative_tab = "minecraft:decorations"}
  for _, k in ipairs({{standing, "sign"}, {wall, "wall_sign"}}) do
    local b = D.block(k[1], spec.name, {hardness = 1000, resistance = 1000, tool = "axe", material = 1, sound = spec.sound or 1,
      texture = spec.planks, tab = "minecraft:decorations"})
    b.shape, b.no_item, b.drop, b.board_texture = k[2], true, key, board
    def.blocks[#def.blocks + 1] = b
  end
  local P, S = spec.planks, "minecraft:stick"
  def.recipes[#def.recipes + 1] = {key = key, result = key, count = 3, width = 3, height = 3, cells = {P, P, P, P, P, P, false, S, false}}
  return standing, wall
end

return M
