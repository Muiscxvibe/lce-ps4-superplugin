-- CopperWaxingBlock interaction keeps Java's creative inventory semantics for
-- palette copper, cut-copper stairs, and cut-copper slabs.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local world, handlers, consumed, damaged, fail_set = {}, {}, 0, 0, false
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
lce = {
  block_state = function(_, x, y, z) return world[pos(x, y, z)] end,
  set_block = function(_, x, y, z, key, data)
    if fail_set then return -2 end
    world[pos(x, y, z)] = {key = key, data = data, variant = data}
    return 0
  end,
  resolve_item = function(key)
    return key == "backport:honeycomb" and 10 or key == "minecraft:wooden_axe" and 11 or nil
  end,
  player = {state = function(player) return player end, get_slot = function(player) return player.held end},
  consume_held_item = function(_, count) consumed = consumed + count end,
  damage_held_item = function(_, count) damaged = damaged + count end,
}

local wax = require("updates.caves_cliffs_1.copper_waxing")
local ctx = {live = function() return true end, on = function(name, fn) handlers[name] = fn end}
wax.behaviour(ctx)
local function use(key, variant, gamemode, held_id)
  local p = {selected_slot = 0, gamemode = gamemode, held = {item_id = held_id}}
  world[pos(4, 70, 9)] = {key = key, data = variant, variant = variant}
  local used = handlers.BlockUse({level = 0, x = 4, y = 70, z = 9, player = p})
  return used, world[pos(4, 70, 9)]
end

for _, state in ipairs({
  {"backport:copper", 5, "backport:waxed_copper", "palette copper"},
  {"backport:weathered_cut_copper_stairs", 6, "backport:waxed_weathered_cut_copper_stairs", "cut stairs"},
  {"backport:weathered_cut_copper_slab", 9, "backport:waxed_weathered_cut_copper_slab", "cut slab"},
}) do
  local before = consumed
  local used, next_state = use(state[1], state[2], "creative", 10)
  assert(used == true and next_state.key == state[3] and next_state.data == state[2],
         state[4] .. " waxes in Creative and keeps stage/facing/half data")
  assert(consumed == before, state[4] .. " does not consume honeycomb in string Creative mode")
end

local used, next_state = use("backport:exposed_cut_copper_stairs", 3, 1, 10)
assert(used == true and next_state.key == "backport:waxed_exposed_cut_copper_stairs" and next_state.data == 3,
       "stairs wax in numeric Creative mode and retain facing data")
assert(consumed == 0, "numeric Creative mode does not consume honeycomb")

used, next_state = use("backport:weathered_cut_copper_slab", 11, 0, 10)
assert(used == true and next_state.key == "backport:waxed_weathered_cut_copper_slab" and next_state.data == 11,
       "a survival player waxes the slab without changing its variant")
assert(consumed == 1, "survival waxing consumes exactly one honeycomb")

used, next_state = use("backport:waxed_weathered_cut_copper_slab", 11, "creative", 10)
assert(used == nil and next_state.key == "backport:waxed_weathered_cut_copper_slab" and consumed == 1,
       "a waxed slab cannot consume another honeycomb")

for _, state in ipairs({
  {"backport:waxed_copper", 5, "backport:copper", "palette copper"},
  {"backport:waxed_weathered_cut_copper_stairs", 6, "backport:weathered_cut_copper_stairs", "cut stairs"},
  {"backport:waxed_weathered_cut_copper_slab", 9, "backport:weathered_cut_copper_slab", "cut slab"},
}) do
  local used, plain = use(state[1], state[2], "creative", 11)
  assert(used == true and plain.key == state[3] and plain.data == state[2],
         state[4] .. " is unwaxed in Creative without changing its variant")
  assert(damaged == 0, state[4] .. " Creative axe keeps its durability")
end

used, next_state = use("backport:waxed_weathered_cut_copper_slab", 9, 0, 11)
assert(used == true and next_state.key == "backport:weathered_cut_copper_slab" and next_state.data == 9,
       "survival axe removes wax while preserving the slab variant")
assert(damaged == 1, "survival unwaxing damages the axe once")

world[pos(4, 70, 9)] = {key = "backport:weathered_cut_copper_slab", data = 6, variant = 6}
local original = world[pos(4, 70, 9)]
local consumed_before, damaged_before = consumed, damaged
fail_set = true
used = handlers.BlockUse({level = 0, x = 4, y = 70, z = 9,
  player = {selected_slot = 0, gamemode = 0, held = {item_id = 10}}})
assert(used == nil and world[pos(4, 70, 9)].key == original.key and world[pos(4, 70, 9)].data == original.data,
       "failed wax-state write leaves the block unchanged")
assert(consumed == consumed_before, "failed waxing does not consume honeycomb")

world[pos(4, 70, 9)] = {key = "backport:waxed_weathered_cut_copper_slab", data = 6, variant = 6}
original = world[pos(4, 70, 9)]
used = handlers.BlockUse({level = 0, x = 4, y = 70, z = 9,
  player = {selected_slot = 0, gamemode = 0, held = {item_id = 11}}})
assert(used == nil and world[pos(4, 70, 9)].key == original.key and world[pos(4, 70, 9)].data == original.data,
       "failed unwax-state write leaves the block unchanged")
assert(damaged == damaged_before, "failed unwaxing does not damage the axe")

print("copper waxing interactions: ok")
