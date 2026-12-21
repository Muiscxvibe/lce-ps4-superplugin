-- Copper families that are one SDK block per state (Java WeatheringCopper + waxing): trapdoor, grate, door. Each family
-- is eight blocks: four oxidation stages, plain and waxed. Shared here: names and keys, the stage pictures, Java's ageing
-- odds and the honeycomb / axe behaviour (a block keeps its data value: a trapdoor's facing and open bit, a door's half).
local art_blocks = require("art.blocks")
local A = require("lib.art")

local M = {}
M.STAGES = {"", "exposed_", "weathered_", "oxidized_"}
M.NAMES = {"", "Exposed ", "Weathered ", "Oxidized "}
M.CHANCE = require("lib.weathering").CHANCE   -- ChangeOverTimeBlock's 0.05688889F (the neighbour rule itself: lib/weathering.lua)
M.AXES = {"minecraft:wooden_axe", "minecraft:stone_axe", "minecraft:iron_axe", "minecraft:golden_axe",
          "minecraft:diamond_axe", "backport:netherite_axe", "backport:copper_axe"}

function M.key(base, stage, waxed) return "backport:" .. (waxed and "waxed_" or "") .. M.STAGES[stage + 1] .. base end
function M.name(display, stage, waxed) return (waxed and "Waxed " or "") .. M.NAMES[stage + 1] .. display end
-- The picture key: waxed blocks look like the plain ones (Java reuses the textures).
function M.texture(base, stage) return "backport:" .. M.STAGES[stage + 1] .. base end

local function shade(stage)
  local s = art_blocks.COPPER_STAGES[stage + 1]
  return {d = A.c(s.d), m = A.c(s.m), l = A.c(s.l), h = A.c(s.h)}
end
local function grid(f)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do row[#row + 1] = f(x, y) end
    rows[#rows + 1] = table.concat(row)
  end
  return rows
end
M.shade, M.grid = shade, grid   -- shared with the other copper families (chest, statue)
-- Pictures per stage. trapdoor: a frame round a 2 x 2 window pattern; grate: a frame and a cross round four holes.
function M.trapdoor_art(stage)
  return A.paint(grid(function(x, y)
    if x == 0 or y == 0 or x == 15 or y == 15 then return "d" end
    if x == 1 or y == 1 or x == 14 or y == 14 then return "h" end
    if x >= 3 and x <= 12 and y >= 3 and y <= 12 and (x == 7 or x == 8 or y == 7 or y == 8) then return "l" end
    if x >= 3 and x <= 12 and y >= 3 and y <= 12 then return "d" end
    return "m"
  end), shade(stage))
end
function M.grate_art(stage)
  return A.paint(grid(function(x, y)
    local bar = x <= 1 or y <= 1 or x >= 14 or y >= 14 or x == 7 or x == 8 or y == 7 or y == 8
    if not bar then return "." end   -- the four holes are see-through
    if x == 0 or y == 0 or x == 15 or y == 15 then return "d" end
    if (x + y) % 5 == 0 then return "h" end
    return (x + y) % 2 == 0 and "m" or "l"
  end), shade(stage))
end

-- The kind of a block key: {base, stage, waxed}. `bases` are the family ids ("copper_trapdoor", ...).
function M.kinds(bases)
  local kind = {}
  for _, base in ipairs(bases) do
    for stage = 0, 3 do
      for _, waxed in ipairs({false, true}) do kind[M.key(base, stage, waxed)] = {base = base, stage = stage, waxed = waxed} end
    end
  end
  return kind
end

-- WeatheringCopper.changeOverTime: the next stage of a plain block (nil = stays).
function M.aged(kind, roll)
  if kind.waxed or kind.stage >= 3 then return nil end
  if roll >= M.CHANCE * (kind.stage == 0 and 0.75 or 1.0) then return nil end
  return M.key(kind.base, kind.stage + 1, false)
end
-- HoneycombItem: the waxed block; AxeItem: wax off first, else one stage back (nil = nothing to do).
function M.waxed(kind) if not kind.waxed then return M.key(kind.base, kind.stage, true) end end
function M.scraped(kind)
  if kind.waxed then return M.key(kind.base, kind.stage, false) end
  if kind.stage > 0 then return M.key(kind.base, kind.stage - 1, false) end
end

-- Install the shared behaviour for a family: random-tick ageing, honeycomb, axe. `on_use(e, st, kind)` may take the click
-- when neither item did (a trapdoor or door opening by hand); it returns true when it did. `replace(e, st, key)` changes a
-- two-block family's both halves (default: the one block). `can_tick(e, st, kind)` (optional) says whether this block takes part in the random
-- tick (Java: only the lower half of a door ticks; a chest only when it is not the right half of a double chest and nobody has it open).
function M.behaviour(ctx, KIND, on_use, replace, can_tick)
  -- Copper in Java shares ChangeOverTimeBlock's neighbour rule across every
  -- WeatheringCopper block. Register these families with the common reader so
  -- their neighbours include copper from other features too.
  local W = require("lib.weathering")
  W.register(function(st)
    if not ctx.live() then return nil end
    local kind = st and KIND[st.key]
    if kind and not kind.waxed then return kind.stage end
    return nil
  end)
  local function change(e, st, key)   -- `replace` swaps a two-block family (doors) as one
    if replace then return replace(e, st, key) end
    local status = lce.set_block(e.level, e.x, e.y, e.z, key, st.data)
    return status == nil or status == 0 or status == true
  end
  local ids
  local function item_ids()
    if not ids then
      ids = {axe = {}, honeycomb = lce.resolve_item("backport:honeycomb")}
      for _, k in ipairs(M.AXES) do local n = lce.resolve_item(k); if n and n > 0 then ids.axe[n] = true end end
    end
    return ids
  end
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if kind and not kind.waxed and (not can_tick or can_tick(e, st, kind)) and W.changes(e.level, e.x, e.y, e.z, kind.stage) then
      change(e, st, M.key(kind.base, kind.stage + 1, false))
    end
  end)
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if not kind then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    local i = item_ids()
    if held and held.item_id ~= 0 and held.item_id == i.honeycomb then
      local nxt = M.waxed(kind)
      if nxt then
        if change(e, st, nxt) == false then return end
        if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.consume_held_item(e.player, 1) end
        return true
      end
    elseif held and i.axe[held.item_id] then
      local nxt = M.scraped(kind)
      if nxt then
        if change(e, st, nxt) == false then return end
        if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.damage_held_item(e.player, 1) end
        return true
      end
    end
    -- Java: a sneaking player with something in hand places / uses that instead of opening the trapdoor or door
    if on_use and not (ps and ps.sneaking and held and held.item_id ~= 0) then return on_use(e, st, kind) end
  end)
end

return M
