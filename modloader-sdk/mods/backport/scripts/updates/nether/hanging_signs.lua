-- Java 1.20 hanging signs for every wood (13): ceiling hanging signs (straight chains, or the flat plate under a chain / when sneaking) and wall hanging
-- signs, with Java's models (lib/hanging_models.lua) and the game's sign block entity for the text (four lines, the text screen opens after placing:
-- lce.player.open_sign_editor). See lib/hanging_signs.lua for how the blocks are built and drawn.
-- Recipe (Java): 2 chains over 6 stripped logs -> 6 signs. Vanilla woods use the 1.95 stripped_log_<wood> items.
-- Not done: text on the back (the game's sign has one side), waxing / dyeing, the back-face text colour, glowing text, signs on the ends of
-- chains of other signs, waterlogging.
local H = require("lib.hanging_signs")
local art = require("lib.art")
local Pd = require("updates.caves_cliffs_1.pointed_dripstone")

local function logs(w, kind)   -- the recipe cell for the logs of a wood
  if kind == "vanilla" then return "minecraft:stripped_log_" .. w[1] end
  return "backport:stripped_" .. w[1] .. "_" .. kind
end
-- id, name, log kind (custom woods: the key suffix), plank rgb (own art), vanilla log item + aux
local WOODS = {
  {"oak", "Oak", "vanilla", "minecraft:log", 0, 0xb8945f}, {"spruce", "Spruce", "vanilla", "minecraft:log", 1, 0x7a5a36},
  {"birch", "Birch", "vanilla", "minecraft:log", 2, 0xd7c185}, {"jungle", "Jungle", "vanilla", "minecraft:log", 3, 0xb88764},
  {"acacia", "Acacia", "vanilla", "minecraft:log2", 0, 0xba6337}, {"dark_oak", "Dark Oak", "vanilla", "minecraft:log2", 1, 0x4a3018},
  {"crimson", "Crimson", "stem", nil, nil, 0x6a344b}, {"warped", "Warped", "stem", nil, nil, 0x2b6963},
  {"cherry", "Cherry", "log", nil, nil, 0xe0b8b4}, {"mangrove", "Mangrove", "log", nil, nil, 0x75352e},
  {"bamboo", "Bamboo", "block", nil, nil, 0xc9b362}, {"pale_oak", "Pale Oak", "log", nil, nil, 0xe3dcd2},
  {"poplar", "Poplar", "log", nil, nil, 0xcdb27a},
}
local NEEDS = {"chain_soul_lantern", "nether_wood", "cherry_wood", "mangrove_wood", "bamboo_wood", "pale_oak_wood", "poplar_wood"}

local function sheet(rgb)   -- the 16x16 sheet: plank (u 0..16, v 8..16), chains up in the corner (own art; Java's picture replaces it)
  local c = art.c
  local function mix(k)
    local r, g, b = (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255
    return c((math.floor(math.min(255, r * k)) << 16) | (math.floor(math.min(255, g * k)) << 8) | math.floor(math.min(255, b * k)))
  end
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      if y >= 8 and y <= 13 and x >= 1 then row[#row + 1] = (x == 1 or y == 8 or y == 13) and "d" or "m"
      elseif y >= 3 and y <= 6 and x >= 11 then row[#row + 1] = (x + y) % 2 == 0 and "k" or "g"
      else row[#row + 1] = "." end
    end
    rows[#rows + 1] = table.concat(row)
  end
  return art.paint(rows, {m = mix(1.0), d = mix(0.7), k = c(0x3a3a40), g = c(0x7a7a84)})
end
local function icon(rgb)
  local c = art.c
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      if y >= 1 and y <= 5 and (x == 4 or x == 11) then row[#row + 1] = "k"
      elseif y >= 6 and y <= 12 and x >= 2 and x <= 13 then row[#row + 1] = (y == 6 or y == 12 or x == 2 or x == 13) and "d" or "m"
      else row[#row + 1] = "." end
    end
    rows[#rows + 1] = table.concat(row)
  end
  local function mix(k) return c((math.floor(math.min(255, ((rgb >> 16) & 255) * k)) << 16) | (math.floor(math.min(255, ((rgb >> 8) & 255) * k)) << 8) | math.floor(math.min(255, (rgb & 255) * k))) end
  return art.paint(rows, {m = mix(1.0), d = mix(0.7), k = c(0x3a3a40)})
end

local def = {
  id = "hanging_signs", update = "nether", java = "1.20", title = "Hanging signs", default = true,
  needs = NEEDS, textures = {{key = "backport:hanging_sign_hidden", atlas = "armor", rgba = string.rep("\0", 8192)}},
  items = {}, blocks = {}, models = {}, recipes = {},
}
local KEYS = {}   -- block key -> {wood, kind}
local ITEMS = {}  -- item key -> wood
for _, w in ipairs(WOODS) do
  local tex, icon_key = "backport:" .. w[1] .. "_hanging_sign", "backport:" .. w[1] .. "_hanging_sign_item"
  def.textures[#def.textures + 1] = {key = tex, atlas = "terrain", art = sheet(w[6])}
  def.textures[#def.textures + 1] = {key = icon_key, atlas = "items", art = icon(w[6])}
  local keys = H.add(def, {id = w[1], name = w[2], tex = tex, icon = icon_key, logs = logs(w, w[3])})
  KEYS[keys.ceiling], KEYS[keys.attached], KEYS[keys.wall] = {w[1], "ceiling"}, {w[1], "attached"}, {w[1], "wall"}
  ITEMS["backport:" .. w[1] .. "_hanging_sign"] = {w[1], keys}
end
def.KEYS, def.WOODS = KEYS, WOODS

function def.behaviour(ctx)
  local item_ids, chain_ok
  local function items()
    if not item_ids then
      item_ids = {}
      for key, v in pairs(ITEMS) do local n = lce.resolve_item(key); if n and n > 0 then item_ids[n] = v end end
    end
    return item_ids
  end
  local function creative(p) local s = lce.player.state(p); return s and (s.gamemode == 1 or s.gamemode == "creative") end
  -- the kind of the block at a position, for the survival rules
  local function kind(level, x, y, z)
    if y < 0 or y > 255 then return "other" end
    local st = lce.block_state(level, x, y, z)
    if st then
      local k = KEYS[st.key]
      if k then return k[2] == "wall" and "hanging_wall" or "hanging" end
      if st.key:find("chain", 1, true) then return "chain" end
      return "solid"
    end
    local v = lce.get_block(level, x, y, z)
    local id = v and v >= 0 and (v & 0xfff) or 0
    if id == 0 then return "air" end
    return Pd.sturdy(id) and "solid" or "other"
  end
  local function getter(level, x, y, z) return function(dx, dy, dz) return kind(level, x + dx, y + dy, z + dz) end end
  local STEP = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() or not e.player then return end
    local it = items()[e.item_id]
    if not it or e.face < 0 or e.face > 5 then return end
    local s = STEP[e.face + 1]
    local tx, ty, tz = e.x + s[1], e.y + s[2], e.z + s[3]
    if ty < 0 or ty > 255 or kind(e.level, tx, ty, tz) ~= "air" then return end
    local ps = lce.player.state(e.player)
    if not ps then return end
    local get = getter(e.level, tx, ty, tz)
    local order = H.look_order(ps.yaw, ps.pitch)
    local placed, facing = H.choose(order, e.face, function() return H.ceiling_survives(get) end, function(f) return H.wall_survives(get, f) end)
    if not placed then return end
    local keys = it[2]
    if placed == "ceiling" then
      -- Java: attached (the flat plate) when what hangs above is not a full block (a chain) or while sneaking
      local attached = ps.sneaking or get(0, 1, 0) == "chain"
      lce.set_block(e.level, tx, ty, tz, attached and keys.attached or keys.ceiling, H.data_of_rotation(H.segment(ps.yaw or 0)))
    else
      lce.set_block(e.level, tx, ty, tz, keys.wall, facing)
    end
    if lce.play_sound then lce.play_sound(e.level, tx, ty, tz, "step.wood") end
    if not creative(e.player) then lce.consume_held_item(e.player, 1) end
    if lce.player.open_sign_editor then lce.player.open_sign_editor(e.player, tx, ty, tz) end
    return true
  end)
  ctx.on("BlockNeighbor", function(e)   -- the support went: the sign drops as an item (Java updateShape -> canSurvive)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local k = st and KEYS[st.key]
    if not k then return end
    local get = getter(e.level, e.x, e.y, e.z)
    local ok
    if k[2] == "wall" then ok = H.wall_survives(get, st.data or st.variant or 3) else ok = H.ceiling_survives(get) end
    if ok then return end
    lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
    lce.drop_item(e.level, e.x, e.y, e.z, "backport:" .. k[1] .. "_hanging_sign", 1)
  end)
end

return def
