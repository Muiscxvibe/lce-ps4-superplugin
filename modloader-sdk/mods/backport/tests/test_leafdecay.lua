-- Java LeavesBlock distance propagation and persistent player placed leaves.
package.path = "scripts/?.lua;" .. package.path

local state, blocks, writes, drops, unavailable, ids = {}, {}, {}, {}, {}, {}
local next_id = 100
local set_mode, replace_during_scan
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if key == "minecraft:air" then return 0 end
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
_G.lce = {
  resolve_block = resolve,
  get_block = function(_, x, y, z)
    local p = pos(x, y, z)
    if unavailable[p] then return -1 end
    if replace_during_scan == pos(1, 64, 0) then
      state[pos(0, 64, 0)], blocks[pos(0, 64, 0)] = "backport:cherry_leaves", resolve("backport:cherry_leaves")
      replace_during_scan = nil
    end
    return blocks[p] or 0
  end,
  block_state = function(_, x, y, z)
    local key = state[pos(x, y, z)]
    return key and {key = key, data = 0} or nil
  end,
  set_block = function(_, x, y, z, key)
    local p = pos(x, y, z)
    writes[#writes + 1] = {p, key}
    if set_mode == "refuse" then return 1 end
    if set_mode == "silent" then return 0 end
    if set_mode == "change" then
      state[p], blocks[p] = "minecraft:stone", resolve("minecraft:stone")
      return 0
    end
    if set_mode == "refuse_change" then
      state[p], blocks[p] = "minecraft:stone", resolve("minecraft:stone")
      return 1
    end
    state[p], blocks[p] = key, resolve(key)
    return 0
  end,
  drop_item = function(_, x, y, z, key, count)
    drops[#drops + 1] = {pos(x, y, z), key, count}
  end,
}

local cherry_def = require("updates.trails_tales.cherry_wood")
local pale_def = require("updates.garden_awakens.pale_oak_wood")
local mangrove_def = require("updates.wild.mangrove_wood")
local cherry_item, cherry_natural, cherry_map = "backport:cherry_leaves", "backport:cherry_leaves_natural", cherry_def.NATURAL
local pale_item, pale_natural, pale_map = "backport:pale_oak_leaves", "backport:pale_oak_leaves_natural", pale_def.NATURAL
local mangrove_item, mangrove_natural, mangrove_map = "backport:mangrove_leaves", "backport:mangrove_leaves_natural", mangrove_def.NATURAL
for wood, def in pairs({cherry = cherry_def, pale_oak = pale_def, mangrove = mangrove_def}) do
  local available = {}
  for _, b in ipairs(def.blocks) do available[b.key] = true; resolve(b.key) end
  for _, suffix in ipairs({"_log", "_wood", "stripped_" .. wood .. "_log", "stripped_" .. wood .. "_wood"}) do
    local key = suffix:sub(1, 1) == "_" and ("backport:" .. wood .. suffix) or ("backport:" .. suffix)
    assert(available[key], "registered " .. wood .. " wood set includes " .. key)
  end
end
local Decay = require("lib.leafdecay")
local function context()
  local callbacks = {}
  return {callbacks = callbacks,
    on = function(name, fn) callbacks[name] = fn end,
    live = function() return true end}
end
local cherry_ctx, pale_ctx = context(), context()
local mangrove_ctx = context()
Decay.behaviour(cherry_ctx, cherry_map)
Decay.behaviour(pale_ctx, pale_map)
Decay.behaviour(mangrove_ctx, mangrove_map)
local function put_at(x, y, z, key, data)
  local k = pos(x, y, z)
  state[k], blocks[k] = key, resolve(key) | ((data or 0) << 12)
end
local function put(x, key) put_at(x, 64, 0, key) end
local function tick_at(ctx, x, y, z)
  ctx.callbacks.BlockTick({level = "test", x = x, y = y, z = z})
end
local function reset()
  state, blocks, writes, drops, unavailable = {}, {}, {}, {}, {}
  set_mode, replace_during_scan = nil, nil
end
local function tick(ctx, x)
  tick_at(ctx, x, 64, 0)
end

-- Java distance is the shortest six-face path through any leaves, with a log at distance <= 6.
-- Mix species to ensure all active leaf types participate in the same propagation network.
for _, case in ipairs({
  {ctx = cherry_ctx, target = cherry_natural, intermediate = pale_natural, log = "backport:pale_oak_log", sapling = "backport:cherry_sapling"},
  {ctx = pale_ctx, target = pale_natural, intermediate = cherry_natural, log = "backport:cherry_log", sapling = "backport:pale_oak_sapling"},
  {ctx = mangrove_ctx, target = mangrove_natural, intermediate = cherry_natural, log = "backport:mangrove_log"},
}) do
  reset()
  put(0, case.target)
  for x = 1, 5 do put(x, case.intermediate) end
  put(6, case.log)
  tick(case.ctx, 0)
  assert(state[pos(0, 64, 0)] == case.target and #writes == 0,
    "a log six blocks away through mixed leaves supports " .. case.target)

  reset()
  put(0, case.target)
  for x = 1, 6 do put(x, case.intermediate) end
  put(7, case.log)
  local old_random = math.random
  math.random = function() return 1 end -- force the jar's sapling and stick loot entries
  tick(case.ctx, 0)
  math.random = old_random
  assert(state[pos(0, 64, 0)] == "minecraft:air" and #writes == 1,
    "a log seven blocks away does not support " .. case.target)
  if case.sapling then
    assert(#drops == 2 and drops[1][2] == case.sapling and drops[2][2] == "minecraft:stick",
      "unsupported " .. case.target .. " drops its species sapling and sticks without a tool")
  else
    assert(#drops == 1 and drops[1][2] == "minecraft:stick",
      "unsupported " .. case.target .. " drops sticks without a tool and no sapling")
  end
end

-- LeavesBlock's logs tag includes stripped logs and both wood block forms, with axis data irrelevant to support.
for _, case in ipairs({
  {wood = "cherry", ctx = cherry_ctx, target = cherry_natural},
  {wood = "pale_oak", ctx = pale_ctx, target = pale_natural},
  {wood = "mangrove", ctx = mangrove_ctx, target = mangrove_natural},
}) do
  for _, key in ipairs({"backport:" .. case.wood .. "_log", "backport:" .. case.wood .. "_wood",
                        "backport:stripped_" .. case.wood .. "_log", "backport:stripped_" .. case.wood .. "_wood"}) do
    reset()
    put(0, case.target)
    for x = 1, 5 do put(x, case.target) end
    put_at(6, 64, 0, key, 8)
    tick(case.ctx, 0)
    assert(state[pos(0, 64, 0)] == case.target and #writes == 0,
      key .. " supports natural leaves at the Java distance limit")
  end
end

-- Random ticks cannot decay leaves in an unreadable neighbor chunk; defer until it is loaded.
reset()
put(0, cherry_natural)
unavailable[pos(1, 64, 0)] = true
tick(cherry_ctx, 0)
assert(state[pos(0, 64, 0)] == cherry_natural and #writes == 0,
  "an unloaded neighbor is treated conservatively for natural leaf decay")

-- At a real chunk edge, defer decay while the crossing cell is unreadable, then decay once it is known air.
reset()
put_at(15, 64, 0, pale_natural)
unavailable[pos(16, 64, 0)] = true
tick_at(pale_ctx, 15, 64, 0)
assert(state[pos(15, 64, 0)] == pale_natural and #writes == 0, "unloaded chunk boundary defers pale leaf decay")
unavailable[pos(16, 64, 0)] = nil
for x = 16, 20 do put_at(x, 64, 0, cherry_natural) end
put_at(21, 64, 0, "backport:stripped_pale_oak_wood", 8)
tick_at(pale_ctx, 15, 64, 0)
assert(state[pos(15, 64, 0)] == pale_natural, "cross-boundary cherry leaves and stripped pale wood provide distance-six support")
put_at(21, 64, 0, "minecraft:air")
tick_at(pale_ctx, 15, 64, 0)
assert(state[pos(15, 64, 0)] == "minecraft:air", "unsupported pale leaves decay after the cross-boundary log is removed")

-- Repeat with mangrove leaves beside an unreadable chunk: never decay from a truncated support walk,
-- then recompute support once the chunk loads and the distance-six mangrove log is visible.
reset()
put_at(15, 64, 0, mangrove_natural)
unavailable[pos(16, 64, 0)] = true
tick_at(mangrove_ctx, 15, 64, 0)
assert(state[pos(15, 64, 0)] == mangrove_natural and #writes == 0,
  "mangrove leaves beside an unloaded chunk do not decay prematurely")
unavailable[pos(16, 64, 0)] = nil
for x = 16, 20 do put_at(x, 64, 0, cherry_natural) end
put_at(21, 64, 0, "backport:mangrove_wood", 8)
tick_at(mangrove_ctx, 15, 64, 0)
assert(state[pos(15, 64, 0)] == mangrove_natural,
  "loaded mixed-species leaves find a mangrove wood support at distance six")
put_at(21, 64, 0, "minecraft:air")
tick_at(mangrove_ctx, 15, 64, 0)
assert(state[pos(15, 64, 0)] == "minecraft:air", "mangrove leaves decay after their loaded support is removed")

-- The support walk is a window for edits: recheck the target so a player-placed persistent leaf cannot be cleared.
reset()
put(0, cherry_natural)
replace_during_scan = pos(1, 64, 0)
tick(cherry_ctx, 0)
assert(state[pos(0, 64, 0)] == cherry_item and #writes == 0 and #drops == 0,
  "decay preserves a player leaf placed while support is being checked")

-- A refused or silent setter must not drop loot while the natural leaf remains.
for _, mode in ipairs({"refuse", "silent", "change", "refuse_change"}) do
  reset()
  put(0, cherry_natural)
  set_mode = mode
  tick(cherry_ctx, 0)
  assert(#drops == 0, mode .. " leaf removal does not award duplicate drops")
  if mode == "change" or mode == "refuse_change" then
    assert(state[pos(0, 64, 0)] == "minecraft:stone", "unexpected replacement state is preserved")
  else
    assert(state[pos(0, 64, 0)] == cherry_natural, mode .. " setter leaves the natural leaf intact")
  end
end

-- The actual leaf item is Java persistent=true and has no decay callback.
for _, case in ipairs({{cherry_ctx, cherry_item}, {pale_ctx, pale_item}, {mangrove_ctx, mangrove_item}}) do
  reset()
  put(0, case[2])
  tick(case[1], 0)
  assert(state[pos(0, 64, 0)] == case[2] and #writes == 0,
    "player placed leaves remain persistent: " .. case[2])
end

-- Registration keeps player-placeable leaves persistent while tree leaves alone receive random ticks.
for _, def in ipairs({cherry_def, pale_def, mangrove_def}) do
  local item, natural
  for _, b in ipairs(def.blocks) do
    if b.key:match("_leaves$") then item = b end
    if b.key:match("_leaves_natural$") then natural = b end
  end
  assert(item and not item.random_tick, "placed leaves remain persistent: " .. def.id)
  assert(natural and natural.random_tick and natural.no_item, "natural leaves alone random-tick: " .. def.id)
end

print("leaf decay: passed")
