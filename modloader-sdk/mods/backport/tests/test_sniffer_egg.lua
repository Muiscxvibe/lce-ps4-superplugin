package.path = "mods/backport/scripts/?.lua;mods/backport/tests/?.lua;" .. package.path
local mock = require("mock_lce")
local game = mock.new()
lce = game.lce
local def = require("updates.trails_tales.sniffer_egg")
local egg, cracked, ready = "backport:sniffer_egg", "backport:sniffer_egg_1", "backport:sniffer_egg_2"
local handlers, ages = {}, {}
local function earliest(lo, hi) assert(lo == 0 and hi == 299); return lo end
local function latest(lo, hi) assert(lo == 0 and hi == 299); return hi end
assert(def.step_delay(false, earliest) == 8000 and def.step_delay(false, latest) == 8299)
assert(def.step_delay(true, earliest) == 4000 and def.step_delay(true, latest) == 4299)
for _, b in ipairs(def.blocks) do assert(table.concat(b.box, ",") == "1,0,2,15,16,14") end
def.behaviour({live = function() return true end, on = function(n, f) handlers[n] = f end})
local rng = math.random
math.random = earliest
local a, b = {level = 1, x = 0, y = 64, z = 1}, {level = 1, x = 1, y = 64, z = 1}
lce.resolve_block = function(k) assert(k == "backport:moss_block"); return 302 end
lce.get_block = function(_, x, y) return y == 63 and x == 1 and 302 or 0 end
lce.entity = {set_age = function(e, n) ages[e] = n end}
local function set(e, k) game.place(e.x, e.y, e.z, k, 0) end
local function key(e) local s = lce.block_state(1, e.x, e.y, e.z); return s and s.key end
local function at(t) game.game_time = t; handlers.ServerTick() end
set(a, egg); set(b, egg); handlers.BlockPlace(a); handlers.BlockPlace(b)
at(3999); assert(key(a) == egg and key(b) == egg)
handlers.BlockTick(b) -- a random tick must not restart the timer
at(4000); assert(key(a) == egg and key(b) == cracked)
handlers.WorldUnload()
require("lib.levels").forget_all() -- main.lua clears the level map after all features flush
handlers.BlockTick(a) -- rediscover both stored timers for this level
at(7999); assert(key(a) == egg and key(b) == cracked)
at(8000); assert(key(a) == cracked and key(b) == ready)
local calls = 0
lce.spawn_entity = function(_, k, x)
  assert(k == "backport:sniffer" and x == 1)
  calls = calls + 1
  if calls == 1 then return -1 end
  return 0, 111
end
at(12000); assert(key(b) == ready and calls == 1)
at(12019); assert(calls == 1)
at(12020); assert(not key(b) and calls == 2 and ages[111] == -48000)
handlers.BlockBroken(a)
set(a, "minecraft:air")
at(24000); assert(calls == 2 and next(game.world_store) == nil)
-- Breeding only cancels the newborn after the replacement egg was placed.
lce.world.nearby = function() return {{entity = 10, key = "backport:sniffer"}} end
lce.entity.get_age = function() return -24000 end
local spawn = {entity = 10, level = 1, type = "polar_bear", x = 0, y = 64, z = 1}
local set_block = lce.set_block
lce.set_block = function() return -1 end
assert(not handlers.EntitySpawn(spawn))
lce.set_block = set_block
assert(handlers.EntitySpawn(spawn) and key(a) == egg)
at(32000); assert(key(a) == cracked)
math.random = rng
print("Sniffer eggs: dimensions, delays, moss, reload, hatching, retry and breeding passed")
