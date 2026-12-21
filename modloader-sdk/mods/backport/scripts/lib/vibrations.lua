-- Java's game events and VibrationSystem, as a mod-side bus (1.95 has no game event system): features emit(level, event, x, y, z)
-- from the hooks that exist, and every registered listener (the sculk sensors) within its range hears it.
--   * frequency: Java's VibrationSystem.VIBRATION_FREQUENCY_FOR_EVENT (an event without one is no vibration)
--   * range: the listener radius (8 for a sculk sensor, 16 calibrated); the distance is from the event to the listener's centre
--   * wool in the way (occludes_vibration_signals: #wool) stops it: all six rays between block centers must hit wool
--   * it arrives floor(distance) ticks later; the listener only takes it while it can activate (not active, not cooling down)
--   * the listener's redstone strength is max(1, 15 - floor(distance / range * 15)) (getRedstoneStrengthForDistance)
-- A listener describes itself through env.listener(level, x, y, z) -> {range, calibrated, ...} (nil: not one any more) and acts
-- through env.activate(level, x, y, z, frequency, power) / env.input(level, x, y, z); phases run on timers kept here.
local V = {}
V.FREQ = {
  step = 1, swim = 1, flap = 1,
  projectile_land = 2, hit_ground = 2, splash = 2, bounce = 2,
  item_interact_finish = 3, projectile_shoot = 3, instrument_play = 3,
  entity_action = 4, elytra_glide = 4, unequip = 4,
  entity_dismount = 5, equip = 5,
  entity_interact = 6, shear = 6, entity_mount = 6,
  entity_damage = 7,
  drink = 8, eat = 8,
  container_close = 9, block_close = 9, block_deactivate = 9, block_detach = 9,
  container_open = 10, block_open = 10, block_activate = 10, block_attach = 10, prime_fuse = 10, note_block_play = 10,
  block_change = 11,
  block_destroy = 12, fluid_pickup = 12,
  block_place = 13, fluid_place = 13,
  entity_place = 14, lightning_strike = 14, teleport = 14,
  entity_die = 15, explode = 15,
}
-- Java's resonance events carry the original vibration frequency.
for frequency = 1, 15 do V.FREQ["resonate_" .. frequency] = frequency end
-- #minecraft:ignore_vibrations_sneaking: a sneaking source makes none of these
V.IGNORE_SNEAKING = {hit_ground = true, projectile_shoot = true, step = true, swim = true, item_interact_finish = true}
V.OCCLUDER_IDS = {[35] = true}   -- wool (block id 35, every colour); the hook reads stock blocks by id

V.DIRECTIONS = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}

local state = {tick = 0, listeners = {}, pending = {}, timers = {}}
function V.reset() state = {tick = 0, listeners = {}, pending = {}, timers = {}} end
-- Features that react to a sensor's tendrils clicking (Java GameEvent.SCULK_SENSOR_TENDRILS_CLICKING: sculk shriekers hear it,
-- carrying the player who caused it): V.on_click(fn(level, x, y, z, source)); V.click(...) is called by the sensor.
local click_hooks = {}
function V.on_click(fn) click_hooks[#click_hooks + 1] = fn end
function V.click(level, x, y, z, src) for _, fn in ipairs(click_hooks) do fn(level, x, y, z, src) end end
-- Every vibration emitted (a warden listens like this, range 16): V.on_event(fn(level, event, x, y, z, src, frequency))
local event_hooks = {}
function V.on_event(fn) event_hooks[#event_hooks + 1] = fn end
function V.clear_hooks() click_hooks = {}; event_hooks = {} end
function V.state() return state end

local function pos_key(x, y, z) return x .. "," .. y .. "," .. z end

-- Listeners are learnt when they are placed, when they random-tick and when they hear something; one set per level.
function V.register(level, x, y, z)
  local set = state.listeners[level]
  if not set then set = {}; state.listeners[level] = set end
  set[pos_key(x, y, z)] = {x, y, z}
end
function V.forget(level, x, y, z)
  local set = state.listeners[level]
  local key = pos_key(x, y, z)
  if set then set[key] = nil end
  local pending, timers = state.pending[level], state.timers[level]
  if pending then pending[key] = nil end
  if timers then timers[key] = nil end
end

local function float(value)
  return (string.unpack("f", string.pack("f", value)))
end

function V.strength(distance, range)
  return math.max(1, 15 - math.floor((15 / range) * float(distance)))
end

-- BlockGetter.traverseBlocks: walk voxel crossings in order, including the end cells.
local function ray_hits(env, level, origin, target)
  local cell, step, delta, crossing = {}, {}, {}, {}
  for axis = 1, 3 do
    local span = target[axis] - origin[axis]
    local start = origin[axis] - span * 1e-7
    local finish = target[axis] + span * 1e-7
    cell[axis] = math.floor(start)
    step[axis] = span > 0 and 1 or -1
    delta[axis] = 1 / math.abs(finish - start)
    local fraction = start - cell[axis]
    crossing[axis] = span == 0 and math.huge or delta[axis] * (span > 0 and 1 - fraction or fraction)
  end
  while true do
    if env.occluder(level, cell[1], cell[2], cell[3]) then return true end
    local axis
    if crossing[1] < crossing[2] then
      axis = crossing[1] < crossing[3] and 1 or 3
    else
      axis = crossing[2] < crossing[3] and 2 or 3
    end
    if crossing[axis] > 1 then return false end
    crossing[axis] = crossing[axis] + delta[axis]
    cell[axis] = cell[axis] + step[axis]
  end
end

function V.occluded(env, level, ex, ey, ez, sx, sy, sz)
  local x, y, z = math.floor(ex) + 0.5, math.floor(ey) + 0.5, math.floor(ez) + 0.5
  local target = {math.floor(sx) + 0.5, math.floor(sy) + 0.5, math.floor(sz) + 0.5}
  local epsilon = 9.999999747378752e-6
  for _, direction in ipairs(V.DIRECTIONS) do
    local origin = {x + direction[1] * epsilon, y + direction[2] * epsilon, z + direction[3] * epsilon}
    if not ray_hits(env, level, origin, target) then return false end
  end
  return true
end

-- Emit a game event at (x, y, z) (block coordinates are cell centres: pass + 0.5). Returns how many listeners will hear it.
function V.emit(env, level, event, x, y, z, src)
  local freq = V.FREQ[event]
  if freq then for _, fn in ipairs(event_hooks) do fn(level, event, x, y, z, src, freq) end end
  local set = freq and state.listeners[level]
  if not set then return 0 end
  local pending = state.pending[level] or {}
  state.pending[level] = pending
  local heard = 0
  for key, p in pairs(set) do
    local sx, sy, sz = p[1], p[2], p[3]
    local info = env.listener(level, sx, sy, sz)
    if not info then
      V.forget(level, sx, sy, sz)
    else
      local cx, cy, cz = sx + 0.5, sy + 0.5, sz + 0.5
      local distance = math.sqrt((cx - x) ^ 2 + (cy - y) ^ 2 + (cz - z) ^ 2)
      local dx, dy, dz = sx - math.floor(x), sy - math.floor(y), sz - math.floor(z)
      local own_edit = dx == 0 and dy == 0 and dz == 0 and (event == "block_place" or event == "block_destroy")
      local current = pending[key]
      if (not current or current.emitted == state.tick) and distance <= info.range
          and not own_edit and env.can_activate(level, sx, sy, sz) then
        local input = info.calibrated and env.input(level, sx, sy, sz) or 0
        if (not info.calibrated or input == 0 or input == freq) and not V.occluded(env, level, x, y, z, cx, cy, cz) then
          heard = heard + 1
          local dist = float(distance)
          if not current or dist < current.dist or (dist == current.dist and freq > current.freq) then
            pending[key] = {x = sx, y = sy, z = sz, freq = freq, dist = dist, src = src, emitted = state.tick,
                            power_distance = float(math.sqrt(dx * dx + dy * dy + dz * dz)), left = math.floor(dist)}
          end
        end
      end
    end
  end
  return heard
end

-- Persistence (lib/levels.lua knows the dimension): what is in flight for one level as plain data, and the way back.
function V.snapshot(level)
  local out = {pending = {}, timers = {}}
  for _, v in pairs(state.pending[level] or {}) do
    out.pending[#out.pending + 1] = {x = v.x, y = v.y, z = v.z, freq = v.freq, dist = v.dist, src = v.src,
                                    left = v.left, power_distance = v.power_distance}
  end
  for lv, t in pairs(state.timers) do
    if lv == level then
      for _, tm in pairs(t) do out.timers[#out.timers + 1] = {x = tm.x, y = tm.y, z = tm.z, phase = tm.phase, left = math.max(0, tm.at - state.tick)} end
    end
  end
  return out
end
function V.restore(level, data)
  if type(data) ~= "table" then return end
  local pending = state.pending[level] or {}
  state.pending[level] = pending
  for _, v in ipairs(data.pending or {}) do
    local key = pos_key(v.x, v.y, v.z)
    -- Older saves can contain several in-flight arrivals for one listener.
    local previous = pending[key]
    if not previous or v.left < previous.left or (v.left == previous.left and
        (v.dist < previous.dist or (v.dist == previous.dist and v.freq > previous.freq))) then
      pending[key] = {x = v.x, y = v.y, z = v.z, freq = v.freq, dist = v.dist, src = v.src,
                      left = v.left, power_distance = v.power_distance or v.dist}
    end
  end
  for _, tm in ipairs(data.timers or {}) do V.after(level, tm.x, tm.y, tm.z, tm.left, tm.phase) end
end

-- Phase timers: ACTIVE for info.active_ticks, then COOLDOWN for 10, then INACTIVE (SculkSensorBlock.ACTIVE_TICKS 30 / 10, COOLDOWN_TICKS 10)
function V.after(level, x, y, z, ticks, phase)
  local t = state.timers[level]
  if not t then t = {}; state.timers[level] = t end
  t[pos_key(x, y, z)] = {at = state.tick + ticks, phase = phase, x = x, y = y, z = z}
end
function V.timed(level, x, y, z)
  local t = state.timers[level]
  return t and t[pos_key(x, y, z)] ~= nil
end

-- The levels that world services can reach right now (the server tick runs in one level's frame; others wait their turn).
function V.alive_levels(env)
  local out = {}
  for level in pairs(state.listeners) do if env.alive(level) then out[#out + 1] = level end end
  return out
end

-- One server tick: vibrations that arrive now activate their listener; phases advance. Work on a level that is out of reach
-- (another dimension than the frame's) stays queued, and so does a change that was refused.
function V.step(env)
  state.tick = state.tick + 1
  local alive = {}
  local function reachable(level)
    local a = alive[level]
    if a == nil then a = env.alive(level) and true or false; alive[level] = a end
    return a
  end
  local ending = {}
  for level, t in pairs(state.timers) do
    if reachable(level) then
      for key, tm in pairs(t) do
        if tm.at <= state.tick then ending[#ending + 1] = {level, tm}; t[key] = nil end
      end
    end
  end
  for _, e in ipairs(ending) do
    local level, tm = e[1], e[2]
    local ok
    if tm.phase == "cooldown" then ok = env.cooldown(level, tm.x, tm.y, tm.z) else ok = env.deactivate(level, tm.x, tm.y, tm.z) end
    if ok == false then
      V.after(level, tm.x, tm.y, tm.z, 1, tm.phase)   -- try again next tick
    elseif tm.phase == "cooldown" then
      V.after(level, tm.x, tm.y, tm.z, 10, "inactive")
    end
  end
  local arrivals = {}
  for level, pending in pairs(state.pending) do
    if reachable(level) then
      for key, v in pairs(pending) do
        if v.emitted ~= state.tick then
          v.emitted = nil
          v.left = math.max(0, v.left - 1)
          if v.left == 0 then
            arrivals[#arrivals + 1] = {level, key, v}
          end
        end
      end
    end
  end
  for _, arrival in ipairs(arrivals) do
    local level, key, v = arrival[1], arrival[2], arrival[3]
    local pending = state.pending[level]
    if pending[key] == v and (not env.delivery_ready or env.delivery_ready(level, v.x, v.z)) then
      local info = env.listener(level, v.x, v.y, v.z)
      if not info or not env.can_activate(level, v.x, v.y, v.z) then
        pending[key] = nil
      elseif env.activate(level, v.x, v.y, v.z, v.freq, V.strength(v.power_distance, info.range), v.src) ~= false then
        pending[key] = nil
        V.after(level, v.x, v.y, v.z, info.active_ticks, "cooldown")
      end
    end
  end
end

return V
