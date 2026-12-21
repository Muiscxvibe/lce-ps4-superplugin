package.path = "mods/backport/scripts/?.lua;mods/backport/tests/?.lua;" .. package.path
local mock = require("mock_lce")
local game = mock.new()
lce = game.lce
local handlers = {}
require("updates.wild.frogspawn").behaviour({live=function() return true end, on=function(k,f) handlers[k]=f end})
local egg = "backport:frogspawn"
local count, rolls, dry = 0, 0, {}
local rng = math.random
math.random = function(lo, hi)
  if lo == 2 then assert(hi == 6); return count == 0 and 2 or 6 end
  assert(lo == 3600 and hi == 11999)
  rolls = rolls + 1
  return rolls == 1 and hi or lo
end
lce.spawn_entity = function(_, key, x, y)
  assert(key == "backport:tadpole" and y == 63 and (x == 1 or x == 2))
  count = count + 1
  return 0
end
lce.get_block = function(_, x, y) return y == 63 and not dry[x] and 9 or 0 end
local function at(t) game.game_time=t; handlers.ServerTick() end
local function place(x)
  local e = {level=1,x=x,y=64,z=1}
  game.place(x,64,1,egg,0)
  handlers.BlockPlace(e)
  return e
end
local a,b,c,d = place(1), place(2), place(3), place(4)
handlers.BlockBroken(c)
game.place(3,64,1,"minecraft:air",0)
dry[4] = true
handlers.BlockNeighbor(d)
assert(not lce.block_state(1,4,64,1))
at(3599)
assert(count == 0 and rolls == 4)
handlers.WorldUnload()
require("lib.levels").forget_all()
handlers.BlockTick(a)
handlers.BlockTick(b)
assert(rolls == 4)
local set = lce.set_block
lce.set_block = function() return -1 end
at(3600)
lce.set_block = set
at(3619)
assert(count == 0)
at(3620)
assert(count == 2 and not lce.block_state(1,2,64,1))
at(11998)
assert(count == 2)
at(11999)
assert(count == 8 and next(game.world_store) == nil)
place(5)
dry[5] = true
at(15599)
assert(count == 8 and not lce.block_state(1,5,64,1) and next(game.world_store) == nil)
math.random = rng
print("Frogspawn deadlines, reload, retries, support checks and hatch counts passed")
