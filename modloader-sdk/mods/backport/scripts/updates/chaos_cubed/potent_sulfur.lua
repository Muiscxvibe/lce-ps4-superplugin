-- Java 26.2 potent sulfur (PotentSulfurBlock + PotentSulfurBlockEntity; 1.5 / 6 as the jar, any pickaxe; nine sulfur -> one) with its geyser.
-- One block, data = Java's `state`: 0 dry, 1 wet, 2 dormant, 3 erupting, 4 continuous (all five look the same in Java: one model).
--  * validBlockState (neighbour change and random tick): no water SOURCE directly above -> dry; lava below -> continuous; magma below -> dormant / erupting (kept
--    while it is one of them, else dormant); anything else below -> wet.
--  * Waiting countdown (the entity ticker, once a second = every 20 ticks, only while a water source is found within 5 blocks above):
--    h = the number of blocks between the potent sulfur and that water source's cell; when the countdown is <= 0 it is reloaded: dormant -> 10 * (h - 1) + 15..30,
--    erupting -> (h - 1) + 1..2; then it counts down by 1 and at 0 the state flips dormant <-> erupting.
--  * Nausea (wet and dormant): every 10 ticks a living thing within 3 blocks of the block above gets Nausea for 80 ticks.
--  * Launch (erupting and continuous), every tick: a column of passable blocks (air / water / no collision) from the cell above, up to 6 * h long; a thing in it
--    (not a flying player, not a rider) whose upward motion is below 0.3 + 0.1 * h gets +0.2 upward (motion read with lce.entity.get_motion).
--  * Fall distance: every entity in the column has its fall distance set to 0 each tick (checkFallDistanceAccumulation; lce.entity.set_fall_distance).
--  * Plume: bubble particles up the column every other tick while erupting; the wet / dormant block lets gas (cloud) particles rise once a second; the eruption
--    start, the continuous start and the eruption loop use the nearest 1.95 sounds (portal.trigger, random.explode, liquid.water at low volume).
-- Tag not_affected_by_geysers (the ender dragon) is honoured. Not done: Java's line-of-sight test for the gas and the exact AABB of the nausea range, the exact
-- plume particle shapes.
local D = require("lib.blockdef")
local art = require("art.blocks")
local K, S = "backport:potent_sulfur", "backport:sulfur"
local DRY, WET, DORMANT, ERUPTING, CONTINUOUS = 0, 1, 2, 3, 4
local def = {
  id = "potent_sulfur", update = "chaos_cubed", java = "26.2", title = "Potent sulfur", default = true, needs = {"cinnabar_sulfur"},
  textures = {D.tex(K, art.plain(0x7501, 0xe0c82a))}, blocks = {},
  recipes = {{key = K, result = K, count = 1, shapeless = true, cells = {S, S, S, S, S, S, S, S, S}}},
}
local b = D.block(K, "Potent Sulfur", {hardness = 1500, resistance = 6000, texture = K})
b.variants = {{}, {name = "Potent Sulfur", texture = K}, {name = "Potent Sulfur", texture = K}, {name = "Potent Sulfur", texture = K}, {name = "Potent Sulfur", texture = K}}
b.drop_base, b.random_tick = true, true
def.blocks[1] = b
def.STATE = {dry = DRY, wet = WET, dormant = DORMANT, erupting = ERUPTING, continuous = CONTINUOUS}
def.ALLOWED_WATER_ABOVE = 4
def.RANGE, def.NAUSEA_EVERY, def.NAUSEA_TICKS = 3.0, 10, 80
def.BASE_SPEED, def.FORCE, def.PER_WATER = 0.3, 0.2, 0.1
def.NOT_AFFECTED = {["minecraft:ender_dragon"] = true, ["minecraft:enderdragon"] = true, ["ender_dragon"] = true, ["enderdragon"] = true}   -- the jar's tag entity_type/not_affected_by_geysers

-- pure rules (the tests run them on plain values)
-- above: "water_source" | other; below: "lava_source" | "lava" | "magma" | other
function def.valid_state(above, below, cur)
  if above ~= "water_source" then return DRY end
  if below == "lava_source" then return CONTINUOUS end
  if below == "magma" then return (cur == ERUPTING or cur == DORMANT) and cur or DORMANT end
  return WET
end
-- rnd(a, b) -> an integer in [a, b]; h = blocks of water between the potent sulfur and the source cell
function def.countdown(state, h, rnd)
  if state == DORMANT then return 10 * (h - 1) + rnd(15, 30) end
  return (h - 1) + rnd(1, 2)
end
-- one second of the entity ticker: returns the new countdown and the new state (nil: unchanged)
function def.wait_step(state, countdown, h, rnd)
  if countdown <= 0 then countdown = def.countdown(state, h, rnd) end
  if countdown > 0 then countdown = countdown - 1 end
  if countdown == 0 then return countdown, state == DORMANT and ERUPTING or DORMANT end
  return countdown, nil
end
function def.launches(vy, h) return vy < def.BASE_SPEED + h * def.PER_WATER end
function def.column_length(h) return 6 * h end

function def.behaviour(ctx)
  local tick = 0
  local geysers = {}   -- "x,y,z" -> {level, x, y, z, countdown}
  local magma, lava_a, lava_b, water_a, water_b
  local function ids()
    magma = magma or lce.resolve_block("minecraft:magma") or -1
    lava_a, lava_b, water_a, water_b = 10, 11, 8, 9
  end
  local function kind_at(level, x, y, z)
    ids()
    local v = lce.get_block(level, x, y, z)
    if not v or v < 0 then return nil end
    local id, data = v & 0xfff, v >> 12
    if (id == water_a or id == water_b) then return data == 0 and "water_source" or "water" end
    if id == lava_a or id == lava_b then return data == 0 and "lava_source" or "lava" end
    if id == magma then return "magma" end
    if id == 0 then return "air" end
    return "other", id
  end
  local function state_of(level, x, y, z)
    local st = lce.block_state(level, x, y, z)
    if st and st.key == K then return st.variant or st.data or 0 end
  end
  local function track(level, x, y, z)
    local k = x .. "," .. y .. "," .. z
    local g = geysers[k]
    if not g then g = {level = level, x = x, y = y, z = z, countdown = -1}; geysers[k] = g end
    g.level = level
    return g
  end
  local function refresh(level, x, y, z)
    local cur = state_of(level, x, y, z)
    if not cur then return end
    local want = def.valid_state(kind_at(level, x, y + 1, z), kind_at(level, x, y - 1, z), cur)
    if want ~= cur then lce.set_block(level, x, y, z, K, want); track(level, x, y, z).countdown = -1 end
    return want
  end
  -- the water source above: scan up to ALLOWED_WATER_ABOVE + 1 cells through water / passable cells; returns h (blocks between) or nil
  local function water_height(level, x, y, z)
    for dy = 1, def.ALLOWED_WATER_ABOVE + 1 do
      local k = kind_at(level, x, y + dy, z)
      if k == "water_source" then return dy - 1 end
      if k ~= "water" and k ~= "air" then return nil end
    end
    return nil
  end
  local function column(level, x, y, z, limit)
    local n = 0
    for dy = 1, limit do
      local k = kind_at(level, x, y + dy, z)
      if k ~= "air" and k ~= "water_source" and k ~= "water" then break end
      n = n + 1
    end
    return n
  end
  ctx.on("BlockPlace", function(e) if ctx.live() and state_of(e.level, e.x, e.y, e.z) then track(e.level, e.x, e.y, e.z); refresh(e.level, e.x, e.y, e.z) end end)
  ctx.on("BlockNeighbor", function(e) if ctx.live() and state_of(e.level, e.x, e.y, e.z) then track(e.level, e.x, e.y, e.z); refresh(e.level, e.x, e.y, e.z) end end)
  ctx.on("BlockTick", function(e) if ctx.live() and state_of(e.level, e.x, e.y, e.z) then track(e.level, e.x, e.y, e.z); refresh(e.level, e.x, e.y, e.z) end end)
  ctx.on("BlockBroken", function(e) if ctx.live() then geysers[e.x .. "," .. e.y .. "," .. e.z] = nil end end)
  local function nausea(g)
    for _, n in ipairs(lce.world.nearby(g.x + 0.5, g.y + 1.0, g.z + 0.5, def.RANGE, 32) or {}) do
      if n.living then
        if n.player then pcall(lce.player.add_effect, n.entity, "nausea", def.NAUSEA_TICKS / 20, 0)
        else pcall(lce.add_effect, n.entity, "nausea", def.NAUSEA_TICKS / 20, 0) end
      end
    end
  end
  local function snd(g, name, vol) if lce.play_sound then pcall(lce.play_sound, g.level, g.x + 0.5, g.y + 1.0, g.z + 0.5, name) end end
  local function plume(g, len, id)
    if not lce.spawn_particles then return end
    pcall(lce.spawn_particles, g.level, id, g.x + 0.5, g.y + 1 + len / 2, g.z + 0.5, 6, 0.25, len / 2, 0.25, 0.1)
  end
  local function launch(g, h)
    local len = column(g.level, g.x, g.y, g.z, def.column_length(h))
    if len <= 0 then return end
    if tick % 2 == 0 then plume(g, len, 0) end   -- bubbles
    for _, n in ipairs(lce.world.nearby(g.x + 0.5, g.y + 1 + len / 2, g.z + 0.5, len / 2 + 1.5, 32) or {}) do
      if n.living and not def.NOT_AFFECTED[n.key or ""] and math.abs(n.x - (g.x + 0.5)) <= 0.8 and math.abs(n.z - (g.z + 0.5)) <= 0.8 and n.y >= g.y + 0.9 and n.y <= g.y + 1 + len then
        local ps = n.player and lce.player.state(n.entity)
        local flying = ps and (ps.flying or ps.gamemode == 3 or ps.gamemode == "spectator")
        if not flying then
          pcall(lce.entity.set_fall_distance, n.entity, 0)   -- checkFallDistanceAccumulation
          local mx, my, mz = lce.entity.get_motion(n.entity)
          if my and def.launches(my, h) then pcall(lce.set_motion, n.entity, mx, my + def.FORCE, mz) end
        end
      end
    end
  end
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    tick = tick + 1
    for k, g in pairs(geysers) do
      local st = state_of(g.level, g.x, g.y, g.z)
      if not st then geysers[k] = nil
      else
        local h = water_height(g.level, g.x, g.y, g.z)
        if st == ERUPTING or st == CONTINUOUS then if h then launch(g, h) end end
        if tick % 20 == 0 and h then
          if st == DORMANT or st == ERUPTING then
            local cd, new = def.wait_step(st, g.countdown, h, math.random)
            g.countdown = cd
            if new then
              lce.set_block(g.level, g.x, g.y, g.z, K, new)
              if new == ERUPTING then snd(g, "random.explode") end   -- GEYSER_ERUPTION_START
            end
          end
        end
        if tick % def.NAUSEA_EVERY == 0 and (st == WET or st == DORMANT) then nausea(g) end
        if tick % 20 == 0 and (st == WET or st == DORMANT) and h then plume(g, 2, 37) end   -- noxious gas: cloud particles
        if tick % 40 == 0 and (st == ERUPTING or st == CONTINUOUS) then snd(g, "liquid.water") end   -- GEYSER_ERUPTION_ACTIVE
      end
    end
  end)
end
return def
