-- SaplingBlock random ticks and BoneMealItem growth gates (Java SaplingBlock / BoneMealItem).
package.path = "scripts/?.lua;" .. package.path

local states, ids, writes = {}, { ["minecraft:air"] = 0, ["minecraft:dirt"] = 3, ["minecraft:stone"] = 1 }, {}
local next_id, light, light_reads, consumes, held = 700, 15, 0, 0, {item_id = 50, aux = 15}
local function p(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function put(x, y, z, key, data)
  states[p(x, y, z)] = {key = key, id = resolve(key), data = data or 0}
end
_G.lce = {
  resolve_block = resolve,
  resolve_item = function(key) return key == "minecraft:dye" and 50 or 0 end,
  get_block = function(_, x, y, z)
    local s = states[p(x, y, z)]
    return s and (s.id | (s.data << 12)) or 0
  end,
  block_state = function(_, x, y, z) return states[p(x, y, z)] end,
  set_block = function(_, x, y, z, key, data)
    writes[#writes + 1] = {p(x, y, z), key}
    if key == "minecraft:air" then states[p(x, y, z)] = nil else put(x, y, z, key, data) end
    return 0
  end,
  drop_item = function() end,
  consume_held_item = function() consumes = consumes + 1 end,
  player = {
    state = function() return {gamemode = 0, selected_slot = 0} end,
    get_slot = function() return held end,
  },
  world = {light_at = function(x, y, z) light_reads = light_reads + 1; return {combined = light} end},
}

local def = require("updates.trails_tales.cherry_sapling")
local events = {}
def.behaviour({on = function(k, fn) events[k] = fn end, live = function() return true end})
local function reset(stage)
  states, writes = {}, {}
  put(0, 63, 0, "minecraft:dirt")
  put(0, 64, 0, stage)
  light, light_reads, consumes = 15, 0, 0
  held = {item_id = 50, aux = 15}
end
local function tick() events.BlockTick({level = "level", x = 0, y = 64, z = 0}) end
local function use() return events.BlockUse({level = "level", x = 0, y = 64, z = 0, player = "player"}) end
local old_random = math.random

-- Java SaplingBlock tests the block above at light 9; random ticks do not advance below 9.
reset("backport:cherry_sapling")
light = 8
math.random = function(n) if n then return 1 end return 0 end
tick()
assert(states[p(0, 64, 0)].key == "backport:cherry_sapling" and #writes == 0,
  "low light prevents a stage-0 random-tick transition")
assert(light_reads == 1, "random growth checks light above the sapling once")
light = 9
tick()
assert(states[p(0, 64, 0)].key == "backport:cherry_sapling_stage1",
  "light level 9 is sufficient for a random-tick stage transition")

-- The random tick chance is one in seven; success advances stage 0, then stage 1 attempts a tree.
reset("backport:cherry_sapling")
math.random = function(n) if n then return n == 7 and 2 or 1 end return 0 end
tick()
assert(states[p(0, 64, 0)].key == "backport:cherry_sapling" and #writes == 0,
  "a failed one-in-seven roll leaves stage 0 intact")
math.random = function(n) if n then return 1 end return 0 end
tick()
assert(states[p(0, 64, 0)].key == "backport:cherry_sapling_stage1",
  "a successful one-in-seven roll advances to stage 1")

-- Bone meal bypasses the random-tick light gate and uses Java's 45% success roll.
reset("backport:cherry_sapling")
light = 0
math.random = function(n) if n then return 1 end return 0.4 end
assert(use() == true and states[p(0, 64, 0)].key == "backport:cherry_sapling_stage1",
  "successful bone meal advances a sapling even at low light")
assert(light_reads == 0 and consumes == 1, "bone meal bypasses light and consumes once on a valid sapling")

-- BoneMealItem treats the sapling as a valid target regardless of its 45% growth roll,
-- so a failed growth roll still consumes the item but does not alter the stage.
reset("backport:cherry_sapling")
math.random = function(n) if n then return 1 end return 0.45 end
assert(use() == true and states[p(0, 64, 0)].key == "backport:cherry_sapling",
  "a failed 45% bone-meal roll leaves the current stage")
assert(consumes == 1, "a valid-target bone-meal attempt consumes one item even when its chance fails")

math.random = old_random
print("sapling Java parity: passed")
