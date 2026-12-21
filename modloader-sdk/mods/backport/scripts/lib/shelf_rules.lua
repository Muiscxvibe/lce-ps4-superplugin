-- Java 26.x shelves (ShelfBlock, SideChainPartBlock, SelectableSlotContainer, ShelfBlockEntity): the rules without any game call, so the host tests can run them.
--   facing   0 north 1 east 2 south 3 west = the way the open front looks (Java FACING; the shelf is placed facing the player)
--   part     SideChainPart: 0 UNCONNECTED, 1 RIGHT, 2 CENTER, 3 LEFT (the position of the shelf in a powered chain of up to three)
--   state    {facing, powered, part}; a block id + data value is {code (0 unpowered, 1 powered alone, 2 right, 3 center, 4 left)} x facing
local M = {}
M.UNCONNECTED, M.RIGHT, M.CENTER, M.LEFT = 0, 1, 2, 3
M.SLOTS, M.MAX_CHAIN, M.ROWS, M.COLUMNS = 3, 3, 1, 3

local VEC = {[0] = {0, -1}, {1, 0}, {0, 1}, {-1, 0}}   -- facing -> (dx, dz)
M.VEC = VEC
local function cw(f) return (f + 1) % 4 end    -- Direction.getClockWise
local function ccw(f) return (f + 3) % 4 end   -- Direction.getCounterClockWise

-- SideChainPart (the four tables of the enum, read from its bytecode)
function M.is_connected(p) return p ~= 0 end
function M.connects_towards(p, side) return p == 2 or p == side end   -- CENTER, or the end that points that way
function M.is_chain_end(p) return p ~= 2 end
function M.when_connected_to_the_right(p) return (p == 0 or p == 3) and 3 or 2 end
function M.when_connected_to_the_left(p) return (p == 0 or p == 1) and 1 or 2 end
function M.when_disconnected_from_the_right(p) return (p == 1 or p == 2) and 1 or 0 end
function M.when_disconnected_from_the_left(p) return (p == 2 or p == 3) and 3 or 0 end

-- (code, facing) of a state and back; code 0 = unpowered (always UNCONNECTED), 1.. = powered with part + 1 mapped as below
local CODE_OF_PART = {[0] = 1, [1] = 2, [2] = 3, [3] = 4}
local PART_OF_CODE = {[1] = 0, [2] = 1, [3] = 2, [4] = 3}
function M.code(powered, part) return powered and CODE_OF_PART[part] or 0 end
function M.decode(code) if code == 0 then return false, 0 end return true, PART_OF_CODE[code] end

-- w.get(x, y, z) -> {facing, powered, part} of a shelf there, or nil; w.set_part(x, y, z, part) changes the part of the shelf there.
-- The neighbour i blocks to the left (clockwise of the facing) or right: a SideChainNeighbor when it is a powered shelf with the same
-- facing (Neighbors.isConnectableToThisBlock), else an EmptyNeighbor.
local function neighbor(w, x, y, z, facing, side, i)
  local v = VEC[side == "left" and cw(facing) or ccw(facing)]
  local px, pz = x + v[1] * i, z + v[2] * i
  local s = w.get(px, y, pz)
  if s and s.powered and s.facing == facing then return {x = px, y = y, z = pz, connectable = true, part = s.part} end
  return {x = px, y = y, z = pz, connectable = false, part = 0}
end
M.neighbor = neighbor

-- SideChainPartBlock.getAllBlocksConnectedTo: the shelves of the chain through (x, y, z), left to right, or {} when it is not a powered shelf
function M.connected(w, x, y, z)
  local s = w.get(x, y, z)
  if not s or not s.powered then return {} end
  local list = {{x, y, z}}
  for _, side in ipairs({"left", "right"}) do
    local toward = side == "left" and M.LEFT or M.RIGHT
    for i = 1, M.MAX_CHAIN - 1 do
      local n = neighbor(w, x, y, z, s.facing, side, i)
      if n.connectable and M.connects_towards(n.part, toward) then
        if side == "left" then table.insert(list, 1, {n.x, n.y, n.z}) else list[#list + 1] = {n.x, n.y, n.z} end
      end
      if not n.connectable or M.is_chain_end(n.part) then break end
    end
  end
  return list
end

-- updateNeighborsAfterPoweringDown: the neighbours let go of this shelf
function M.power_down(w, x, y, z, facing)
  local l, r = neighbor(w, x, y, z, facing, "left", 1), neighbor(w, x, y, z, facing, "right", 1)
  if l.connectable then w.set_part(l.x, l.y, l.z, M.when_disconnected_from_the_right(l.part)) end
  if r.connectable then w.set_part(r.x, r.y, r.z, M.when_disconnected_from_the_left(r.part)) end
end

-- updateSelfAndNeighborsOnPoweringUp: `state` is the new state, `old` the one it replaces ({powered, part} or nil). Returns the new part
-- of the shelf (also written with w.set_part), or nil when nothing was to be done.
function M.power_up(w, x, y, z, state, old)
  if not state.powered then return nil end
  if M.is_connected(state.part) or (old and old.powered and M.is_connected(old.part)) then return nil end   -- isBeingUpdatedByNeighbor
  local f = state.facing
  local l, r = neighbor(w, x, y, z, f, "left", 1), neighbor(w, x, y, z, f, "right", 1)
  local lc = l.connectable and #M.connected(w, l.x, l.y, l.z) or 0
  local rc = r.connectable and #M.connected(w, r.x, r.y, r.z) or 0
  local part, total = 0, 1
  if lc > 0 and total + lc <= M.MAX_CHAIN then   -- canConnect
    part = M.when_connected_to_the_left(part)
    w.set_part(l.x, l.y, l.z, M.when_connected_to_the_right(l.part))
    total = total + lc
  end
  if rc > 0 and total + rc <= M.MAX_CHAIN then
    part = M.when_connected_to_the_right(part)
    w.set_part(r.x, r.y, r.z, M.when_connected_to_the_left(r.part))
  end
  w.set_part(x, y, z, part)
  return part
end

-- SelectableSlotContainer.getHitSlot on the front face: hx, hy, hz = the click point inside the block (0..1), facing = the front.
-- Returns the slot 0..2 (left to right as the player sees it), or nil when the click is on another face (the caller checks the face).
local function section(f, n) local s = math.floor(f * n); if s < 0 then s = 0 elseif s > n - 1 then s = n - 1 end return s end
function M.hit_slot(facing, hx, hy, hz)
  local x
  if facing == 0 then x = 1 - hx elseif facing == 2 then x = hx elseif facing == 3 then x = hz else x = 1 - hz end
  return section(hy, M.ROWS) * M.COLUMNS + section(x, M.COLUMNS)
end

-- ShelfBlock.getAnalogOutputSignal: bit i = slot i holds something
function M.comparator(filled) return (filled[1] and 1 or 0) | (filled[2] and 2 or 0) | (filled[3] and 4 or 0) end

-- ShelfBlock.swapHotbar: the chain (left to right) of n shelves; the hotbar slot that shelf index i (0-based) slot j swaps with, or nil
function M.hotbar_slot(n, i, j)
  local idx = 9 - (n - i) * M.SLOTS + j
  if idx < 0 or idx > 36 then return nil end   -- Inventory.getContainerSize() = 36 in 1.95 (Java: 41); a slot index past it is skipped
  return idx
end

-- ShelfBlock.swapSingleItem for one slot. held / slot = {item, aux, count} or nil (empty); creative: the player keeps what they put in.
-- Returns the new held stack, the new slot content, and the sound ("place" | "take" | "swap") or nil when nothing happens.
function M.swap_single(held, slot, creative)
  if not held and not slot then return nil end
  local sound = (not slot) and "place" or (not held and "take" or "swap")
  local new_held = slot
  if creative and held and not slot then new_held = held end   -- hasInfiniteMaterials and nothing came out: the held stack stays
  return new_held, held, sound
end

-- The wooden pieces (SHAPES: Shapes.or of the body 0,0,13..16,16,16, the bottom 0,0,11..16,4,13 and the top 0,12,11..16,16,13, rotated)
local NORTH_BOXES = {{0, 0, 13, 16, 16, 16}, {0, 0, 11, 16, 4, 13}, {0, 12, 11, 16, 16, 13}}
local function rot(f, x, z)   -- the model turned y = 90 * f (north -> east -> south -> west)
  if f == 0 then return x, z elseif f == 1 then return 16 - z, x elseif f == 2 then return 16 - x, 16 - z end
  return z, 16 - x
end
M.rotate_point = rot
function M.boxes(facing)
  local out = {}
  for i, b in ipairs(NORTH_BOXES) do
    local ax, az = rot(facing, b[1], b[3])
    local bx, bz = rot(facing, b[4], b[6])
    out[i] = {math.min(ax, bx), b[2], math.min(az, bz), math.max(ax, bx), b[5], math.max(az, bz)}
  end
  return out
end

-- ShelfRenderer.submitItem: where slot s (0..2) draws its item, in blocks from the block's corner, for a shelf facing `facing`:
-- centre of the block + (s - 1) * 0.3125 along the shelf, 0.25 towards the back wall, vertically in the middle (or on the floor when
-- align_items_to_bottom), scaled 0.25.  Returns x, y, z of the item's centre and the scale.
function M.item_spot(facing, s, align_bottom)
  local off = (s - 1) * 0.3125
  -- unrotated (facing north): the shelf's left-to-right runs along +x? ShelfRenderer rotates by 180 - yaw, so slot 0 is on the viewer's left
  local lx, lz = -off, 0.25   -- along the shelf as the viewer sees it (to his right = -x for a north front) and towards the back (+z)
  local rx, rz = 0, 0
  if facing == 0 then rx, rz = lx, lz elseif facing == 1 then rx, rz = -lz, lx elseif facing == 2 then rx, rz = -lx, -lz else rx, rz = lz, -lx end
  return 0.5 + rx, align_bottom and 0.25 or 0.5, 0.5 + rz, 0.25
end

return M
