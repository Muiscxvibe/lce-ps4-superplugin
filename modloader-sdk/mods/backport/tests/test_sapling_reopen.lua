-- Save/reopen keeps sapling stages and pale oak's 2x2 ownership in block state alone.
package.path = "scripts/?.lua;" .. package.path

local blocks, states, datas, unloaded, writes, drops = {}, {}, {}, {}, {}, {}
local ids, next_id = { ["minecraft:air"] = 0, ["minecraft:stone"] = 1, ["minecraft:dirt"] = 3 }, 300
local function p(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function put(x, y, z, key, data)
  local k = p(x, y, z)
  data = data or 0
  states[k], datas[k], blocks[k] = key, data, resolve(key) | (data << 12)
end
_G.lce = {
  resolve_block = resolve,
  get_block = function(_, x, y, z)
    local k = p(x, y, z)
    if unloaded[k] then return -1 end
    return blocks[k] or 0
  end,
  block_state = function(_, x, y, z)
    local k = p(x, y, z)
    if unloaded[k] then return nil end
    local key = states[k]
    return key and {key = key, data = datas[k] or 0} or nil
  end,
  set_block = function(_, x, y, z, key, data)
    writes[#writes + 1] = {p(x, y, z), key, data or 0}
    put(x, y, z, key, data)
    return 0
  end,
  drop_item = function(_, x, y, z, key, n) drops[#drops + 1] = {p(x, y, z), key, n} end,
  world = {light_at = function() return {combined = 15} end},
}
local old_random = math.random
math.random = function(n) if n then return 1 end return 0 end

local function reload_sapling_module(name)
  for _, module in ipairs({"lib.sapling", "lib.plants", "lib.trees", name}) do package.loaded[module] = nil end
  local def = require(name)
  local events = {}
  def.behaviour({on = function(key, fn) events[key] = fn end, live = function() return true end})
  return def, events
end
local function clear_writes() writes = {} end
local function cell_is(x, y, z, key) return states[p(x, y, z)] == key end
local function snapshot(cells)
  local out = {}
  for _, c in ipairs(cells) do
    local k = p(c[1], c[2], c[3])
    out[k] = {blocks[k] or 0, states[k]}
  end
  return out
end
local function same_snapshot(s)
  for k, v in pairs(s) do
    assert((blocks[k] or 0) == v[1] and (states[k] or "minecraft:air") == (v[2] or "minecraft:air"), "reopen state matches at " .. k)
  end
end

-- Cherry stage 0 advances to stage 1, then a fresh module/context grows that persisted stage-1 block.
local cherry_def, cherry_events = reload_sapling_module("updates.trails_tales.cherry_sapling")
put(15, 64, -16, "minecraft:dirt")
put(15, 65, -16, "backport:cherry_sapling")
cherry_events.BlockTick({level = "level", x = 15, y = 65, z = -16})
assert(cell_is(15, 65, -16, "backport:cherry_sapling_stage1"), "cherry stage 1 is persisted as its block key")
local cherry_sample = require("lib.tree_data").cherry
local cherry_cells = require("lib.trees").decode(cherry_sample.samples[1], cherry_sample.palette)
local crossing
for _, c in ipairs(cherry_cells) do if c[4][3] == "leaf" and 15 + c[1] >= 16 then crossing = c; break end end
assert(crossing, "cherry sample reaches across its chunk edge")
local cherry_boundary = p(15 + crossing[1], 65 + crossing[2], -16 + crossing[3])
unloaded[cherry_boundary] = true
clear_writes()
cherry_def, cherry_events = reload_sapling_module("updates.trails_tales.cherry_sapling")
cherry_events.BlockTick({level = "level", x = 15, y = 65, z = -16})
assert(#writes == 0 and cell_is(15, 65, -16, "backport:cherry_sapling_stage1"),
  "reopened cherry stage 1 waits without consuming or partially growing across an unloaded chunk")
unloaded[cherry_boundary] = nil
clear_writes()
cherry_def, cherry_events = reload_sapling_module("updates.trails_tales.cherry_sapling")
cherry_events.BlockTick({level = "level", x = 15, y = 65, z = -16})
assert(cell_is(15, 65, -16, "backport:cherry_log"), "reopened cherry sapling grows when the neighboring chunk is available")
local cherry_leaves = 0
for _, v in pairs(states) do if v == "backport:cherry_leaves_natural" then cherry_leaves = cherry_leaves + 1 end end
assert(cherry_leaves > 0, "reopened cherry growth places decaying natural leaves")

-- Pale oak reconstructs a mixed-stage 2x2 from persisted keys. Unknown neighbor reads reject the whole attempt;
-- a fresh retry consumes only the four saplings, leaving a fifth nearby sapling untouched.
blocks, states, datas, unloaded, writes = {}, {}, {}, {}, {}
local nw_x, nw_y, nw_z = 15, 70, -16
for dx = 0, 1 do for dz = 0, 1 do
  put(nw_x + dx, nw_y - 1, nw_z + dz, "minecraft:dirt")
  local stage = ((dx == 0 and dz == 0) or (dx == 1 and dz == 1)) and "backport:pale_oak_sapling_stage1" or "backport:pale_oak_sapling"
  put(nw_x + dx, nw_y, nw_z + dz, stage)
end end
put(nw_x + 2, nw_y, nw_z + 1, "backport:pale_oak_sapling_stage1")
local pale_data = require("lib.tree_data").pale_oak
local pale_cells = require("lib.trees").decode(pale_data.samples[1], pale_data.palette)
local pale_edge
for _, c in ipairs(pale_cells) do if c[4][3] == "leaf" and nw_x + c[1] >= 16 then pale_edge = c; break end end
assert(pale_edge, "pale oak sample reaches across its chunk edge")
local pale_boundary = p(nw_x + pale_edge[1], nw_y + pale_edge[2], nw_z + pale_edge[3])
unloaded[pale_boundary] = true
local sapling_cells = {
  {nw_x, nw_y, nw_z}, {nw_x + 1, nw_y, nw_z}, {nw_x, nw_y, nw_z + 1}, {nw_x + 1, nw_y, nw_z + 1},
}
local pale_before = snapshot(sapling_cells)
local pale_def, pale_events = reload_sapling_module("updates.garden_awakens.pale_oak_sapling")
-- Trigger at the south-east block to exercise ownership discovery after reload.
pale_events.BlockTick({level = "level", x = nw_x + 1, y = nw_y, z = nw_z + 1})
assert(#writes == 0, "pale oak with an unknown edge cell makes no partial writes")
same_snapshot(pale_before)

unloaded[pale_boundary] = nil
clear_writes()
pale_def, pale_events = reload_sapling_module("updates.garden_awakens.pale_oak_sapling")
pale_events.BlockTick({level = "level", x = nw_x + 1, y = nw_y, z = nw_z + 1})
for _, c in ipairs(sapling_cells) do
  local key = states[p(c[1], c[2], c[3])]
  assert(key ~= "backport:pale_oak_sapling" and key ~= "backport:pale_oak_sapling_stage1",
    "reopened pale oak growth consumes each owned 2x2 sapling")
end
assert(cell_is(nw_x + 2, nw_y, nw_z + 1, "backport:pale_oak_sapling_stage1"),
  "pale oak growth leaves the nearby fifth sapling outside its ownership set")
local pale_logs, pale_leaves = 0, 0
for _, v in pairs(states) do
  if v == "backport:pale_oak_log" then pale_logs = pale_logs + 1 end
  if v == "backport:pale_oak_leaves_natural" then pale_leaves = pale_leaves + 1 end
end
assert(pale_logs > 0 and pale_leaves > 0, "reopened pale oak growth places the baked trunk and natural foliage")

-- Natural leaf support has no saved distance cache. On reopen it is recomputed from the current tree;
-- a missing chunk defers decay and removing the support makes it decay on a later random tick.
blocks, states, datas, unloaded, writes, drops = {}, {}, {}, {}, {}, {}
local W = require("lib.woodset")
local leaf_defs = {}
for _, wood in ipairs({"cherry", "pale_oak"}) do
  local d = {textures = {}, blocks = {}}
  W.leaves(d, "backport:" .. wood .. "_leaves", wood, 0x55aa55, 0x1111, true, "backport:" .. wood .. "_sapling")
  leaf_defs[wood] = d
end
put(0, 64, 0, "backport:cherry_leaves_natural")
for x = 1, 5 do put(x, 64, 0, "backport:pale_oak_leaves_natural") end
put(6, 64, 0, "backport:pale_oak_log")
local callbacks = {}
package.loaded["lib.leafdecay"] = nil
local Decay = require("lib.leafdecay")
Decay.behaviour({on = function(key, fn) callbacks.cherry = fn end, live = function() return true end}, leaf_defs.cherry.NATURAL)
Decay.behaviour({on = function(key, fn) callbacks.pale = fn end, live = function() return true end}, leaf_defs.pale_oak.NATURAL)
unloaded[p(1, 64, 0)] = true
callbacks.cherry({level = "level", x = 0, y = 64, z = 0})
assert(cell_is(0, 64, 0, "backport:cherry_leaves_natural"), "reopened leaves with unknown support remain safe")
unloaded[p(1, 64, 0)] = nil
put(6, 64, 0, "minecraft:air")
package.loaded["lib.leafdecay"] = nil
callbacks = {}
Decay = require("lib.leafdecay")
local function bind_decay(wood)
  local fn
  Decay.behaviour({on = function(key, cb) fn = cb end, live = function() return true end}, leaf_defs[wood].NATURAL)
  return fn
end
callbacks.cherry = bind_decay("cherry")
callbacks.pale = bind_decay("pale_oak")
callbacks.cherry({level = "level", x = 0, y = 64, z = 0})
assert(cell_is(0, 64, 0, "minecraft:air"), "natural leaf decay recomputes unsupported distance after reopen")
put(8, 64, 0, "backport:cherry_leaves")
callbacks.cherry({level = "level", x = 8, y = 64, z = 0})
assert(cell_is(8, 64, 0, "backport:cherry_leaves"), "persistent player placed leaves survive after reopen")
put(9, 64, 0, "backport:pale_oak_leaves")
callbacks.pale({level = "level", x = 9, y = 64, z = 0})
assert(cell_is(9, 64, 0, "backport:pale_oak_leaves"), "persistent pale oak player leaves survive after reopen")

math.random = old_random
print("sapling reopen: passed")
