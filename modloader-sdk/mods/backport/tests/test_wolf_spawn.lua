-- Exercise spawn before the first nearby scan, then refresh from legacy and namespaced keys.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local W = require("updates.armored_paws.wolf_variants")
local ED = require("lib.entity_data")
local handlers, tags, sent, ages = {}, {}, {}, {[1]=-24000,[2]=100,[3]=0,[4]=-10}
local nearby = {
  {entity=1,key="Wolf",x=0,y=70,z=0},
  {entity=4,key="Wolf",x=1,y=70,z=0},
  {entity=2,key="Wolf",x=2,y=70,z=0},
  {entity=3,key="minecraft:wolf",x=3,y=70,z=0},
  {entity=5,key="minecraft:cow",x=4,y=70,z=0}
}
local live = true
lce = {
  world = {nearby=function() return nearby end, biome_at=function(x) return x end},
  biome_info=function(id) return {key=id == 2 and "minecraft:forest" or id == 3 and "minecraft:savanna" or "minecraft:plains"} end,
  player={list=function() return {10,11} end,state=function() return {x=0,y=70,z=0} end},
  entity={get_age=function(h) return ages[h] end},
  entity_id=function(h) return 40+h end,
  entity_model_param_id=function(id,kind,value)
    assert(kind==7)
    sent[#sent+1]={id,value}
  end,
  nbt={
    get=function(h) return tags[h] or "[]" end,
    merge=function(h,s) tags[h]=s; return 0 end
  }
}
W.behaviour({live=function() return live end,on=function(k,f) handlers[k]=f end})
local function spawn(h,kind)
  if handlers.EntitySpawn then handlers.EntitySpawn({type=kind or "wolf",entity=h,x=0,y=70,z=0,level=1}) end
end
local random = math.random
math.random = function(a,b) assert(a==0 and b==1); return 0 end
spawn(1)
assert(#sent==1 and sent[1][1]==41 and sent[1][2]==7,"baby should immediately inherit the nearest adult's woods skin")
assert(ED.find(1,"wv")=="7")
math.random = function() error("a saved variant must not reroll") end
spawn(1)
assert(#sent==2 and sent[2][2]==7)
spawn(5,"cow")
live=false; spawn(6)
assert(#sent==2 and not tags[5] and not tags[6])
live=true
handlers.EntityDespawn({entity=1})
tags[1]='["backport:wv3"]'
spawn(1)
assert(sent[#sent][2]==3)
handlers.WorldUnload({})
tags[1]='["backport:wv8"]'
tags[4]='["backport:wv1"]'
sent={}
for i=1,W.REFRESH_TICKS do handlers.ServerTick() end
assert(#sent==4 and sent[1][2]==8,"both players should share one refresh per wolf")
assert(ED.find(2,"wv")=="7" and ED.find(3,"wv")=="2")
-- The second parent can also win, with the saved skin taking precedence over
-- both the biome and a stale periodic refresh.
tags[3]='["backport:wv9"]'
ages[7]=-24000
math.random=function(a,b) assert(a==0 and b==1); return 1 end
spawn(7)
assert(ED.find(7,"wv")=="9")
math.random=random
print("Wolf spawn, parental variants, saved skins, legacy keys and two-player refresh passed")
