package.path = "mods/backport/scripts/?.lua;mods/backport/scripts/?/init.lua;" .. package.path
local F = require("lib.flowerbed")
local key = "backport:pink_petals"
local world, drops, consumed = {}, {}, 0
local lce = {
  block_state = function(_, x,y,z) return world[x..","..y..","..z] end,
  resolve_item = function(k) return k == "minecraft:dye" and 351 or -1 end,
  player = {state = function(p) return p end, get_slot = function(p) return p.held end},
  set_block = function(_,x,y,z,k,data) world[x..","..y..","..z] = {key=k,data=data} end,
  drop_item = function(_,x,y,z,k,n) drops[#drops+1] = {key=k,n=n} end,
  consume_held_item = function(_,n) consumed = consumed + n end,
}
_G.lce = lce
local def = F.def{id="test_petals",update="test",java="1.20",title="test",key=key,name="Petals",art=function() return "x" end}
local events = {}
def.behaviour({live=function() return true end,on=function(name,fn) events[name] = events[name] or {}; events[name][#events[name]+1] = fn end})
local function use(n, creative)
  world["0,64,0"] = {key = n == 1 and key or key.."_"..n, data=3}
  local p = {held={item_id=351,aux=15},selected_slot=0,gamemode=creative and "creative" or "survival"}
  local result = events.BlockUse[3]({player=p,level="L",x=0,y=64,z=0})
  return result, world["0,64,0"]
end
for n=1,3 do
  local result, st = use(n)
  assert(result and st.key == key.."_"..(n+1) and st.data == 3, "bone meal increments petal count and preserves facing")
end
local result, st = use(4)
assert(result and st.key == key.."_4" and #drops == 1 and drops[1].key == key and drops[1].n == 1,
  "full bed drops one petal without replacing the bed")
assert(consumed == 4, "survival consumes one bone meal per successful use")
use(2, true)
assert(consumed == 4, "creative bone meal is not consumed")
local p = {held={item_id=351,aux=0},selected_slot=0,gamemode="survival"}
assert(events.BlockUse[3]({player=p,level="L",x=0,y=64,z=0}) == nil, "other dye does not trigger growth")
print("flowerbed bonemeal: passed")
