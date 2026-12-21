-- Java 1.17 pointed dripstone (PointedDripstoneBlock): one block, ten states = vertical direction (up: a stalagmite, down: a
-- stalactite, named for where the tip points) x thickness (tip, tip_merge, frustum, middle, base), drawn from Java's cross models
-- with each state's own picture, with Java's collision shapes. Strength 1.5, blast resistance 3, any pickaxe; one item.
-- State (variant) = direction * 5 + thickness: 0 up tip, 1 up tip_merge, 2 up frustum, 3 up middle, 4 up base, 5..9 the same pointing down.
-- Java's rules, done in script on placement and on every neighbour change:
--   * it needs a block it can stand on (or hang from) or another pointed dripstone of the same direction behind it; the tip points
--     away from that support (up when it stands on something, down when it hangs); with no support it breaks and drops itself;
--   * thickness from the neighbours (calculateDripstoneThickness): a tip facing another tip merges (tip_merge); a stack of the same
--     direction is frustum below the tip, middle under that, base where it meets a block.
-- Placement uses the looking direction (pitch) like Java.
-- Growth (PointedDripstoneBlock.randomTick, done): a stalactite hanging from dripstone with a water source above it grows a tip below
-- itself (chance 0.011377778 per random tick; half of the growths instead make a stalagmite up to 10 blocks below), and the pieces
-- re-thicken (thickness / merge rules above).
-- Falling (done): a stalactite that loses its support becomes falling blocks (lce.container.spawn_falling_block): the tip hurts
-- 1 x max(length, 6) per block fallen, up to 40. Cauldrons below a dripping stalactite fill by one level (water).
-- Mud above the root block drips as water and turns into clay (done).
-- Not done: the random horizontal offset Java gives it (the game has no per-position model offset), lava into cauldrons (no lava cauldron
-- in 1.95), a stalagmite tip doubling fall damage (a block cannot change its fall factor by state; no damage-amount hook), the
-- 2-tick delay before a stalactite falls, Java's dropping the landed stalactite at once (here the next random tick).
local art = require("lib.art")
local D = require("lib.blockdef")
local A = art.c
local K = "backport:pointed_dripstone"
local THICK = {"tip", "tip_merge", "frustum", "middle", "base"}
local DIRS = {"up", "down"}
local function tex(d, t) return "backport:pointed_dripstone_" .. DIRS[d] .. "_" .. THICK[t] end
local function state(d, t) return (d - 1) * 5 + (t - 1) end

local PAL = {d = A(0x5a4a3c), m = A(0x7c6a58), l = A(0x93806c)}
local function pic(d, t)   -- a tapering column: wide at the base, thin at the tip (tip toward the top for "down"? no: up = tip on top)
  local width = ({2, 2, 4, 6, 8})[t]
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      local from_tip = (d == 1) and y or (15 - y)
      local half = (t == 5) and 4 or (t == 4) and 3 or (t == 3) and 2.5 or math.min(width / 2, 0.6 + from_tip * width / 32)
      local dx = math.abs(x - 7.5)
      row[#row + 1] = (dx <= half) and ((x < 7.5) and "l" or (dx > half - 1) and "d" or "m") or "."
    end
    rows[#rows + 1] = table.concat(row)
  end
  return art.paint(rows, PAL)
end

-- shapes (1/16) per thickness / direction (PointedDripstoneBlock static shapes)
local function box(d, t)
  if t == 2 then return {5, 0, 5, 11, 16, 11} end        -- tip_merge
  if t == 1 then return d == 1 and {5, 0, 5, 11, 11, 11} or {5, 5, 5, 11, 16, 11} end   -- tip
  if t == 3 then return {3, 0, 3, 13, 16, 13} end        -- frustum
  if t == 4 then return {2, 0, 2, 14, 16, 14} end        -- middle
  return {4, 0, 4, 12, 16, 12}                           -- base
end
local THICK_ORDER = {1, 2, 3, 4, 5}   -- tip, tip_merge, frustum, middle, base as indexes of THICK

local def = {
  id = "pointed_dripstone", update = "caves_cliffs_1", java = "1.17", title = "Pointed dripstone", default = true,
  needs = {"dripstone_block"}, textures = {}, blocks = {}, models = {},
}
local variants, vboxes = {{}}, {}
for d = 1, 2 do
  for t = 1, 5 do
    def.textures[#def.textures + 1] = D.tex(tex(d, t), pic(d, t))
    vboxes[#vboxes + 1] = {box(d, t)}
    if state(d, t) > 0 then variants[#variants + 1] = {name = "Pointed Dripstone", texture = tex(d, t)} end
  end
end
local b = D.block(K, "Pointed Dripstone", {hardness = 1500, resistance = 3000, material = 0, sound = 0, texture = tex(1, 1), tab = "minecraft:decorations"})
b.variants, b.variant_boxes, b.drop_base, b.random_tick = variants, vboxes, true, true
b.placement = nil
def.blocks[1] = b
local CROSS = [[{"textures": {"cross": "%s"}, "elements": [
  {"from": [0.8, 0, 8], "to": [15.2, 16, 8], "shade": false, "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45, "rescale": true},
   "faces": {"north": {"uv": [0, 0, 16, 16], "texture": "#cross"}, "south": {"uv": [0, 0, 16, 16], "texture": "#cross"}}},
  {"from": [8, 0, 0.8], "to": [8, 16, 15.2], "shade": false, "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45, "rescale": true},
   "faces": {"west": {"uv": [0, 0, 16, 16], "texture": "#cross"}, "east": {"uv": [0, 0, 16, 16], "texture": "#cross"}}}]}]]
for d = 1, 2 do
  for t = 1, 5 do def.models[#def.models + 1] = {block = K, layer = "cutout", json = CROSS:format(tex(d, t)), variant = state(d, t)} end
end

-- ---- the rules, pure so the tests can run them on a fake world
-- cell(dx, dy, dz) -> nil (a block that does not hold it: air, a plant ...), "solid", or a state number of a pointed dripstone
local NOT_STURDY = {}
for _, id in ipairs({0, 6, 8, 9, 10, 11, 27, 28, 30, 31, 32, 37, 38, 39, 40, 50, 51, 55, 59, 63, 64, 65, 66, 68, 69, 70, 71, 72, 75, 76,
                     77, 78, 83, 90, 93, 94, 96, 104, 105, 106, 115, 131, 132, 140, 141, 142, 143, 147, 148, 149, 150, 157, 171, 175}) do
  NOT_STURDY[id] = true
end
function def.sturdy(id) return id == nil or id < 0 or not NOT_STURDY[id & 0xfff] end
local function dir_of(s) return s // 5 + 1 end
local function thick_of(s) return s % 5 + 1 end
-- can the block with its tip pointing `d` (1 up, 2 down) stay here: support behind the tip (below for up, above for down)
local function survives(cell, d)
  local behind = cell(0, d == 1 and -1 or 1, 0)
  if behind == "solid" then return true end
  return type(behind) == "number" and dir_of(behind) == d
end
function def.tip_direction(cell, preferred)   -- the preferred direction if it can stay, else the other, else none (calculateTipDirection)
  preferred = preferred or 1
  local other = preferred == 1 and 2 or 1
  if survives(cell, preferred) then return preferred end
  if survives(cell, other) then return other end
  return nil
end
-- calculateDripstoneThickness
function def.thickness(cell, d, merging)
  local step = d == 1 and 1 or -1
  local ahead = cell(0, step, 0)
  if type(ahead) == "number" and dir_of(ahead) ~= d then   -- a dripstone pointing back at it
    return (merging or thick_of(ahead) == 2) and 2 or 1
  end
  if not (type(ahead) == "number" and dir_of(ahead) == d) then return 1 end
  local ta = thick_of(ahead)
  if ta == 1 or ta == 2 then return 3 end
  local behind = cell(0, -step, 0)
  return (type(behind) == "number" and dir_of(behind) == d) and 4 or 5
end
function def.next_state(cell, merging, preferred)   -- the state it should have here, or nil to break
  local d = def.tip_direction(cell, preferred)
  if not d then return nil end
  return state(d, def.thickness(cell, d, merging ~= false))
end

-- ---- growth (pure on a function get(dx, dy, dz) -> "air" | "water_source" | "water" | "lava" | "dripstone_block" | "solid" | "plant" | a state number)
local GROW_CHANCE = 0.011377778
local function pointed(c, d) return type(c) == "number" and (d == nil or dir_of(c) == d) end
local function fluid(c) return c == "water_source" or c == "water" or c == "lava" end
local function unmerged_tip(c, d) return pointed(c, d) and thick_of(c) == 1 end
local function can_tip_grow(get, dx, dy, dz, d)   -- canTipGrow: the space ahead of the tip is free or an opposite tip
  local ahead = get(dx, dy + (d == 1 and 1 or -1), dz)
  if fluid(ahead) then return false end
  if ahead == "air" then return true end
  return unmerged_tip(ahead, d == 1 and 2 or 1)
end
-- Returns the list of {dx, dy, dz, state} to set, or nil: `start` is the stalactite at (0,0,0) that got the random tick.
function def.plan_growth(get, roll_a, roll_b)
  if roll_a >= GROW_CHANCE then return nil end
  local here = get(0, 0, 0)
  if not (pointed(here, 2) and get(0, 1, 0) == "dripstone_block" and get(0, 2, 0) == "water_source") then return nil end
  -- findTip downwards through pieces of the same direction, at most 7
  local ty
  for i = 0, 7 do
    local c = get(0, -i, 0)
    if not pointed(c, 2) then return nil end
    if thick_of(c) == 1 then ty = -i break end
    if thick_of(c) == 2 then return nil end
  end
  if not ty or not can_tip_grow(get, 0, ty, 0, 2) then return nil end
  if roll_b < 0.5 then   -- grow the stalactite one down
    return {{0, ty - 1, 0, state(2, 1)}}
  end
  for i = 1, 10 do   -- growStalagmiteBelow
    local y = ty - i
    local c = get(0, y, 0)
    if fluid(c) then return nil end
    if unmerged_tip(c, 1) and can_tip_grow(get, 0, y, 0, 1) then return {{0, y + 1, 0, state(1, 1)}} end
    local support = get(0, y - 1, 0)
    if (support == "solid" or pointed(support, 1)) and (c == "air" or c == "plant") and not fluid(get(0, y - 1, 0)) then return {{0, y, 0, state(1, 1)}} end
    if not (c == "air" or c == "plant") then return nil end
  end
  return nil
end

-- maybeTransferFluid / findFillableCauldronBelowStalactiteTip (water): the stalactite start under its root block with water above the root drips
-- with chance 0.17578125 per random tick; the tip is found within 11 pieces, the first non-air block below it within 11 blocks that is a cauldron
-- with room gets one more level. Returns {dy, new data} relative to (0,0,0) = the start piece, or nil.
local DRIP_CHANCE = 0.17578125
function def.plan_drip(get, roll)
  if roll >= DRIP_CHANCE or not pointed(get(0, 0, 0), 2) then return nil end
  local ry
  for i = 1, 12 do   -- the root: the first block above that is not a stalactite piece
    if not pointed(get(0, i, 0), 2) then ry = i break end
  end
  local above = ry and get(0, ry + 1, 0)
  if above ~= "water_source" and above ~= "water" and above ~= "mud" then return nil end   -- mud above the root counts as water (getFluidAboveStalactite)
  local ty
  for i = 0, 11 do
    local c = get(0, -i, 0)
    if not pointed(c, 2) then return nil end
    if thick_of(c) <= 2 then ty = -i break end
  end
  if not ty then return nil end
  if above == "mud" then return {"clay", ry + 1} end   -- water dripping through mud turns it into clay (maybeTransferFluid) instead of filling a cauldron
  for j = 1, 11 do
    local c = get(0, ty - j, 0)
    if c ~= "air" then
      local n = type(c) == "string" and c:match("^cauldron(%d)$")
      if n and tonumber(n) < 3 then return {ty - j, tonumber(n) + 1} end
      return nil
    end
  end
  return nil
end

function def.behaviour(ctx)
  local function cell_at(e)
    return function(dx, dy, dz)
      local x, y, z = e.x + dx, e.y + dy, e.z + dz
      if y < 0 or y > 255 then return nil end
      local st = lce.block_state(e.level, x, y, z)
      if st then
        if st.key == K then return st.variant end
        return "solid"
      end
      local id = lce.get_block(e.level, x, y, z)
      if id and id > 0 and def.sturdy(id) then return "solid" end
      return nil
    end
  end
  -- A piece that lost its support: a stalactite falls (PointedDripstoneBlock.spawnFallingStalactite: every piece down to the tip becomes a
  -- falling block, the tip hurts 1 per block of the stalactite's length, at least 6, up to 40); a stalagmite breaks. Without the world service
  -- (or when it refuses) the piece breaks and drops itself.
  local function break_piece(e)
    lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
    lce.drop_item(e.level, e.x, e.y, e.z, K, 1)
  end
  local function release(e, st)
    if dir_of(st.variant) ~= 2 or not (lce.container and lce.container.spawn_falling_block) then return break_piece(e) end
    local pieces = {}
    for dy = 0, -40, -1 do
      local p = lce.block_state(e.level, e.x, e.y + dy, e.z)
      if not p or p.key ~= K or dir_of(p.variant) ~= 2 then break end
      pieces[#pieces + 1] = {y = e.y + dy, tip = thick_of(p.variant) <= 2}
      if thick_of(p.variant) <= 2 then break end
    end
    for i = #pieces, 1, -1 do   -- the tip first: its removal does not disturb the pieces above (they fall in this loop)
      local pc = pieces[i]
      local hurt = pc.tip and math.min(40000, math.max(1 + e.y - pc.y, 6) * 1000) or 0
      local rc = lce.container.spawn_falling_block(e.x, pc.y, e.z, hurt)
      if rc ~= 0 then break_piece({level = e.level, x = e.x, y = pc.y, z = e.z}) end
    end
  end
  local function update(e, placed)
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= K then return end
    local sneaking, preferred = false, dir_of(st.variant)   -- a neighbour change keeps the tip direction if it still holds
    if placed and e.player then
      local ps = lce.player and lce.player.state(e.player)
      sneaking = ps and ps.sneaking or false
      -- Java: getNearestLookingVerticalDirection().getOpposite(): looking down (pitch > 0) -> tip up, looking up -> tip down
      if ps and ps.pitch then preferred = ps.pitch > 0 and 1 or 2 end
    end
    local nxt = def.next_state(cell_at(e), not sneaking, preferred)   -- Java: sneaking while placing does not merge tips
    if not placed and not survives(cell_at(e), dir_of(st.variant)) then nxt = nil end   -- a neighbour change never turns the tip around (updateShape)
    if nxt == nil then
      release(e, st)
    elseif nxt ~= st.variant then
      lce.set_block(e.level, e.x, e.y, e.z, K, nxt)
    end
  end
  ctx.on("BlockTick", function(e)   -- random tick: a stalactite start grows
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= K then return end
    -- a piece with nothing holding it (a fallen stalactite that landed, or a missed update): a stalagmite breaks; a stalactite over open
    -- air falls, one resting on something is broken (Java drops a landed stalactite as its item)
    if not survives(cell_at(e), dir_of(st.variant)) then
      if dir_of(st.variant) == 2 and cell_at(e)(0, -1, 0) == nil then release(e, st) else break_piece(e) end
      return
    end
    if dir_of(st.variant) ~= 2 then return end
    local function get(dx, dy, dz)
      local x, y, z = e.x + dx, e.y + dy, e.z + dz
      if y < 0 or y > 255 then return "solid" end
      local s2 = lce.block_state(e.level, x, y, z)
      if s2 then return s2.key == K and s2.variant or s2.key == "backport:mud" and "mud" or s2.key == "backport:dripstone_block" and "dripstone_block" or "solid" end
      local v = lce.get_block(e.level, x, y, z)
      local id = v and v & 0xfff or 0
      if id == 0 then return "air" end
      if id == 118 then return "cauldron" .. math.min(3, v >> 12) end
      if id == 8 or id == 9 then return (v >> 12) == 0 and "water_source" or "water" end
      if id == 10 or id == 11 then return "lava" end
      return def.sturdy(id) and "solid" or "plant"
    end
    local drip = def.plan_drip(get, math.random())   -- water dripping from the tip fills a cauldron below
    if drip and drip[1] == "clay" then
      lce.set_block(e.level, e.x, e.y + drip[2], e.z, "minecraft:clay", 0)
    elseif drip then
      lce.set_block(e.level, e.x, e.y + drip[1], e.z, "minecraft:cauldron", drip[2])
      if lce.container and lce.container.level_event then lce.container.level_event(1505, e.x, e.y + drip[1], e.z, 0) end
    end
    local plan = def.plan_growth(get, math.random(), math.random())
    if not plan then return end
    for _, c in ipairs(plan) do lce.set_block(e.level, e.x + c[1], e.y + c[2], e.z + c[3], K, c[4]) end
    -- the pieces around the new tip re-thicken (Java: updateShape runs down the stack); walk the column both ways
    for dy = -12, 12 do
      local x, y, z = e.x, e.y + dy, e.z
      local s2 = lce.block_state(e.level, x, y, z)
      if s2 and s2.key == K then
        local ee = {level = e.level, x = x, y = y, z = z}
        update(ee)
      end
    end
  end)
  ctx.on("BlockPlace", function(e) if ctx.live() then update(e, true) end end)
  ctx.on("BlockNeighbor", function(e) if ctx.live() then update(e) end end)
end

return def
