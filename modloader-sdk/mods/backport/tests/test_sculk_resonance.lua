-- Run from modloader-sdk with the Backport Lua host.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local sensor = require("updates.wild.sculk_sensor")
local V = require("lib.vibrations")
for frequency = 1, 15 do assert(V.FREQ["resonate_" .. frequency] == frequency) end
local world, handlers, stored, events, sounds
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
local function put(x, y, z, key, data) world[pos(x, y, z)] = {key = key, data = data or 0} end
local function at(x, y, z) return world[pos(x, y, z)] end
local signal, refuse, neighboring_chunk_loaded
lce = {
  block_state = function(_, x, y, z) return at(x, y, z) end,
  get_block = function(_, x, y, z)
    local state = at(x, y, z)
    return state and state.key == "minecraft:wool" and 35 or 0
  end,
  set_block = function(_, x, y, z, key, data)
    if refuse then return -1 end
    put(x, y, z, key, data)
    return 0
  end,
  play_sound = function(_, x, y, z, key) sounds[#sounds + 1] = {x, y, z, key} end,
  player = {list = function() return {} end, state = function(player) return player end},
  world = {
    signal_from = function() return signal end,
    is_chunk_loaded = function(dim, cx, cz)
      assert(dim == 0)
      return neighboring_chunk_loaded or cx ~= 1 or cz ~= -1
    end,
  },
  store = {
    keys = function() return {} end,
    get = function(key) return stored[key] end,
    set = function(key, value) stored[key] = value end,
  },
}
local ctx = {live = function() return true end, on = function(name, fn) handlers[name] = fn end}
local function ticks(count)
  for _ = 1, count do handlers.ServerTick() end
end

local regular = "backport:sculk_sensor"
local calibrated = "backport:calibrated_sculk_sensor"
local amethyst = "backport:amethyst_block"
local function setup(sender, receiver, resonator, filter, wool)
  world, handlers, stored, events, sounds = {}, {}, {}, {}, {}
  signal, refuse, neighboring_chunk_loaded = filter, false, true
  V.reset()
  V.clear_hooks()
  require("lib.levels").reset()
  sensor.behaviour(ctx)
  V.on_event(function(_, event, x, y, z, src, freq)
    if event:match("^resonate_") then events[#events + 1] = {event, x, y, z, src, freq} end
  end)
  put(0, 64, 0, sender)
  put(9, 64, 0, receiver)
  if resonator then put(1, 64, 0, resonator) end
  if wool then put(4, 64, 0, "minecraft:wool") end
  handlers.BlockTick({level = 1, x = 0, y = 64, z = 0})
  handlers.BlockTick({level = 1, x = 9, y = 64, z = 0})
end

local function place()
  handlers.BlockPlace({level = 1, x = -8, y = 64, z = 0, player = {name = "Builder"}})
end

setup(regular, calibrated, amethyst, 13)
put(0, 65, 0, amethyst)
put(1, 65, 0, amethyst) -- diagonal, so this block does not resonate
place()
ticks(7)
assert(#events == 0 and at(0, 64, 0).key == regular)
ticks(1)
assert(at(0, 64, 0).key == regular .. "_active_1" and #events == 2)
assert(table.concat(events[1], ",") == "resonate_13,0.5,65.5,0.5,Builder,13")
assert(table.concat(events[2], ",") == "resonate_13,1.5,64.5,0.5,Builder,13")
assert(#sounds == 2 and table.concat(sounds[1], ","):match("^0,65,0,backport:amethyst_resonate_13_[1-4]$"))
assert(table.concat(sounds[2], ","):match("^1,64,0,backport:amethyst_resonate_13_[1-4]$"))
ticks(7)
assert(at(9, 64, 0).key == calibrated)
ticks(1)
assert(at(9, 64, 0).key == calibrated .. "_active_8" and at(9, 64, 0).data == 13)

setup(calibrated, regular, amethyst, 13)
place()
ticks(16)
assert(at(9, 64, 0).key == regular .. "_active_1" and at(9, 64, 0).data == 13)

setup(regular, calibrated, amethyst, 12)
place()
ticks(16)
assert(#events == 1 and at(9, 64, 0).key == calibrated)

setup(regular, calibrated, amethyst, 13, true)
place()
ticks(16)
assert(#events == 1 and at(9, 64, 0).key == calibrated)

setup(regular, calibrated, "backport:budding_amethyst", 13)
place()
ticks(16)
assert(#events == 0 and at(9, 64, 0).key == calibrated)

setup(regular, calibrated, amethyst, 13)
place()
refuse = true
ticks(8)
assert(#events == 0 and #sounds == 0 and at(0, 64, 0).key == regular)
refuse = false
ticks(1)
assert(#events == 1)
-- A later, closer event cannot overtake the first tick's chosen vibration.
setup(regular, regular, amethyst, 0)
place()
ticks(1)
handlers.Explosion({level = 1, x = -0.5, y = 64.5, z = 0.5})
ticks(6)
assert(at(0, 64, 0).key == regular)
ticks(1)
assert(at(0, 64, 0).data == 13 and events[1][6] == 13)

-- Candidates in the same tick use distance first, then frequency as a tie-breaker.
setup(regular, regular, amethyst, 0)
place()
handlers.Explosion({level = 1, x = -7.5, y = 64.5, z = 0.5})
ticks(8)
assert(at(0, 64, 0).data == 15 and events[1][6] == 15)

-- Compare the actual source distance for travel, but block-center distance for power.
setup(regular, regular, amethyst, 0)
handlers.Explosion({level = 1, x = -4.9, y = 64.5, z = 0.5})
ticks(4)
assert(at(0, 64, 0).key == regular)
ticks(1)
assert(at(0, 64, 0).key == regular .. "_active_6")

-- Corner-grazing wool blocks only some of the six rays; both cells block them all.
setup(regular, regular, nil, 0)
local env = sensor.env
put(1, 64, 0, "minecraft:wool")
assert(not V.occluded(env, 1, 0.5, 64.5, 0.5, 2.5, 64.5, 2.5))
put(0, 64, 1, "minecraft:wool")
assert(V.occluded(env, 1, 0.5, 64.5, 0.5, 2.5, 64.5, 2.5))
put(0, 64, 0, "minecraft:wool")
assert(V.occluded(env, 1, 0.1, 64.5, 0.5, 0.5, 64.5, 2.5))

-- Loading a legacy snapshot with several arrivals keeps its earliest vibration.
setup(regular, regular, amethyst, 0)
V.restore(1, {pending = {
  {x = 0, y = 64, z = 0, freq = 3, dist = 7, left = 6},
  {x = 0, y = 64, z = 0, freq = 5, dist = 3, left = 2},
}})
assert(#V.snapshot(1).pending == 1)
ticks(2)
assert(at(0, 64, 0).data == 5 and events[1][6] == 5)

-- Wait at the destination while one of its neighboring chunks is unloaded.
setup(regular, regular, amethyst, 0)
neighboring_chunk_loaded = false
place()
ticks(10)
assert(#events == 0 and at(0, 64, 0).key == regular)
neighboring_chunk_loaded = true
ticks(1)
assert(#events == 1 and at(0, 64, 0).data == 13)

print("sculk resonance: passed")
