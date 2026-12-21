-- Java 26.3 spear rules, pure (no lce calls): the seven materials as the game holds them (tools/oracle/SpearRef.java prints the same numbers from the real
-- registry; tests/test_spear_oracle.py compares), KineticWeapon.Condition.test, KineticWeapon.damageEntities' per-target decision, AttackRange and
-- ProjectileUtil.getHitEntitiesAlong's segment, and SpearUseGoal's state machine.
local M = {}

-- name, durability, enchantability, attack damage bonus (ToolMaterial.attackDamageBonus), repair item, swing ticks (swing seconds * 20),
-- damage multiplier, delay ticks, {dismount: max ticks, min speed}, {knockback}, {damage: max ticks, min relative speed}
M.MATERIALS = {
  {id = "wooden",    name = "Wooden",    durability = 59,   enchant = 15, bonus = 0, repair = "minecraft:planks",       swing = 13, mult = 0.7,   delay = 15, dismount = {100, 14.0}, knockback = {200, 5.1}, damage = {300, 4.6}},
  {id = "stone",     name = "Stone",     durability = 131,  enchant = 5,  bonus = 1, repair = "minecraft:cobblestone",   swing = 15, mult = 0.82,  delay = 14, dismount = {90, 13.0},  knockback = {180, 5.1}, damage = {275, 4.6}},
  {id = "copper",    name = "Copper",    durability = 190,  enchant = 13, bonus = 1, repair = "backport:copper_ingot",  swing = 17, mult = 0.82,  delay = 13, dismount = {80, 12.0},  knockback = {165, 5.1}, damage = {250, 4.6}},
  {id = "iron",      name = "Iron",      durability = 250,  enchant = 14, bonus = 2, repair = "minecraft:iron_ingot",   swing = 19, mult = 0.95,  delay = 12, dismount = {50, 11.0},  knockback = {135, 5.1}, damage = {225, 4.6}},
  {id = "golden",    name = "Golden",    durability = 32,   enchant = 22, bonus = 0, repair = "minecraft:gold_ingot",   swing = 19, mult = 0.7,   delay = 14, dismount = {70, 13.0},  knockback = {170, 5.1}, damage = {275, 4.6}},
  {id = "diamond",   name = "Diamond",   durability = 1561, enchant = 10, bonus = 3, repair = "minecraft:diamond",      swing = 21, mult = 1.075, delay = 10, dismount = {60, 10.0},  knockback = {130, 5.1}, damage = {200, 4.6}},
  {id = "netherite", name = "Netherite", durability = 2031, enchant = 15, bonus = 4, repair = "backport:netherite_ingot", swing = 23, mult = 1.2,  delay = 8,  dismount = {50, 9.0},   knockback = {110, 5.1}, damage = {175, 4.6}},
}
M.BY_ID = {}
for _, m in ipairs(M.MATERIALS) do M.BY_ID[m.id] = m end
M.CONTACT_COOLDOWN = 10   -- KineticWeapon.contactCooldownTicks: the same entity is not stabbed again for 10 ticks
M.FORWARD_MOVEMENT = 0.38
M.USE_DURATION = 72000    -- UseEffects / the trident's getUseDuration in 1.95
M.RANGE = {min = 2.0, max = 4.5, min_creative = 2.0, max_creative = 6.5, margin = 0.125, mob_factor = 0.5}   -- AttackRange of every spear
M.PLAYER_BASE_DAMAGE = 1.0   -- the attacker's own ATTACK_DAMAGE base value: a player's 1.0; a mob passes its own

-- KineticWeapon.computeDamageUseDuration: delay + the damage condition's duration
function M.use_duration(m) return m.delay + m.damage[1] end
-- Item attack damage as the player shows it: the base 1 plus the material bonus (1.95 sword items add 4 to their tier, see spears.lua)
function M.attack_damage(m) return 1 + m.bonus end

-- Condition.test(ticks, attackerSpeed, relativeSpeed, mobFactor); `cond` is {maxDurationTicks, minSpeed, minRelativeSpeed}
function M.test(cond, ticks, attacker_speed, relative_speed, factor)
  return ticks <= cond[1] and attacker_speed >= cond[2] * factor and relative_speed >= cond[3] * factor
end
-- the three conditions of a material: dismount / knockback are attacker-speed ones, damage is a relative-speed one
function M.conditions(m)
  return {dismount = {m.dismount[1], m.dismount[2], 0}, knockback = {m.knockback[1], m.knockback[2], 0}, damage = {m.damage[1], 0, m.damage[2]}}
end

local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
M.dot = dot
-- Entity look direction from yaw / pitch degrees (1.95: yaw 0 = south, pitch > 0 looks down), as Entity.calculateViewVector
function M.look(yaw, pitch)
  local p, y = math.rad(pitch), math.rad(-yaw)
  local cy, sy, cp, sp = math.cos(y), math.sin(y), math.cos(p), math.sin(p)
  return {sy * cp, -sp, cy * cp}
end

-- KineticWeapon.damageEntities for one target. `useTicks` = getUseDuration - remaining; `look` unit vector; `motion` / `target_motion` blocks per second;
-- `is_player` picks the mob factor 1 / 0.2. Returns nil when the target is not stabbed this tick, else {damage, knockback, dismount, deals_damage}.
function M.stab(m, use_ticks, look, motion, target_motion, is_player, base_damage)
  if use_ticks < m.delay then return nil end
  local ticks = use_ticks - m.delay
  local speed = dot(look, motion)
  local factor = is_player and 1.0 or 0.2
  local rel = math.max(0.0, speed - dot(look, target_motion))
  local c = M.conditions(m)
  local dismount = M.test(c.dismount, ticks, speed, rel, factor)
  local knockback = M.test(c.knockback, ticks, speed, rel, factor)
  local hurt = M.test(c.damage, ticks, speed, rel, factor)
  if not (dismount or knockback or hurt) then return nil end
  return {damage = (base_damage or M.PLAYER_BASE_DAMAGE) + math.floor(rel * m.mult), knockback = knockback, dismount = dismount, hurt = hurt}
end

-- AttackRange.effectiveMinRange / effectiveMaxRange
function M.reach(creative)
  local r = M.RANGE
  if creative then return r.min_creative, r.max_creative end
  return r.min, r.max
end
-- ProjectileUtil.getHitEntitiesAlong: the segment from eye + look * minReach to eye + look * (maxReach + max(0, knownMovement . look))
function M.segment(eye, look, creative, known_movement)
  local lo, hi = M.reach(creative)
  local extra = math.max(0.0, known_movement and dot(known_movement, look) or 0.0)
  return {eye[1] + look[1] * lo, eye[2] + look[2] * lo, eye[3] + look[3] * lo}, {eye[1] + look[1] * (hi + extra), eye[2] + look[2] * (hi + extra), eye[3] + look[3] * (hi + extra)}
end
-- AABB.clip: the entry point of the segment a -> b into the box {x0,y0,z0,x1,y1,z1}, or nil (Java's Optional); a start inside the box returns the start
function M.clip(box, a, b)
  local tmin, tmax = 0.0, 1.0
  for i = 1, 3 do
    local d = b[i] - a[i]
    local lo, hi = box[i], box[i + 3]
    if math.abs(d) < 1e-9 then
      if a[i] < lo or a[i] > hi then return nil end
    else
      local t1, t2 = (lo - a[i]) / d, (hi - a[i]) / d
      if t1 > t2 then t1, t2 = t2, t1 end
      if t1 > tmin then tmin = t1 end
      if t2 < tmax then tmax = t2 end
      if tmin > tmax then return nil end
    end
  end
  return {a[1] + (b[1] - a[1]) * tmin, a[2] + (b[2] - a[2]) * tmin, a[3] + (b[3] - a[3]) * tmin}, tmin
end
function M.inflate(box, g) return {box[1] - g, box[2] - g, box[3] - g, box[4] + g, box[5] + g, box[6] + g} end
-- A box from an entity's feet position and size (Entity bounding box: width x height x width centred on x / z)
function M.box_of(x, y, z, w, h) return {x - w / 2, y, z - w / 2, x + w / 2, y + h, z + w / 2} end
-- getManyEntityHitResult without the block test: the entities whose margin-inflated box the segment touches, nearest first
function M.hits(boxes, a, b, margin)
  local out = {}
  for i, bx in ipairs(boxes) do
    local p, t = M.clip(bx, a, b)
    if not p and margin > 0 then p, t = M.clip(M.inflate(bx, margin), a, b) end
    if p then out[#out + 1] = {index = i, t = t, point = p} end
  end
  table.sort(out, function(u, v) return u.t < v.t end)
  return out
end

-- ---- SpearUseGoal (Zombie.addBehaviourGoals: SpearUseGoal(this, 1.0, 1.0, 10.0, 2.0) at priority 2) ----
M.GOAL = {charge = 1.0, reposition = 1.0, approach = 10.0, in_range = 2.0, min_reposition = 6, max_reposition = 7, min_cooldown = 9, max_cooldown = 11}
M.GOAL.MAX_FLEEING = math.floor((100 + 1) / 2)   -- reducedTickDelay(100)
function M.reduced_tick_delay(n) return math.floor((n + 1) / 2) end
function M.new_state() return {engage = -1, fleeing = -1, away = nil, done = false} end
-- One tick of SpearUseGoal.tick. `s` the state, `w` the world as the goal sees it:
--   dist_sq (to the target), passenger (is the mob riding), charge_modifier (the root vehicle's chargeSpeedModifier, 1.0 for a plain mob), use_duration (KineticWeapon use duration of the held item),
--   nav_done (the navigation has no path left), away(min, max) -> {x,y,z}|nil (LandRandomPos.getPosAway)
-- Returns the list of orders the caller carries out: {"look"}, {"move_target", speed}, {"move_to", x, y, z, speed}, {"start_using"}, {"stop_using"}.
function M.goal_tick(s, w)
  local G = M.GOAL
  local orders = {}
  if s.done then return orders end
  local e = w.passenger and 2 or 0
  orders[#orders + 1] = {"look"}
  if s.engage < 0 then   -- notEngagedYet
    if w.dist_sq > G.approach * G.approach then
      orders[#orders + 1] = {"move_target", w.charge_modifier * G.reposition}
      return orders
    end
    s.engage = M.reduced_tick_delay(w.use_duration)
    orders[#orders + 1] = {"start_using"}
  end
  if s.engage > 0 then   -- tickAndCheckEngagement: counts down, true on reaching 0
    s.engage = s.engage - 1
    if s.engage == 0 then
      orders[#orders + 1] = {"stop_using"}
      local d = math.sqrt(w.dist_sq)
      s.away = w.away(math.max(0.0, G.min_cooldown + e - d), math.max(1.0, G.max_cooldown + e - d))
      s.fleeing = 1
    end
  end
  if s.fleeing > 0 then   -- tickAndCheckFleeing
    s.fleeing = s.fleeing + 1
    if s.fleeing > G.MAX_FLEEING then s.done = true; return orders end
  end
  if s.away then
    orders[#orders + 1] = {"move_to", s.away[1], s.away[2], s.away[3], w.charge_modifier * G.reposition}
    if w.nav_done then
      if s.fleeing > 0 then s.done = true; return orders end
      s.away = nil
    end
    return orders
  end
  orders[#orders + 1] = {"move_target", w.charge_modifier * G.charge}
  if w.dist_sq < G.in_range * G.in_range and w.nav_done then
    local d = math.sqrt(w.dist_sq)
    s.away = w.away(G.min_reposition + e - d, G.max_reposition + e - d)
  end
  return orders
end
return M
