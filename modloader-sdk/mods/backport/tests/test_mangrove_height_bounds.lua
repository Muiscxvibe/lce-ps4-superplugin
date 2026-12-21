-- Mangrove TreeFeature writes obey stock and tall-world Y ranges and roll back atomically.
-- The client/server y_ok contract is inclusive for stock 0..255, and uses min <= y < top
-- for an enabled tall world (-64..320, therefore highest valid Y 319).
package.path = "scripts/?.lua;" .. package.path

local Trees = require("lib.trees")
local Data = require("lib.tree_data")
local sample = Trees.decode(Data.mangrove.samples[1], Data.mangrove.palette)
local root
for _, c in ipairs(sample) do
  if c[4][1] == "backport:mangrove_roots" and c[1] < 0 then root = c; break end
end
assert(root, "mangrove Java sample includes waterloggable roots")
assert(math.floor((-16 + root[1]) / 16) == -2,
  "selected root crosses the negative x=-16 chunk boundary")

local states, fluids, writes, ids, next_id = {}, {}, {}, { ["minecraft:air"] = 0, ["minecraft:dirt"] = 3 }, 1300
local range, fail_after_root, root_written
local function p(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function valid_y(y)
  -- Mirrors integration/r72_world_bind195.cpp y_ok(): stock 0..255 always works;
  -- tall worlds then accept their configured half-open [min_y, top) range.
  if y >= 0 and y <= 255 then return true end
  return range and y >= range[1] and y < range[2]
end
local function put(x, y, z, key, data)
  states[p(x, y, z)] = {key = key, data = data or 0, id = resolve(key)}
end
local function current(x, y, z)
  if not valid_y(y) then return -1 end
  local st = states[p(x, y, z)]
  return st and (st.id | ((st.data or 0) << 12)) or 0
end
_G.lce = {
  resolve_block = resolve,
  get_block = function(_, x, y, z) return current(x, y, z) end,
  block_state = function(_, x, y, z)
    if not valid_y(y) then return nil end
    return states[p(x, y, z)]
  end,
  set_block = function(_, x, y, z, key, data)
    writes[#writes + 1] = {x, y, z, key}
    if not valid_y(y) then return 1 end
    local pos = p(x, y, z)
    if key == "minecraft:air" then states[pos] = nil else put(x, y, z, key, data) end
    local is_waterloggable = key == "backport:mangrove_roots" or key:find("mangrove_propagule", 1, true)
    if not is_waterloggable then fluids[pos] = 0 end
    if key == "backport:mangrove_roots" then root_written = true end
    if fail_after_root and root_written and #writes > fail_after_root then return 1 end
    return 0
  end,
  world = {
    get_fluid = function(x, y, z) return fluids[p(x, y, z)] or 0 end,
    set_fluid = function(x, y, z, key, data)
      local id = ({["minecraft:flowing_water"] = 8, ["minecraft:water"] = 9,
        ["minecraft:flowing_lava"] = 10, ["minecraft:lava"] = 11})[key]
      if not id then return 1 end
      fluids[p(x, y, z)] = id | ((data or 0) << 12)
      return 0
    end,
  },
}

local function reset(y, fluid_api)
  states, fluids, writes, root_written = {}, {}, {}, false
  fail_after_root = nil
  put(-16, y - 1, -16, "minecraft:dirt")
  put(-16, y, -16, "backport:mangrove_propagule_stage1")
  fluids[p(-16, y, -16)] = 9
  fluids[p(-16 + root[1], y + root[2], -16 + root[3])] = 9
  if not fluid_api then lce.world.get_fluid, lce.world.set_fluid = nil, nil end
end

local function grow(x, y, z)
  return Trees.grow_named("level", x, y, z, "mangrove", function(n) return 1 end,
    {{x, z, "backport:mangrove_propagule_stage1"}})
end

-- Stock top row is Y=255. The Java sample reaches exactly there and may grow.
range = nil
reset(243, true) -- sample 1 max delta is 12
assert(grow(-16, 243, -16), "stock world accepts a tree whose topmost cell is Y=255")
local top_root = p(-16 + root[1], 243 + root[2], -16 + root[3])
assert(states[top_root] and states[top_root].key == "backport:mangrove_roots" and fluids[top_root] == 9,
  "waterlogged roots remain waterlogged while growth reaches the stock top row")

-- The next origin would place a feature cell at Y=256, which is unreadable in stock worlds.
reset(244, true)
local stock_origin = p(-16, 244, -16)
assert(not grow(-16, 244, -16), "stock world rejects writes above Y=255")
assert(#writes == 0 and states[stock_origin].key == "backport:mangrove_propagule_stage1",
  "stock height rejection performs no writes and preserves the propagule")

-- Tall mode is [min_y, top), so 319 is valid but 320 is not.
range = {-64, 320}
reset(307, true)
assert(grow(-16, 307, -16), "configured tall world accepts sample output at Y=319")
reset(308, true)
local tall_origin = p(-16, 308, -16)
assert(not grow(-16, 308, -16), "configured tall world rejects sample output at Y=320")
assert(#writes == 0 and states[tall_origin].key == "backport:mangrove_propagule_stage1",
  "tall height rejection performs no writes and preserves the propagule")

-- Use the negative chunk seam and make a setter fail after writing a root, with no fluid APIs.
-- Block rollback must still complete safely; exact fluid restoration is unsupported in this runtime.
range = {-64, 320}
reset(70, false)
local old_fluid_get, old_fluid_set = lce.world.get_fluid, lce.world.set_fluid
fail_after_root = 1
assert(not grow(-16, 70, -16), "failed mangrove write across the negative seam reports failure")
assert(states[p(-16, 70, -16)].key == "backport:mangrove_propagule_stage1",
  "failed transaction restores the waterlogged propagule block without fluid APIs")
assert(states[p(-16 + root[1], 70 + root[2], -16 + root[3])] == nil,
  "failed transaction removes its partially written root across the negative seam")
for _, w in ipairs(writes) do
  local st = states[p(w[1], w[2], w[3])]
  if w[4] == "backport:mangrove_roots" then
    assert(not st or st.key ~= w[4], "failed transaction removes its partially placed root")
  end
end
lce.world.get_fluid, lce.world.set_fluid = old_fluid_get, old_fluid_set

print("mangrove height bounds: passed")
