-- Java's ChangeOverTimeBlock (copper ageing), shared by every Backport block that weathers.
--   changeOverTime: nextFloat() < 0.05688889, then getNextState: look at every other ageing block within Manhattan
--   distance 4. A younger one (lower stage) stops the change; with `older` blocks of a higher stage and `same` blocks
--   of this stage, f = (older + 1) / (older + same + 1) and the block changes when nextFloat() < f * f * m, where
--   m = 0.75 for an unaffected block and 1 for the others (WeatheringCopper.getChanceModifier).
-- Waxed blocks are plain blocks in Java, so they are not ChangeOverTimeBlocks and never count as a neighbour.
local M = {}
-- Java computes in 32-bit floats (0.05688889F, nextFloat() 24 bits, chance * chance * modifier); the constants and the odds are rounded the same way.
local function f32(v) return (string.unpack("<f", string.pack("<f", v))) end
M.f32 = f32
M.CHANCE = f32(0.05688889)
M.RADIUS = 4

-- ---- the census: which blocks are ChangeOverTimeBlocks (Java isSameAgeingType: any block whose age is a WeatheringCopper.WeatherState) ----
-- Java's list (WeatheringCopper.NEXT_BY_BLOCK): copper block, cut copper, chiseled copper, cut copper slab / stairs, door, trapdoor, bars, grate, bulb,
-- lantern, chest, golem statue, lightning rod, chain. Waxed copper is a plain block and is never counted. Every unwaxed block key of those families
-- is listed here by name (one table, so a family can neither forget to register itself nor be counted by half of the others); a state-packed
-- block (the palette) is read by data. `M.register(fn)` still adds a reader for anything else.
local PREFIX = {"", "exposed_", "weathered_", "oxidized_"}
-- block key base -> the suffixes of its own states (a rod is powered / not, a bulb lit and / or powered)
local FAMILIES = {
  copper_door_block = {""}, copper_trapdoor = {""}, copper_grate = {""}, copper_bars = {""}, copper_chain = {""}, copper_lantern = {""},
  copper_chest = {""}, copper_golem_statue = {""}, cut_copper_stairs = {""}, cut_copper_slab = {""},
  lightning_rod = {"", "_on"},
  copper_bulb = {"", "_lit", "_powered", "_lit_powered"},
}
local BY_KEY = {}   -- unwaxed block key -> stage 0..3
for base, suffixes in pairs(FAMILIES) do
  for stage = 0, 3 do
    for _, suffix in ipairs(suffixes) do BY_KEY["backport:" .. PREFIX[stage + 1] .. base .. suffix] = stage end
  end
end
M.BY_KEY = BY_KEY
local PALETTE = "backport:copper"   -- the 12-state palette block: data = family * 4 + stage (its waxed twin backport:waxed_copper is never counted)

local readers = {}
-- A feature may register fn(state) -> stage 0..3 when `state` (lce.block_state) is one of its ageing blocks, else nil.
function M.register(fn) readers[#readers + 1] = fn end
function M.clear_readers() for i = #readers, 1, -1 do readers[i] = nil end end   -- tests: look at the census alone

-- The stage of a block_state table, or nil when it is not an ageing block. A block alias (lce:block_alias) shows its member key in `key` and the
-- block it is packed into in `shared_key`: the palette is read through the shared key.
function M.stage_of_state(st)
  if not st then return nil end
  local key = st.shared_key or st.key
  if key == PALETTE then return (st.variant or st.data or 0) % 4 end
  local s = BY_KEY[key]
  if s then return s end
  for _, fn in ipairs(readers) do
    s = fn(st)
    if s then return s end
  end
  return nil
end

function M.stage_of(level, x, y, z)
  -- The LCE block read accepts only its 0..255 build range. The Manhattan scan
  -- around copper at either limit must see out-of-range cells as air.
  if y < 0 or y > 255 then return nil end
  return M.stage_of_state(lce.block_state(level, x, y, z))
end

-- stage_at(dx, dy, dz) -> neighbour stage or nil. Returns f, or nil when a younger neighbour stops the change.
function M.factor(stage, stage_at)
  local older, same = 0, 0
  for dx = -M.RADIUS, M.RADIUS do
    local ax = math.abs(dx)
    for dy = -(M.RADIUS - ax), M.RADIUS - ax do
      local ay = ax + math.abs(dy)
      for dz = -(M.RADIUS - ay), M.RADIUS - ay do
        if dx ~= 0 or dy ~= 0 or dz ~= 0 then
          local s = stage_at(dx, dy, dz)
          if s then
            if s < stage then return nil end
            if s > stage then older = older + 1 else same = same + 1 end
          end
        end
      end
    end
  end
  return f32((older + 1) / (older + same + 1))
end

function M.modifier(stage) return stage == 0 and 0.75 or 1.0 end

-- Whole random-tick decision for the block at (x, y, z) of this stage: true when it moves to the next stage.
-- `roll` / `roll2` default to math.random() (tests pass fixed values).
function M.changes(level, x, y, z, stage, roll, roll2)
  if stage >= 3 then return false end
  if (roll or math.random()) >= M.CHANCE then return false end
  local f = M.factor(stage, function(dx, dy, dz) return M.stage_of(level, x + dx, y + dy, z + dz) end)
  if not f then return false end
  return (roll2 or math.random()) < f32(f32(f * f) * M.modifier(stage))
end

-- The pure decision for a block with no ageing neighbours (f = 1), both rolls folded into one uniform draw.
function M.isolated(stage, roll)
  if stage >= 3 then return false end
  return roll < M.CHANCE * M.modifier(stage)
end

-- ---- lightning (LightningBolt.clearCopperOnLightningStrike) ----
-- Java WeatheringCopper's lightning half: LightningBolt.clearCopperOnLightningStrike. A struck block of unwaxed copper goes
-- back to its fresh stage, then 3-5 random walks of 1-8 steps wander through the neighbouring copper, scraping one stage off
-- every unwaxed copper block they step on (waxed copper is left alone but a struck waxed block still starts the walks).
-- Each copper feature registers a provider for its own blocks; the features that listen to LightningStrike all call strike(),
-- and the first one that runs does the work (the event table is shared by the handlers).
M.providers = {}

-- p.live() -> feature on; p.match(st) -> this provider's block; p.weathering(st) -> unwaxed copper (instanceof WeatheringCopper);
-- p.waxed(st) -> a waxed copper block; p.previous(st) -> key, data one stage younger (nil at the first stage);
-- p.first(st) -> key, data of the first stage (WeatheringCopper.getFirst)
function M.provider(p) M.providers[#M.providers + 1] = p end

local function find(st)
  if not st then return nil end
  for _, p in ipairs(M.providers) do
    if p.live() and p.match(st) then return p end
  end
  return nil
end

-- Java level event 3002 (ELECTRIC_SPARK; data -1 = no axis): ParticleUtils.spawnParticlesOnBlockFaces(level, pos, ELECTRIC_SPARK, UniformInt.of(3, 5)): on each of the six
-- faces 3..5 particles at 0.55 out of the face centre, spread +-0.5 over the face, each with a random velocity (-0.5..0.5 per axis; GlowParticle scales it by 0.25).
-- The particle type is the mod's own (lib/mod_particles.lua: Java's glow picture); without lce:particle the stock firework spark stands in.
M.SPARK_PARTICLE = 33   -- fireworksSpark (1.95 id read from the image; 3 is netherportal): lib/particles.lua
local FACES = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
function M.spark(lce, level, x, y, z, count)
  local MP = require("lib.mod_particles")
  if MP.register() then
    local function r(lo, hi) return lo + math.random() * (hi - lo) end
    local ok = true
    for _, f in ipairs(FACES) do
      for _ = 1, math.random(3, 5) do
        local px = x + 0.5 + f[1] * 0.55 + (f[1] == 0 and r(-0.5, 0.5) or 0)
        local py = y + 0.5 + f[2] * 0.55 + (f[2] == 0 and r(-0.5, 0.5) or 0)
        local pz = z + 0.5 + f[3] * 0.55 + (f[3] == 0 and r(-0.5, 0.5) or 0)
        ok = MP.spawn(level, "backport:electric_spark", px, py, pz, r(-0.5, 0.5), r(-0.5, 0.5), r(-0.5, 0.5), 0, 1) and ok
      end
    end
    if ok then return end
  end
  if lce.spawn_particles then pcall(lce.spawn_particles, level, M.SPARK_PARTICLE, x + 0.5, y + 0.5, z + 0.5, count or 8, 0.3, 0.3, 0.3, 0.05) end
end

local function state_at(lce, level, x, y, z)
  if y < 0 or y > 255 then return nil end
  return lce.block_state(level, x, y, z)
end

-- One of ten random cells within 1 of (x, y, z) that holds unwaxed copper: it loses a stage and the walk goes on from there.
-- (BlockPos.randomInCube(random, 10, pos, 1); the walk continues even when the block was already fresh.)
function M.step(lce, level, x, y, z, rng)
  for _ = 1, 10 do
    local nx, ny, nz = x + rng(3) - 1, y + rng(3) - 1, z + rng(3) - 1
    local st = state_at(lce, level, nx, ny, nz)
    local p = find(st)
    if p and p.weathering(st) then
      local key, data = p.previous(st)
      if key then lce.set_block(level, nx, ny, nz, key, data) end
      M.spark(lce, level, nx, ny, nz)   -- levelEvent(3002, pos, -1) after every scrape attempt
      return nx, ny, nz
    end
  end
  return nil
end

function M.walk(lce, level, x, y, z, steps, rng)
  for _ = 1, steps do
    local nx, ny, nz = M.step(lce, level, x, y, z, rng)
    if not nx then return end
    x, y, z = nx, ny, nz
  end
end

-- LightningBolt.clearCopperOnLightningStrike(level, strike position). rng(n) = an integer 0..n-1.
function M.strike(lce, level, x, y, z, rng)
  rng = rng or function(n) return math.random(0, n - 1) end
  local st = state_at(lce, level, x, y, z)
  local p = find(st)
  if not p then return false end
  local weathering, waxed = p.weathering(st), p.waxed(st)
  if not weathering and not waxed then return false end
  if weathering then
    local key, data = p.first(st)
    if key then lce.set_block(level, x, y, z, key, data) end
  end
  for _ = 1, rng(3) + 3 do M.walk(lce, level, x, y, z, rng(8) + 1, rng) end
  return true
end

-- The event handler every copper feature installs: whichever live feature runs first handles the strike.
function M.on_strike(lce)
  return function(e)
    if e.weathered or not e.level then return end
    e.weathered = true
    M.strike(lce, e.level, e.x, e.y, e.z)
  end
end

return M
