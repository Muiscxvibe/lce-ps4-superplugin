-- Zombified piglin (Java 26.3 model): a stock pigman that appears is replaced by the clone with the piglin model; the clone's arms follow its target.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local F = require("updates.nether.zombified_piglin")
local n = 0
local function ok(c, m) n = n + 1; if not c then error("FAIL: " .. m, 2) end end
local e1 = F.entities[1]
ok(e1.key == "backport:zombified_piglin" and e1.base_mob == "minecraft:zombie_pigman" and e1.model == "zombified_piglin" and e1.max_health_milli == 20000 and e1.move_speed_milli == 230 and e1.attack_damage_milli == 5000, "registration with Java's stats")
ok(F.should_replace("minecraft:zombie_pigman") and not F.should_replace("backport:piglin") and not F.should_replace("backport:zombified_piglin") and not F.should_replace(nil), "only the stock pigman is replaced")
ok(F.ingot_chance(0) == 0.025 and F.ingot_chance(1) == 0.035 and math.abs(F.ingot_chance(3) - 0.055) < 1e-12, "exact gold ingot chance")
ok(F.arms_lowered(true, 283) and not F.arms_lowered(false, 283) and not F.arms_lowered(true, 0), "a baby with a weapon lowers its arms")
ok(F.aggressive_factor(true) == 1.0 and F.aggressive_factor(false) == 0.0, "aggressive factor")
local merged, dropped, targets = nil, {}, {}
local handlers, spawned, despawned, ages, helds, factors, scheduled = {}, {}, {}, {}, {}, {}, {}
lce = {
  world = {nearby = function() return {{entity = 1, key = "minecraft:zombie_pigman"}, {entity = 2, key = "backport:piglin"}, {entity = 3, key = "backport:zombified_piglin"}} end},
  spawn_entity = function(_, key, x, y, z) spawned[#spawned + 1] = {key, x, y, z}; return 0, 90 end,
  entity = {get_age = function(h) return h == 1 and -12000 or 0 end, set_age = function(h, a) ages[h] = a; return 0 end, despawn = function(h) despawned[#despawned + 1] = h; return 0 end,
    get_held_item = function() return {item = 283, aux = 0, count = 1} end, set_held_item = function(h, i, a, c) helds[h] = {i, a, c}; return 0 end,
    get_target = function(h) return (h == 3 or h == 1) and 5 or nil end, set_target = function(h, t) targets[h] = t; return 0 end},
  entity_nbt_get = function(h, path) return ({Health = 14.5, Anger = 120, IsBaby = 1})[path] end,
  nbt = {merge = function(h, snbt) merged = snbt; return 0 end}, drop_item = function(_, x, y, z, k) dropped[#dropped + 1] = k; return 0 end,
  schedule = function(t, f) scheduled[#scheduled + 1] = {t, f} end,
  entity_id = function(h) return 100 + h end, entity_model_param_id = function(id, kind, v) factors[#factors + 1] = {id, kind, v} end, send_payload = function() end, register_channel = function() end,
}
F.behaviour({live = function() return true end, on = function(k, f) handlers[k] = f end})
handlers.EntitySpawn({type = "zombie_pigman", entity = 1, level = 1, x = 10.5, y = 70, z = -3.5})
ok(#scheduled == 1 and #spawned == 0, "the replacement waits for the world to know the mob")
scheduled[1][2]()
ok(#spawned == 1 and spawned[1][1] == "backport:zombified_piglin" and spawned[1][2] == 10 and spawned[1][4] == -4, "the clone appears at the pigman's cell")
ok(helds[90][1] == 283 and despawned[1] == 1, "held item is kept, the stock pigman goes")
ok(merged and merged:find("IsBaby:1b", 1, true) and merged:find("Health:14.500f", 1, true) and merged:find("Anger:120s", 1, true) and targets[90] == 5, "baby flag, health, anger time and target are carried over: " .. tostring(merged))
handlers.EntitySpawn({type = "zombie_pigman", entity = 2, level = 1, x = 0, y = 64, z = 0}); scheduled[2][2]()
handlers.EntitySpawn({type = "zombie_pigman", entity = 3, level = 1, x = 0, y = 64, z = 0}); scheduled[3][2]()
ok(#spawned == 1, "piglins and clones are left alone")
handlers.EntityTick({entity = 3, level = 1, x = 0, y = 64, z = 0})
ok(factors[1] and factors[1][1] == 103 and factors[1][2] == 4 and factors[1][3] == 255, "a pigman with a target holds its arms high (factor 1 = 255)")
handlers.EntityTick({entity = 3, level = 1, x = 0, y = 64, z = 0})
local k4 = 0; for _, f in ipairs(factors) do if f[2] == 4 then k4 = k4 + 1 end end
ok(k4 == 1, "sent only when it changes")
math.random = function() return 0.0 end
handlers.EntitySpawn({type = "zombie_pigman", entity = 3, level = 1, x = 0, y = 64, z = 0})
handlers.EntityTick({entity = 3, level = 1, x = 0, y = 64, z = 0})
handlers.EntityDeath({entity = 3, level = 1, x = 0, y = 64, z = 0, by_player = true, looting = 0})
ok(dropped[1] == "minecraft:gold_ingot", "a player kill rolls the ingot")
print("zombified piglin: " .. n .. " checks ok")
