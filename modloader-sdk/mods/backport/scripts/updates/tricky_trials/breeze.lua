-- Java 1.21 breeze, breeze rod and wind charge. Breeze.createAttributes: 30 health, speed 0.63, attack 3, follow range 24 (it never melees:
-- the attack is the wind charge). Java's model and keyframes (BreezeModel / BreezeAnimation, tools/java_model_geo.py, tools/java_anim.py)
-- with the eyes as an emissive layer in private builds; the wind layer is not drawn. Behaviour here: within 16 blocks of a player (Shoot
-- ATTACK_RANGE_MAX_SQRT 256) it plays the shoot pose, 15 ticks later a wind charge leaves it: a real projectile (lce.spawn_projectile: the stock
-- Snowball with the "backport:breeze_charge" item's vtable, 0.7 blocks per tick, Java spread (5 + 4 * difficulty) * 0.0075) that bursts on impact
-- (ProjectileHit; radius 3, knockback). Where the spawn is unavailable the same flight is simulated as a point (lib/wind.lua). Then it rests 40 ticks. Long jump (LongJump): when not shooting and the target is more than 4 blocks away it inhales 20 ticks (state 3) and
-- leaps (state 2) at the target at an angle of 40..60 degrees, speed min(1.4, 0.06 * distance + 0.4). It deflects projectiles (arrows etc. do
-- no damage and play the deflect sound). Sounds (private builds): charge, shoot, inhale, jump, deflect, slide, wind burst. The wind charge item is
-- thrown like a snowball (burst radius 1.2); a breeze rod crafts into 4 wind charges. The wind layer (BreezeWindLayer: wind_* parts in a 128x128 UV
-- space with a scrolling texture) is not drawn: the model packer has one UV space per model.
local A = require("lib.art")
local items = require("art.items")
local W = require("lib.wind")
local MS = require("lib.model_state")
local KEY = "backport:breeze"
local ROD, CHARGE, BCHARGE = "backport:breeze_rod", "backport:wind_charge", "backport:breeze_charge"
local c = A.c
local def = {
  id = "breeze", update = "tricky_trials", java = "1.21", title = "Breeze and wind charge", default = true,
  textures = {
    {key = ROD, atlas = "items", art = A.paint(items.TEMPLATES.ingot, {o = c(0x3a4a66), d = c(0x6f8fb8), m = c(0xa9c6e8), l = c(0xd8ecff), h = c(0xffffff)})},
    {key = CHARGE, atlas = "items", art = A.paint(items.TEMPLATES.scrap, {o = c(0x4a5f78), d = c(0x7f9fc2), m = c(0xb9d4ee), l = c(0xe2f1ff), h = c(0xffffff)})},
  },
  items = {
    {key = ROD, name = "Breeze Rod", handheld = true, texture = ROD, creative_tab = "minecraft:materials"},
    {key = CHARGE, name = "Wind Charge", texture = CHARGE, max_stack = 64, creative_tab = "minecraft:materials",
     throwable = {speed = 1.5, inaccuracy = 1.0, damage = 0}},
    -- the breeze's own charge: a throwable item that is never given (no Creative tab), launched with lce.spawn_projectile
    {key = BCHARGE, name = "Wind Charge (breeze)", texture = CHARGE, max_stack = 64, throwable = {speed = 0.7, inaccuracy = 13.0, damage = 0}},
  },
  recipes = {{key = CHARGE, result = CHARGE, count = 4, shapeless = true, cells = {ROD}}},
  entities = {
    {key = KEY, name = "Breeze", base_mob = "minecraft:zombie_pigman", model = "breeze", category = 0, spawn_egg = true,
     max_health_milli = 30000, move_speed_milli = 630, attack_damage_milli = 0, follow_range_milli = 24000,
     drops = {{item = ROD, min = 1, max = 2, looting = 1}},
     sound_ambient = "backport:breeze_ambient#entity.zombie.ambient", sound_hurt = "backport:breeze_hurt#entity.zombie.hurt",
     sound_death = "backport:breeze_death#entity.zombie.death"},
  },
}
def.STATE = {shoot = 1, jump = 2, inhale = 3, slide = 4}
def.RANGE_SQ, def.WINDUP, def.SHOT_TICKS, def.REST = 256, 15, 23, 40
def.JUMP_MIN_DIST, def.INHALE_TICKS, def.JUMP_COOLDOWN = 4, 20, 10
def.JUMP_ANGLES = {40, 45, 50, 55, 60}   -- LongJump.ALLOWED_ANGLES
-- the leap: returns vx, vy, vz of a jump from (0, 0) towards (dx, dz) at the given angle (degrees) and distance
function def.jump_velocity(dx, dz, dist, angle)
  local v = math.min(1.4, 0.06 * dist + 0.4)
  local a = math.rad(angle)
  local len = math.sqrt(dx * dx + dz * dz)
  if len < 1e-6 then return 0, v * math.sin(a), 0 end
  return dx / len * v * math.cos(a), v * math.sin(a), dz / len * v * math.cos(a)
end

-- one tick of the behaviour cycle: st = {phase, t, jump_next}; dist_sq to the target (nil = none). Returns the model state to show and an
-- action: "charge" (the shoot starts), "fire" (the charge leaves), "inhale" (a long jump starts), "jump" (the leap).
-- It shoots, rests, then (target more than 4 blocks away) leaps, and repeats.
function def.step(st, dist_sq)
  st.t = st.t or 0
  if st.phase == "shoot" then
    st.t = st.t + 1
    if st.t == def.WINDUP then return def.STATE.shoot, "fire" end
    if st.t >= def.SHOT_TICKS then st.phase, st.t = "rest", 0 end
    return def.STATE.shoot
  elseif st.phase == "rest" then
    st.t = st.t + 1
    if st.t >= def.REST then st.phase, st.t = nil, 0 end
    return 0
  elseif st.phase == "inhale" then
    st.t = st.t + 1
    if st.t >= def.INHALE_TICKS then st.phase, st.t = "air", 0; return def.STATE.jump, "jump" end
    return def.STATE.inhale
  elseif st.phase == "air" then
    st.t = st.t + 1
    if st.t >= 12 then st.phase, st.t = nil, -def.JUMP_COOLDOWN end
    return def.STATE.jump
  end
  if st.t < 0 then st.t = st.t + 1; return 0 end
  if not dist_sq then return 0 end
  if st.jump_next and dist_sq > def.JUMP_MIN_DIST ^ 2 and dist_sq <= 24 * 24 then
    st.jump_next, st.phase, st.t = false, "inhale", 0
    return def.STATE.inhale, "inhale"
  end
  if dist_sq <= def.RANGE_SQ then st.jump_next, st.phase, st.t = true, "shoot", 0; return def.STATE.shoot, "charge" end
  if dist_sq > def.JUMP_MIN_DIST ^ 2 and dist_sq <= 24 * 24 then st.phase, st.t = "inhale", 0; return def.STATE.inhale, "inhale" end
  return 0
end

function def.behaviour(ctx)
  local seen, identified, chargeid, bchargeid = {}, {}, nil, nil
  local flights = W.new_flights()
  local function sound(e, name) if lce.play_sound then pcall(lce.play_sound, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), "backport:" .. name) end end
  local function gauss() local u1, u2 = math.random(), math.random(); return math.sqrt(-2 * math.log(u1 + 1e-12)) * math.cos(2 * math.pi * u2) end
  local function is_breeze(e)
    local v = identified[e.entity]
    if v ~= nil then return v end
    v = false
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 2, 8) or {}) do if n.entity == e.entity then v = n.key == KEY end end
    end
    identified[e.entity] = v
    return v
  end
  ctx.on("EntityDeath", function(e) identified[e.entity] = nil; seen[e.entity] = nil end)
  -- Breeze: projectiles are deflected (no damage)
  ctx.on("EntityDamage", function(e)
    if not ctx.live() or not e.entity or not e.projectile then return end
    if is_breeze({entity = e.entity, x = e.x, y = e.y, z = e.z}) then sound(e, "breeze_deflect"); return true end
  end)
  -- the charges in flight (simulated)
  ctx.on("ServerTick", function()
    if not ctx.live() or #flights == 0 then return end
    W.step(flights,
      function(level, x, y, z) local b = lce.get_block(level, x, y, z); return b ~= nil and b >= 0 and (b & 0xfff) ~= 0 end,
      function(level, x, y, z, owner)
        local out = {}
        for _, p in ipairs(lce.player.list() or {}) do
          local ps = lce.player.state(p)
          if ps and ps.alive ~= false and ps.gamemode ~= 1 and ps.gamemode ~= 3 then out[#out + 1] = {x = ps.x, y = ps.y + 0.9, z = ps.z} end
        end
        for _, n in ipairs(lce.world.nearby(x, y, z, 2, 6) or {}) do if n.entity ~= owner and n.key ~= KEY then out[#out + 1] = {x = n.x, y = n.y + 0.5, z = n.z} end end
        return out
      end)
  end)
  ctx.on("ProjectileHit", function(e)   -- the player's wind charge
    if not ctx.live() then return end
    chargeid = chargeid or (lce.resolve_item and lce.resolve_item(CHARGE))
    bchargeid = bchargeid or (lce.resolve_item and lce.resolve_item(BCHARGE))
    if e.item_id == chargeid then W.burst(e.level, e.x + 0.5, e.y + 0.5, e.z + 0.5, W.PLAYER_RADIUS)
    elseif e.item_id == bchargeid then W.burst(e.level, e.x + 0.5, e.y + 0.5, e.z + 0.5, W.BREEZE_RADIUS) end
  end)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_breeze(e) then return end
    local w = seen[e.entity]
    if not w then w = {st = {}, shown = 0}; seen[e.entity] = w end
    local cx, cy, cz = e.x + 0.5, e.y + 0.5, e.z + 0.5
    local target, td
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false and ps.gamemode ~= 1 and ps.gamemode ~= 3 then
        local d = (ps.x - cx) ^ 2 + (ps.y - cy) ^ 2 + (ps.z - cz) ^ 2
        if not td or d < td then target, td = {handle = p, ps = ps}, d end
      end
    end
    if target then pcall(lce.entity.set_target, e.entity, target.handle) end
    local state, action = def.step(w.st, td)
    if state ~= w.shown then
      w.shown = state; MS.set(e.entity, state)
      -- it stands still while it charges and inhales
      pcall(lce.entity.set_attribute, e.entity, "movement_speed", (state == def.STATE.shoot or state == def.STATE.inhale) and 0.0 or 0.63)
    end
    if action == "charge" then sound(e, "breeze_charge") end
    if action == "inhale" then sound(e, "breeze_inhale") end
    if action == "fire" and target then
      sound(e, "breeze_shoot")
      local difficulty = 2   -- the spread is (5 + 4 * difficulty); Normal until the difficulty is readable
      local dx, dy, dz = target.ps.x - cx, target.ps.y + 1.0 - (cy + 1.0), target.ps.z - cz
      local ok = lce.spawn_projectile and lce.spawn_projectile(BCHARGE, e.level, cx, cy + 1.0, cz, dx, dy, dz, 0.7, 5 + 4 * difficulty)
      if not ok then W.launch(flights, e.level, cx, cy + 1.0, cz, dx, dy, dz, 0.7, W.BREEZE_RADIUS, e.entity, 5 + 4 * difficulty, gauss) end
    end
    if action == "jump" and target then
      local ang = def.JUMP_ANGLES[math.random(1, #def.JUMP_ANGLES)]
      local vx, vy, vz = def.jump_velocity(target.ps.x - cx, target.ps.z - cz, math.sqrt(td), ang)
      sound(e, "breeze_jump")
      pcall(lce.set_motion, e.entity, vx, vy, vz)
    end
  end)
end
return def
