-- Java's MultifaceBlock (glow lichen, resin clump film): a film on any set of the six faces of a cell, 6 bits D U N S W E =
-- 1 2 4 8 16 32 (63 sets). Java stores the set as block state; here it is the block's data value: 4 blocks of 16 states each,
-- set = group * 16 + data (group 0 data 0 is the empty set and is never placed). This keeps a film family at 4 block ids
-- (1.95 block ids above 1024 are read as item aliases by the game, so ids are scarce). Each state is drawn as a plane 0.1 inside
-- the cell on every face of its set, with a thin box per face (padded to 6 boxes by repeating its own: every state of a block
-- needs the same box count).
--   M.add(def, {prefix, name, texture, hardness, light, flammability, ignite_odds, drop})  4 blocks + 64 models; returns GROUP[key] = group
--   M.place(prefix, mask) -> key, data      the block and data value that hold a set
--   M.mask_of(group_table, state) -> mask   the set of a block_state ({key, data}), nil for another block
--   M.attach_bit(face)      the bit a film gets when an item is used on the clicked `face` (0 D 1 U 2 N 3 S 4 W 5 E)
--   M.STEP[i]               the step from a cell to the block a face bit i (1..6) rests on
local D = require("lib.blockdef")
local M = {}
M.BIT = {D = 1, U = 2, N = 4, S = 8, W = 16, E = 32}
M.STEP = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
M.GROUPS = 4
local BOX = {{0, 0, 0, 16, 1, 16}, {0, 15, 0, 16, 16, 16}, {0, 0, 0, 16, 16, 1}, {0, 0, 15, 16, 16, 16}, {0, 0, 0, 1, 16, 16}, {15, 0, 0, 16, 16, 16}}
local PLANE = {
  {{0, 0.1, 0}, {16, 0.1, 16}, "down", "up"}, {{0, 15.9, 0}, {16, 15.9, 16}, "up", "down"},
  {{0, 0, 0.1}, {16, 16, 0.1}, "north", "south"}, {{0, 0, 15.9}, {16, 16, 15.9}, "south", "north"},
  {{0.1, 0, 0}, {0.1, 16, 16}, "west", "east"}, {{15.9, 0, 0}, {15.9, 16, 16}, "east", "west"},
}
-- clicked face (0 down .. 5 east) -> the bit of the film in the cell beside it, on the side touching the clicked block
local ATTACH = {[0] = 2, [1] = 1, [2] = 8, [3] = 4, [4] = 32, [5] = 16}
function M.attach_bit(face) return ATTACH[face] end
function M.group_key(prefix, group) return prefix .. "_" .. group end
function M.place(prefix, mask) return M.group_key(prefix, mask >> 4), mask & 15 end
function M.mask_of(groups, st)
  if not st then return nil end
  local g = groups[st.key]
  if not g then return nil end
  local mask = g * 16 + ((st.data or st.variant or 0) & 15)
  return mask ~= 0 and mask or nil
end
function M.popcount(mask) local n = 0; for i = 0, 5 do if mask & (1 << i) ~= 0 then n = n + 1 end end return n end

local function json(mask, tex)
  local els = {}
  for i = 1, 6 do
    if mask & (1 << (i - 1)) ~= 0 then
      local p = PLANE[i]
      els[#els + 1] = ([[{"from": [%s, %s, %s], "to": [%s, %s, %s], "faces": {"%s": {"uv": [16, 0, 0, 16], "texture": "#t"},
        "%s": {"uv": [0, 0, 16, 16], "texture": "#t"}}}]]):format(p[1][1], p[1][2], p[1][3], p[2][1], p[2][2], p[2][3], p[3], p[4])
    end
  end
  return ('{"textures": {"particle": "%s", "t": "%s"}, "elements": ['):format(tex, tex) .. table.concat(els, ",") .. "]}"
end
M.json = json

-- the boxes of a set, padded to 6 by repeating its own (the empty set gets the down face, it is never placed)
local function boxes(mask)
  local out = {}
  for i = 1, 6 do if mask & (1 << (i - 1)) ~= 0 then out[#out + 1] = BOX[i] end end
  if #out == 0 then out[1] = BOX[1] end
  local n = #out
  for i = n + 1, 6 do out[i] = out[(i - 1) % n + 1] end
  return out
end
M.boxes = boxes

function M.add(def, o)
  def.models = def.models or {}
  local GROUP = {}
  for g = 0, M.GROUPS - 1 do
    local key = M.group_key(o.prefix, g)
    local b = D.block(key, o.name, {hardness = o.hardness, resistance = o.hardness, tool = false, material = 3, sound = 3, texture = o.texture,
      light = o.light, flammability = o.flammability, ignite_odds = o.ignite_odds, tab = "minecraft:decorations"})
    b.variants, b.variant_boxes = {}, {}
    for v = 0, 15 do
      b.variants[v + 1] = v == 0 and {} or {name = o.name}
      local mask = g * 16 + v
      b.variant_boxes[v + 1] = boxes(mask)
      def.models[#def.models + 1] = {block = key, layer = "cutout", variant = v, json = json(mask ~= 0 and mask or 1, o.texture)}
    end
    b.no_collision = true
    b.no_item, b.no_drop, b.drop = true, true, o.drop
    def.blocks[#def.blocks + 1] = b
    GROUP[key] = g
  end
  return GROUP
end

-- The behaviour of a film item: use on a face, support check, drops (only with shears / Silk Touch unless o.always_drop), bone meal.
--   M.behaviour(ctx, {item, prefix, mask = GROUP table from M.add, always_drop})
function M.behaviour(ctx, o)
  local ITEM, PREFIX, GROUP, ALWAYS = o.item, o.prefix, o.mask, o.always_drop
  local item
  local function film(level, x, y, z) return M.mask_of(GROUP, lce.block_state(level, x, y, z)) end
  local function solid(level, x, y, z)   -- is there a block to hold a film (1.95 has no sturdy-face query: not air, liquid or plant)
    local v = lce.get_block(level, x, y, z)
    if not v or v < 0 then return true end
    local id = v & 0xfff
    return id ~= 0 and id ~= 8 and id ~= 9 and id ~= 10 and id ~= 11 and id ~= 31 and id ~= 32 and id ~= 37 and id ~= 38 and not film(level, x, y, z)
  end
  local function put(level, x, y, z, mask)
    if mask == 0 then lce.set_block(level, x, y, z, "minecraft:air", 0) else local k, d = M.place(PREFIX, mask); lce.set_block(level, x, y, z, k, d) end
  end
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() then return end
    item = item or lce.resolve_item(ITEM)
    if e.item_id ~= item or e.face < 0 or e.face > 5 then return end
    local s = M.STEP[e.face + 1]
    local tx, ty, tz = e.x + s[1], e.y + s[2], e.z + s[3]
    local bit = M.attach_bit(e.face)
    local cur = film(e.level, tx, ty, tz)
    if cur then
      if cur & bit ~= 0 then return end
    elseif lce.get_block(e.level, tx, ty, tz) ~= 0 then return end
    put(e.level, tx, ty, tz, (cur or 0) | bit)
    local ps = e.player and lce.player.state(e.player)
    if ps and not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
    return true
  end)
  ctx.on("BlockNeighbor", function(e)   -- a face with nothing behind it goes
    if not ctx.live() then return end
    local mask = film(e.level, e.x, e.y, e.z)
    if not mask then return end
    local keep = mask
    for i = 1, 6 do
      if mask & (1 << (i - 1)) ~= 0 then
        local s = M.STEP[i]
        if not solid(e.level, e.x + s[1], e.y + s[2], e.z + s[3]) then keep = keep & ~(1 << (i - 1)) end
      end
    end
    if keep ~= mask then put(e.level, e.x, e.y, e.z, keep) end
  end)
  local by_id
  ctx.on("BlockBroken", function(e)   -- shears or Silk Touch: one item per face
    if not ctx.live() or not e.player then return end
    if not by_id then
      by_id = {}
      for key, g in pairs(GROUP) do local id = lce.resolve_block(key); if id and id > 0 then by_id[id] = g end end
    end
    local g = by_id[e.block_id]
    if not g then return end
    local mask = g * 16 + ((e.aux or 0) & 15)
    if mask == 0 then return end
    local held = require("lib.loot").held(e.player)
    if held.creative or not (ALWAYS or held.shears or held.silk > 0) then return end
    lce.drop_item(e.level, e.x, e.y, e.z, ITEM, M.popcount(mask))
  end)
  local dye
  ctx.on("BlockUse", function(e)   -- bone meal
    if not ctx.live() or not e.player then return end
    if not film(e.level, e.x, e.y, e.z) then return end
    dye = dye or lce.resolve_item("minecraft:dye")
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id ~= dye or held.aux ~= 15 then return end
    if not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
    for _ = 1, 8 do   -- try cells around until one can hold a film
      local nx, ny, nz = e.x + math.random(-1, 1), e.y + math.random(-1, 1), e.z + math.random(-1, 1)
      local bits = 0
      local cur = film(e.level, nx, ny, nz) or 0
      if cur ~= 0 or lce.get_block(e.level, nx, ny, nz) == 0 then
        for i = 1, 6 do
          local s = M.STEP[i]
          if cur & (1 << (i - 1)) == 0 and solid(e.level, nx + s[1], ny + s[2], nz + s[3]) then bits = bits | (1 << (i - 1)); break end
        end
        if bits ~= 0 then put(e.level, nx, ny, nz, cur | bits); break end
      end
    end
    return true
  end)
end

return M
