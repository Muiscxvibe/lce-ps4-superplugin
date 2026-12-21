-- Drive both features against a mock of the entity Tags and bucket APIs.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local age = require("lib.tadpole_age")
local tags, held, consumed, given, block = {}, 1001, 0, {}, 0
local status, handle = 0, 42
local tad, bucket = "backport:tadpole", "backport:tadpole_bucket"
local ids = {[bucket] = 1, ["minecraft:slime_ball"] = 2, ["minecraft:water_bucket"] = 3}
lce = {
  nbt = {get = function(h) return tags[h] end, merge = function(h, s) tags[h] = s end},
  world = {nearby = function() return {{entity=42, key=tad}, {entity=43, key=tad}} end},
  resolve_item = function(k) return ids[k] or -1 end,
  get_block = function() return block end,
  set_block = function(_, _, _, _, k) block = k == "minecraft:water" and 9 or 0; return 0 end,
  entity = {despawn = function() return 0 end},
  spawn_entity = function(_, k) assert(k == tad); return status, handle end,
  player = {state = function() return {selected_slot=0} end, get_slot = function() return {aux=held} end},
  consume_held_item = function() consumed = consumed + 1 end,
  give_item = function(_, k, _, aux) given[#given+1] = {k, aux} end,
}
local function events(name)
  local h = {}
  require("updates.wild." .. name).behaviour({live = function() return true end, on = function(k, f) h[k] = f end})
  return h
end
local t, f = events("tadpole"), events("frogspawn")
local e = {level=1, entity=42, attacker=1, attacker_item_id=2, x=0, y=64, z=0}
local function release()
  assert(f.ItemUseOn({level=1, player=1, item_id=1, x=0, y=63, z=0, face=1}))
end
status = -1
release()
assert(block == 0 and consumed == 0 and #given == 0)
status = 0
release()
assert(block == 9 and tags[42]:find("bp_tpage=1001") and consumed == 1)
assert(given[1][1] == "minecraft:bucket")
e.entity = 43
t.EntityTick(e)
assert(age.get(e) == 1)
e.entity = 42
t.WorldUnload()
assert(t.EntityInteract(e)) -- before first tick, preserve saved age, accelerate by 114 whole seconds
assert(age.get(e) == 3281 and consumed == 2)
t.EntityDespawn(e)
assert(not age.age[42] and age.get(e) == 3281)
t.EntityTick(e)
e.attacker_item_id = 3
assert(f.EntityInteract(e))
assert(given[2][1] == bucket and given[2][2] == 3282 and not age.age[42])
-- Hosts without a handle must never assign this age to an already tagged tadpole,
-- a different dimension, or a new world after unload.
held, handle = 7100, nil
release()
assert(age.get(e) == 3281)
e.entity, e.level = 43, 2
assert(age.get(e) == 0)
t.EntityDespawn(e)
e.level = 1
assert(age.get(e) == 7100 and tags[43]:find("bp_tpage=7100"))
release()
for i = 1, 20 do t.ServerTick() end
e.entity = 44
assert(age.get(e) == 0)
release()
t.WorldUnload()
assert(age.get(e) == 0)
print("Backport tadpole age, feeding, bucket failures, release isolation and reload passed")
