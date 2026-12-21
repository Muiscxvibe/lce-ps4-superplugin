-- Piglin / brute decisions (nether/piglin.lua) against a fake lce. Run: lua54 test_piglin.lua <mod dir>
local MOD = arg[1]
package.path = MOD .. "/scripts/?.lua;" .. package.path
local fails, n = 0, 0
local function check(c, m) n = n + 1; if not c then fails = fails + 1; print("FAIL " .. m) end end
local IDS = {["minecraft:gold_ingot"] = 266, ["minecraft:golden_helmet"] = 314, ["minecraft:golden_sword"] = 283, ["minecraft:iron_boots"] = 309,
             ["minecraft:potion"] = 373, ["minecraft:gravel"] = 13, ["backport:blackstone"] = 9001}
local players = {P = {x = 5, y = 64, z = 0, gamemode = "survival", slots = {}}}
local targets, held, drops, consumed, spawned, despawned, attrs = {}, {}, {}, 0, {}, {}, {}
local dim = "nether"
lce = {
  resolve_item = function(k) return IDS[k] end,
  world = {state = function() return {dimension = dim} end,
           nearby = function() return {{entity = "G", key = "backport:piglin", x = 0, y = 64, z = 0}, {entity = "H", key = "backport:hoglin", x = 3, y = 64, z = 0}} end},
  player = {state = function(p) return players[p] end, list = function() return {"P"} end,
            get_slot = function(p, s) return players[p].slots[s] end},
  entity = {get_target = function(m) return targets[m] end, set_target = function(m, t) targets[m] = t; return 0 end,
            set_held_item = function(m, id) held[m] = id; return 0 end, get_age = function() return 0 end, despawn = function(m) despawned[#despawned + 1] = m; return 0 end,
            set_attribute = function(m, a, v) attrs[#attrs + 1] = {a, v}; return 0 end},
  container = {drop = function(x, y, z, id, aux, c) drops[#drops + 1] = {id, aux, c} end},
  consume_held_item = function() consumed = consumed + 1 end,
  spawn_entity = function(...) spawned[#spawned + 1] = {...}; return 0 end,
}
local def = require("updates.nether.piglin")
-- the table: every entry resolves to an item here, weights sum like the loot table over the entries that exist
local seen, sum = {}, 0
for i = 1, 400 do
  local id, aux, c = def.roll(function(k) return math.random(k) end, lce.resolve_item)
  check(id and c >= 1, "a roll gives an item")
  seen[id] = true
end
check(seen[309] and seen[13], "iron boots and gravel come up")
local w, _, cnt = def.roll(function(k) return k end, lce.resolve_item)   -- the last entry that resolves: blackstone 8..16 with the top roll
check(w == 9001 and cnt == 16, "top roll takes the last entry at its maximum count " .. tostring(w) .. " " .. tostring(cnt))
check(def.wearing_gold({1, 314}, {[314] = true}) and not def.wearing_gold({1, 2}, {[314] = true}), "gold armour test")
local handlers = {}
def.behaviour({live = function() return true end, on = function(n, f) handlers[n] = f end})
local E = {entity = "G", x = 0, y = 64, z = 0, level = 0, tick = 0}
local function tick() E.tick = E.tick + 20; handlers.EntityTick(E) end
tick()
check(held.G == 283 and targets.G == "P", "armed with a golden sword, hostile to a player without gold")
targets.G = nil; players.P.slots[39] = {item_id = 314}
tick(); check(targets.G == "H", "a player in gold is left alone; it hunts the hoglin instead")
targets.G = "P"; tick(); check(targets.G == nil or targets.G == "H", "a target that put gold on is let go")
-- barter
targets.G = nil
handlers.EntityInteract({entity = "G", attacker = "P", attacker_item_id = 266, x = 0, y = 64, z = 0})
check(consumed == 1 and attrs[#attrs][2] == 0.0, "gold ingot: used up, the piglin stands still")
for _ = 1, 6 do tick() end
check(#drops == 1 and attrs[#attrs][2] == 0.35, "after 120 ticks it drops the loot and walks again")
-- zombification outside the Nether
dim = "overworld"
for _ = 1, 15 do tick() end
check(#spawned == 1 and spawned[1][2] == "minecraft:zombie_pigman" and despawned[1] == "G", "an Overworld piglin turns into a zombified piglin after 300 ticks")
print(string.format("piglin tests: %d checks, %d failures", n, fails))
os.exit(fails == 0 and 0 or 1)
