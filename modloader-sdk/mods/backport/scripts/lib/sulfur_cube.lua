-- Java 26.2 / 26.3 sulfur cube: the pure rules (no game calls; tests/test_sulfur_cube.lua runs them on plain values, tools/oracle/SulfurCubeRef.java
-- checks the numbers against the game's own classes). Ported from SulfurCube / AbstractCubeMob / SulfurCubeArchetype / LivingEntity.travelInAir /
-- Entity.restituteMovementAfterCollisions of the 26.3 client jar; every constant below is the jar's.
local D = require("lib.sulfur_cube_data")
local M = {D = D}

-- ---------------------------------------------------------------------------------------------------------------- sizes (AbstractCubeMob / SulfurCube)
M.ADULT_SIZE, M.BABY_SIZE = 2, 1            -- SulfurCube.MAX_SIZE / MIN_SIZE
M.TYPE_SIZE = 0.49                          -- EntityTypes.SULFUR_CUBE .sized(0.49, 0.49); the box is that times the size (getDefaultDimensions)
M.EYE_HEIGHT = 0.175                        -- .eyeHeight(0.175) scaled by the size as the dimensions
M.TEMPT_RANGE = 8.0                         -- createSulfurCubeAttributes: TEMPT_RANGE 8
M.PICKUP_TIMER = 100                        -- SulfurCube.PICKUP_TIMER_DURATION: after a shear it takes no item for 100 ticks
M.BABY_AGE = -24000                         -- AgeableMob.BABY_START_AGE
M.SEARCH_RADIUS = 8.0                       -- SulfurCubeSearchForItemsGoal: items within an 8 block box
function M.width(size) return M.TYPE_SIZE * size end
function M.height(size) return M.TYPE_SIZE * size end
function M.max_health(size) return 4 * size end                 -- SulfurCube.setCubeMobHealth
function M.movement_speed(size) return 0.2 + 0.1 * size end     -- AbstractCubeMob.setSize: 0.2F + 0.1F * size
function M.xp_reward(is_baby, nextint2) return is_baby and 0 or 1 + nextint2 end   -- getBaseExperienceReward: 1 + nextInt(2)
function M.split_count(primed) return primed and 0 or 2 end     -- getSplitCount
function M.fluid_jump_threshold(height) return height * 0.2 end -- getFluidJumpThreshold
function M.passenger_attachment_y(height, size) return height - 0.015625 * size end   -- getPassengerAttachmentPoint (scale 1)
function M.squish_sound_volume(size) return 0.4 * size end      -- getSoundVolume
function M.sound_pitch(tiny, r1, r2) return ((r1 - r2) * 0.2 + 1.0) * (tiny and 1.4 or 0.8) end   -- getSoundPitch
function M.jump_delay(nextint20) return nextint20 + 10 end
-- the position and age a split cube starts with (AbstractCubeMob.remove / setUpSplitCube): count babies of half the size
function M.split_offsets(width, count)
  local out, off = {}, width / 2
  for i = 0, count - 1 do out[#out + 1] = {((i % 2) - 0.5) * off, ((i // 2) - 0.5) * off} end
  return out
end

-- ---------------------------------------------------------------------------------------------------------------- archetypes (data/minecraft/sulfur_cube_archetype)
local CLAMP = {   -- Attributes' RangedAttribute limits (MobRef.java "A" lines)
  knockback_resistance = {-2.0, 1.0}, explosion_knockback_resistance = {0.0, 1.0}, bounciness = {0.0, 1.0},
  friction_modifier = {0.0, 2048.0}, air_drag_modifier = {0.0, 2048.0},
}
local BASE = {knockback_resistance = 0.0, explosion_knockback_resistance = 0.0, bounciness = 0.0, friction_modifier = 1.0, air_drag_modifier = 1.0}
M.BASE = BASE
-- AttributeInstance.calculateValue: base + add_value, then x (1 + sum add_multiplied_base), then x (1 + each add_multiplied_total), clamped
function M.attribute_value(name, mods)
  local v = BASE[name]
  for _, m in ipairs(mods) do if m[1] == name and m[2] == "add_value" then v = v + m[3] end end
  local s = v
  for _, m in ipairs(mods) do if m[1] == name and m[2] == "add_multiplied_base" then s = s + v * m[3] end end
  v = s
  for _, m in ipairs(mods) do if m[1] == name and m[2] == "add_multiplied_total" then v = v * (1.0 + m[3]) end end
  local lim = CLAMP[name]
  return math.max(lim[1], math.min(lim[2], v))
end
-- the effective attribute values of a cube with this archetype (nil = no block: the cube's own defaults)
function M.attributes(archetype)
  local out = {}
  for name in pairs(BASE) do
    out[name] = archetype and M.attribute_value(name, D.archetypes[archetype].attributes) or BASE[name]
  end
  return out
end
function M.archetype_of(key, aux)   -- "minecraft:dirt", 0 -> "regular"; the generated table is keyed "key|aux"
  return D.items[key .. "|" .. (aux or 0)]
end
function M.swallowable(key, aux) return M.archetype_of(key, aux) ~= nil end
function M.profile(archetype)   -- everything the behaviour reads for a block inside the cube
  local a = archetype and D.archetypes[archetype]
  return {
    archetype = archetype, attributes = M.attributes(archetype),
    buoyant = a and a.buoyant or false, explosion = a and a.explosion or nil, contact_damage = a and a.contact_damage or nil,
    knockback = a and a.knockback or D.default_knockback, sound = a and a.sound or D.default_sound,
  }
end

-- ---------------------------------------------------------------------------------------------------------------- the fuse (SulfurCube.primeTime / tickFuse)
function M.short_fuse(fuse, nextint)   -- PrimedTnt.getRandomShortFuse: nextInt(max(1, fuse / 4)) + fuse / 8   (integer divisions)
  return nextint(math.max(1, fuse // 4)) + fuse // 8
end
-- primeTime(imminent): the new fuse (nil: it cannot be primed). state: {has_explosion, alive, fuse (-1 = not primed), tnt_explodes}
function M.prime(state, imminent, nextint)
  if not state.explosion or not state.alive or not state.tnt_explodes or state.fuse >= 0 then return nil end
  return imminent and M.short_fuse(state.explosion.fuse, nextint) or state.explosion.fuse
end
-- Renderer: the swell while fuse < 10 (SulfurCubeRenderer.scale -> TntRenderer.getSwellAmount)
function M.swell(fuse_remaining)
  if fuse_remaining < 10.0 and fuse_remaining > 0.0 then
    local g = 1.0 - fuse_remaining / 10.0
    g = math.max(0.0, math.min(1.0, g)); g = g * g; g = g * g
    return 1.0 + g * 0.3
  end
  return 1.0
end
function M.lit(fuse_remaining) return fuse_remaining >= 0 and math.floor(fuse_remaining / 5) % 2 == 0 end   -- TntRenderer.isLit

-- ---------------------------------------------------------------------------------------------------------------- hurt (SulfurCube.hurtServer)
-- Does a hit prime a cube that holds an explosive block? -> nil | "fire" (not imminent) | "explosion" (imminent: a short fuse)
function M.prime_trigger(is_fire, projectile_on_fire, is_explosion)
  if is_fire or projectile_on_fire then return "fire" end
  if is_explosion then return "explosion" end
  return nil
end
local IMMUNE = {}
for _, n in ipairs(D.immune_damage) do IMMUNE[n] = true end
M.IMMUNE = IMMUNE
-- a cube that holds a block takes no damage of these types (DamageTypeTags.SULFUR_CUBE_WITH_BLOCK_IMMUNE_TO) and is knocked back instead
function M.immune_to(damage_type, is_explosion) return IMMUNE[damage_type] == true or (is_explosion and true or false) end

-- ---------------------------------------------------------------------------------------------------------------- knockback (SulfurCube.knockback)
local function rot2(x, y, a)   -- Vec2.rotate
  local c, s = math.cos(a), math.sin(a)
  return x * c - y * s, y * c + x * s
end
local function clamped_map(v, a, b, lo, hi)   -- Mth.clampedMap(value, fromMin, fromMax, toMin, toMax)
  local f = (v - a) / (b - a)
  if f < 0 then return lo elseif f > 1 then return hi end
  return lo + f * (hi - lo)
end
local function norm3(x, y, z)
  local l = math.sqrt(x * x + y * y + z * z)
  if l < 1e-5 then return 0, 0, 0 end
  return x / l, y / l, z / l
end
M.HORIZONTAL_HIT_ANGLE_SCALE, M.VERTICAL_HIT_ANGLE_SCALE, M.VERTICAL_POSITION_ANGLE_SCALE = 1.6, 0.5, 0.8
-- the three steps of SulfurCube.knockback, each on its own so tools/oracle/SulfurCubeRef.java can check it against the game's methods
-- applyHorizontalHitAngleScale: the push direction (xd, zd) turned by the angle between where the attacker looks and where the cube is
function M.hit_angle(xd, zd, scale, attacker_eye, attacker_look, target_center)
  local a2t = {norm3(target_center[1] - attacker_eye[1], target_center[2] - attacker_eye[2], target_center[3] - attacker_eye[3])}
  local diff = math.atan(attacker_look[1] * a2t[3] - attacker_look[3] * a2t[1], attacker_look[1] * a2t[1] + attacker_look[3] * a2t[3])
  return rot2(xd, zd, diff * scale)
end
-- applyVerticalHitAnglePowerTransfer: a hit above the middle drives the cube down, one below lifts it
function M.vertical_transfer(scale, hp, vp, attacker_eye, attacker_look, target_center, height)
  local half = 0.5 * height
  local top = {norm3(target_center[1] - attacker_eye[1], target_center[2] + half - attacker_eye[2], target_center[3] - attacker_eye[3])}
  local bot = {norm3(target_center[1] - attacker_eye[1], target_center[2] - half - attacker_eye[2], target_center[3] - attacker_eye[3])}
  local factor = clamped_map(attacker_look[2], top[2], bot[2], -1.0, 1.0)
  local ratio = math.abs(factor * scale)
  if factor < 0 then ratio = -ratio end
  return hp * (1.0 - ratio), vp * (1.0 + ratio)
end
-- applyVerticalPositionAnglePowerRotation: the power turned by the slope from the attacker's feet to the cube's feet, then scaled back into the archetype's bounds
function M.position_rotation(scale, hp, vp, orig_h, orig_v, attacker_pos, target_pos)
  local dx, dy, dz = target_pos[1] - attacker_pos[1], target_pos[2] - attacker_pos[2], target_pos[3] - attacker_pos[3]
  local angle = math.atan(-dy, math.sqrt(dx * dx + dz * dz))
  local rx, ry = rot2(hp, vp, -angle * scale)
  local hr = orig_h > 0 and math.abs(rx) / orig_h or 0.0
  local vr = orig_v > 0 and math.abs(ry) / orig_v or 0.0
  local mx = math.max(hr, vr)
  if mx > 1.0 then rx, ry = rx / mx, ry / mx end
  return rx, ry
end
-- p: {xd, zd (the push direction), attacker_eye = {x,y,z}, attacker_look = {x,y,z} (unit), attacker_pos = {x,y,z} (feet), target_center = {x,y,z}, target_pos = {x,y,z} (feet),
--     height, horizontal_power, vertical_power (the archetype's), damage, from_effect, power, knockback_resistance}
-- returns the motion to ADD to the cube (SulfurCube.knockback: x - hx, y + vy * 1.2, z - hz) as dx, dy, dz
function M.knockback(p)
  local xd, zd = M.hit_angle(p.xd, p.zd, M.HORIZONTAL_HIT_ANGLE_SCALE, p.attacker_eye, p.attacker_look, p.target_center)
  local hp, vp = M.vertical_transfer(M.VERTICAL_HIT_ANGLE_SCALE, p.horizontal_power, p.vertical_power, p.attacker_eye, p.attacker_look, p.target_center, p.height)
  hp, vp = M.position_rotation(M.VERTICAL_POSITION_ANGLE_SCALE, hp, vp, p.horizontal_power, p.vertical_power, p.attacker_pos, p.target_pos)
  local mult = math.sqrt(p.damage) * (p.from_effect and p.power * 0.25 or 1.0)
  hp, vp = hp * mult, vp * mult
  hp, vp = hp * (1.0 - p.knockback_resistance), vp * (1.0 - p.knockback_resistance)
  hp = hp * 0.4
  hp = math.max(-128.0, math.min(128.0, hp)); vp = math.max(-128.0, math.min(128.0, vp))
  local hx, hz = norm3(xd, 0.0, zd)
  return -hx * hp, vp * 1.2, -hz * hp
end

-- ---------------------------------------------------------------------------------------------------------------- pushed by a player (SulfurCube.playerPush)
M.PUSH_DISTANCE = 1.3
M.MAX_PUSH_SPEED, M.PLAYER_PUSH_SCALE, M.VEHICLE_PUSH_SCALE, M.VERTICAL_PUSH = 0.5, 0.3, 0.16, 0.3
-- p: {dx, dz (cube - pusher, horizontal), pusher_y, pusher_height, cube_y, cube_height, riding, speed (the pusher's known speed, blocks per tick), on_ground, knockback_resistance,
--     threshold (the archetype's push sound threshold), cooldown_left}
-- returns nil (no push) or {vx, vy, vz, sound (bool), cooldown (ticks to wait after a sound)}
function M.player_push(p)
  local dist = math.sqrt(p.dx * p.dx + p.dz * p.dz)
  local cube_top, pusher_top = p.cube_y + p.cube_height, p.pusher_y + p.pusher_height
  if not (dist < M.PUSH_DISTANCE and p.pusher_y <= cube_top and pusher_top > p.cube_y) then return nil end
  local kb = math.max(0.0, 1.0 - p.knockback_resistance)
  local nx, nz = 0.0, 0.0
  if dist > 1e-5 then nx, nz = p.dx / dist, p.dz / dist end
  nx, nz = nx * kb, nz * kb
  local scale = p.riding and M.VEHICLE_PUSH_SCALE or M.PLAYER_PUSH_SCALE
  local speed = math.max(0.0, math.min(M.MAX_PUSH_SPEED, p.speed * 2.0 * scale))
  local vx, vy, vz = nx * speed, (p.on_ground and kb * M.VERTICAL_PUSH or 0.0) * speed, nz * speed
  local sound = vx * vx + vy * vy + vz * vz > p.threshold * p.threshold and p.cooldown_left <= 0
  return {vx, vy, vz, sound, sound and math.floor(p.cooldown * 20.0) or 0}
end

-- ---------------------------------------------------------------------------------------------------------------- movement (LivingEntity.travelInAir + Entity.restituteMovementAfterCollisions)
M.GRAVITY, M.AIR_DRAG_H, M.AIR_DRAG_V = 0.08, 0.91, 0.98
function M.modified_friction(friction, modifier)   -- LivingEntity.computeModifiedFriction
  return math.max(0.0, math.min(1.0, 1.0 - (1.0 - friction) * modifier))
end
-- The friction a block gives a cube standing on it (Block.getFriction): the 26.3 values for the blocks that differ from 0.6
M.BLOCK_FRICTION = {ice = 0.98, packed_ice = 0.98, frosted_ice = 0.98, blue_ice = 0.989, slime = 0.8, soul_sand = 0.6}
-- One tick of a cube that holds a block, from its motion before the move (v), the collisions the move had and the block's friction.
-- c: {x = bool, y = bool, below = bool (the y collision was downwards), z = bool}, restitution = the cube's bounciness (attribute) and block_bounciness (Block.getBounceRestitution of
-- the block below, 0 for stone; slime 0.8 -> 0.8 * 0.8 for non-living... a LivingEntity takes it as it is), gravity = the effective gravity (0.08), moved_fraction = the part of the
-- vertical motion that was applied before the collision (movement.y / v.y).
-- returns the motion Java has after the tick (the one the next move uses)
function M.travel(v, c, p)
  local restitution = p.suppress_bounce and 0.0 or p.bounciness
  local x, y, z = v[1], v[2], v[3]
  if c.x then x = -v[1] * restitution end
  if c.z then z = -v[3] * restitution end
  if c.y then
    local r = restitution
    if c.below then
      if (-v[2] <= p.gravity) or p.suppress_bounce or p.suppresses_bounce_block then r = 0.0 else r = math.max(restitution, p.block_bounciness or 0.0) end
    end
    local comp, drag = 0.0, 1.0
    if r > 0.0 then
      local portion = p.moved_fraction or 0.0
      comp = portion * p.gravity
      drag = 1.0 + portion * (M.air_drag(p) - 1.0)
    end
    y = (comp - v[2]) * drag * r
  end
  -- travelInAir: friction by the block below only when it stood on it, gravity, then the drags (omnidirectional air mover: the vertical drag is the horizontal one)
  local block_friction = p.on_ground and M.modified_friction(p.block_friction or 0.6, p.friction_modifier) or 1.0
  local air = M.modified_friction(M.AIR_DRAG_H, p.air_drag_modifier)
  local f = block_friction * air
  return x * f, (y - p.gravity) * air, z * f
end
function M.air_drag(p) return M.modified_friction(M.AIR_DRAG_H, p.air_drag_modifier) end   -- LivingEntity.getAirDrag for an omnidirectional air mover

-- The correction a script applies on top of the game's own physics (the engine moves the cube with its stock friction 0.6 x 0.91 / 0.91 and drag 0.98): given the motion
-- the script set before the tick (v), what the position did (collided axes) and the motion the engine left (m), the motion Java would have. The engine's own tick is
-- (R_engine(v) - g) * 0.98 vertically and x * f_e horizontally (R_engine zeroes a collided axis).
M.ENGINE_AIR_H, M.ENGINE_AIR_V, M.ENGINE_BLOCK = 0.91, 0.98, 0.6
function M.engine_factor(on_ground, block_friction)
  return (on_ground and (block_friction or M.ENGINE_BLOCK) or 1.0) * M.ENGINE_AIR_H
end
function M.java_motion(v, m, c, p)
  -- axes that did not collide keep the engine's result, rescaled from the engine's friction to Java's; a collided axis is recomputed from v (bounce)
  local fe = M.engine_factor(p.engine_on_ground, p.block_friction)
  local vx, vy, vz = M.travel(v, c, p)
  local out = {vx, vy, vz}
  if not c.x then out[1] = (m[1] / fe) * (M.modified_friction(p.on_ground and (p.block_friction or 0.6) or 1.0, p.on_ground and p.friction_modifier or 1.0) * M.air_drag(p)) end
  if not c.z then out[3] = (m[3] / fe) * (M.modified_friction(p.on_ground and (p.block_friction or 0.6) or 1.0, p.on_ground and p.friction_modifier or 1.0) * M.air_drag(p)) end
  if not c.y then out[2] = ((m[2] / M.ENGINE_AIR_V) + M.GRAVITY - p.gravity) * M.air_drag(p) end
  return out[1], out[2], out[3]
end

-- ---------------------------------------------------------------------------------------------------------------- swimming (SulfurCube.travelInFluid): a cube with a buoyant block bobs at the surface
function M.fluid_float(tick, fluid_height, jump_threshold)
  local vibe = 0.2 * math.sin(tick * 0.4)
  local immersion = fluid_height - jump_threshold + vibe
  if immersion > 0.0 then return math.min(1.0, immersion) * 0.04 end
  return 0.0
end

-- ---------------------------------------------------------------------------------------------------------------- squish (AbstractCubeMob.tick)
-- one tick: returns the new squish, targetSquish
function M.squish_tick(squish, target, on_ground, was_on_ground)
  squish = squish + (target - squish) * 0.5
  if on_ground and not was_on_ground then target = -0.5
  elseif not on_ground and was_on_ground then target = 1.0 end
  target = target * 0.6
  return squish, target
end
-- the render scale of the body (SulfurCubeRenderer.applySizeAndSquish): the cube squishes only without a block inside
function M.squish_scale(size, squish, has_block)
  local ss = has_block and 0.0 or squish / (size * 0.5 + 1.0)
  local w = 1.0 / (ss + 1.0)
  return w * size, 1.0 / w * size
end

-- ---------------------------------------------------------------------------------------------------------------- the body item (equipItem / pickUpItem / shear)
function M.can_hold(has_item, is_baby, swallowable) return (not has_item) and swallowable and not is_baby end
-- equipItem: false when the held item is the same item as the swallowed one (nothing changes); true when it is taken (the old one is dropped first)
function M.equip(has_item, same_item, is_baby)
  if is_baby then return false end
  if has_item and same_item then return false end
  return true
end
-- Java's food for a baby: slime balls (tag sulfur_cube_food); an adult is tempted by anything it can swallow
function M.is_food(key) for _, f in ipairs(D.food) do if key == "minecraft:" .. f or key == "minecraft:slime_ball" then return true end end return false end
function M.ageup_seconds_when_feeding(ticks_until_adult) return math.floor(ticks_until_adult / 20 * 0.1) end   -- AgeableMob.getSpeedUpSecondsWhenFeeding (-age = ticks until adult)
-- ageUp(seconds): the new age, capped at 0
function M.age_up(age, seconds) age = age + seconds * 20; if age > 0 then age = 0 end return age end
-- the pickup timer: a swallowed item cannot be taken again for 100 ticks after a shear
return M
