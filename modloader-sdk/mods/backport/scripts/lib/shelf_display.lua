-- The items shown on a shelf (Java ShelfRenderer draws each stack with its item model at ON_SHELF, 0.25 size, three to a row).
-- A block-entity renderer for a Lua block is not something the game has: 1.95 draws items only from entities, from item frames and from
-- the item layers of living models. The game's own ArmorStand is the entity made for showing an item at a chosen spot: one small, invisible,
-- marker (no hit box, never picked or hit), gravity-free armour stand per shown stack, holding the stack in its hand. It is saved with the
-- chunk, sent to every client by the game's own entity tracking (so it also shows on a dedicated server and in every split-screen pane) and
-- drawn by the game's own item layer. Each stand carries the tags "bp_shelf" and "bp_shelf:x:y:z:slot"; the shelf's slots are the truth
-- (lib/block_data.lua) and sync() makes the stands agree with them, so a stand that is lost or left behind is rebuilt or removed.
-- Fails closed: when a spawn, the NBT service or a tag read is missing, nothing is shown and the shelf itself keeps working.
local R = require("lib.shelf_rules")
local M = {}
M.TAG = "bp_shelf"
M.STAND = "minecraft:armor_stand"

-- Where the stand's hand holds the item, in blocks, for a SMALL armour stand (half scale: the model's right arm pivot is at (-5, 22) / 16
-- of the full stand, the item sits 7/16 down the arm, the arm points forward): read from ArmorStandModel / ItemInHandLayer, NOT yet checked on a
-- console. One table so a console look can correct it without touching the rules.
M.HAND = {
  side = -0.1875,    -- the hand's offset to the stand's own right (blocks, small stand): arm pivot -5/16 * 0.5 and the layer's -1/16 * 0.5 -> negative = right
  up = 0.6875,       -- the hand's height above the stand's feet: (24 - 2) / 16 * 0.5
  forward = 0.21875, -- 7/16 * 0.5 along the forward-pointing arm
  turn = 90,         -- degrees added to the facing so the flat item's plane looks at the player (the held sprite's plane is the stand's side plane)
  arm_pitch = -90,   -- the right arm points straight forward
}

local function yaw_of(facing) return facing * 90 + M.HAND.turn end   -- Java yaw 0 = south; facing 0 = the front looks north (yaw 180)
-- the position of the stand's feet and its yaw so the held stack lands on the item spot of slot s
function M.stand_pose(x, y, z, facing, s, align_bottom)
  local cx, cy, cz = R.item_spot(facing, s, align_bottom)
  local yaw = (facing * 90 + 180 + M.HAND.turn) % 360   -- yaw of a stand that looks along the shelf's front direction, turned by HAND.turn
  local rad = math.rad(yaw)
  -- stand axes in the world: forward = (-sin, cos), right (its own right) = (-cos, -sin)
  local fx, fz = -math.sin(rad), math.cos(rad)
  local rx, rz = -math.cos(rad), -math.sin(rad)
  local h = M.HAND
  local ox, oy, oz = rx * (-h.side) + fx * h.forward, h.up, rz * (-h.side) + fz * h.forward
  return x + cx - ox, y + cy - oy, z + cz - oz, yaw
end

function M.tag(x, y, z, slot) return ("%s:%d:%d:%d:%d"):format(M.TAG, x, y, z, slot) end

local function num(v) return ("%.4fd"):format(v) end
-- the SNBT merged into a fresh stand
function M.snbt(item, aux, count, px, py, pz, yaw, tag, item_tag)
  return ("{Pos:[%s,%s,%s],Rotation:[%.1ff,0.0f],Invisible:1b,Marker:1b,NoGravity:1b,Small:1b,ShowArms:1b,NoBasePlate:1b,DisabledSlots:4144959,"
          .. "Pose:{RightArm:[%.1ff,0.0f,0.0f]},HandItems:[{id:%ds,Count:%db,Damage:%ds%s},{}],Tags:[\"%s\",\"%s\"]}"):format(
    num(px), num(py), num(pz), yaw, M.HAND.arm_pitch, item, count > 127 and 127 or count, aux,
    item_tag and (",tag:" .. item_tag) or "", M.TAG, tag)
end

-- env: spawn(level, key, x, y, z) -> status, handle; merge(h, snbt) -> status; tags(h) -> text of the Tags list or nil; nearby(x, y, z, r, n) ->
-- {{entity, key, x, y, z}}; despawn(h). The default env is the game through lce.*.
function M.default_env()
  if not (lce.spawn_entity and lce.nbt and lce.nbt.merge and lce.nbt.get and lce.world and lce.world.nearby and lce.entity and lce.entity.despawn) then return nil end
  return {
    spawn = function(level, key, x, y, z) return lce.spawn_entity(level, key, x, y, z) end,
    merge = function(h, s) return lce.nbt.merge(h, s) end,
    tags = function(h) local t, st = lce.nbt.get(h, "Tags"); if st == 0 or st == nil then return t end end,
    nearby = function(x, y, z, r, n) return lce.world.nearby(x, y, z, r, n) end,
    despawn = function(h) return lce.entity.despawn(h) end,
  }
end

-- the stands of this shelf (every slot), or of one slot: list of handles
function M.stands(env, x, y, z, slot)
  local out = {}
  local want = slot and M.tag(x, y, z, slot)
  for _, n in ipairs(env.nearby(x + 0.5, y + 0.5, z + 0.5, 2, 32) or {}) do
    if n.key == M.STAND then
      local t = env.tags(n.entity)
      if t and t:find(M.TAG, 1, true) then
        if want then
          if t:find(want, 1, true) then out[#out + 1] = n.entity end
        else
          local px = ("\"" .. M.TAG .. ":%d:%d:%d:"):format(x, y, z)
          if t:find(px, 1, true) then out[#out + 1] = n.entity end
        end
      end
    end
  end
  return out
end

-- make slot `slot` of the shelf at x,y,z show `stack` ({item, aux, count} or nil). Returns true when the display is as wanted.
function M.sync_slot(env, level, x, y, z, facing, slot, stack, align_bottom)
  if not env then return false end
  local have = M.stands(env, x, y, z, slot)
  for _, h in ipairs(have) do pcall(env.despawn, h) end   -- replaced every time: the stack, its count and the spot may all have changed
  if not stack then return true end
  local px, py, pz, yaw = M.stand_pose(x, y, z, facing, slot, align_bottom)
  local tag = M.tag(x, y, z, slot)
  local ok, status, h = pcall(env.spawn, level, M.STAND, math.floor(px), math.floor(py), math.floor(pz))
  if not ok or status ~= 0 or not h then return false end
  local st = env.merge(h, M.snbt(stack.item, stack.aux, stack.count, px, py, pz, yaw, tag, stack.tag))
  if st ~= 0 then pcall(env.despawn, h); return false end   -- the game would not take the data: no half-made stand stays
  return true
end

function M.clear(env, x, y, z)
  if not env then return end
  for _, h in ipairs(M.stands(env, x, y, z)) do pcall(env.despawn, h) end
end

return M
