-- Java SaplingBlock random ticks require light 9 above; bone meal itself does not.
package.path = "scripts/?.lua;" .. package.path

local states, ids, writes, consumed = {}, { ["minecraft:air"] = 0, ["minecraft:dirt"] = 3 }, {}, 0
local next_id, light = 1400, nil
local function p(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function put(x, y, z, key, data)
  states[p(x, y, z)] = {key = key, data = data or 0, id = resolve(key)}
end
_G.lce = {
  resolve_block = resolve,
  resolve_item = function(key) return key == "minecraft:dye" and 50 or 0 end,
  get_block = function(_, x, y, z)
    local st = states[p(x, y, z)]
    return st and (st.id | ((st.data or 0) << 12)) or 0
  end,
  block_state = function(_, x, y, z) return states[p(x, y, z)] end,
  set_block = function(_, x, y, z, key, data)
    writes[#writes + 1] = {p(x, y, z), key}
    put(x, y, z, key, data)
    return 0
  end,
  consume_held_item = function() consumed = consumed + 1 end,
  player = {
    state = function() return {gamemode = 0, selected_slot = 0} end,
    get_slot = function() return {item_id = 50, aux = 15} end,
  },
  world = {light_at = function() return light end},
}

local old_random = math.random
math.random = function(n) if n then return 1 end return 0 end -- random-tick trigger; guaranteed bone-meal growth roll
local def = require("updates.wild.mangrove_propagule")
local events = {}
def.behaviour({on = function(k, fn) events[k] = fn end, live = function() return true end})
local x, y, z = -16, 70, -16
local function plant() put(x, y - 1, z, "minecraft:dirt"); put(x, y, z, "backport:mangrove_propagule") end
local function tick() events.BlockTick({level = "level", x = x, y = y, z = z}) end

plant(); tick()
assert(#writes == 0 and states[p(x, y, z)].key == "backport:mangrove_propagule",
  "random sapling tick defers when the light service returns no reading")
local light_at = lce.world.light_at
lce.world.light_at = nil
tick()
assert(#writes == 0 and states[p(x, y, z)].key == "backport:mangrove_propagule",
  "random sapling tick defers when the light service is unsupported")
lce.world.light_at = light_at
light = {combined = 8}; tick()
assert(#writes == 0, "random sapling tick defers below Java's light-9 threshold")
light = {combined = 9}; tick()
assert(states[p(x, y, z)].key == "backport:mangrove_propagule_stage1",
  "random sapling tick advances at light 9")

-- Bone meal uses its own 45% chance and has no light-level gate in Java.
light = nil
lce.world.light_at = nil
put(x, y, z, "backport:mangrove_propagule")
writes = {}
assert(events.BlockUse({level = "level", x = x, y = y, z = z, player = "p"}) == true,
  "bone meal is accepted even when light is unavailable")
assert(states[p(x, y, z)].key == "backport:mangrove_propagule_stage1" and consumed == 1,
  "bone meal advances the sapling without a light read")
lce.world.light_at = light_at

math.random = old_random
print("sapling light gate: passed")
