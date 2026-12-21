-- Spears (Java 26.3 KineticWeapon): the rule functions with hand-worked numbers, the registered items and recipes, a charge through the behaviour with a mock world, and SpearUseGoal.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local R = require("lib.spear_rules")
local fails, n = 0, 0
local function eq(a, b, what) n = n + 1; if a ~= b then fails = fails + 1; print("FAIL " .. what .. ": got " .. tostring(a) .. ", want " .. tostring(b)) end end
local function near(a, b, what) n = n + 1; if math.abs(a - b) > 1e-9 then fails = fails + 1; print("FAIL " .. what .. ": got " .. tostring(a) .. ", want " .. tostring(b)) end end

-- the seven materials
eq(#R.MATERIALS, 7, "seven spears")
local iron = R.BY_ID.iron
eq(R.use_duration(iron), 12 + 225, "iron: computeDamageUseDuration = delay + damage condition")
eq(R.use_duration(R.BY_ID.netherite), 8 + 175, "netherite use duration")
-- Condition.test: the tick limit, then the speed limits scaled by the mob factor
eq(R.test({225, 0, 4.6}, 225, 0, 4.6, 1.0), true, "condition: all limits inclusive")
eq(R.test({225, 0, 4.6}, 226, 0, 9, 1.0), false, "condition: past the tick limit")
eq(R.test({135, 5.1, 0}, 10, 5.0, 0, 1.0), false, "condition: too slow")
eq(R.test({135, 5.1, 0}, 10, 1.1, 0, 0.2), true, "condition: a mob's limits are 0.2 x")
-- a player charging at 10 blocks/s straight into a still target, 8 ticks after the delay: knockback and damage, no dismount (11 needed): 1 + floor(10 * 0.95)
local r = R.stab(iron, 20, {0, 0, 1}, {0, 0, 10}, {0, 0, 0}, true, 1.0)
eq(r and r.damage, 10, "iron stab: 1 + floor(10 * 0.95)"); eq(r.knockback, true, "iron stab: knocks back"); eq(r.dismount, false, "iron stab: 10 < 11 does not dismount"); eq(r.hurt, true, "iron stab: hurts")
eq(R.stab(iron, 11, {0, 0, 1}, {0, 0, 10}, {0, 0, 0}, true, 1.0), nil, "before the delay nothing happens")
eq(R.stab(iron, 20, {0, 0, 1}, {0, 0, 4}, {0, 0, 0}, true, 1.0), nil, "too slow for anything (damage needs 4.6 relative)")
r = R.stab(iron, 20, {0, 0, 1}, {0, 0, 12}, {0, 0, 0}, true, 1.0)
eq(r.dismount, true, "iron stab at 12: dismounts"); eq(r.damage, 1 + math.floor(12 * 0.95), "iron stab at 12: damage")
r = R.stab(iron, 20, {0, 0, 1}, {0, 0, 12}, {0, 0, 12}, true, 1.0)
eq(r.hurt, false, "a target running along at the same speed takes no damage"); eq(r.dismount, true, "but is still dismounted by the attacker's speed")
r = R.stab(iron, 20, {0, 0, 1}, {0, 0, 12}, {0, 0, 0}, false, 3.0)
eq(r.damage, 3 + math.floor(12 * 0.95), "a mob's own base attack is the base of the damage")
eq(R.stab(iron, 12 + 226, {0, 0, 1}, {0, 0, 12}, {0, 0, 0}, true, 1.0), nil, "past every limit nothing is stabbed any more")
-- reach: 2 .. 4.5 blocks, 2 .. 6.5 in creative, lengthened by the forward speed along the look
local a, b = R.segment({0, 0, 0}, {0, 0, 1}, false, nil)
near(a[3], 2.0, "segment start"); near(b[3], 4.5, "segment end")
a, b = R.segment({0, 0, 0}, {0, 0, 1}, true, {0, 0, 0.5})
near(b[3], 7.0, "creative segment end + movement")
local hits = R.hits({R.box_of(0, 0, 3, 0.6, 1.8), R.box_of(0, 0, 8, 0.6, 1.8), R.box_of(0, 0, 2.5, 0.6, 1.8)}, {0, 0.9, 2}, {0, 0.9, 4.5}, 0.125)
eq(#hits, 2, "two boxes along the segment"); eq(hits[1].index, 3, "the nearest first")
-- the margin catches a box the line just misses
eq(#R.hits({R.box_of(0.4, 0, 3, 0.6, 1.8)}, {0, 0.9, 2}, {0, 0.9, 4.5}, 0.125), 1, "hitbox margin 0.125 catches a near miss")
eq(#R.hits({R.box_of(0.6, 0, 3, 0.6, 1.8)}, {0, 0.9, 2}, {0, 0.9, 4.5}, 0.125), 0, "but not a clear miss")

-- SpearUseGoal: out of range it only approaches (4.0 x the camel husk's pace); in range it lifts the spear, charges, then retreats and finishes
local s = R.new_state()
local function w(d2, nav) return {dist_sq = d2, passenger = true, charge_modifier = 4.0, use_duration = R.use_duration(iron), nav_done = nav or false, away = function(lo, hi) return {lo, 0, hi} end} end
local o = R.goal_tick(s, w(15 * 15))
eq(o[1][1], "look", "goal: looks at the target"); eq(o[2][1], "move_target", "goal: approaches"); near(o[2][2], 4.0, "goal: the camel husk's chargeSpeedModifier")
o = R.goal_tick(s, w(9 * 9))
local names = {}; for _, x in ipairs(o) do names[#names + 1] = x[1] end
eq(table.concat(names, ","), "look,start_using,move_target", "goal: in range it starts using the spear and charges")
eq(s.engage, R.reduced_tick_delay(237) - 1, "goal: engagement counts down from reducedTickDelay(use duration)")
local stopped
for i = 1, 200 do
  o = R.goal_tick(s, w(9 * 9))
  for _, x in ipairs(o) do if x[1] == "stop_using" then stopped = i end end
  if stopped then break end
end
eq(stopped, s.engage == 0 and stopped, "goal: the spear is lowered when the engagement ends"); eq(stopped, R.reduced_tick_delay(237) - 1, "goal: after the engagement time")
eq(R.GOAL.charge, 1.0, "goal: charge speed 1.0"); eq(R.GOAL.approach, 10.0, "goal: approach distance 10"); eq(R.GOAL.in_range, 2.0, "goal: in range 2")
local done
for i = 1, 400 do R.goal_tick(s, w(9 * 9, true)); if s.done then done = i; break end end
eq(done ~= nil, true, "goal: the retreat ends")

-- the feature: items, recipes, the charge behaviour with a mock world
package.loaded["lib.smithing"] = {install = function() end}
local D = require("updates.mounts_of_mayhem.spears")
eq(#D.items, 7, "seven spear items"); eq(#D.recipes, 7, "seven recipes"); eq(D.items[1].key, "backport:wooden_spear", "first spear"); eq(D.items[4].max_damage, 250, "iron durability")
eq(D.items[7].craft_hook, true, "netherite is a smithing upgrade"); eq(D.recipes[7].shapeless, true, "netherite spear: shapeless upgrade of the diamond spear")
local rc = D.recipes[4]; eq(rc.cells[3], "minecraft:iron_ingot", "iron spear recipe: material top right"); eq(rc.cells[5], "minecraft:stick", "iron spear recipe: stick in the middle"); eq(rc.cells[7], "minecraft:stick", "iron spear recipe: stick bottom left")
for _, it in ipairs(D.items) do eq(it.spear, true, it.key .. " carries the spear flag"); eq(it.kind, 2, it.key .. " is sword kind") end
eq(D.items[4].attack_bonus_milli, -1000, "iron: attack 1 + 2 over the sword base of 4")

local subs, ticks = {}, 0
local ctx = {live = function() return true end, on = function(ev, f) subs[ev] = subs[ev] or {}; subs[ev][#subs[ev] + 1] = f end}
local items = {}; for i, m in ipairs(R.MATERIALS) do items["backport:" .. m.id .. "_spear"] = 500 + i end
local dmg, slots, using, pos, played = {}, {}, {}, {}, {}
lce = {
  resolve_item = function(k) return items[k] end,
  player = {list = function() return {"P"} end, state = function() return {x = pos.x, y = 64, z = pos.z, yaw = 0, pitch = 0, alive = true, gamemode = "survival", selected_slot = 3} end,
            damage_slot = function(p, s, n) slots[#slots + 1] = {p, s, n} end},
  entity = {using_item = function(h) return using[h] end, get_motion = function() return 0, 0, 0 end, get_vehicle = function() return nil end},
  world = {nearby = function() return {{entity = "Z", key = "minecraft:zombie", living = true, health = 20, x = 0, y = 64, z = pos.z + 3.2}} end, get_block = function() return 0 end},
  damage_entity = function(t, milli, by) dmg[#dmg + 1] = {t, milli, by}; return true end,
  set_motion = function() end,
  play_sound = function(lv, x, y, z, key) played[#played + 1] = key end,
}
D.behaviour(ctx)
pos = {x = 0, z = 0}
local function tick(z) pos.z = z; for _, f in ipairs(subs.ServerTick) do f({level = "lv"}) end end
tick(0)            -- first tick: no previous position
using["P"] = {item = items["backport:iron_spear"], remaining = R.USE_DURATION - 20}
tick(0.5)          -- 0.5 blocks per tick = 10 blocks per second
eq(#dmg, 1, "the charge hurts the zombie in the ray"); eq(dmg[1][2], 10000, "damage 10 hearts-halves = 1 + floor(10 * 0.95)"); eq(dmg[1][1], "Z", "target")
eq(played[1], "backport:spear_use", "Item.use: the spear use sound once at the start of the use")
eq(played[2] and played[2]:match("^backport:spear_hit_[123]$") ~= nil, true, "a stab plays one of Java's three hit sounds"); eq(#played, 2, "no other sounds yet")
eq(#slots, 1, "one durability point per stabbed target"); eq(slots[1][3], 1, "1 point")
tick(1.0)
eq(#dmg, 1, "the contact cooldown (10 ticks) protects the same target")
for i = 1, 10 do tick(1.0 + i * 0.5) end
eq(#dmg >= 2, true, "after the cooldown it is stabbed again")
using["P"] = nil; local before = #dmg
tick(20)
eq(#dmg, before, "no stab when the spear is not in use")
print(string.format("spears: %d checks, %d failures", n, fails))
os.exit(fails == 0 and 0 or 1)
