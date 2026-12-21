-- Doors (Java DoorBlock + DoorItem): the game's DoorBlock (LCE_SHAPE_DOOR) and its DoorItem. A door is two things here:
--   * the block, key "<door>_block": shape "door", no item of its own, drops the door item; texture {down = lower half picture,
--     up = upper half picture}; hardness / sound / material of the Java block;
--   * the item, key "<door>": the game's DoorItem (place_block = the block), drawn flat from the items atlas.
-- Doors are 1.95 data: lower half bits 0..1 facing, bit 2 open; upper half bit 3 set (hinge bit 0, powered bit 1). Wood opens
-- by hand and by redstone; metal by redstone only (a script opens it by hand: Doors.toggle).
-- Other feature files add their own doors with Doors.add (wood of cherry / mangrove / bamboo: `Doors.add(def, {...})`).
local A = require("lib.art")
local D = require("lib.blockdef")

local M = {}

local function shades(rgb)
  local function mix(c, k)
    local r, g, b = (c >> 16) & 255, (c >> 8) & 255, c & 255
    r, g, b = math.max(0, math.min(255, math.floor(r * k))), math.max(0, math.min(255, math.floor(g * k))), math.max(0, math.min(255, math.floor(b * k)))
    return A.c((r << 16) | (g << 8) | b)
  end
  return {o = mix(rgb, 0.45), d = mix(rgb, 0.7), m = mix(rgb, 1.0), l = mix(rgb, 1.2), h = mix(rgb, 1.4), w = A.c(0xb8dcec), v = A.c(0x6f9bb0)}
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
-- the picture of one half: a frame, two panels, a handle on the lower half; the upper half has a window
function M.block_art(rgb, upper)
  return A.paint(grid(function(x, y)
    if x == 0 or x == 15 or y == 0 or y == 15 then return "o" end
    if x == 1 or y == 1 then return "h" end
    if x == 14 or y == 14 then return "d" end
    if upper and x >= 3 and x <= 12 and y >= 3 and y <= 7 then return (x == 3 or y == 3) and "o" or ((x + y) % 4 == 0 and "w" or "v") end
    if (x == 3 or x == 12 or y == 8 and not upper) and x >= 3 and x <= 12 and y >= (upper and 9 or 3) and y <= 13 then return "d" end
    if not upper and x == 12 and y == 8 then return "h" end
    return (x + y) % 5 == 0 and "l" or "m"
  end), shades(rgb))
end
-- the flat item picture: the whole door, upper half over lower half
function M.item_art(rgb)
  return A.paint(grid(function(x, y)
    if x < 4 or x > 11 then return "." end
    if x == 4 or x == 11 or y == 0 or y == 15 then return "o" end
    if x == 5 then return "h" end
    if y >= 2 and y <= 5 and x >= 6 and x <= 10 then return (x + y) % 2 == 0 and "w" or "v" end
    if y == 7 or y == 8 then return "d" end
    if x == 10 and y == 9 then return "h" end
    return (x + y) % 4 == 0 and "l" or "m"
  end), shades(rgb))
end

-- Door texture keys of a door item key: "<key>" (items atlas), "<key>_lower" / "<key>_upper" (terrain atlas)
function M.block_key(door_key) return door_key .. "_block" end

-- Add a door to a feature def: its textures, item, block and recipe. spec = {key, name, rgb, wood = true | false (metal), hardness,
-- resistance, tier (metal), planks (the wood ingredient), count (doors per recipe, Java 3), creative_tab, sound, texture_key}.
function M.add(def, spec)
  local key, block = spec.key, M.block_key(spec.key)
  local lower, upper = (spec.texture_key or key) .. "_lower", (spec.texture_key or key) .. "_upper"
  def.textures = def.textures or {}
  def.items, def.blocks, def.recipes = def.items or {}, def.blocks or {}, def.recipes or {}
  if not spec.shared_textures then
    def.textures[#def.textures + 1] = {key = spec.texture_key or key, atlas = "items", art = M.item_art(spec.rgb)}
    def.textures[#def.textures + 1] = D.tex(lower, M.block_art(spec.rgb, false))
    def.textures[#def.textures + 1] = D.tex(upper, M.block_art(spec.rgb, true))
  end
  def.items[#def.items + 1] = {key = key, name = spec.name, texture = spec.texture_key or key, place_block = block,
    creative_tab = spec.creative_tab or "minecraft:redstone"}
  local b = D.block(block, spec.name, {hardness = spec.hardness or 3000, resistance = spec.resistance or 3000,
    tool = spec.wood and "axe" or "pickaxe", tier = spec.wood and 0 or (spec.tier or 2), material = spec.wood and 1 or 2,
    sound = spec.sound or (spec.wood and 1 or 4), texture = {down = lower, up = upper, side = upper}})
  b.shape, b.no_item, b.drop = "door", true, key
  if spec.random_tick then b.random_tick = true end
  def.blocks[#def.blocks + 1] = b
  if spec.planks then
    local p = spec.planks
    def.recipes[#def.recipes + 1] = {key = key, result = key, count = spec.count or 3, width = 2, height = 3, cells = {p, p, p, p, p, p}}
  end
  return b
end

-- Data of the half below / above: the lower half is data bit 3 clear. Returns the y of the lower half for a click at y.
function M.lower_y(data, y) return (data & 8) ~= 0 and y - 1 or y end
-- DoorBlock.use for a door that cannot open by hand (metal): flip the lower half's open bit (bit 2), sound as Java.
function M.toggle(e, st, set_both)
  local ly = M.lower_y(st.data, e.y)
  local low = ly == e.y and st or lce.block_state(e.level, e.x, ly, e.z)
  if not low or low.key ~= st.key then return false end
  local opening = (low.data & 4) == 0
  lce.set_block(e.level, e.x, ly, e.z, low.key, low.data ~ 4)
  if lce.play_sound then lce.play_sound(e.level, e.x, e.y, e.z, opening and "block.iron_door.open" or "block.iron_door.close") end
  return true
end

-- Replace both halves of the door at (x, y, z) with another block key, each keeping its own data (Java DoorBlock.updateShape:
-- the half beside a changed half takes its block). Returns true when the other half was found.
function M.replace(level, x, y, z, st, new_key)
  lce.set_block(level, x, y, z, new_key, st.data)
  local oy = (st.data & 8) ~= 0 and y - 1 or y + 1
  local other = lce.block_state(level, x, oy, z)
  if other and other.key == st.key then lce.set_block(level, x, oy, z, new_key, other.data); return true end
  return false
end

return M
