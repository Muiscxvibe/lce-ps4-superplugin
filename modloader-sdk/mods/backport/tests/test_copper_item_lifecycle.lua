-- Copper variants keep their auxiliary data through recipes and player-driven
-- wax/scrape changes, including a full P2 inventory and a fresh script module.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local world, handlers, players = {}, {}, {}
local fail_write = false
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
local target = pos(3, 72, 5)
lce = {
  block_state = function(_, x, y, z) return world[pos(x, y, z)] end,
  set_block = function(_, x, y, z, key, data)
    if fail_write then return -2 end
    world[pos(x, y, z)] = {key = key, data = data, variant = data}
    return 0
  end,
  resolve_item = function(key)
    return key == "backport:honeycomb" and 10 or key:match("_axe$") and 11 or -1
  end,
  resolve_block = function() return 300 end,
  player = {
    state = function(handle) return players[handle] end,
    get_slot = function(handle, slot) return players[handle] and players[handle].slots[slot] end,
  },
  consume_held_item = function(handle, n)
    local p = players[handle]; local stack = p.slots[p.selected_slot]
    stack.count = stack.count - n; p.consumed = (p.consumed or 0) + n
    return 0
  end,
  damage_held_item = function(handle, n)
    local p = players[handle]; p.damage = (p.damage or 0) + n
    return 0
  end,
}

local function full_player(item_id, aux, count)
  local slots = {}
  for i = 0, 35 do slots[i] = {item_id = 700 + i, count = 64, aux = 0} end
  slots[0] = {item_id = item_id, count = count or 1, aux = aux or 0}
  return {selected_slot = 0, gamemode = 0, slots = slots}
end
players.P1, players.P2 = full_player(501, 0, 1), full_player(10, 0, 2)
players.P1.slots[1] = {item_id = 301, count = 1, aux = 6, key = "backport:copper"}
players.P2.slots[1] = {item_id = 301, count = 1, aux = 6, key = "backport:copper"}
local ctx = {live = function() return true end, on = function(name, fn) handlers[name] = fn end}
local function install(path)
  handlers = {}
  package.loaded[path] = nil
  local module = require(path)
  module.behaviour(ctx)
  return module
end
local function use(handle)
  return handlers.BlockUse({level = 2, x = 3, y = 72, z = 5, player = handle})
end

-- The shared palette's block item aux is family * 4 + oxidation stage.
local shared = require("shared.blocks")
local wax = require("updates.caves_cliffs_1.copper_waxing")
for family = 0, 2 do
  for stage = 0, 3 do
    local aux = shared.copper_data(family, stage)
    assert(aux == family * 4 + stage and shared.copper_palette.block.variants[aux + 1], "plain copper palette aux exists")
    assert(shared.waxed_copper_palette.block.variants[aux + 1], "waxed copper keeps the same palette aux")
    local key = ("backport:waxed_copper_%d_%d"):format(family, stage)
    local recipe
    for _, row in ipairs(wax.recipes) do if row.key == key then recipe = row; break end end
    assert(recipe and recipe.result == "backport:waxed_copper" and recipe.result_aux == aux,
           key .. " crafting preserves family/stage aux")
    local result, data = wax.waxed("backport:copper", aux)
    assert(result == "backport:waxed_copper" and data == aux, key .. " waxing preserves aux")
    result, data = wax.unwaxed("backport:waxed_copper", aux)
    assert(result == "backport:copper" and data == aux, key .. " unwaxing preserves aux")
  end
end

-- P2 waxes a cut-copper variant while both players have all inventory slots
-- occupied. Consumption must address P2's selected stack and leave every aux
-- field in the carried copper stack intact.
local aux = shared.copper_data(1, 2)
world[target] = {key = "backport:copper", data = aux, variant = aux}
install("updates.caves_cliffs_1.copper_waxing")
assert(use("P2") == true)
assert(world[target].key == "backport:waxed_copper" and world[target].data == aux, "waxed block retains its palette variant")
assert(players.P2.slots[0].count == 1 and players.P2.consumed == 1 and players.P1.slots[0].count == 1 and not players.P1.consumed,
       "full inventories consume exactly P2's honeycomb stack")
assert(players.P2.slots[1].aux == aux and players.P1.slots[1].aux == aux,
       "carried copper stacks in both player inventories retain their aux")
for slot = 2, 35 do
  assert(players.P2.slots[slot].item_id == 700 + slot and players.P2.slots[slot].count == 64 and
         players.P1.slots[slot].item_id == 700 + slot and players.P1.slots[slot].count == 64,
         "full inventory slot " .. slot .. " is untouched")
end

-- A restart discards Lua module state but leaves the block data and both
-- player inventories intact. P2 can remove the wax without touching P1.
players.P2.slots[0] = {item_id = 11, count = 1, aux = 0}
local reloaded_wax = install("updates.caves_cliffs_1.copper_waxing")
assert(use("P2") == true)
assert(world[target].key == "backport:copper" and world[target].data == aux,
       "reloaded axe unwax preserves the placed block's family/stage aux")
assert(players.P2.damage == 1 and players.P1.damage == nil and players.P1.slots[1].aux == aux,
       "reloaded interaction updates only P2 tool and leaves P1's copper item intact")

players.P2.gamemode = "creative"
players.P2.slots[0] = {item_id = 10, count = 1, aux = 0}
world[target] = {key = "backport:weathered_lightning_rod_on", data = 3, variant = 3}
install("updates.caves_cliffs_1.lightning_rod")
local p2_consumed = players.P2.consumed
assert(use("P2") == true and world[target].key == "backport:waxed_weathered_lightning_rod_on" and world[target].data == 3,
       "Creative waxing of a powered lightning rod preserves data and state")
assert(players.P2.consumed == p2_consumed and players.P1.consumed == nil,
       "Creative lightning rod waxing does not consume P2's honeycomb")
players.P2.gamemode = 0

-- No interaction may pay for a state change if the target refuses the write.
local function failed_use(path, key, data, item_id, expected_cost)
  world[target] = {key = key, data = data, variant = data}
  install(path)
  local before = world[target]
  local cost_before = expected_cost == "consume" and (players.P2.consumed or 0) or (players.P2.damage or 0)
  fail_write = true
  assert(use("P2") == nil, path .. " reports a refused state change")
  fail_write = false
  assert(world[target].key == before.key and world[target].data == before.data, path .. " refusal leaves block state unchanged")
  local cost_after = expected_cost == "consume" and (players.P2.consumed or 0) or (players.P2.damage or 0)
  assert(cost_after == cost_before, path .. " refusal does not consume or damage the held stack")
end

players.P2.slots[0] = {item_id = 10, count = 1, aux = 0}
failed_use("updates.tricky_trials.copper_bulb", "backport:weathered_copper_bulb_lit_powered", 0, 10, "consume")
players.P2.slots[0] = {item_id = 11, count = 1, aux = 0}
failed_use("updates.tricky_trials.copper_bulb", "backport:waxed_weathered_copper_bulb_lit_powered", 0, 11, "damage")
failed_use("updates.caves_cliffs_1.copper_oxidation", "backport:copper", 5, 11, "damage")
failed_use("updates.caves_cliffs_1.cut_copper_steps", "backport:weathered_cut_copper_stairs", 7, 11, "damage")
players.P2.slots[0] = {item_id = 10, count = 1, aux = 0}
failed_use("updates.caves_cliffs_1.lightning_rod", "backport:weathered_lightning_rod_on", 3, 10, "consume")
players.P2.slots[0] = {item_id = 11, count = 1, aux = 0}
failed_use("updates.caves_cliffs_1.lightning_rod", "backport:waxed_weathered_lightning_rod_on", 3, 11, "damage")

print("copper item lifecycle: ok")
