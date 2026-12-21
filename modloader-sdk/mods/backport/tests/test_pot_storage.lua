-- Decorated pot storage and comparator, run from modloader-sdk.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local pot = require("updates.trails_tales.decorated_pot")
local data = require("lib.block_data")
local world, handlers, drops = {}, {}, {}
local used, refreshes, full, refuse = 0, 0, false, false
local player = {selected_slot = 1, gamemode = "survival"}
local state = {key = "backport:decorated_pot", data = 5}
local event = {level = 1, x = 5, y = 60, z = 10, player = player, block_id = 815}
lce = {
  store = {
    get = function(k) return world[k] end,
    set = function(k, v) if full then return false end; world[k] = v; return true end,
  },
  block_state = function() return state end,
  resolve_block = function(k) if k == state.key then return event.block_id end end,
  set_block = function(_, x, y, z, key, variant)
    assert(key == state.key and variant == state.data)
    refreshes = refreshes + 1
    return 0
  end,
  player = {state = function(p) return p end, get_slot = function(p, slot) return p[slot] end},
  consume_held_item = function(_, n) if refuse then return -1 end; used = used + n; return 0 end,
  container = {drop = function(_, _, _, id, aux, count) drops[#drops + 1] = {id, aux, count} end},
}
local function install()
  pot.behaviour({live = function() return true end, on = function(ev, fn) handlers[ev] = fn end})
end
local function insert(id, cap, aux)
  player[1] = {item_id = id, aux = aux or 0, count = 1, max_stack = cap}
  assert(handlers.BlockUse(event))
end
local function signal()
  local e = {key = state.key, level = 1, x = event.x, y = event.y, z = event.z}
  handlers.BlockAnalog(e)
  return e.signal
end
install()
assert(signal() == 0)
insert(325, 16)
for _ = 2, 8 do insert(325, 16) end
assert(signal() == 8, "eight items in a sixteen-stack pot should give signal 8")
install()
assert(signal() == 8, "the limit survives a handler reload")
insert(325, 16, 1)
insert(332, 16)
assert(used == 8, "different item and aux refused")
for _ = 9, 17 do insert(325, 16) end
assert(used == 16 and refreshes == 16 and signal() == 15, "full pot refuses further deposits")
handlers.BlockBroken(event)
assert(#drops == 1 and drops[1][1] == 325 and drops[1][3] == 16 and signal() == 0)
full = true
insert(346, 1)
assert(used == 16 and signal() == 0, "full store must not consume an item")
full, refuse = false, true
insert(346, 1)
assert(signal() == 0, "failed consume must not manufacture an item")
refuse = false
insert(346, 1)
insert(346, 1)
assert(signal() == 15 and used == 17, "unstackable item fills a pot")
handlers.BlockBroken(event)
player.gamemode = "creative"
insert(1, 64)
assert(used == 17 and signal() == 1, "creative deposit does not consume")
local old = data.entry(0, 5, 60, 10)
old.max_stack, old.count = nil, 32
assert(signal() == 8, "legacy stack without a saved maximum defaults to 64")
state.key, state.data = "backport:decorated_pot_mixed", 1
local faces = "1,2,3,4"
data.replace(0, 5, 60, 10, {faces = faces})
local prev = refreshes
insert(325, 16)
assert(data.get(0, 5, 60, 10, "faces") == faces and refreshes == prev + 1, "deposit keeps mixed patterns")
player.gamemode, refuse = "survival", true
insert(325, 16)
assert(data.get(0, 5, 60, 10, "count") == 1 and data.get(0, 5, 60, 10, "faces") == faces, "rollback keeps existing stack and patterns")
print("ok")
