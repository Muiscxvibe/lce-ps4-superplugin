-- Farm animal variants (Java 1.21.5): biome rule, clone replacement, the variant egg of a laying chicken, thrown eggs.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local F = require("updates.spring_to_life.farm_variants")
local n = 0
local function ok(c, m) n = n + 1; if not c then error("FAIL: " .. m, 2) end end
ok(#F.entities == 6 and F.entities[1].key == "backport:cold_cow" and F.entities[6].key == "backport:warm_chicken", "six clone types")
for _, e in ipairs(F.entities) do ok(e.base_mob == F.MOBS[e.key:match("_(%a+)$")] and e.model == e.key:match("^backport:(.*)$") and e.category == 0, e.key .. " base / model") end
ok(F.items[1].key == "backport:blue_egg" and F.items[2].key == "backport:brown_egg" and F.items[1].max_stack == 16 and F.items[1].throwable, "egg items")
ok(F.variant_of_biome("minecraft:snowy_plains") == "cold" and F.variant_of_biome("taiga") == "cold" and F.variant_of_biome("minecraft:end_highlands") == "cold" and F.variant_of_biome("minecraft:deep_dark") == "cold", "cold biomes")
ok(F.variant_of_biome("minecraft:desert") == "warm" and F.variant_of_biome("minecraft:jungle") == "warm" and F.variant_of_biome("savanna_plateau") == "warm" and F.variant_of_biome("minecraft:nether_wastes") == "warm" and F.variant_of_biome("minecraft:badlands") == "warm" and F.variant_of_biome("minecraft:mangrove_swamp") == "warm", "warm biomes")
ok(F.variant_of_biome("minecraft:plains") == nil and F.variant_of_biome("minecraft:forest") == nil and F.variant_of_biome(nil) == nil, "temperate elsewhere")
ok(F.egg_of("cold") == "backport:blue_egg" and F.egg_of("warm") == "backport:brown_egg" and F.egg_of(nil) == "minecraft:egg", "egg of a variant")
ok(F.hatch(function(n) return 1 end) == 0 and F.hatch(function(n) return 0 end) == 4 and F.hatch(function(n) return n == 8 and 0 or 5 end) == 1, "hatch 0 / 1 / 4")
ok(F.lay_time(function(n) ok(n == 6000, "nextInt(6000)"); return 0 end) == 6000, "egg timer 6000 + nextInt(6000)")
ok(F.lays(false, false, 0) and not F.lays(true, false, 0) and not F.lays(false, true, 0) and not F.lays(false, false, 1), "lays only grown, not a jockey, at 0")
local st, ang = F.flap_step({flap = 0, speed = 0, flapping = 0}, false)
ok(math.abs(st.speed - 1.0) < 1e-9 and math.abs(st.flapping - 0.9) < 1e-9 and math.abs(st.flap - 1.8) < 1e-9 and math.abs(ang - (math.sin(1.8) + 1) * 1.0) < 1e-9, "flap: in the air speed +1.2 (clamped 1), flapping 1 x 0.9, flap += 1.8")
local st2, ang2 = F.flap_step(st, true)
ok(math.abs(st2.speed - 0.7) < 1e-9 and math.abs(st2.flapping - 0.81) < 1e-9, "on the ground the speed falls by 0.3 and the flapping decays")
ok(F.child_variant({}, function() return 0 end) == nil and F.child_variant({"cold"}, function() return 0 end) == "cold" and F.child_variant({"cold", "warm"}, function() return 1 end) == "warm"
   and F.child_variant({"cold", "temperate"}, function() return 1 end) == nil and F.child_variant({"temperate", "temperate"}, function() return 0 end) == nil, "a baby takes one parent's variant at random")
-- on a fake game
local handlers, spawned, merged, dropped, sched, ages = {}, {}, {}, {}, {}, {}
local biome_key = "minecraft:desert"
local keys = {[1] = "minecraft:cow", [2] = "minecraft:pig", [3] = "minecraft:chicken", [4] = "backport:cold_chicken", [5] = "backport:warm_cow"}
lce = {
  world = {nearby = function() local o = {}; for h, k in pairs(keys) do o[#o + 1] = {entity = h, key = k} end return o end, biome_at = function() return 7 end},
  biome_info = function() return {key = biome_key} end,
  spawn_entity = function(_, key) spawned[#spawned + 1] = key; return 0, 100 + #spawned end,
  entity = {get_age = function(h) return h == 3 and -5000 or 0 end, set_age = function(h, a) ages[h] = a; return 0 end, despawn = function() return 0 end},
  entity_nbt_get = function(h, p) return ({Health = 9.0, Saddle = 1})[p] end,
  nbt = {merge = function(h, s) merged[h] = s; return 0 end},
  schedule = function(t, f) sched[#sched + 1] = f end, resolve_item = function(k) return ({["backport:blue_egg"] = 900, ["backport:brown_egg"] = 901})[k] or 0 end,
  drop_item = function(_, x, y, z, k) dropped[#dropped + 1] = k; return 0 end, play_sound = function() return 0 end,
}
lce.nbt.merge = function(h, sn) merged[h] = (merged[h] and merged[h] .. "|" or "") .. sn; return 0 end
lce.entity_nbt_get = function(h, p) return ({Health = 9.0, Saddle = 1, CustomName = "Bessie", CustomNameVisible = 1, ["Leash/X"] = 5, ["Leash/Y"] = 64, ["Leash/Z"] = 7})[p] end
F.behaviour({live = function() return true end, on = function(k, f) local old = handlers[k]; handlers[k] = old and function(ev) old(ev); f(ev) end or f end})
handlers.EntitySpawn({type = "cow", entity = 1, level = 1, x = 0, y = 64, z = 0}); sched[1]()
ok(spawned[1] == "backport:warm_cow", "a stock cow in a desert becomes a warm cow")
handlers.EntitySpawn({type = "pig", entity = 2, level = 1, x = 0, y = 64, z = 0}); sched[2]()
ok(spawned[2] == "backport:warm_pig" and merged[102]:find("Saddle:1b", 1, true) and merged[102]:find("Health:9.000f", 1, true), "pig: variant, health and saddle kept")
ok(merged[102]:find('CustomName:"Bessie"', 1, true) and merged[102]:find("CustomNameVisible:1b", 1, true) and merged[102]:find("Leash:{X:5,Y:64,Z:7}", 1, true), "custom name and a fence leash are kept")
biome_key = "minecraft:snowy_plains"
handlers.EntitySpawn({type = "chicken", entity = 3, level = 1, x = 0, y = 64, z = 0}); sched[3]()
ok(spawned[3] == "backport:cold_chicken" and ages[103] == -5000 and merged[103]:find("EggLayTime", 1, true), "baby chicken: cold clone, age kept, stock egg timer parked")
biome_key = "minecraft:plains"
handlers.EntitySpawn({type = "cow", entity = 1, level = 1, x = 0, y = 64, z = 0}); ok(#spawned == 3, "a seen cow is not replaced twice")
keys[1] = "minecraft:cow"; handlers.EntityDespawn({entity = 1}); handlers.EntitySpawn({type = "cow", entity = 1, level = 1, x = 0, y = 64, z = 0}); sched[4]()
ok(#spawned == 3, "temperate biome: nothing")
handlers.EntitySpawn({type = "cow", entity = 5, level = 1, x = 0, y = 64, z = 0}); sched[5](); ok(#spawned == 3, "a clone is left alone")
-- the laying chicken (entity 4 is a cold clone): drops a blue egg after its timer
handlers.EntitySpawn({type = "chicken", entity = 4, level = 1, x = 0, y = 64, z = 0}); sched[6]()
math.random = function(a, b) return 0 end
for _ = 1, 6100 do handlers.EntityTick({entity = 4, level = 1, x = 0, y = 64, z = 0}) end
ok(dropped[1] == "backport:blue_egg", "a cold chicken lays a blue egg")
-- thrown eggs
local before = #spawned
handlers.ProjectileHit({item_id = 900, level = 1, x = 3, y = 64, z = 3})
ok(#spawned == before + 4 and spawned[#spawned] == "backport:cold_chicken" and ages[100 + #spawned] == -24000, "a blue egg hatches four cold chicks when both rolls hit")
handlers.ProjectileHit({item_id = 901, level = 1, x = 3, y = 64, z = 3})
ok(spawned[#spawned] == "backport:warm_chicken", "a brown egg hatches warm chicks")
local n2 = #spawned
math.random = function(a, b) return 3 end
handlers.ProjectileHit({item_id = 901, level = 1, x = 3, y = 64, z = 3})
ok(#spawned == n2, "most eggs hatch nothing")
-- a stock egg that hit a moment ago: the stock chick stays temperate even in a desert
keys[6] = "minecraft:chicken"; biome_key = "minecraft:desert"
lce.resolve_item = function(k) return ({["backport:blue_egg"] = 900, ["backport:brown_egg"] = 901, ["minecraft:egg"] = 344})[k] or 0 end
handlers.ServerTick(); handlers.ProjectileHit({item_id = 344, level = 1, x = 2, y = 64, z = 2})
local cnt = #spawned
lce.entity.get_age = function() return -24000 end
handlers.EntitySpawn({type = "chicken", entity = 6, level = 1, x = 2, y = 64, z = 2}); sched[#sched]()
ok(#spawned == cnt, "a stock egg's chick stays temperate")
-- a breeding baby: its two parents are a cold and a warm cow -> one of the two variants
keys = {[7] = "backport:cold_cow", [8] = "backport:warm_cow", [9] = "minecraft:cow"}
lce.world.nearby = function() local o = {}; for h, k in pairs(keys) do o[#o + 1] = {entity = h, key = k, living = true} end table.sort(o, function(a, b) return a.entity < b.entity end) return o end
lce.entity.get_age = function(h) return h == 9 and -20000 or 0 end
math.random = function(a, b) return 1 end
handlers.EntitySpawn({type = "cow", entity = 9, level = 1, x = 0, y = 64, z = 0}); sched[#sched]()
ok(spawned[#spawned]:match("^backport:(%a+)_cow$") == "warm" and ages[100 + #spawned] == -20000, "a baby takes a parent's variant")
print("farm variants: " .. n .. " checks ok")
