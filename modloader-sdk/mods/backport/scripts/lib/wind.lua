-- Java's wind burst: AbstractWindCharge.explode is a Level.explode with SimpleExplosionDamageCalculator(no block damage, no entity damage,
-- knockback multiplier 1.22): every entity within 2 * radius is pushed away from the centre by (1 - distance / (2 * radius)) * 1.22 blocks per
-- tick (no exposure test here; Java scales by the seen fraction of its box). radius 1.2 for the player's wind charge, 3.0 for the breeze's.
local W = {KNOCKBACK = 1.22, PLAYER_RADIUS = 1.2, BREEZE_RADIUS = 3.0}

-- the push on a point (x, y, z) from a burst at (cx, cy, cz): returns vx, vy, vz (0, 0, 0 outside 2 * radius)
function W.push(cx, cy, cz, x, y, z, radius, kb)
  local dx, dy, dz = x - cx, y - cy, z - cz
  local d = math.sqrt(dx * dx + dy * dy + dz * dz)
  local reach = 2 * radius
  if d >= reach then return 0, 0, 0 end
  kb = kb or W.KNOCKBACK
  if d < 1e-4 then return 0, kb, 0 end
  local k = (1 - d / reach) * kb
  return dx / d * k, dy / d * k, dz / d * k
end

-- bursts at the point: players and nearby mobs are pushed
function W.burst(level, cx, cy, cz, radius, kb)
  local n = 0
  local reach = math.ceil(2 * radius)
  if lce.player and lce.player.list then
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false then
        local vx, vy, vz = W.push(cx, cy, cz, ps.x, ps.y + 0.9, ps.z, radius, kb)
        if vx ~= 0 or vy ~= 0 or vz ~= 0 then
          if lce.set_motion and pcall(lce.set_motion, p, vx, vy, vz) then n = n + 1 end
        end
      end
    end
  end
  if lce.world and lce.world.nearby and lce.set_motion then
    for _, e in ipairs(lce.world.nearby(cx, cy, cz, reach, 16) or {}) do
      if e.entity and e.x then
        local vx, vy, vz = W.push(cx, cy, cz, e.x, e.y + 0.5, e.z, radius, kb)
        if vx ~= 0 or vy ~= 0 or vz ~= 0 then
          if pcall(lce.set_motion, e.entity, vx, vy, vz) then n = n + 1 end
        end
      end
    end
  end
  if lce.play_sound then pcall(lce.play_sound, level, math.floor(cx), math.floor(cy), math.floor(cz), "backport:wind_burst") end
  return n
end

-- ---- wind charges in flight (simulated: the game has no projectile entity for them, so a charge is a moving point) ----
-- BreezeWindCharge / WindCharge: no gravity, no drag; it bursts when it enters a solid block or comes within 0.6 of a living entity (not its
-- owner), or after 100 ticks. Breeze shot: speed 0.7 blocks per tick (Shoot.PROJECTILE_MOVEMENT_SCALE), aim spread (5 + 4 * difficulty) * 0.0075.
W.LIFETIME, W.HIT_RADIUS = 100, 0.6
function W.new_flights() return {} end
function W.launch(list, level, x, y, z, dx, dy, dz, speed, radius, owner, uncertainty, gauss)
  local len = math.sqrt(dx * dx + dy * dy + dz * dz)
  if len < 1e-6 then return false end
  dx, dy, dz = dx / len, dy / len, dz / len
  if uncertainty and uncertainty > 0 and gauss then
    dx, dy, dz = dx + gauss() * 0.0075 * uncertainty, dy + gauss() * 0.0075 * uncertainty, dz + gauss() * 0.0075 * uncertainty
  end
  list[#list + 1] = {level = level, x = x, y = y, z = z, vx = dx * speed, vy = dy * speed, vz = dz * speed, radius = radius, owner = owner, age = 0}
  return true
end
-- one tick of every flight; solid(level, x, y, z) -> bool and victims(level, x, y, z, owner) -> {{x, y, z}...} are the world probes. Returns the number of bursts.
function W.step(list, solid, victims)
  local bursts, keep = 0, {}
  for _, f in ipairs(list) do
    f.age = f.age + 1
    local hit = false
    local steps = 4   -- sub-steps so a fast charge cannot skip a thin wall
    for _ = 1, steps do
      local nx, ny, nz = f.x + f.vx / steps, f.y + f.vy / steps, f.z + f.vz / steps
      if solid(f.level, math.floor(nx), math.floor(ny), math.floor(nz)) then hit = true break end
      f.x, f.y, f.z = nx, ny, nz
      for _, v in ipairs(victims(f.level, f.x, f.y, f.z, f.owner) or {}) do
        if (v.x - f.x) ^ 2 + (v.y - f.y) ^ 2 + (v.z - f.z) ^ 2 <= W.HIT_RADIUS ^ 2 then hit = true break end
      end
      if hit then break end
    end
    if hit or f.age >= W.LIFETIME then
      if hit then W.burst(f.level, f.x, f.y, f.z, f.radius); bursts = bursts + 1 end
    else keep[#keep + 1] = f end
  end
  for i = #list, 1, -1 do list[i] = nil end
  for _, f in ipairs(keep) do list[#list + 1] = f end
  return bursts
end
return W
