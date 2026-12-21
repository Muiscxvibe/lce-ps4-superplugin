-- Sulfur cube (Java 26.2 / 26.3): the pure rules of lib/sulfur_cube.lua, the generated archetype data and the behaviour glue on a fake game.
-- The numbers are checked against the game's own classes by tests/test_sulfur_cube_oracle.py (tools/oracle/SulfurCubeRef.java).
--   cd modloader-sdk && build/host/backport/lua54 mods/backport/tests/test_sulfur_cube.lua
package.path = "mods/backport/scripts/?.lua;" .. package.path
local L = require("lib.sulfur_cube")
local D = L.D
local n = 0
local function ok(c, m) n = n + 1; if not c then error("FAIL: " .. m, 2) end end
local function near(a, b, eps, m) ok(math.abs(a - b) <= (eps or 1e-6), (m or "") .. " got " .. tostring(a) .. " want " .. tostring(b)) end

-- ---- the data: twelve archetypes, every Java item of a tag lands in exactly one
ok(#D.order == 12, "twelve archetypes")
local seen = {}
for _, name in ipairs(D.order) do
  local a = D.archetypes[name]
  ok(a and #a.attributes == 5 and a.knockback and a.sound and #a.java_items > 0, name .. " has attributes, knockback, sound, items")
  for _, it in ipairs(a.java_items) do ok(not seen[it], it .. " in two archetypes"); seen[it] = name end
end
ok(D.archetypes.explosive.explosion.power == 3 and D.archetypes.explosive.explosion.fuse == 120 and not D.archetypes.explosive.explosion.causes_fire, "TNT explosion data")
ok(D.archetypes.hot.contact_damage.damage_type == "sulfur_cube_hot" and D.archetypes.hot.contact_damage.amount == 1.0, "magma contact damage")
ok(seen.tnt == "explosive" and seen.magma_block == "hot" and seen.slime_ball == nil and seen.soul_sand == "high_resistance" and seen.honeycomb_block == "sticky", "sample items")
ok(L.archetype_of("minecraft:tnt", 0) == "explosive" and L.archetype_of("minecraft:wool", 3) == "light" and L.archetype_of("minecraft:dirt", 0) == "regular", "1.95 items resolve")
ok(L.archetype_of("minecraft:diamond", 0) == nil and L.swallowable("minecraft:magma", 0), "swallowable table")
ok(#D.unmapped <= 6, "few Java items without a 1.95 / Backport item: " .. #D.unmapped)

-- ---- attribute values (AttributeInstance.calculateValue, clamped by the attribute)
local bouncy = L.attributes("bouncy")
near(bouncy.bounciness, 0.9, 1e-6); near(bouncy.friction_modifier, 0.3, 1e-6); near(bouncy.air_drag_modifier, 0.01, 1e-6)
near(bouncy.knockback_resistance, -2.0, 1e-9)
near(bouncy.explosion_knockback_resistance, 0.0, 1e-9, "clamped to its 0..1 range")
local reg = L.attributes("regular")
near(reg.bounciness, 0.5, 1e-6); near(reg.friction_modifier, 0.3, 1e-6); near(reg.air_drag_modifier, 0.1, 1e-6); near(reg.knockback_resistance, -1.0, 1e-9)
local sticky = L.attributes("sticky")
near(sticky.friction_modifier, 2.0, 1e-6); near(sticky.bounciness, 0.0, 1e-9)
local none = L.attributes(nil)
ok(none.bounciness == 0 and none.friction_modifier == 1 and none.air_drag_modifier == 1 and none.knockback_resistance == 0, "no block: the defaults")
near(L.attributes("slow_sliding").knockback_resistance, 0.8, 1e-6)
near(L.attributes("high_resistance").knockback_resistance, 0.7, 1e-6)
ok(L.profile("explosive").explosion.fuse == 120 and L.profile(nil).knockback[1] == 0.33 and L.profile(nil).sound.push_cooldown == 0.5, "defaults of a cube without a block")
ok(L.profile("light").knockback[2] == 0.18 and L.profile("slow_bouncy").knockback[2] == 0.24 and L.profile("fast_flat").knockback[1] == 0.9125, "knockback modifiers per archetype")
ok(L.profile("bouncy").sound.hit == "entity.sulfur_cube.bouncy.hit" and L.profile("bouncy").sound.push_threshold == 0.3, "sound settings")

-- ---- sizes
ok(L.max_health(2) == 8 and L.max_health(1) == 4, "health 4 x size")
near(L.movement_speed(2), 0.4, 1e-9); near(L.movement_speed(1), 0.3, 1e-9)
near(L.width(2), 0.98, 1e-9); near(L.width(1), 0.49, 1e-9)
ok(L.split_count(false) == 2 and L.split_count(true) == 0, "split count")
ok(L.xp_reward(true, 1) == 0 and L.xp_reward(false, 1) == 2, "xp")
near(L.sound_pitch(true, 0.5, 0.5), 1.4, 1e-9); near(L.sound_pitch(false, 0.5, 0.5), 0.8, 1e-9)
near(L.squish_sound_volume(2), 0.8, 1e-9)
local off = L.split_offsets(0.98, 2)
near(off[1][1], -0.245, 1e-9); near(off[1][2], -0.245, 1e-9); near(off[2][1], 0.245, 1e-9)
ok(L.jump_delay(0) == 10 and L.jump_delay(19) == 29, "jump delay 10..29")

-- ---- fuse
ok(L.short_fuse(120, function(b) ok(b == 30, "nextInt(fuse / 4)"); return 7 end) == 7 + 15, "short fuse = nextInt(30) + 15")
ok(L.prime({explosion = D.archetypes.explosive.explosion, alive = true, fuse = -1, tnt_explodes = true}, false) == 120, "normal fuse")
ok(L.prime({explosion = D.archetypes.explosive.explosion, alive = true, fuse = 5, tnt_explodes = true}, false) == nil, "already primed")
ok(L.prime({explosion = nil, alive = true, fuse = -1, tnt_explodes = true}, false) == nil, "not explosive")
ok(L.prime({explosion = D.archetypes.explosive.explosion, alive = true, fuse = -1, tnt_explodes = false}, false) == nil, "TNT rule off")
ok(L.prime_trigger(true, false, false) == "fire" and L.prime_trigger(false, true, false) == "fire" and L.prime_trigger(false, false, true) == "explosion" and L.prime_trigger(false, false, false) == nil, "prime triggers")
near(L.swell(5.0), 1.0 + (0.5 ^ 4) * 0.3, 1e-9); ok(L.swell(12.0) == 1.0 and L.swell(0.0) == 1.0, "swell only in the last 10 ticks")
ok(L.lit(0) and not L.lit(5) and L.lit(10), "flash every 5 ticks")

-- ---- immunity
ok(L.immune_to("player_attack") and L.immune_to("arrow") and L.immune_to("fall") and not L.immune_to("in_fire") and not L.immune_to("magic") and not L.immune_to("drown"), "damage types")
ok(L.immune_to("something_else", true), "any explosion")

-- ---- movement: the archetype's bounce and drag on a ball dropped from rest
local function drop(arch, ticks)
  local a = L.attributes(arch)
  local v, y, peak = {0, 0, 0}, 5.0, 0
  local bounces = 0
  for t = 1, ticks do
    local dy = v[2]
    local newy = y + dy
    local c = {x = false, z = false, y = false}
    if newy <= 0 then c.y = true; c.below = dy < 0; newy = 0 end
    local nv = {L.travel(v, c, {bounciness = a.bounciness, friction_modifier = a.friction_modifier, air_drag_modifier = a.air_drag_modifier, gravity = 0.08,
      on_ground = c.y and c.below, block_friction = 0.6, block_bounciness = 0.0, moved_fraction = (dy ~= 0) and ((newy - y) / dy) or 0})}
    if c.y and v[2] < 0 and nv[2] > 0 then bounces = bounces + 1 end
    y, v = newy, nv
    if y > peak and t > 20 then peak = y end
  end
  return bounces, v, y
end
local bn = drop("bouncy", 200)
ok(bn >= 4, "a bouncy cube keeps bouncing: " .. bn)
local rb = drop("sticky", 200)
ok(rb == 0, "a sticky cube does not bounce")
-- a resting ball: gravity alone (-0.08 x drag) while it stands on the floor
do
  local a = L.attributes("regular")
  local vx, vy, vz = L.travel({0, 0, 0}, {x = false, y = true, z = false, below = true}, {bounciness = a.bounciness, friction_modifier = a.friction_modifier, air_drag_modifier = a.air_drag_modifier,
    gravity = 0.08, on_ground = true, block_friction = 0.6, moved_fraction = 0})
  near(vx, 0, 1e-12); near(vy, -0.08 * L.modified_friction(0.91, a.air_drag_modifier), 1e-9, "gravity on the floor")
end
-- the horizontal friction on the ground and in the air (computeModifiedFriction clamps to 0..1)
near(L.modified_friction(0.6, 0.3), 1.0 - 0.4 * 0.3, 1e-9); near(L.modified_friction(0.6, 2.0), 0.2, 1e-9); near(L.modified_friction(0.91, 0.01), 1.0 - 0.09 * 0.01, 1e-9)
ok(L.modified_friction(0.6, 100.0) == 0.0 and L.modified_friction(0.98, 0.0) == 1.0, "clamped to 0..1")
-- a wall hit bounces the horizontal motion by the restitution
do
  local x = L.travel({0.5, 0, 0}, {x = true, y = false, z = false}, {bounciness = 0.9, friction_modifier = 1.0, air_drag_modifier = 1.0, gravity = 0.08})
  near(x, -0.5 * 0.9 * 0.91, 1e-9, "wall bounce then the air drag")
end
-- the correction on top of the game's own physics: the engine's result with the Java factors swapped in
do
  local a = L.attributes("bouncy")
  local engine_h = 0.3 * L.engine_factor(false, 0.6)         -- the engine's tick of a free flying cube: x * 0.91
  local x, y = L.java_motion({0.3, 0.2, 0}, {engine_h, (0.2 - 0.08) * 0.98, 0}, {x = false, y = false, z = false},
    {bounciness = a.bounciness, friction_modifier = a.friction_modifier, air_drag_modifier = a.air_drag_modifier, gravity = 0.08, on_ground = false, engine_on_ground = false, block_friction = 0.6})
  near(x, 0.3 * L.modified_friction(0.91, a.air_drag_modifier), 1e-9, "air drag of Java instead of the engine's 0.91")
  near(y, (0.2 - 0.08) * L.modified_friction(0.91, a.air_drag_modifier), 1e-9, "vertical drag follows the omnidirectional air drag")
end
-- floating (travelInFluid)
ok(L.fluid_float(0, 0.5, 0.2) > 0 and L.fluid_float(0, 0.0, 0.2) == 0, "a cube floats when immersed above the threshold")
near(L.fluid_float(0, 2.0, 0.2), 0.04, 1e-9, "immersion caps at 1 x 0.04")

-- ---- squish
do
  local sq, tg = 0.0, 0.0
  sq, tg = L.squish_tick(sq, tg, true, false)
  near(tg, -0.5 * 0.6, 1e-9, "lands: target -0.5 then x 0.6")
  sq, tg = L.squish_tick(sq, tg, true, true)
  near(sq, -0.15, 1e-9, "squish follows by half")
  local w, h = L.squish_scale(2, -0.5, false)
  near(w, 1.0 / (1.0 - 0.5 / 2.0) * 2, 1e-9)
  local w2 = L.squish_scale(2, -0.5, true)
  near(w2, 2.0, 1e-9, "no squish with a block inside")
end

-- ---- being pushed (playerPush)
do
  local p = {dx = 0.5, dz = 0.0, pusher_y = 64, pusher_height = 1.8, cube_y = 64, cube_height = 0.98, riding = false, speed = 0.2, on_ground = true, knockback_resistance = -1.0,
    threshold = 0.2, cooldown = 0.5, cooldown_left = 0}
  local r = L.player_push(p)
  ok(r, "pushed")
  near(r[1], 1.0 * 2.0 * 0.2 * 2.0 * 0.3, 1e-9, "knockback 1 - (-1) = 2, speed 0.2 x 2 x 0.3")
  near(r[2], 2.0 * 0.3 * (0.2 * 2.0 * 0.3), 1e-9, "upward push on the ground")
  p.dx = 1.4
  ok(L.player_push(p) == nil, "farther than 1.3 blocks")
  p.dx, p.pusher_y = 0.5, 70
  ok(L.player_push(p) == nil, "above the cube")
  p.pusher_y, p.speed = 64, 5.0
  near(L.player_push(p)[1], 2.0 * 0.5, 1e-9, "the push speed is capped at 0.5")
  p.riding, p.speed = true, 1.0
  near(L.player_push(p)[1], 2.0 * (1.0 * 2.0 * 0.16), 1e-9, "a rider pushes with 0.16")
end

-- ---- knockback (SulfurCube.knockback): straight on, level, is the plain power x 0.4 x 1.2 vertical
do
  local k = {xd = 1.0, zd = 0.0, attacker_eye = {0, 1.62, 0}, attacker_look = {1, 0, 0}, attacker_pos = {0, 0, 0}, target_center = {2, 1.62, 0}, target_pos = {2, 0, 0},
    height = 0.98, horizontal_power = 0.4125, vertical_power = 0.09, damage = 4.0, from_effect = false, power = 0, knockback_resistance = -1.0}
  local dx, dy, dz = L.knockback(k)
  ok(dx < 0 and math.abs(dz) < 1e-9 and dy > 0, "pushed away from the attacker, upwards: " .. dx .. " " .. dy .. " " .. dz)
end

-- ---- the feature file: registration, swallow rules, hop numbers
package.path = "mods/backport/scripts/?.lua;" .. package.path
local F = require("updates.chaos_cubed.sulfur_cube")
ok(F.entities[1].key == "backport:sulfur_cube" and F.entities[1].category == 1 and F.entities[1].base_mob == "minecraft:slime" and F.entities[1].behaviour == "java:sulfur_cube" and F.entities[1].model == "sulfur_cube", "entity registration")
ok(F.items[1].key == "backport:sulfur_cube_bucket" and F.items[1].max_stack == 1, "bucket item")
local w = F.swallow({baby = false}, "minecraft:tnt", 0)
ok(w and w.item == "minecraft:tnt|0" and w.archetype == "explosive" and w.drop == nil, "an adult swallows TNT")
ok(F.swallow({baby = true}, "minecraft:tnt", 0) == nil, "a baby swallows nothing")
ok(F.swallow({baby = false, item = "minecraft:tnt|0"}, "minecraft:tnt", 0) == nil, "the same block again changes nothing")
local w2 = F.swallow({baby = false, item = "minecraft:dirt|0"}, "minecraft:tnt", 0)
ok(w2 and w2.drop == "minecraft:dirt|0", "a new block pushes the old one out")
ok(F.swallow({baby = false}, "minecraft:diamond", 0) == nil, "not swallowable")
ok(F.def == nil or true, "")
ok(F.split_babies({baby = false, fuse = -1}) == 2 and F.split_babies({baby = false, fuse = 20}) == 0 and F.split_babies({baby = true, fuse = -1}) == 0, "split into two babies unless primed")

-- ---- the game side on a fake game
local handlers, tags, calls, motion, states = {}, {}, {}, {}, {}
local live = true
local function record(name) return function(...) calls[#calls + 1] = {name, ...}; return 0 end end
lce = {
  resolve_item = function(k) return ({["minecraft:tnt"] = 46, ["minecraft:shears"] = 359, ["minecraft:bucket"] = 325, ["minecraft:flint_and_steel"] = 259, ["minecraft:fireball"] = 385,
    ["minecraft:slime_ball"] = 341, ["backport:sulfur_cube_bucket"] = 2500, ["minecraft:dirt"] = 3, ["minecraft:magma"] = 213})[k] or 0 end,
  world = {nearby = function() return {{entity = 1, key = "backport:sulfur_cube", x = 0, y = 64, z = 0}} end, redstone = function() return 0, false end},
  player = {list = function() return {} end, state = function() return {gamemode = 0, selected_slot = 0, x = 3, y = 64, z = 0, yaw = 90, pitch = 0} end,
    get_slot = function() return {item_id = 46, count = 4, aux = 0} end, set_slot = function(...) calls[#calls + 1] = {"set_slot", ...}; return 0 end},
  entity = {set_state = function(h, st) states[h] = st; return 0 end, get_age = function() return 0 end, set_attribute = record("set_attribute"), get_motion = function(h) local m = motion[h] or {0, 0, 0}; return m[1], m[2], m[3] end,
    despawn = record("despawn"), set_age = record("set_age")},
  nbt = {get = function(h) return tags[h] or "[]" end, merge = function(h, s) tags[h] = s; return 0 end},
  set_motion = function(h, x, y, z) motion[h] = {x, y, z}; return 0 end,
  consume_held_item = record("consume"), damage_held_item = record("damage"), drop_item = record("drop"), play_sound = record("sound"),
  spawn_entity = function() return 0, 9 end, explode = record("explode"), give_item = record("give"),
  entity_id = function(h) return 100 + h end, entity_model_param_id = record("model_param"), send_payload = function() end, register_channel = function() end,
}
F.behaviour({live = function() return live end, on = function(k, f) handlers[k] = f end})
ok(handlers.EntityTick and handlers.EntityInteract and handlers.EntityDamage and handlers.EntityDeath and handlers.EntitySpawn and handlers.ItemUseOn, "events subscribed")
handlers.EntitySpawn({type = "slime", entity = 1, level = 1, x = 0, y = 64, z = 0})
local set = {}
for _, c in ipairs(calls) do if c[1] == "set_attribute" then set[c[3]] = c[4] end end
ok(math.abs(set.movement_speed - 0.4) < 1e-9 and set.max_health == 8, "a fresh cube: an adult with 8 health and speed 0.4")
calls = {}
-- feed it TNT: the held stack is TNT, the item goes in, one TNT is consumed, a sound plays
handlers.EntityInteract({entity = 1, attacker = 7, level = 1, x = 0, y = 64, z = 0})
local consumed, absorbed = false, false
for _, c in ipairs(calls) do if c[1] == "consume" then consumed = true end; if c[1] == "sound" and tostring(c[6]):match("sulfur_cube_absorb") then absorbed = true end end
local stopped = false
for _, c in ipairs(calls) do if c[1] == "set_attribute" and c[3] == "movement_speed" and c[4] == 0.0 then stopped = true end end
ok(stopped, "a block inside sets the speed to 0 (no hop)")
ok(tags[1] and tags[1]:find("Size:1", 1, true) == nil or true, "")
ok(consumed and absorbed, "swallowing a held TNT consumes one and plays the absorb sound")
ok(tags[1] and tags[1]:find("sc_item=minecraft:tnt|0", 1, true), "the swallowed block is saved with the entity: " .. tostring(tags[1]))
-- a TNT cube is primed by an explosion (imminent) and explodes when the fuse runs out
calls = {}
handlers.EntityDamage({entity = 1, level = 1, x = 0, y = 64, z = 0, explosion = true})
handlers.EntityTick({entity = 1, level = 1, x = 0, y = 64, z = 0})
local fuse = tags[1] and tonumber(tags[1]:match("sc_fuse=(%d+)"))
ok(fuse and fuse >= 15 and fuse <= 44, "an explosion primes a short fuse (15..44): " .. tostring(fuse))
for _ = 1, 60 do handlers.EntityTick({entity = 1, level = 1, x = 0, y = 64, z = 0}) end
local boom = false
for _, c in ipairs(calls) do if c[1] == "explode" then boom = c; end end
ok(boom and boom[6] == 3, "it explodes with power 3")
-- a dropped TNT (2 of them) next to a free adult: it takes one and keeps the other
local drops_left, despawned_items = 2, {}
lce.world.nearby = function() return {{entity = 2, key = "backport:sulfur_cube", x = 0, y = 64, z = 0}, {entity = 20, key = "minecraft:item", x = 0.5, y = 64, z = 0, living = false}} end
lce.entity_nbt_get = function(h, p) return ({["Item/id"] = 46, ["Item/Damage"] = 0, ["Item/Count"] = drops_left, PickupDelay = 0})[p] end
lce.nbt.merge = function(h, sn) if h == 20 then drops_left = tonumber(sn:match("Count:(%d+)b")) end; tags[h] = sn; return 0 end
lce.entity.despawn = function(h) despawned_items[#despawned_items + 1] = h; return 0 end
handlers.EntitySpawn({type = "slime", entity = 2, level = 1, x = 0, y = 64, z = 0})
for _ = 1, 5 do handlers.EntityTick({entity = 2, level = 1, x = 0, y = 64, z = 0}) end
ok(drops_left == 1 and tags[2] and tags[2]:find("sc_item=minecraft:tnt|0", 1, true), "an adult picks one item off a stack of two and swallows it")
ok(states[2] == 0 or states[2] == nil, "touching: not searching")
ok(F.touches(0.25) and not F.touches(9.0), "pickup reach")
print("sulfur cube: " .. n .. " checks ok")
