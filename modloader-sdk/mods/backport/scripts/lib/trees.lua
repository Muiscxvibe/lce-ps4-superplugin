-- Sapling growth: a plain trunk with a stacked leaf canopy, laid out by set_block. APPROXIMATION: Java grows its trees
-- with the TreeFeature placers (cherry branches, pale oak 2x2 trunks, poplar's own shape); Backport grows a single-trunk tree
-- of the same wood and leaves, 4-9 blocks tall, that needs the same room above the sapling.
--   T.plan(spec, rand)           -> cells {{dx, dy, dz, "log" | "leaves"}, ...} (pure)
--   T.grow(level, x, y, z, spec) -> true when the tree was placed
-- spec = {log = key, leaves = key, base = n, extra = n, canopy = {{dy_from_top, radius}, ...}}
local T = {}

-- Oak-like: radius 2 for the two layers under the top, 1 for the two above (corners of the wide layers are cut half the time).
T.OAK = {{-3, 2}, {-2, 2}, {-1, 1}, {0, 1}}

function T.plan(spec, rand)
  rand = rand or math.random
  local height = spec.base + (spec.extra > 0 and rand(0, spec.extra) or 0)
  local cells = {}
  for dy = 0, height - 1 do cells[#cells + 1] = {0, dy, 0, "log"} end
  local top = height - 1
  for _, layer in ipairs(spec.canopy or T.OAK) do
    local dy, r = top + layer[1], layer[2]
    for dx = -r, r do
      for dz = -r, r do
        local corner = math.abs(dx) == r and math.abs(dz) == r
        local keep = not corner or (r >= 2 and rand() < 0.5)
        if keep and (dx ~= 0 or dz ~= 0 or dy > top) then cells[#cells + 1] = {dx, dy, dz, "leaves"} end
      end
    end
  end
  cells[#cells + 1] = {0, top + 1, 0, "leaves"}
  return cells, height
end

local function id_at(level, x, y, z)
  local v = lce.get_block(level, x, y, z)
  if not v or v < 0 then return nil end
  return v & 0xfff
end
local state_before, apply_ops, fluid_before

function T.grow(level, x, y, z, spec, rand)
  local cells = T.plan(spec, rand)
  local leaf_id = lce.resolve_block(spec.leaves)
  local observed, packed = {}, {}
  for idx, c in ipairs(cells) do
    local raw = lce.get_block(level, x + c[1], y + c[2], z + c[3])
    if not raw or raw < 0 then return false end -- do not grow into or across an unreadable chunk
    packed[idx], observed[idx] = raw, raw & 0xfff
  end
  local ops = {}
  for idx, c in ipairs(cells) do   -- room: the trunk needs air (or the sapling itself), the canopy air or leaves
    local id = observed[idx]
    if id ~= 0 and not (c[4] == "leaves" and id == leaf_id) and not (c[1] == 0 and c[2] == 0 and c[3] == 0) then
      if c[4] == "log" then return false end
    end
  end
  for idx, c in ipairs(cells) do
    local id, key = observed[idx]
    if c[4] == "log" then key = spec.log
    elseif id == 0 then key = spec.leaves end
    if key then
      local cx, cy, cz = x + c[1], y + c[2], z + c[3]
      local before = state_before(level, cx, cy, cz, packed[idx])
      if not before then return false end
      ops[#ops + 1] = {cx, cy, cz, key, 0, before[1], before[2], packed[idx], fluid_before(cx, cy, cz)}
    end
  end
  return apply_ops(level, ops)
end

-- Baked Java trees (lib/tree_data.lua): samples of the real TreeFeature output (cherry branching, mangrove roots, azalea, poplar, the pale
-- oak 2x2), so a sapling grows a tree Java itself could have grown. Leaves are placed without Java's `distance` / `persistent`
-- (Backport leaves never decay); decorators that need blocks 1.95 lacks (shelf mushrooms, creaking hearts) are left out.
local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DEC
local function decoder()
  if not DEC then
    DEC = {}
    for i = 1, #ALPHA do DEC[ALPHA:byte(i)] = i - 1 end
  end
  return DEC
end
-- A sample -> {{dx, dy, dz, palette entry}, ...}
function T.decode(sample, palette)
  local d, cells = decoder(), {}
  for i = 1, #sample, 4 do
    local b1, b2, b3, b4 = sample:byte(i, i + 3)
    local v = (d[b1] << 18) | (d[b2] << 12) | (d[b3] << 6) | d[b4]
    cells[#cells + 1] = {((v >> 18) & 63) - 32, ((v >> 12) & 63) - 16, ((v >> 6) & 63) - 32, palette[(v & 63) + 1]}
  end
  return cells
end

-- Stock block ids a tree may grow through: air, saplings, leaves, tall grass, dead bush, flowers, vines.
local SOFT = {[0] = true, [6] = true, [18] = true, [31] = true, [32] = true, [37] = true, [38] = true, [106] = true, [161] = true}
-- Java's root / dirt providers change natural soil; they must not turn a player's stone floor into dirt.
local SOIL = {[2] = true, [3] = true, [110] = true}
local soil_resolved = false
local function is_soil(id)
  if not soil_resolved then
    soil_resolved = true
    for _, key in ipairs({"backport:mud", "backport:rooted_dirt"}) do
      local resolved = lce.resolve_block(key)
      if resolved and resolved > 0 then SOIL[resolved] = true end
    end
  end
  return SOIL[id] == true
end

local STOCK_STATE = {[0] = "minecraft:air", [2] = "minecraft:grass", [3] = "minecraft:dirt", [110] = "minecraft:mycelium"}
state_before = function(level, x, y, z, raw)
  local st = lce.block_state(level, x, y, z)
  if st and st.key then return {st.key, st.data or 0} end
  local id = raw & 0xfff
  local key = STOCK_STATE[id]
  if key then return {key, raw >> 12} end
  return nil
end
local function is_state(level, x, y, z, key, data)
  local raw = lce.get_block(level, x, y, z)
  if not raw or raw < 0 then return false end -- do not issue rollback writes into an unloaded chunk
  local id = lce.resolve_block(key)
  if id == nil or (raw & 0xfff) ~= id then return false end
  local st = lce.block_state(level, x, y, z)
  if st and st.key then return st.key == key and (st.data or 0) == data end
  return (raw >> 12) == data
end
local function is_tree_state(level, op) return is_state(level, op[1], op[2], op[3], op[4], op[5]) end
local FLUID_KEYS = {[8] = "minecraft:flowing_water", [9] = "minecraft:water",
                    [10] = "minecraft:flowing_lava", [11] = "minecraft:lava"}
fluid_before = function(x, y, z)
  local world = lce.world
  if not world or type(world.get_fluid) ~= "function" then return nil end
  local ok, state = pcall(world.get_fluid, x, y, z)
  if ok and type(state) == "number" and state >= 0 then return state end
end
local function restore_fluid(op)
  local previous, world = op[9], lce.world
  if not op[10] or not previous or previous == 0 or not world or type(world.get_fluid) ~= "function"
      or type(world.set_fluid) ~= "function" then return end
  local ok, current = pcall(world.get_fluid, op[1], op[2], op[3])
  -- Restore only an emptied layer. A non-empty fluid may have been changed by a
  -- player or flowed in after our block write, so leave that newer state alone.
  if not ok or type(current) ~= "number" or current == previous or current ~= 0 then return end
  local id, data = previous & 0xfff, previous >> 12
  local key = FLUID_KEYS[id]
  if key then pcall(world.set_fluid, op[1], op[2], op[3], key, data) end
end
apply_ops = function(level, ops)
  local applied = {}
  local function rollback(op)
    for _ = 1, 2 do
      if is_state(level, op[1], op[2], op[3], op[6], op[7]) then restore_fluid(op); return true end
      if not is_tree_state(level, op) then return false end -- preserve any intervening state
      local current_fluid = fluid_before(op[1], op[2], op[3])
      lce.set_block(level, op[1], op[2], op[3], op[6], op[7])
      local after_fluid = fluid_before(op[1], op[2], op[3])
      if current_fluid and current_fluid ~= 0 and current_fluid ~= op[9] then op[10] = false
      elseif current_fluid == op[9] and current_fluid ~= 0 and after_fluid == 0 then op[10] = true end
    end
    return is_state(level, op[1], op[2], op[3], op[6], op[7])
  end
  for _, op in ipairs(ops) do
    local current = lce.get_block(level, op[1], op[2], op[3])
    if not current or current < 0 or current ~= op[8] then
      for i = #applied, 1, -1 do rollback(applied[i]) end
      return false -- a chunk unloaded or another writer changed this cell after preflight
    end
    local status = lce.set_block(level, op[1], op[2], op[3], op[4], op[5])
    local after_fluid = fluid_before(op[1], op[2], op[3])
    if op[9] and op[9] ~= 0 and after_fluid == 0 then op[10] = true end
    if status ~= 0 or not is_tree_state(level, op) then
      -- A setter may refuse after mutating, claim success without writing, or
      -- disagree with the requested state. Undo only a cell still matching our
      -- exact write; retain any intervening or unexpected state.
      rollback(op)
      for i = #applied, 1, -1 do rollback(applied[i]) end
      return false
    end
    applied[#applied + 1] = op
  end
  return true
end

-- Grow the baked tree `name` with its origin at x, y, z; `own` lists {x, z} of the sapling cells it replaces (default the origin).
function T.grow_named(level, x, y, z, name, rand, own)
  local data = require("lib.tree_data")[name]
  if not data then return false end
  rand = rand or function(n) return math.random(n) end
  local cells = T.decode(data.samples[rand(#data.samples)], data.palette)
  local mine = {}
  for _, c in ipairs(own or {{x, z}}) do mine[c[1] .. "," .. c[2]] = true end
  local function soft(id) return id ~= nil and SOFT[id] end
  local observed, packed = {}, {}
  for idx, c in ipairs(cells) do   -- preflight the whole feature: never commit a tree whose canopy crosses an unloaded chunk
    local cx, cy, cz = x + c[1], y + c[2], z + c[3]
    local raw = lce.get_block(level, cx, cy, cz)
    if not raw or raw < 0 then return false end -- unloaded: wait; a partial canopy is not a successful Java growth
    packed[idx], observed[idx] = raw, raw & 0xfff
  end
  for idx, c in ipairs(cells) do   -- room: every trunk and root cell must be free (the sapling's own cells count as free)
    if c[4][3] == "solid" then
      local cx, cy, cz = x + c[1], y + c[2], z + c[3]
      local id = observed[idx]
      if not soft(id) and not (cy == y and mine[cx .. "," .. cz]) then return false end
    end
  end
  local ops, written = {}, {}
  for _, kind in ipairs({"ground", "solid", "leaf"}) do
    for idx, c in ipairs(cells) do
      local e, id = c[4], observed[idx]
      local place = e[3] == kind
      if kind == "ground" then place = place and is_soil(id)
      elseif kind == "leaf" then place = place and ((soft(id) and id ~= 18) or id == 0) end
      if place then
        local cx, cy, cz = x + c[1], y + c[2], z + c[3]
        local before = state_before(level, cx, cy, cz, packed[idx])
        if not before then return false end -- without a restorable state we cannot safely begin a multi-block placement
        local key = e[1]
        if kind == "leaf" and key:find("^backport:[%w_]*_leaves$") then key = key .. "_natural" end
        ops[#ops + 1] = {cx, cy, cz, key, e[2], before[1], before[2], packed[idx], fluid_before(cx, cy, cz)}
        written[cx .. "," .. cy .. "," .. cz] = true
      end
    end
  end
  -- A mega-tree can leave an own sapling cell outside its sampled feature. Remove that sapling as
  -- part of the same transaction instead of clearing all four before feature preflight.
  for _, c in ipairs(own or {}) do
    local cx, cz = c[1], c[2]
    local p = cx .. "," .. y .. "," .. cz
    local raw = lce.get_block(level, cx, y, cz)
    local st = lce.block_state(level, cx, y, cz)
    if not raw or raw < 0 or (c[3] and (not st or st.key ~= c[3])) then return false end
    if not written[p] then
      local before = state_before(level, cx, y, cz, raw)
      if not before then return false end
      ops[#ops + 1] = {cx, y, cz, "minecraft:air", 0, before[1], before[2], raw, fluid_before(cx, y, cz)}
    end
  end
  return apply_ops(level, ops)
end

return T
