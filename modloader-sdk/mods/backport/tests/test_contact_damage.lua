-- The shared event fires on unrelated blocks too. Each local player must be safe on grass.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local bus = require("lib.bus").new(print)
local berries = require("updates.vp_leftovers.sweet_berries")
local now, blocks, damage, effects = 0, {}, {0,0}, {0,0}
lce = {
  world={state=function() return {game_time=now} end},
  block_state=function(_, x) return blocks[x] end,
  damage_entity=function(entity, n) damage[entity] = damage[entity] + n end,
  add_effect=function(entity, effect) if effect.effect == "minecraft:wither" then effects[entity] = effects[entity] + 1 end end
}
local nearby = {{entity=1,living=true,player=true},{entity=2,living=true,player=true}}
local motion, slowed = {{0.1,0.5,-0.2},{-0.2,0.0,0.1}}, {}
lce.world.nearby = function() return nearby end
lce.entity = {get_motion=function(h) return table.unpack(motion[h]) end}
lce.set_motion = function(h,x,y,z) slowed[#slowed+1] = {h,x,y,z} end
for _,d in ipairs({berries, require("updates.nether.soul_fire_torch"), (require("updates.vp_leftovers.flowers"))}) do
  d.behaviour({live=function() return true end, on=function(k,f) bus:on(k,d.id,f) end})
end
local function touch(player,key,id)
  blocks[player] = {key=key,id=id,data=0}
  bus:dispatch("BlockEntityInside",{level=1,x=player,y=65,z=0,entity=player,block_id=id})
end
for _,key in ipairs({"minecraft:grass","minecraft:tallgrass","backport:short_dry_grass","backport:tall_dry_grass",
                     "backport:copper_block","backport:mud","backport:cornflower",berries.STAGE[1]}) do
  touch(1,key,258); touch(2,key,514)
  assert(damage[1]==0 and damage[2]==0, key .. " damaged a player")
  now = now + 20
end
-- A hazard in the neighboring cell must not affect an entity whose event
-- coordinates still identify harmless grass. This also exercises the event
-- block-id check against the current state at the exact contacted position.
blocks[1] = {key="minecraft:grass",id=258,data=0}
blocks[2] = {key=berries.STAGE[4],id=770,data=0}
bus:dispatch("BlockEntityInside",{level=1,x=1,y=65,z=0,entity=1,block_id=770})
assert(damage[1] == 0 and effects[1] == 0, "neighboring berry bush leaked damage into grass contact")
for i=2,4 do
  touch(1,berries.STAGE[i],770); touch(2,berries.STAGE[i],770)
  touch(1,berries.STAGE[i],770)
  assert(damage[1]==i-1 and damage[2]==i-1)
  now = now + 20
end
touch(1,"backport:soul_fire",1026)
touch(2,"backport:short_dry_grass",258)
assert(damage[1]==5 and damage[2]==3 and bus.errors==0)
touch(1,"backport:wither_rose",1282)
assert(effects[1] == 1 and effects[2] == 0, "wither rose effect applies only to its contacted entity")
now = now + 20
motion = {{0,0,0},{0,1,0}}
touch(1,berries.STAGE[4],770); touch(2,berries.STAGE[4],770)
assert(damage[1]==5 and damage[2]==3, "stationary or vertical-only movement caused thorn damage")
assert(#slowed==10, "all bush ages slow at most once per tick, grass never slows")
assert(math.abs(slowed[1][2]-0.08)<1e-6 and slowed[1][3]==0.375 and math.abs(slowed[1][4]+0.16)<1e-6)
now = now + 20
motion = {{0.00299,0,-0.00299},{0,0,-0.003000000026077032}}
touch(1,berries.STAGE[4],770); touch(2,berries.STAGE[4],770)
assert(damage[1]==5 and damage[2]==4, "threshold is per axis, not total distance")
for _,mob in ipairs({{key="backport:fox",living=true},{key="backport:bee",living=true},{living=false}}) do
  now = now + 20
  mob.entity=2
  nearby[2]=mob
  touch(2,berries.STAGE[4],770)
end
assert(damage[2]==4 and #slowed==12 and bus.errors==0)
bus:dispatch("WorldUnload",{})
now=0
nearby[2]={entity=2,living=true,player=true}
touch(2,berries.STAGE[4],770)
assert(damage[2]==5 and bus.errors==0)
now=20
touch(2,berries.STAGE[1],770); touch(2,berries.STAGE[4],771)
assert(damage[2]==6 and #slowed==14, "a young bush must not shield a neighbouring grown bush")
print("Two-player grass, harmless blocks, berry stages and soul fire passed")
