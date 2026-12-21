-- Use the real loot feature with the host event shapes. Death lacks attacker metadata.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local d = require("updates.chase_the_skies.tears_lava_chicken_discs")
local handlers, drops, tick = {}, {}, 0
local entity_id, live = 44, true
local rider, mount, vehicle, age = "Zombie", "Chicken", 2, 1
local event = {entity=1, level=5, attacker=101, amount=2, x=-5, y=70, z=4}
local function emit(name, e) if handlers[name] then handlers[name](e or event) end end
lce = {
  player={list=function() return {100,101} end},
  entity={vehicle=function(h) assert(h==1); return vehicle end},
  world={
    state=function() return {game_time=tick} end,
    nearby=function() return {
      {entity=1,entity_id=entity_id,key=rider}, {entity=2,entity_id=45,key=mount},
      {entity=3,entity_id=46,key="Chicken"}, {entity=4,entity_id=47,key="Zombie"}
    } end
  },
  nbt={value=function(h,k) assert(h==1 and k=="IsBaby"); return age end},
  drop_item=function(level,x,y,z,key,count)
    assert(level==5 and x==-5 and y==70 and z==4 and count==1)
    drops[#drops+1]=key
  end
}
assert(d.items[1].key=="backport:music_disc_tears" and d.items[2].key=="backport:music_disc_lava_chicken")
if d.behaviour then d.behaviour({live=function() return live end, on=function(k,f) handlers[k]=f end}) end
local function hit(by)
  event.attacker=by or 101
  emit("EntityDamage")
end
local function death()
  event.attacker=nil
  emit("EntityDeath")
end
hit(); death(); death()
assert(#drops==1 and drops[1]==d.items[2].key,"no unique Lava Chicken reward for the second player's chicken jockey kill")
rider="minecraft:zombie"; mount="minecraft:chicken"
hit(100); tick=99; death()
assert(#drops==2)
hit(); tick=199; death()
hit(55); death()
hit(); vehicle=nil; death()
vehicle=2
for _,key in ipairs({"Husk","ZombieVillager","ZombiePigman","minecraft:drowned","backport:zombie"}) do
  rider=key; hit(); death()
end
rider="Zombie"; mount="Cow"; hit(); death()
mount="Chicken"; age=0; hit(); death()
age=nil; hit(); death()
age=1; hit(); emit("EntityDespawn"); death()
hit(); emit("WorldUnload",{}); death()
hit(); entity_id=99; death()
hit(); event.level=6; death(); event.level=5
hit(); live=false; death(); live=true
event.amount=0; hit(); death()
assert(#drops==2,"ineligible or stale kill credited")
print("Lava Chicken player attribution, mount, age, credit expiry and lifecycle checks passed")
