-- Java 1.20 chiseled bookshelf (ChiseledBookShelfBlock): six slots on the front (top row left to right = slots 0..2, bottom row 3..5). Right-click a
-- slot with a book (book, writable book, written book, enchanted book) to put it in, an occupied slot with anything to take the book out. The
-- front is where the player was looking from when it was placed. Strength 1.5, an axe, wood sound; breaking it drops the shelf and its books.
-- Java keeps facing (4) and six booleans (64) as block states = 256 states: here 16 block ids (facing x occupancy / 16) of 16 data values, the
-- way lib/multiface.lua does it: block `chiseled_bookshelf_<facing>_<group>`, data = occupancy & 15, occupancy = group * 16 + data, bit i =
-- slot i holds a book. Facing 0 north 1 east 2 south 3 west is where the front looks. Only the north / group 0 block has an item.
-- The books themselves (item and data value per slot) are kept per block with lib/block_data.lua; the drawn state is the occupancy.
-- Models: Java's chiseled_bookshelf body plus the empty / occupied slot quads of template_chiseled_bookshelf_slot_* rotated by the facing.
-- Sounds: the game's own pop for taking a book and the wood step for putting one in (Java's item.book.put / pickup have no 1.95 sound).
-- Comparator: BlockAnalog answers last slot used + 1 (block_data field `last`; a comparator updates when the occupancy changes).
-- Not done: a hopper or dispenser reaching the books.
local art = require("lib.art")
local D = require("lib.blockdef")
local BD = require("lib.block_data")
local Levels = require("lib.levels")
local A = art.c

local PREFIX = "backport:chiseled_bookshelf"
local TEX = {side = PREFIX .. "_side", top = PREFIX .. "_top", empty = PREFIX .. "_empty", occupied = PREFIX .. "_occupied"}
local function solid(rgb, edge)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do row[#row + 1] = (edge and (x == 0 or y == 0 or x == 15 or y == 15)) and "e" or "m" end
    rows[#rows + 1] = table.concat(row)
  end
  return art.paint(rows, {m = A(rgb), e = A(edge or rgb)})
end

-- the six slot rectangles of the north front (x0, y0, x1, y1 in 1/16, uv) as template_chiseled_bookshelf_slot_*
local SLOTS = {
  {{10, 8, 16, 16}, {0, 0, 6, 8}}, {{5, 8, 10, 16}, {6, 0, 11, 8}}, {{0, 8, 5, 16}, {11, 0, 16, 8}},
  {{10, 0, 16, 8}, {0, 8, 6, 16}}, {{5, 0, 10, 8}, {6, 8, 11, 16}}, {{0, 0, 5, 8}, {11, 8, 16, 16}},
}
local FACE = {"north", "east", "south", "west"}
local function rot(f, x, z)   -- the model rotated by y = 90 * f (north -> east -> south -> west)
  if f == 0 then return x, z elseif f == 1 then return 16 - z, x elseif f == 2 then return 16 - x, 16 - z end
  return z, 16 - x
end
local function quad(f, s, tex)
  local r = SLOTS[s]
  local x0, y0, x1, y1 = r[1][1], r[1][2], r[1][3], r[1][4]
  local ax, az = rot(f, x0, 0)
  local bx, bz = rot(f, x1, 0)
  local fx, tx = math.min(ax, bx), math.max(ax, bx)
  local fz, tz = math.min(az, bz), math.max(az, bz)
  local uv = r[2]
  -- the quad is flat (zero thick) on the front face plane
  return ('{"from": [%s, %s, %s], "to": [%s, %s, %s], "faces": {"%s": {"uv": [%s, %s, %s, %s], "texture": "%s", "cullface": "%s"}}}'):format(
    fx, y0, fz, tx, y1, tz, FACE[f + 1], uv[1], uv[2], uv[3], uv[4], tex, FACE[f + 1])
end
local BODY = {   -- the faces of the body cube except the front, per facing
  [0] = {"east", "south", "west", "up", "down"}, [1] = {"north", "south", "west", "up", "down"},
  [2] = {"north", "east", "west", "up", "down"}, [3] = {"north", "east", "south", "up", "down"},
}
local function json(f, occ)
  local faces = {}
  for _, n in ipairs(BODY[f]) do
    local flat = n == "up" or n == "down"   -- the turned model's top and bottom picture is turned with it (180 for east / west)
    faces[#faces + 1] = ('"%s": {"uv": [0, 0, 16, 16], "texture": "%s", "cullface": "%s"%s}'):format(n, flat and "#top" or "#side", n,
      (flat and f % 2 == 1) and ', "rotation": 180' or '')
  end
  local els = {('{"from": [0, 0, 0], "to": [16, 16, 16], "faces": {%s}}'):format(table.concat(faces, ", "))}
  for s = 1, 6 do els[#els + 1] = quad(f, s, (occ >> (s - 1)) & 1 == 1 and "#occupied" or "#empty") end
  return ('{"textures": {"particle": "%s", "top": "%s", "side": "%s", "empty": "%s", "occupied": "%s"}, "elements": [%s]}'):format(
    TEX.top, TEX.top, TEX.side, TEX.empty, TEX.occupied, table.concat(els, ","))
end

local def = {
  id = "chiseled_bookshelf", update = "trails_tales", java = "1.20", title = "Chiseled bookshelf", default = true,
  textures = {D.tex(TEX.side, solid(0xb08a54, 0x8a6a3c)), D.tex(TEX.top, solid(0xb08a54, 0x6e5230)), D.tex(TEX.empty, solid(0x2f2418, 0x1c150d)),
              D.tex(TEX.occupied, solid(0x7a3b2a, 0x4d2418))},
  blocks = {}, models = {}, recipes = {},
}
local KEYS = {}   -- block key -> {facing, group}
local function key_of(f, g) return PREFIX .. "_" .. f .. "_" .. g end
for f = 0, 3 do
  for g = 0, 3 do
    local key = key_of(f, g)
    local b = D.block(key, "Chiseled Bookshelf", {hardness = 1500, resistance = 1500, tool = "axe", material = 1, sound = 1, texture = TEX.side,
      tab = "minecraft:decorations"})
    b.variants, b.variant_boxes = {}, {}
    for v = 0, 15 do
      b.variants[v + 1] = v == 0 and {} or {name = "Chiseled Bookshelf"}
      b.variant_boxes[v + 1] = {{0, 0, 0, 16, 16, 16}}
      def.models[#def.models + 1] = {block = key, layer = "solid", variant = v, json = json(f, g * 16 + v), item = "cube"}
    end
    b.comparator_callback = true   -- API 1.18: BlockAnalog answers the comparator (Java getAnalogOutputSignal = last slot used + 1)
    b.drop_base = true             -- occupancy is block state, never an item aux variant (Java drops one empty shelf)
    if f ~= 0 or g ~= 0 then b.no_item, b.drop = true, key_of(0, 0) end
    D.silk_only(b, key_of(0, 0))   -- Java chiseled_bookshelf loot: only with Silk Touch (the books come out separately)
    def.blocks[#def.blocks + 1] = b
    KEYS[key] = {f, g}
  end
end
local P, S = "minecraft:planks", "minecraft:wooden_slab"
def.recipes[1] = {key = PREFIX, result = key_of(0, 0), count = 1, width = 3, height = 3,
  cells = {{item = P, aux = -1}, {item = P, aux = -1}, {item = P, aux = -1}, {item = S, aux = -1}, {item = S, aux = -1}, {item = S, aux = -1},
           {item = P, aux = -1}, {item = P, aux = -1}, {item = P, aux = -1}}}
def.KEYS, def.key_of, def.json = KEYS, key_of, json

-- Java ChiseledBookShelfBlock.getRelativeHitCoordinatesForBlockFace + getHitSlot: the slot of a click on the front, or nil
function def.hit_slot(facing, hx, hy, hz)
  local x
  if facing == 0 then x = 1 - hx elseif facing == 2 then x = hx elseif facing == 3 then x = hz else x = 1 - hz end
  local row = hy >= 0.5 and 0 or 1
  local col = x < 0.375 and 0 or (x < 0.6875 and 1 or 2)
  return col + row * 3
end
function def.facing_of(yaw)   -- the front looks back at the player: yaw 0 = the player faces south, so the front is north
  local y = ((yaw or 0) % 360 + 360) % 360
  if y >= 315 or y < 45 then return 0 elseif y < 135 then return 1 elseif y < 225 then return 2 end
  return 3
end

function def.behaviour(ctx)
  local ids
  local function item_ids()
    if not ids then
      ids = {}
      for _, k in ipairs({"minecraft:book", "minecraft:writable_book", "minecraft:written_book", "minecraft:enchanted_book"}) do
        local n = lce.resolve_item(k)
        if n and n > 0 then ids[n] = true end
      end
    end
    return ids
  end
  local function creative(p) local s = lce.player.state(p); return s and (s.gamemode == 1 or s.gamemode == "creative") end
  local function dim(e) return Levels.touch(e.level) or 0 end
  local function put(e, f, occ)   -- the block that shows `occ` for facing f
    local k = key_of(f, occ >> 4)
    lce.set_block(e.level, e.x, e.y, e.z, k, occ & 15)
  end
  ctx.on("BlockPlace", function(e)   -- the item places facing north: turn it to face the player
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= key_of(0, 0) then return end
    local ps = lce.player.state(e.player)
    local f = def.facing_of(ps and ps.yaw)
    if f ~= 0 then put(e, f, 0) end
  end)
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player or not e.hit_x then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local k = st and KEYS[st.key]
    if not k then return end
    local facing = k[1]
    if e.face ~= (({[0] = 2, 5, 3, 4})[facing]) then return end   -- only the front: north 2, east 5, south 3, west 4
    local occ = k[2] * 16 + ((st.data or st.variant or 0) & 15)
    local slot = def.hit_slot(facing, e.hit_x % 1, e.hit_y % 1, e.hit_z % 1)
    local bit = 1 << slot
    local d = dim(e)
    if occ & bit ~= 0 then   -- take the book out
      local rec = BD.get(d, e.x, e.y, e.z, "s" .. slot)
      local id, aux = 340, 0
      if type(rec) == "string" then local a, b = rec:match("^(%d+):(%d+)$"); if a then id, aux = tonumber(a), tonumber(b) end end
      lce.give_item(e.player, id, 1, aux)
      if lce.play_sound then lce.play_sound(e.level, e.x, e.y, e.z, "random.pop") end
      BD.set(d, e.x, e.y, e.z, "s" .. slot, nil)
      BD.set(d, e.x, e.y, e.z, "last", slot)
      put(e, facing, occ & ~bit)
      return true
    end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or not item_ids()[held.item_id] then return end
    BD.set(d, e.x, e.y, e.z, "s" .. slot, held.item_id .. ":" .. (held.aux or 0))
    BD.set(d, e.x, e.y, e.z, "last", slot)
    if not creative(e.player) then lce.consume_held_item(e.player, 1) end
    if lce.play_sound then lce.play_sound(e.level, e.x, e.y, e.z, "step.wood") end
    put(e, facing, occ | bit)
    return true
  end)
  ctx.on("BlockAnalog", function(e)   -- ChiseledBookShelfBlock.getAnalogOutputSignal: the slot used last + 1 (0 when none was)
    if not ctx.live() or not KEYS[e.key] then return end
    local last = BD.get(Levels.touch(e.level) or 0, e.x, e.y, e.z, "last")
    e.signal = type(last) == "number" and last + 1 or 0
  end)
  local by_id
  ctx.on("BlockBroken", function(e)   -- the books fall out
    if not ctx.live() then return end
    if not by_id then
      by_id = {}
      for key in pairs(KEYS) do local id = lce.resolve_block(key); if id and id > 0 then by_id[id] = true end end
    end
    if not by_id[e.block_id] then return end
    local d = dim(e)
    local rec = BD.entry(d, e.x, e.y, e.z)
    if rec then
      for s = 0, 5 do
        local v = rec["s" .. s]
        if type(v) == "string" then
          local a, b = v:match("^(%d+):(%d+)$")
          if a then lce.container.drop(e.x, e.y, e.z, tonumber(a), tonumber(b), 1) end
        end
      end
      BD.remove(d, e.x, e.y, e.z)
    end
  end)
end

return def
