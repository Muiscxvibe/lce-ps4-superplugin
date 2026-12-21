-- Java 1.20: the sniffer egg (SnifferEggBlock). A block with a hatch level 0..2 (three block keys here: the item is the first), hardness 0.5,
-- placed anywhere with ground under it. It hatches into a baby sniffer: the 26.3 numbers are REGULAR_HATCH_TIME_TICKS 24000 and
-- BOOSTED_HATCH_TIME_TICKS 12000 (a moss block under it; SnifferEggBlock.hatchBoost) over three steps (crack, crack, hatch), the baby starts at
-- age -48000 (Sniffer.SNIFFER_BABY_START_AGE). Each step is scheduled for 1/3 of this time plus nextInt(300).
-- Random ticks discover eggs in old saves. The active timer uses game time and the same per-chunk store as other mod blocks.
-- Breeding lays the egg (the baby spawn is cancelled, see below; a baby sniffer reloaded at exactly age -24000 would be taken for a newborn).
-- Not here: the hatching sounds and the hatch level event.
local D = require("lib.blockdef")
local Timer = require("lib.hatch_timer")
local A = require("lib.art")
local c = A.c
local E0, E1, E2 = "backport:sniffer_egg", "backport:sniffer_egg_1", "backport:sniffer_egg_2"
local SNIFFER = "backport:sniffer"
local function egg(crack)   -- a red-brown shell with lighter speckles; the cracks darken it more at each step
  local rows = {}
  local state = 0x5eed
  local pal = {a = c(0xa5493a), b = c(0x8e3b30), d = c(0x6f2a24), s = c(0xd9a089), k = c(0x2a1410)}
  for y = 1, 16 do
    local row = {}
    for x = 1, 16 do
      state = (state * 1103515245 + 12345) & 0x7fffffff
      local r = (state >> 8) % 100
      local ch = r < 40 and "a" or r < 72 and "b" or r < 90 and "d" or "s"
      if crack >= 1 and ((x * 3 + y * 5) % 11 == 0 or (x == 8 and y > 3 and y < 14)) then ch = "k" end
      if crack >= 2 and ((x + y) % 4 == 0 and x > 3 and x < 13) then ch = "k" end
      row[#row + 1] = ch
    end
    rows[#rows + 1] = table.concat(row)
  end
  return A.paint(rows, pal)
end
local function block(key, name, crack)
  local b = D.block(key, name, {hardness = 500, resistance = 500, tool = "pickaxe", tier = 0, material = 3, sound = 3, drop = crack > 0 and E0 or nil, tab = "minecraft:decorations"})
  b.harvest_tool, b.harvest_tier = nil, 0
  b.box = {1, 0, 2, 15, 16, 14}   -- Block.column(14, 12, 0, 16)
  b.random_tick = true
  if crack > 0 then b.no_item = true end
  return b
end
local def = {
  id = "sniffer_egg", update = "trails_tales", java = "1.20", title = "Sniffer egg", default = true,
  needs = {"sniffer", "moss"},
  textures = {D.tex(E0, egg(0)), D.tex(E1, egg(1)), D.tex(E2, egg(2))},
  blocks = {block(E0, "Sniffer Egg", 0), block(E1, "Sniffer Egg", 1), block(E2, "Sniffer Egg", 2)},
}
local STEP = {[E0] = E1, [E1] = E2}
-- Sniffer.spawnChildFromBreeding: two sniffers that breed lay an egg (SnifferEggBlock) instead of a baby. The breeding goal still spawns the
-- baby (age -24000, AgeableMob's default offspring age); that spawn is cancelled here and the egg is put where the parent stands. Hatched
-- sniffers are spawned as adults and set to -48000 afterwards, so only breeding makes a baby at exactly -24000.
local BORN = -24000
function def.step_delay(boosted, random)
  return (boosted and 4000 or 8000) + (random or math.random)(0, 299)
end

function def.behaviour(ctx)
  local moss
  local function delay(level, x, y, z)
    moss = moss or lce.resolve_block("backport:moss_block")
    local below = y > 0 and lce.get_block(level, x, y - 1, z)
    local boosted = moss and moss > 0 and below and (below & 0xfff) == moss
    return def.step_delay(boosted)
  end
  local function is_egg(key) return key == E0 or key == E1 or key == E2 end
  local function advance(level, x, y, z, key)
    if not is_egg(key) then return end
    if STEP[key] then
      if lce.set_block(level, x, y, z, STEP[key], 0) == 0 then return "next" end
      return "retry"
    end
    if lce.set_block(level, x, y, z, "minecraft:air", 0) ~= 0 then return "retry" end
    local status, baby = lce.spawn_entity(level, SNIFFER, x, y, z)
    if status ~= 0 then
      if lce.set_block(level, x, y, z, E2, 0) == 0 then return "retry" end
      lce.drop_item(level, x, y, z, E0, 1)
    elseif baby then
      lce.entity.set_age(baby, -48000)
    end
  end
  local schedule = Timer.new(ctx, "sniffer_due", delay, advance)
  local function discover(e, placed)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or not is_egg(st.key) then return end
    schedule(e.level, e.x, e.y, e.z, not placed)
  end
  ctx.on("BlockPlace", function(e) discover(e, true) end)
  ctx.on("BlockTick", function(e) discover(e, false) end)
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or e.type ~= "polar_bear" then return end
    local key
    for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 2, 16) or {}) do if n.entity == e.entity then key = n.key end end
    if key ~= SNIFFER then return end
    if lce.entity.get_age(e.entity) ~= BORN then return end
    local x, y, z = math.floor(e.x), math.floor(e.y), math.floor(e.z)
    if lce.get_block(e.level, x, y, z) ~= 0 then return end   -- no room for the egg: the baby is born as it always was
    if lce.set_block(e.level, x, y, z, E0, 0) ~= 0 then return end
    schedule(e.level, x, y, z)
    return true
  end)
end
return def
