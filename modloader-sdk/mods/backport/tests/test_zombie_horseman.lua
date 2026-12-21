-- Zombie horseman (Java 1.21.11): a natural zombie horse (the clone type) gets a zombie rider with an iron spear once; a stock zombie horse never does.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local F = require("updates.mounts_of_mayhem.zombie_horseman")
local n = 0
local function ok(c, m) n = n + 1; if not c then error("FAIL: " .. m, 2) end end
local e1 = F.entities[1]
ok(e1.key == "backport:zombie_horse" and e1.base_mob == "minecraft:zombie_horse" and e1.category == 1 and e1.spawn_weight == 5 and e1.min_group == 1 and e1.max_group == 1 and not e1.spawn_egg, "registration: monster weight 5, group 1, no egg")
ok(#e1.spawn_biomes == 7 and e1.drops[1].item == "minecraft:rotten_flesh" and e1.drops[1].min == 2 and e1.drops[1].max == 3 and e1.drops[1].looting_bonus == 1, "biomes and loot")
ok(F.wants_rider(nil, false) and not F.wants_rider(true, false) and not F.wants_rider(nil, true), "one roll")
local handlers, mounted, spawned, held, tags, adopted = {}, {}, {}, {}, {}, {}
package.loaded["updates.mounts_of_mayhem.spears"] = {running = true, adopt = function(h) adopted[#adopted + 1] = h; return true end}
lce = {
  world = {nearby = function() return {{entity = 1, key = "backport:zombie_horse"}, {entity = 2, key = "minecraft:zombie_horse"}} end},
  spawn_entity = function(_, key) spawned[#spawned + 1] = key; return 0, 50 + #spawned end,
  entity = {mount = function(r, v) mounted[#mounted + 1] = {r, v}; return 0 end, set_held_item = function(h, id) held[#held + 1] = {h, id}; return 0 end},
  resolve_item = function(k) return k == "backport:iron_spear" and 700 or 0 end,
  nbt = {get = function(h) return tags[h] or "[]" end, merge = function(h, s) tags[h] = s; return 0 end},
}
F.behaviour({live = function() return true end, on = function(k, f) handlers[k] = f end})
handlers.EntitySpawn({type = "zombie_horse", entity = 2, level = 1, x = 0, y = 64, z = 0})
ok(#spawned == 0, "a stock zombie horse gets no rider")
handlers.EntitySpawn({type = "zombie_horse", entity = 1, level = 1, x = 0, y = 64, z = 0})
ok(#spawned == 1 and spawned[1] == "minecraft:zombie" and mounted[1][1] == 51 and mounted[1][2] == 1, "the clone gets a zombie that rides it")
ok(held[1][1] == 51 and held[1][2] == 700 and adopted[1] == 51, "the iron spear in its hand, the spear goal adopted")
handlers.EntitySpawn({type = "zombie_horse", entity = 1, level = 1, x = 0, y = 64, z = 0})
ok(#spawned == 1, "once per horse")
handlers.EntityDeath({entity = 1})
tags[1] = '{Tags:["backport:horseman_rolled"]}'
handlers.EntitySpawn({type = "zombie_horse", entity = 1, level = 1, x = 0, y = 64, z = 0})
ok(#spawned == 1, "a reloaded horse that already rolled keeps its saved rider")
print("zombie horseman: " .. n .. " checks ok")
