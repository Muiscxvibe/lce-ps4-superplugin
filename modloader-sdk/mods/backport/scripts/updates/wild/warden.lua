-- Java 1.19 warden. Stats are Warden.createAttributes: 500 health, speed 0.3, knockback resistance 1, attack damage 30, follow range
-- 24. Java's model (WardenModel.createBodyLayer through tools/java_model_geo.py: body, ribcages, head, tendrils, arms, legs) and, in
-- private builds, Java's warden.png. It is a zombie pigman underneath (neutral, never burns, melee with the attribute damage) and
-- everything the warden decides is done here: hearing (it listens to the vibrations of lib/vibrations.lua within 16 blocks, +10
-- anger for the player behind each; a player within 6 blocks is smelt, +35 at most every 100 ticks), anger above 80 sets its target
-- (it decays 1 per 2 ticks, and the target is dropped below 40), and the sonic boom (target 3..15 blocks away: after 34 ticks 10
-- damage that armour does not stop (the health is lowered directly) and a knockback, then 100 ticks of rest). Spawned by a shrieker at warning level 4.
-- Fire immune (EntityDamage now carries the DamageSource flags: lce_ev_entity.damage_flags, Lua e.fire / e.explosion / ...).
-- Model states (lce.entity_model_state): emerge on spawn, roar when it first targets, sniff now and then, attack and sonic boom poses; the
-- keyframes are Java's WardenAnimation (tools/import_java_animation.py reads them from the jar). It digs back into the ground and despawns
-- after DIG_COOLDOWN (1200) ticks with no target, anger or vibration (WardenAi.setDigCooldown / Digging behaviour, 100 ticks).
-- the glowing layers are the model's emissive layers (bioluminescent, spots, tendrils, heart); its pose sounds are custom WAV events (the
-- zombie's ambient, hurt and death sounds are still the base mob's).
local V = require("lib.vibrations")
local MS = require("lib.model_state")
local KEY = "backport:warden"
local def = {
  id = "warden", update = "wild", java = "1.19", title = "Warden", default = true,
  needs = {"sculk_growth"},
  entities = {
    {key = KEY, name = "Warden", no_name_tag = false, base_mob = "minecraft:zombie_pigman", model = "warden",
     category = 0, spawn_egg = true, max_health_milli = 500000, move_speed_milli = 300, attack_damage_milli = 30000,
     follow_range_milli = 24000,
     sound_ambient = "backport:warden_ambient#entity.zombie.ambient", sound_hurt = "backport:warden_hurt#entity.zombie.hurt",
     sound_death = "backport:warden_death#entity.zombie.death",
     drops = {{item = "backport:sculk_catalyst", min = 1, max = 1}}},   -- Java entities/warden.json (the stock zombie pigman loot is replaced)
  },
}
def.ANGER_TARGET, def.ANGER_DROP, def.VIBRATION_ANGER, def.SNIFF_ANGER, def.SNIFF_EVERY = 80, 40, 10, 35, 100
-- model states (lce.entity_model_state; the clips of animations/warden.animation.json, mod.json "clips") and their lengths in ticks
-- (WardenAnimation: emerge 6.68 s, dig 5 s, roar 4.2 s, sniff 4.16 s, attack 0.33 s)
def.POSE = {emerge = 1, dig = 2, roar = 3, sniff = 4, attack = 5, sonic_boom = 6}
def.POSE_TICKS = {emerge = 134, dig = 100, roar = 84, sniff = 84, attack = 7, sonic_boom = 60}
def.FROZEN = {emerge = true, dig = true, roar = true, sniff = true, sonic_boom = true}   -- it does not walk while these play
def.BOOM_WINDUP, def.BOOM_TOTAL, def.BOOM_REST, def.BOOM_DAMAGE, def.HEAR_RANGE = 34, 60, 100, 10, 16
-- sounds: the Java events, one variant each (tools/import_warden_sounds.py), played when the pose starts (audio195 custom sounds, G11)
def.POSE_SOUND = {emerge = "emerge", dig = "dig", roar = "roar", sniff = "sniff", attack = "attack_impact", sonic_boom = "sonic_charge"}
def.DIG_COOLDOWN = 1200   -- WardenAi.DIGGING_COOLDOWN: ticks of quiet (no target, no disturbance) before it digs away

-- AngerManagement: anger by name; decays 1 every 2 ticks. Returns the name to target (the most angry above the target mark) or nil.
function def.new_state() return {anger = {}, ticks = 0, boom = nil, rest = 0, sniff = 0, target = nil, pose = nil, pose_left = 0, attack_rest = 0, dig_cd = def.DIG_COOLDOWN} end
-- the model pose machine: start(st, name) -> the state id to show (or nil); tick(st) -> (state id, changed) each tick
function def.pose_start(st, name) st.pose, st.pose_left = name, def.POSE_TICKS[name] end
function def.pose_tick(st)
  if not st.pose then return 0, false end
  st.pose_left = st.pose_left - 1
  if st.pose_left <= 0 then st.pose = nil; return 0, true end
  return def.POSE[st.pose], false
end
function def.hear(st, name, amount)
  st.dig_cd = def.DIG_COOLDOWN   -- a disturbance restarts the dig cooldown (setDisturbanceLocation)
  if name then st.anger[name] = (st.anger[name] or 0) + amount end
end
-- the dig rule: each tick; returns "dig" the tick the dig pose starts. A target keeps the cooldown full (DIG_COOLDOWN_SETTER).
function def.tick_dig(st, has_target)
  if has_target or st.pose then st.dig_cd = def.DIG_COOLDOWN; return nil end
  st.dig_cd = st.dig_cd - 1
  if st.dig_cd <= 0 then st.dig_cd = def.DIG_COOLDOWN; return "dig" end
end
function def.tick_anger(st)
  st.ticks = st.ticks + 1
  if st.ticks % 2 == 0 then
    for n, v in pairs(st.anger) do
      if v <= 1 then st.anger[n] = nil else st.anger[n] = v - 1 end
    end
  end
  local best, bv = nil, 0
  for n, v in pairs(st.anger) do if v > bv then best, bv = n, v end end
  if st.target and (st.anger[st.target] or 0) >= def.ANGER_DROP then return st.target end
  st.target = nil
  if best and bv >= def.ANGER_TARGET then st.target = best end
  return st.target
end
-- the sonic boom: started when the target is 3..15 blocks away and it rests no more; returns "boom" on the tick the damage lands
function def.tick_boom(st, dist)
  if st.rest > 0 then st.rest = st.rest - 1 end
  if st.boom then
    st.boom = st.boom + 1
    if st.boom == def.BOOM_WINDUP then return "boom" end
    if st.boom >= def.BOOM_TOTAL then st.boom = nil; st.rest = def.BOOM_REST end
    return nil
  end
  if st.target and dist and dist >= 3 and dist <= 15 and st.rest <= 0 then st.boom = 0 end
  return nil
end

function def.behaviour(ctx)
  MS.setup(ctx)   -- remote clients receive the pose over a payload channel
  local wardens = {}   -- entity pointer -> state
  local function who(src) return src end
  V.on_event(function(level, event, x, y, z, src)
    if not ctx.live() or not src then return end
    for _, w in pairs(wardens) do
      if w.level == level and (w.x - x) ^ 2 + (w.y - y) ^ 2 + (w.z - z) ^ 2 <= def.HEAR_RANGE ^ 2 then def.hear(w.st, who(src), def.VIBRATION_ANGER); w.pulse = true end   -- the tendrils shake
    end
  end)
  local identified = {}
  local function is_warden(e)
    local v = identified[e.entity]
    if v ~= nil then return v end
    v = false
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 2, 8) or {}) do
        if n.entity == e.entity then v = n.key == KEY end
      end
    end
    identified[e.entity] = v
    return v
  end
  ctx.on("EntityDeath", function(e) if wardens[e.entity] then MS.set(e.entity, 0) end; identified[e.entity] = nil; wardens[e.entity] = nil end)
  -- EntityType.fireImmune(): fire, lava and burning do nothing (explosions still hurt it, as in Java)
  ctx.on("EntityDamage", function(e)
    if not ctx.live() or not e.fire or not e.entity then return end
    if is_warden({entity = e.entity, x = e.x, y = e.y, z = e.z}) then return true end
  end)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_warden(e) then return end
    local w = wardens[e.entity]
    if not w then
      w = {st = def.new_state()}
      wardens[e.entity] = w
      pcall(lce.entity.set_attribute, e.entity, "knockback_resistance", 1.0)
    end
    w.level, w.x, w.y, w.z = e.level, e.x + 0.5, e.y + 0.5, e.z + 0.5
    local st = w.st
    if not w.born then   -- Warden.emerge: it rises from the ground first (134 ticks, no walking)
      w.born = true
      def.pose_start(st, "emerge"); w.shown = nil
    end
    local function sound(name)
      if lce.play_sound then pcall(lce.play_sound, e.level, e.x, e.y, e.z, "backport:warden_" .. name) end
    end
    local function show()
      local id = st.pose and def.POSE[st.pose] or 0
      if id ~= w.shown then
        w.shown = id
        if st.pose and def.POSE_SOUND[st.pose] then sound(def.POSE_SOUND[st.pose]) end
        MS.set(e.entity, id)
        -- it stands still while it emerges, roars, sniffs or booms
        local frozen = st.pose and def.FROZEN[st.pose]
        pcall(lce.entity.set_attribute, e.entity, "movement_speed", frozen and 0.0 or 0.3)
      end
    end
    if st.pose and st.ticks % 20 == 0 then MS.resend(e.entity, def.POSE[st.pose], w.aux) end   -- for a client that joined meanwhile
    local was = st.pose
    local _, ended = def.pose_tick(st)
    if ended and was == "dig" then MS.set(e.entity, 0); pcall(lce.entity.despawn, e.entity); wardens[e.entity] = nil; return end   -- Digging.stop removes it
    show()
    -- sniff: a player within 6 blocks is noticed
    st.sniff = st.sniff - 1
    local nearest, nd
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false and ps.gamemode ~= 1 and ps.gamemode ~= 3 then
        local d = math.sqrt((ps.x - w.x) ^ 2 + (ps.y - w.y) ^ 2 + (ps.z - w.z) ^ 2)
        if not nd or d < nd then nearest, nd = ps, d end
      end
    end
    if nearest and nd <= 6 and st.sniff <= 0 then def.hear(st, nearest.name, def.SNIFF_ANGER); st.sniff = def.SNIFF_EVERY end
    local had_target = st.target
    local target = def.tick_anger(st)
    if w.pulse then w.pulse = nil; MS.pulse(e.entity) end
    if w.aux and st.ticks % (40 - w.aux) == 0 then sound("heartbeat") end   -- Warden.tick: a beat every 40 - aux ticks
    if st.ticks % 10 == 0 then   -- the heartbeat speeds up with anger: delay 40 - floor(clamp(anger / 80, 0, 1) * 30) (Warden.tick)
      local top = 0
      for _, v in pairs(st.anger) do if v > top then top = v end end
      local aux = math.floor(math.min(1, top / 80) * 30)
      if aux ~= w.aux then w.aux = aux; MS.aux(e.entity, aux) end
    end
    if target and not had_target and not st.pose then def.pose_start(st, "roar"); show() end   -- it roars when it first targets someone
    if not target and not st.pose and st.ticks % 200 == 0 then def.pose_start(st, "sniff"); show() end   -- and sniffs now and then
    if def.tick_dig(st, target ~= nil) == "dig" then def.pose_start(st, "dig"); show() end
    local tp = target and lce.player.find and lce.player.find(target)
    if tp then
      local ts = lce.player.state(tp)
      pcall(lce.entity.set_target, e.entity, tp)
      local dist = ts and math.sqrt((ts.x - w.x) ^ 2 + (ts.y - w.y) ^ 2 + (ts.z - w.z) ^ 2)
      if st.boom and st.boom <= 1 and not st.pose then def.pose_start(st, "sonic_boom"); show() end
      if st.attack_rest > 0 then st.attack_rest = st.attack_rest - 1
      elseif dist and dist < 2.6 and not st.pose then def.pose_start(st, "attack"); st.attack_rest = 20; show() end   -- the melee swing
      if def.tick_boom(st, dist) == "boom" and ts then
        sound("sonic_boom")
        -- the sonic boom is DamageTypes.SONIC_BOOM: armour and enchantments do not reduce it, so the health is taken directly (a lethal one
        -- goes through the normal damage path so the player dies properly)
        if ts.health and ts.health > def.BOOM_DAMAGE then lce.player.set_health(tp, ts.health - def.BOOM_DAMAGE)
        else lce.damage_entity(tp, 1000) end
        local dx, dz = ts.x - w.x, ts.z - w.z
        local len = math.max(0.001, math.sqrt(dx * dx + dz * dz))
        pcall(lce.set_motion, tp, dx / len * 2.5, 0.5 * 2.5, dz / len * 2.5)
      end
    else
      st.boom = nil
    end
  end)
end

return def
