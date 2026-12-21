-- Java 1.21.4 creaking (Creaking: 1 health, speed 0.4 while fighting / 0.3 idling, attack 3, follow range 32, step height 1.0625, fire
-- immune; the model, animations and eye layer are Java's, the Java pictures are private builds only). A creaking is a statue while a player
-- who can see it is within 12 blocks (Creaking.checkCanMove: ACTIVATION_RANGE_SQ 144; a player "looks at" it when the view direction is
-- within 60 degrees of the line to its body or head, no line-of-sight test): it does not move or attack then and plays the "invulnerable"
-- twitch when hurt. Otherwise it walks to the nearest player within 32 blocks and attacks (the attack pose plays).
-- A creaking a heart spawned is bound to it (lib/creaking_link.lua): it takes no damage, a hit makes the heart spread resin, and the heart
-- tears it down (creaking_heart.lua). Not done: the hurt / twitch particles, sniffing a player stuck in it, pathing around lit blocks. Spawn egg and Creative only.
local MS = require("lib.model_state")
local Link = require("lib.creaking_link")
local KEY = "backport:creaking"
local def = {
  id = "creaking", update = "garden_awakens", java = "1.21.4", title = "Creaking", default = true,
  entities = {
    {key = KEY, name = "Creaking", base_mob = "minecraft:zombie_pigman", model = "creaking", category = 0, spawn_egg = true,
     max_health_milli = 1000, move_speed_milli = 400, attack_damage_milli = 3000, follow_range_milli = 32000,
     sound_ambient = "backport:creaking_ambient#entity.zombie.ambient", sound_hurt = "backport:creaking_hurt#entity.zombie.hurt",
     sound_death = "backport:creaking_death#entity.zombie.death",
     drops = {{item = "minecraft:stick", min = 0, max = 0}}},   -- Java loot table is empty: a 0..0 entry replaces the base mob's stock loot (the oracle compares it)
  },
}
def.STATE = {attack = 1, invulnerable = 2, death = 3}
def.ACTIVATION_SQ = 144.0
def.SPEED_FIGHT, def.SPEED_IDLE = 0.4, 0.3
def.LOOK_DOT = 0.5

-- the view direction of a player (Entity yRot / xRot: yaw 0 = south, 90 = west; pitch > 0 looks down)
function def.view(yaw, pitch)
  local y, p = math.rad(yaw or 0), math.rad(pitch or 0)
  return -math.sin(y) * math.cos(p), -math.sin(p), math.cos(y) * math.cos(p)
end
-- true when the player at eye (ex, ey, ez) looking along (vx, vy, vz) has the creaking (box centre cx, cy, cz; head cx, cy + 1) in view
function def.looks_at(ex, ey, ez, vx, vy, vz, cx, cy, cz)
  for _, dy in ipairs({0, 1.2}) do
    local dx, dyy, dz = cx - ex, cy + dy - ey, cz - ez
    local len = math.sqrt(dx * dx + dyy * dyy + dz * dz)
    if len < 1e-6 then return true end
    if (dx * vx + dyy * vy + dz * vz) / len >= def.LOOK_DOT then return true end
  end
  return false
end
-- Creaking.checkCanMove for one tick: players = {{x, y, z, yaw, pitch}, ...} (eye position). false = frozen
function def.can_move(cx, cy, cz, players)
  for _, p in ipairs(players) do
    local dx, dy, dz = p.x - cx, p.y - cy, p.z - cz
    if dx * dx + dy * dy + dz * dz <= def.ACTIVATION_SQ then
      local vx, vy, vz = def.view(p.yaw, p.pitch)
      if def.looks_at(p.x, p.y, p.z, vx, vy, vz, cx, cy, cz) then return false end
    end
  end
  return true
end

function def.behaviour(ctx)
  local seen, identified = {}, {}
  local function is_creaking(e)
    local v = identified[e.entity]
    if v ~= nil then return v end
    v = false
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 2, 8) or {}) do if n.entity == e.entity then v = n.key == KEY end end
    end
    identified[e.entity] = v
    return v
  end
  ctx.on("EntityDeath", function(e) identified[e.entity] = nil; seen[e.entity] = nil; Link.unbind(e.entity) end)
  ctx.on("EntityDamage", function(e)   -- fire immune; a hurt creaking while frozen twitches (the invulnerable clip)
    if not ctx.live() or not e.entity then return end
    if Link.bound[e.entity] then Link.hurt(e.entity); return true end   -- bound to a heart: invulnerable, the heart is told
    if e.fire and is_creaking({entity = e.entity, x = e.x, y = e.y, z = e.z}) then return true end
  end)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_creaking(e) then return end
    local w = seen[e.entity]
    if not w then w = {pose = 0, hold = 0}; seen[e.entity] = w; pcall(lce.entity.set_attribute, e.entity, "knockback_resistance", 0.0) end
    local cx, cy, cz = e.x + 0.5, e.y + 0.5, e.z + 0.5
    local players, nearest, nd = {}, nil, 1e9
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false and ps.gamemode ~= 1 and ps.gamemode ~= 3 then
        players[#players + 1] = {x = ps.x, y = ps.y + 1.62, z = ps.z, yaw = ps.yaw, pitch = ps.pitch}
        local d = (ps.x - cx) ^ 2 + (ps.y - cy) ^ 2 + (ps.z - cz) ^ 2
        if d < nd then nearest, nd = p, d end
      end
    end
    local can = def.can_move(cx, cy, cz, players)
    local want = 0
    if not can then want = def.STATE.invulnerable
    elseif nearest and nd < 3 * 3 then want = def.STATE.attack end
    if want ~= w.pose then w.pose = want; MS.set(e.entity, want) end
    -- frozen: no walking and no hitting; otherwise the speed of a fighting creaking towards the nearest player within 32 blocks
    local speed = (not can) and 0.0 or (nearest and nd <= 32 * 32) and def.SPEED_FIGHT or def.SPEED_IDLE
    if speed ~= w.speed then w.speed = speed; pcall(lce.entity.set_attribute, e.entity, "movement_speed", speed) end
    local dmg = can and 3.0 or 0.0
    if dmg ~= w.dmg then w.dmg = dmg; pcall(lce.entity.set_attribute, e.entity, "attack_damage", dmg) end
    if can and nearest and nd <= 32 * 32 then pcall(lce.entity.set_target, e.entity, nearest) end
  end)
end
return def
