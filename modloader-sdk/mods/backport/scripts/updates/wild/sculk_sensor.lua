-- Java 1.19 sculk sensor and 1.20 calibrated sculk sensor (SculkSensorBlock / VibrationSystem, lib/vibrations.lua).
-- A sensor hears game events within 8 blocks (calibrated 16) after floor(distance) ticks, gives redstone strength
-- max(1, 15 - floor(distance / range * 15)) for 30 ticks (calibrated 10) then cools down for 10; its comparator output is the
-- frequency of the last vibration (1..15, Java's table). Wool in the way stops a vibration. A calibrated sensor only takes
-- vibrations whose frequency equals the redstone signal beside it (no signal: all of them).
-- Blocks: inactive, cooldown, and active at strength 1..15 whose 16 variants are the frequency (the comparator reads the variant).
-- Game events 1.95 does not have are made from the hooks it has (block place / break, damage, death, containers, explosions,
-- lightning, projectile landings) and from players walking (a step every 1/0.6 blocks; a sneaking player's steps are silent (the player state's sneaking flag)). Not done: the tendril sounds and particles, a sensor is
-- only known to the system once it is placed or random-ticks after a load (a minute or so), vibrations in flight are lost on unload,
-- waterlogging.
local art = require("art.blocks")
local D = require("lib.blockdef")
local V = require("lib.vibrations")
local Levels = require("lib.levels")
local BD = require("lib.block_data")

-- Java's block/sculk_sensor.json and calibrated_sculk_sensor.json: an 8-high base and four tendril planes turned 45 degrees.
-- Pictures: sculk_sensor_top / side / bottom, sculk_sensor_tendril_inactive / active, calibrated_sculk_sensor_top / input_side /
-- amethyst (Java's in private builds, tools/import_java_art.py; own art otherwise). The calibrated sensor faces south (no facing).
-- the two crossed amethyst planes of block/calibrated_sculk_sensor (they stand above the block: y 8..20)
local AMETHYST = [[,
   {"from": [8, 8, 0], "to": [8, 20, 16], "rotation": {"angle": 45, "axis": "y", "origin": [8, 9, 8], "rescale": true}, "shade": false, "faces": {
     "east": {"uv": [0, 4, 16, 16], "texture": "#amethyst"}, "west": {"uv": [0, 4, 16, 16], "texture": "#amethyst"}}},
   {"from": [0, 8, 8], "to": [16, 20, 8], "rotation": {"angle": 45, "axis": "y", "origin": [8, 9, 8], "rescale": true}, "shade": false, "faces": {
     "north": {"uv": [0, 4, 16, 16], "texture": "#amethyst"}, "south": {"uv": [0, 4, 16, 16], "texture": "#amethyst"}}}]]
local function model(k, tendrils)
  local south = k.calibrated and "calibrated_side" or "side"
  return ([[{"textures": {"top": "%s", "side": "backport:sculk_sensor_side", "bottom": "backport:sculk_sensor_bottom",
    "calibrated_side": "backport:calibrated_sculk_sensor_input_side", "tendrils": "%s", "amethyst": "backport:calibrated_sculk_sensor_amethyst", "particle": "backport:sculk_sensor_bottom"},
  "elements": [
   {"from": [0, 0, 0], "to": [16, 8, 16], "faces": {
     "north": {"uv": [0, 8, 16, 16], "texture": "#side", "cullface": "north"}, "east": {"uv": [0, 8, 16, 16], "texture": "#side", "cullface": "east"},
     "south": {"uv": [0, 8, 16, 16], "texture": "#%s", "cullface": "south"}, "west": {"uv": [0, 8, 16, 16], "texture": "#side", "cullface": "west"},
     "up": {"uv": [0, 0, 16, 16], "texture": "#top"}, "down": {"uv": [0, 0, 16, 16], "texture": "#bottom", "cullface": "down"}}},
   {"from": [-1, 8, 3], "to": [7, 16, 3], "rotation": {"angle": 45, "axis": "y", "origin": [3, 12, 3]}, "faces": {
     "north": {"uv": [4, 8, 12, 16], "texture": "#tendrils"}, "south": {"uv": [12, 8, 4, 16], "texture": "#tendrils"}}},
   {"from": [9, 8, 3], "to": [17, 16, 3], "rotation": {"angle": -45, "axis": "y", "origin": [13, 12, 3]}, "faces": {
     "north": {"uv": [12, 8, 4, 16], "texture": "#tendrils"}, "south": {"uv": [4, 8, 12, 16], "texture": "#tendrils"}}},
   {"from": [9, 8, 13], "to": [17, 16, 13], "rotation": {"angle": 45, "axis": "y", "origin": [13, 12, 13]}, "faces": {
     "north": {"uv": [12, 8, 4, 16], "texture": "#tendrils"}, "south": {"uv": [4, 8, 12, 16], "texture": "#tendrils"}}},
   {"from": [-1, 8, 13], "to": [7, 16, 13], "rotation": {"angle": -45, "axis": "y", "origin": [3, 12, 13]}, "faces": {
     "north": {"uv": [4, 8, 12, 16], "texture": "#tendrils"}, "south": {"uv": [12, 8, 4, 16], "texture": "#tendrils"}}}%s]}]]):format(
    k.calibrated and "backport:calibrated_sculk_sensor_top" or "backport:sculk_sensor_top", tendrils, south, k.calibrated and AMETHYST or "")
end

-- The calibrated sensor has a facing (the player's horizontal direction when placed; its input is the block behind it): one block per
-- facing, the item places the north one and BlockPlace turns it. Faces: 0 down 1 up 2 north 3 south 4 west 5 east.
local KINDS = {
  {id = "sculk_sensor", name = "Sculk Sensor", range = 8, active = 30, calibrated = false},
}
local FACINGS = {{name = "north", suffix = "", y = 0, back = 3}, {name = "east", suffix = "_east", y = 90, back = 4},
                 {name = "south", suffix = "_south", y = 180, back = 2}, {name = "west", suffix = "_west", y = 270, back = 5}}
for _, f in ipairs(FACINGS) do
  KINDS[#KINDS + 1] = {id = "calibrated_sculk_sensor", base = "backport:calibrated_sculk_sensor" .. f.suffix, name = "Calibrated Sculk Sensor",
                       range = 16, active = 10, calibrated = true, facing = f.name, rot = f.y, back = f.back}
end
local def = {
  id = "sculk_sensor", update = "wild", java = "1.19", title = "Sculk sensors", default = true,
  needs = {"sculk"}, uses = {}, blocks = {}, recipes = {}, models = {},
  textures = {
    D.tex("backport:sculk_sensor_top", art.tiles(0x0d3a52)), D.tex("backport:sculk_sensor_side", art.polished(0x0d3a52)),
    D.tex("backport:sculk_sensor_bottom", art.tiles(0x0a2a3a)),
    D.tex("backport:sculk_sensor_tendril_inactive", art.chiseled(0x1b6f8a)), D.tex("backport:sculk_sensor_tendril_active", art.chiseled(0x4fd0f0)),
    D.tex("backport:calibrated_sculk_sensor_top", art.tiles(0x16456a)), D.tex("backport:calibrated_sculk_sensor_input_side", art.chiseled(0x2a6aa0)),
    D.tex("backport:calibrated_sculk_sensor_amethyst", art.chiseled(0x9a6ad6)),
  },
}
local KIND = {}   -- block key -> {kind, phase, power}

local function key_of(k, phase, power)
  local base = k.base or ("backport:" .. k.id)
  if phase == "inactive" then return base end
  if phase == "cooldown" then return base .. "_cooldown" end
  return base .. "_active_" .. power
end
def.key_of = key_of
def.FACING_KEYS = {"backport:calibrated_sculk_sensor", "backport:calibrated_sculk_sensor_east", "backport:calibrated_sculk_sensor_south", "backport:calibrated_sculk_sensor_west"}

for _, k in ipairs(KINDS) do
  local idle = "backport:sculk_sensor_side"   -- the block's own picture (item / particles); the world draws the model
  local lit = idle
  local tend_off, tend_on = "backport:sculk_sensor_tendril_inactive", "backport:sculk_sensor_tendril_active"
  local function block(phase, power)
    local key = key_of(k, phase, power)
    local b = D.block(key, k.name, {hardness = 1500, resistance = 1500, tool = false, material = 3, sound = 6, light = 1,
      texture = phase == "active" and lit or idle, tab = "minecraft:redstone"})
    b.boxes = {{0, 0, 0, 16, 8, 16}}           -- SculkSensorBlock.SHAPE (the tendrils are not solid)
    b.random_tick = true                       -- learns the sensor after a load and frees one stuck mid-phase
    b.comparator = true
    if phase == "active" then
      b.variants = {}                          -- the variant is the vibration's frequency
      local cmp = {}
      for f = 0, 15 do b.variants[f + 1] = {}; cmp[f + 1] = f end
      b.redstone_signal = power
      b.comparator_output = cmp                -- getAnalogOutputSignal: the last frequency while active
    end
    if phase ~= "inactive" or (k.facing and k.facing ~= "north") then b.no_item = true; b.drop = k.calibrated and "backport:calibrated_sculk_sensor" or key_of(k, "inactive") end
    D.silk_only(b, k.calibrated and "backport:calibrated_sculk_sensor" or "backport:sculk_sensor")   -- Java loot: only with Silk Touch (the oracle checks it)
    def.blocks[#def.blocks + 1] = b
    def.models[#def.models + 1] = {block = key, layer = "cutout", json = model(k, phase ~= "inactive" and tend_on or tend_off),
      variant = phase == "active" and "all" or nil, item = "cube", y = k.rot}
    KIND[key] = {kind = k, phase = phase, power = power}
  end
  block("inactive"); block("cooldown")
  for p = 1, 15 do block("active", p) end
end
def.KIND, def.KINDS = KIND, KINDS
-- calibrated sculk sensor: a sculk sensor between three amethyst shards (Java: " # " / "#X#")
local S, A = "backport:sculk_sensor", "backport:amethyst_shard"
def.recipes[1] = {key = "backport:calibrated_sculk_sensor", result = "backport:calibrated_sculk_sensor", count = 1, width = 3, height = 2,
  cells = {false, A, false, A, S, A}}
def.needs = {"sculk", "amethyst"}

function def.behaviour(ctx)
  local function info_of(level, x, y, z)
    local st = lce.block_state(level, x, y, z)
    local d = st and KIND[st.key]
    return d, st
  end
  local env
  env = {
    listener = function(level, x, y, z)
      local d = info_of(level, x, y, z)
      if not d then return nil end
      return {range = d.kind.range, active_ticks = d.kind.active, calibrated = d.kind.calibrated}
    end,
    can_activate = function(level, x, y, z) local d = info_of(level, x, y, z); return d ~= nil and d.phase == "inactive" end,
    input = function(level, x, y, z)   -- CalibratedSculkSensorBlockEntity.getBackSignal: what the block behind it gives
      local d = info_of(level, x, y, z)
      if not (d and d.kind.back and lce.world and lce.world.signal_from) then return 0 end
      local v = lce.world.signal_from(x, y, z, d.kind.back)
      return v or 0
    end,
    occluder = function(level, x, y, z)
      if y < 0 or y > 255 then return false end
      local enc = lce.get_block(level, x, y, z)
      return enc ~= nil and enc >= 0 and V.OCCLUDER_IDS[enc & 0xfff] == true
    end,
    alive = function(level) local ok, enc = pcall(lce.get_block, level, 0, 0, 0); return ok and enc ~= nil and enc >= 0 end,
    delivery_ready = function(level, x, z)
      if not (lce.world and lce.world.is_chunk_loaded) then return true end
      local dimension = Levels.dim(level)
      local cx, cz = x >> 4, z >> 4
      for dx = -1, 1 do
        for dz = -1, 1 do
          if lce.world.is_chunk_loaded(dimension, cx + dx, cz + dz) == false then return false end
        end
      end
      return true
    end,
    activate = function(level, x, y, z, freq, power, src)
      local d = info_of(level, x, y, z)
      local ok = d == nil or lce.set_block(level, x, y, z, key_of(d.kind, "active", power), freq) == 0
      if ok and d then
        -- SculkSensorBlock.tryResonateVibration: each face-adjacent resonator emits from its own center.
        for _, offset in ipairs(V.DIRECTIONS) do
          local nx, ny, nz = x + offset[1], y + offset[2], z + offset[3]
          local st = lce.block_state(level, nx, ny, nz)
          if st and st.key == "backport:amethyst_block" then
            V.emit(env, level, "resonate_" .. freq, nx + 0.5, ny + 0.5, nz + 0.5, src)
            if lce.play_sound then
              lce.play_sound(level, nx, ny, nz, ("backport:amethyst_resonate_%d_%d"):format(freq, math.random(4)))
            end
          end
        end
        V.click(level, x, y, z, src)   -- tendrils clicking: shriekers within 8 hear it
      end
      return ok
    end,
    cooldown = function(level, x, y, z)
      local d = info_of(level, x, y, z)
      return d == nil or lce.set_block(level, x, y, z, key_of(d.kind, "cooldown"), 0) == 0
    end,
    deactivate = function(level, x, y, z)
      local d = info_of(level, x, y, z)
      return d == nil or lce.set_block(level, x, y, z, key_of(d.kind, "inactive"), 0) == 0
    end,
  }
  def.env = env
  -- persistence: which blocks are sensors (so one is known the moment its dimension is first seen) and what was in flight
  Levels.on_new(function(level, dim)
    BD.each(dim, "sculk_listener", function(x, y, z) V.register(level, x, y, z) end)
    V.restore(level, lce.store.get("vib:" .. dim))
    lce.store.set("vib:" .. dim, nil)
  end)
  local function save_all()
    for level, dim in pairs(Levels.dims) do
      local snap = V.snapshot(level)
      lce.store.set("vib:" .. dim, (#snap.pending > 0 or #snap.timers > 0) and snap or nil)
    end
  end
  ctx.on("WorldUnload", function() if ctx.live() then save_all(); V.reset() end end)
  local function emit(level, event, x, y, z, src)
    if not (ctx.live() and level and x) then return end
    if src and V.IGNORE_SNEAKING[event] then   -- a sneaking player is silent (ignore_vibrations_sneaking)
      local ps = lce.player.state(src)
      if ps and ps.sneaking then return end
    end
    Levels.touch(level); V.emit(env, level, event, x, y, z, src)
  end
  local function who(p)   -- a player's name (handles are only valid inside the callback)
    local st = p and lce.player.state(p)
    return st and st.name or nil
  end
  ctx.on("BlockPlace", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if st and KIND[st.key] and KIND[st.key].kind.calibrated and e.player and st.key == "backport:calibrated_sculk_sensor" then
      local ps = lce.player.state(e.player)   -- facing = the direction the player looks: from the player toward the block
      if ps then
        local dx, dz = e.x + 0.5 - ps.x, e.z + 0.5 - ps.z
        local f = math.abs(dz) >= math.abs(dx) and (dz < 0 and 1 or 3) or (dx > 0 and 2 or 4)
        if f ~= 1 then lce.set_block(e.level, e.x, e.y, e.z, def.FACING_KEYS[f] , 0); st = lce.block_state(e.level, e.x, e.y, e.z) or st end
      end
    end
    if st and KIND[st.key] then V.register(e.level, e.x, e.y, e.z); BD.set(Levels.touch(e.level), e.x, e.y, e.z, "sculk_listener", true) end
    emit(e.level, "block_place", e.x + 0.5, e.y + 0.5, e.z + 0.5, who(e.player))
  end)
  ctx.on("BlockBreak", function(e) emit(e.level, "block_destroy", e.x + 0.5, e.y + 0.5, e.z + 0.5, who(e.player)) end)
  ctx.on("BlockBroken", function(e) if ctx.live() then V.forget(e.level, e.x, e.y, e.z); BD.set(Levels.touch(e.level), e.x, e.y, e.z, "sculk_listener", nil) end end)
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local d = info_of(e.level, e.x, e.y, e.z)
    if not d then return end
    Levels.touch(e.level)
    V.register(e.level, e.x, e.y, e.z)
    if d.phase ~= "inactive" and not V.timed(e.level, e.x, e.y, e.z) then   -- saved mid-phase: no timer survived the load
      lce.set_block(e.level, e.x, e.y, e.z, key_of(d.kind, "inactive"), 0)
    end
  end)
  ctx.on("EntityDamage", function(e) emit(e.level, "entity_damage", (e.x or 0) + 0.5, (e.y or 0) + 0.5, (e.z or 0) + 0.5, who(e.attacker)) end)
  ctx.on("EntityDeath", function(e) emit(e.level, "entity_die", (e.x or 0) + 0.5, (e.y or 0) + 0.5, (e.z or 0) + 0.5) end)
  ctx.on("LightningStrike", function(e) emit(e.level, "lightning_strike", e.px, e.py, e.pz) end)
  ctx.on("ProjectileHit", function(e) emit(e.level, "projectile_land", e.x + 0.5, e.y + 0.5, e.z + 0.5) end)
  ctx.on("Explosion", function(e) emit(e.level, "explode", e.x, e.y, e.z) end)
  ctx.on("ContainerOpen", function(e) emit(e.level, "container_open", e.x or 0, e.y or 0, e.z or 0, who(e.player)) end)
  ctx.on("ContainerClose", function(e) emit(e.level, "container_close", e.x or 0, e.y or 0, e.z or 0, who(e.player)) end)
  -- footsteps: Entity.moveDist grows by 0.6 per block walked; a step is made each time it passes the next mark (1.0 further).
  -- The tick runs in one level's frame: only the players in that dimension (the event player's) are heard, in that level.
  local walkers, ticks = {}, 0
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    V.step(env)
    ticks = (ticks or 0) + 1
    if ticks % 600 == 0 then save_all() end
    local levels = V.alive_levels(env)
    local here
    for _, p in ipairs(lce.player.list() or {}) do
      local st = lce.player.state(p)
      if st and st.is_event_player then here = st.dimension end
    end
    for _, p in ipairs(lce.player.list() or {}) do
      local st = lce.player.state(p)
      if st and st.alive ~= false and st.gamemode ~= 3 then
        local w = walkers[p]
        local quiet = st.sneaking   -- ignore_vibrations_sneaking: step
        if w and w.dim == st.dimension and math.abs(st.y - w.y) < 0.02 then
          w.acc = w.acc + 0.6 * math.sqrt((st.x - w.x) ^ 2 + (st.z - w.z) ^ 2)
          if w.acc >= 1.0 then
            w.acc = w.acc - 1.0
            if not quiet and (here == nil or st.dimension == here) then
              for _, level in ipairs(levels) do V.emit(env, level, "step", st.x, st.y, st.z, st.name) end
            end
          end
        end
        walkers[p] = {x = st.x, y = st.y, z = st.z, dim = st.dimension, acc = w and w.acc or 0}
      end
    end
  end)
end

return def
