-- Mangrove growth keeps water in mangrove roots across chunk seams and restores it on transaction rollback/reopen.
package.path = "scripts/?.lua;" .. package.path

local blocks, states, fluids, unloaded, writes = {}, {}, {}, {}, {}
local ids, next_id = { ["minecraft:air"] = 0, ["minecraft:dirt"] = 3 }, 1200
local fail_at, write_count
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function put(x, y, z, key, data)
  local p = pos(x, y, z)
  data = data or 0
  states[p], blocks[p] = {key = key, data = data}, resolve(key) | (data << 12)
end
local function wet_block(key)
  return key == "backport:mangrove_roots" or key == "backport:mangrove_propagule" or key == "backport:mangrove_propagule_stage1"
end
_G.lce = {
  resolve_block = resolve,
  resolve_item = function(key) return key == "minecraft:dye" and 50 or 0 end,
  get_block = function(_, x, y, z)
    local p = pos(x, y, z)
    if unloaded[p] then return -1 end
    return blocks[p] or 0
  end,
  block_state = function(_, x, y, z)
    if unloaded[pos(x, y, z)] then return nil end
    local st = states[pos(x, y, z)]
    return st and {key = st.key, data = st.data, id = resolve(st.key)} or nil
  end,
  set_block = function(_, x, y, z, key, data)
    write_count = write_count + 1
    writes[#writes + 1] = {pos(x, y, z), key}
    if fail_at == write_count then fail_at = nil; return 1 end
    local p, old_fluid = pos(x, y, z), fluids[pos(x, y, z)] or 0
    if key == "minecraft:air" then states[p], blocks[p] = nil, nil else put(x, y, z, key, data) end
    fluids[p] = wet_block(key) and old_fluid or 0
    return 0
  end,
  drop_item = function() end,
  consume_held_item = function() end,
  player = {
    state = function() return {gamemode = 0, selected_slot = 0} end,
    get_slot = function() return {item_id = 50, aux = 15} end,
  },
  world = {
    light_at = function() return {combined = 0} end,
    get_fluid = function(x, y, z) return fluids[pos(x, y, z)] or 0 end,
    set_fluid = function(x, y, z, key, data)
      local id = ({["minecraft:flowing_water"] = 8, ["minecraft:water"] = 9,
                   ["minecraft:flowing_lava"] = 10, ["minecraft:lava"] = 11})[key]
      if not id then return 1 end
      fluids[pos(x, y, z)] = id | ((data or 0) << 12)
      return 0
    end,
  },
}

local Data, Trees = require("lib.tree_data"), require("lib.trees")
local sample = Trees.decode(Data.mangrove.samples[1], Data.mangrove.palette)
local root_cell, log_cell
for _, c in ipairs(sample) do
  if c[4][1] == "backport:mangrove_roots" and c[1] > 0 and not root_cell then root_cell = c end
  if c[4][1] == "backport:mangrove_log" and c[1] > 0 and not log_cell then log_cell = c end
end
assert(root_cell and log_cell, "Java mangrove sample has roots and trunk logs across the east seam")

local function bind()
  for _, name in ipairs({"lib.trees", "lib.plants", "lib.sapling", "updates.wild.mangrove_propagule"}) do package.loaded[name] = nil end
  local def = require("updates.wild.mangrove_propagule")
  local events = {}
  def.behaviour({on = function(k, fn) events[k] = fn end, live = function() return true end})
  return events
end
local function use(events) return events.BlockUse({level = "level", x = 15, y = 70, z = -16, player = "p"}) end
local function reset_world()
  blocks, states, fluids, unloaded, writes, write_count, fail_at = {}, {}, {}, {}, {}, 0, nil
  put(15, 69, -16, "minecraft:dirt")
  put(15, 70, -16, "backport:mangrove_propagule_stage1")
  fluids[pos(15, 70, -16)] = 9
  fluids[pos(15 + root_cell[1], 70 + root_cell[2], -16 + root_cell[3])] = 9
  fluids[pos(15 + log_cell[1], 70 + log_cell[2], -16 + log_cell[3])] = 9
end

local old_random = math.random
math.random = function(n) if n then return 1 end return 0.2 end
reset_world()
local events = bind()
local log_write_index = 0
for _, c in ipairs(sample) do
  if c[4][3] == "solid" then
    log_write_index = log_write_index + 1
    if c == log_cell then break end
  end
end
fail_at = log_write_index + 1 -- let the water-filled trunk cell write, then refuse the next solid cell
assert(use(events) == true, "bone meal attempts the waterlogged propagule at low light")
assert(states[pos(15, 70, -16)].key == "backport:mangrove_propagule_stage1" and fluids[pos(15, 70, -16)] == 9,
  "failed tree transaction restores the waterlogged propagule block and source")
assert(states[pos(15 + log_cell[1], 70 + log_cell[2], -16 + log_cell[3])] == nil,
  "failed transaction removes its partial mangrove log")
assert(fluids[pos(15 + log_cell[1], 70 + log_cell[2], -16 + log_cell[3])] == 9,
  "failed transaction restores water displaced by a partial log write")
assert(fluids[pos(15 + root_cell[1], 70 + root_cell[2], -16 + root_cell[3])] == 9,
  "failed transaction retains source water in the mangrove root cell")

-- Simulate a script reload/save boundary, then allow the exact same tree to finish across x=15/16.
events = bind()
fail_at, write_count, writes = nil, 0, {}
assert(use(events) == true, "reloaded mangrove growth succeeds after the seam is readable")
assert(states[pos(15 + root_cell[1], 70 + root_cell[2], -16 + root_cell[3])].key == "backport:mangrove_roots",
  "the Java mangrove root is placed across the chunk seam")
assert(fluids[pos(15 + root_cell[1], 70 + root_cell[2], -16 + root_cell[3])] == 9,
  "water remains stored in the waterloggable mangrove root after reload")
local origin = states[pos(15, 70, -16)]
assert(not origin or origin.key ~= "backport:mangrove_propagule_stage1",
  "the successful tree transaction consumes its planted propagule")

math.random = old_random
print("mangrove tree fluid: passed")
