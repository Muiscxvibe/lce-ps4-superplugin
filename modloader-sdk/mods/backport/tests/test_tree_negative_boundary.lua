-- Negative chunk-edge growth and Java bone-meal behavior on real baked tree samples.
package.path = "scripts/?.lua;" .. package.path

local states, ids, unloaded, writes = {}, { ["minecraft:air"] = 0, ["minecraft:dirt"] = 3, ["minecraft:stone"] = 1 }, {}, {}
local next_id, consumes, bonemeal_roll = 900, 0, 0.44
local function p(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function put(x, y, z, key, data)
  states[p(x, y, z)] = {key = key, id = resolve(key), data = data or 0}
end
local function reset()
  states, unloaded, writes, consumes = {}, {}, {}, 0
end
_G.lce = {
  resolve_block = resolve,
  resolve_item = function(key) return key == "minecraft:dye" and 50 or 0 end,
  get_block = function(_, x, y, z)
    local k = p(x, y, z)
    if unloaded[k] then return -1 end
    local s = states[k]
    return s and (s.id | (s.data << 12)) or 0
  end,
  block_state = function(_, x, y, z)
    if unloaded[p(x, y, z)] then return nil end
    return states[p(x, y, z)]
  end,
  set_block = function(_, x, y, z, key, data)
    writes[#writes + 1] = {p(x, y, z), key}
    if key == "minecraft:air" then states[p(x, y, z)] = nil else put(x, y, z, key, data) end
    return 0
  end,
  drop_item = function() end,
  consume_held_item = function() consumes = consumes + 1 end,
  player = {
    state = function() return {gamemode = 0, selected_slot = 0} end,
    get_slot = function() return {item_id = 50, aux = 15} end,
  },
  world = {light_at = function() return {combined = 0} end},
}
local old_random = math.random
math.random = function(n) if n then return 1 end return bonemeal_roll end

local Trees, Data = require("lib.trees"), require("lib.tree_data")
local function sample(name) return Trees.decode(Data[name].samples[1], Data[name].palette) end
local function crossing_leaf(name)
  for _, c in ipairs(sample(name)) do
    if c[4][3] == "leaf" and math.floor((-16 + c[1]) / 16) ~= math.floor(-16 / 16) then return c end
  end
  error(name .. " Java sample must cross the negative chunk edge")
end
local function bind(def)
  local events = {}
  def.behaviour({on = function(k, fn) events[k] = fn end, live = function() return true end})
  return events
end
local cherry = require("updates.trails_tales.cherry_sapling")
local pale = require("updates.garden_awakens.pale_oak_sapling")
local cases = {
  {name = "cherry", def = cherry, sample = crossing_leaf("cherry"), sapling = "backport:cherry_sapling",
    stage = "backport:cherry_sapling_stage1", logs = "backport:cherry_log", trigger = {-16, -16}, mega = false},
  {name = "pale_oak", def = pale, sample = crossing_leaf("pale_oak"), sapling = "backport:pale_oak_sapling",
    stage = "backport:pale_oak_sapling_stage1", logs = "backport:pale_oak_log", trigger = {-15, -15}, mega = true},
}

for _, c in ipairs(cases) do
  local events = bind(c.def)
  local x, y, z = -16, 70, -16
  local function plant()
    if c.mega then
      for _, q in ipairs({{x, z, c.sapling}, {x + 1, z, c.sapling}, {x, z + 1, c.sapling}, {x + 1, z + 1, c.stage}}) do
        put(q[1], y - 1, q[2], "minecraft:dirt")
        put(q[1], y, q[2], q[3])
      end
    else
      put(x, y - 1, z, "minecraft:dirt")
      put(x, y, z, c.stage)
    end
  end
  local function use() return events.BlockUse({level = "level", x = c.trigger[1], y = y, z = c.trigger[2], player = "p"}) end
  local function saplings_unchanged()
    if not c.mega then return states[p(x, y, z)] and states[p(x, y, z)].key == c.stage end
    for _, q in ipairs({{x, z, c.sapling}, {x + 1, z, c.sapling}, {x, z + 1, c.sapling}, {x + 1, z + 1, c.stage}}) do
      local st = states[p(q[1], y, q[2])]
      if not st or st.key ~= q[3] then return false end
    end
    return true
  end

  reset(); plant()
  local crossing = p(x + c.sample[1], y + c.sample[2], z + c.sample[3])
  unloaded[crossing] = true
  assert(use() == true, c.name .. " bone meal is accepted at low light")
  assert(#writes == 0 and saplings_unchanged(), c.name .. " preserves its sapling(s) with an unreadable negative-edge cell")
  assert(consumes == 1, c.name .. " consumes the accepted bone-meal use once")

  unloaded[crossing] = nil
  writes, bonemeal_roll = {}, 0.44
  assert(use() == true, c.name .. " retries when the negative chunk loads")
  assert(#writes > 0, c.name .. " places its sampled tree across the negative chunk edge")
  assert(states[p(x, y, z)] and states[p(x, y, z)].key == c.logs,
    c.name .. " replaces the owned stage-1 sapling with its tree trunk")
  assert(consumes == 2, c.name .. " consumes the successful retry once")
end

math.random = old_random
print("negative tree boundary: passed")
