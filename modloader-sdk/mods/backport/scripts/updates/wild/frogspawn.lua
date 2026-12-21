-- Java 1.19: frogspawn, frog breeding and laying, hatching, the tadpole bucket.
--   * Frogspawn (FrogspawnBlock): 1.5/16 tall, instant break, no drop, survives only on a water source with nothing above it (it goes when that changes). It hatches into
--     2 to 6 tadpoles after 3600..11999 ticks. A stored game-time deadline survives reload. The item is creative-only.
--   * Breeding (Frog, Animal love mode): a slimeball in an adult frog's hand (not on cooldown) makes it love for 600 ticks (one is used up outside creative); two frogs in love within
--     8 blocks walk to each other and breed: both get the 6000 tick cooldown and one is pregnant. A pregnant frog walks to the nearest water source within 8 blocks that has air above
--     it and lays frogspawn there (Java TryLaySpawnOnWaterNearTarget). Frogs have no babies.
--   * Tadpole bucket (Bucketable): a water bucket on a tadpole takes it; the bucket puts water and a tadpole back. Not exact: the bucket keeps the tadpole's age (as the item's aux value: ticks lived, up to 24000), love mode
--     (remaining ticks) and pregnancy are saved in the frog's Tags (lib/etags.lua; the 6000 tick cooldown is the frog's own age), no heart particles, no hatching / laying sounds.
local D = require("lib.blockdef")
local A = require("lib.art")
local ET = require("lib.etags")
local TA = require("lib.tadpole_age")
local Timer = require("lib.hatch_timer")
local art = require("art.items")
local c = A.c
local SPAWN, FROG, TAD, BUCKET = "backport:frogspawn", "backport:frog", "backport:tadpole", "backport:tadpole_bucket"
local rows = {}
do   -- clear jelly with a dark dot in each blob, on a transparent tile
  local st = 0x0f0e
  for y = 1, 16 do
    local r = {}
    for x = 1, 16 do
      st = (st * 1103515245 + 12345) & 0x7fffffff
      local v = (st >> 9) % 100
      r[#r + 1] = ((x + y * 2) % 5 == 0 and (x * y) % 3 ~= 1) and "d" or (v < 60 and "g" or v < 85 and "h" or ".")
    end
    rows[#rows + 1] = table.concat(r)
  end
end
local spawn = D.block(SPAWN, "Frogspawn", {hardness = 0, resistance = 0, tool = nil, material = 3, sound = 3, no_drop = true, transparent = true,
                                            tab = "minecraft:decorations"})
spawn.harvest_tool, spawn.harvest_tier = nil, 0
spawn.boxes = {{0, 0, 0, 16, 1.5, 16}}
spawn.random_tick = true
local def = {
  id = "frogspawn", update = "wild", java = "1.19", title = "Frogspawn", default = true,
  needs = {"frog", "tadpole"},
  textures = {{key = SPAWN, atlas = "terrain", art = A.paint(rows, {["."] = 0, g = 0x4a6a3ac0, h = 0x6d8d52a0, d = c(0x141a10)}) },
              {key = BUCKET, atlas = "items", art = art.tadpole_bucket}},
  blocks = {spawn},
  items = {{key = BUCKET, name = "Bucket of Tadpole", texture = BUCKET, max_stack = 1, creative_tab = "minecraft:misc"}},
}
def.LOVE_TICKS, def.BREED_COOLDOWN, def.SEARCH = 600, 6000, 8
local STEP = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
local function delay() return math.random(3600, 11999) end
local function water_source(st) return st and (st % 4096 == 8 or st % 4096 == 9) and st // 4096 == 0 end
function def.can_survive(level, x, y, z)   -- FrogspawnBlock.mayPlaceOn: a water source below and nothing in the fluid above
  return y > 0 and water_source(lce.get_block(level, x, y - 1, z))
end
function def.behaviour(ctx)
  local water, empty, slime
  local function ids()
    if not water then
      water, empty, slime = lce.resolve_item("minecraft:water_bucket"), lce.resolve_item("minecraft:bucket"), lce.resolve_item("minecraft:slime_ball")
    end
  end
  local function key_of(e)
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 3, 16) or {}) do
        if n.entity == e.entity then return n.key end
      end
    end
  end
  local function survival(player)
    local ps = player and lce.player.state(player)
    return not (ps and (ps.gamemode == "creative" or ps.gamemode == 1))
  end
  local function now() local w = lce.world and lce.world.state and lce.world.state(); return w and w.game_time or 0 end
  local function hatch(level, x, y, z, key)
    if key ~= SPAWN then return end
    local below = y == 0 and 0 or lce.get_block(level, x, y - 1, z)
    if not below or below < 0 then return "retry" end
    if lce.set_block(level, x, y, z, "minecraft:air", 0) ~= 0 then return "retry" end
    if water_source(below) then
      for _ = 1, math.random(2, 6) do lce.spawn_entity(level, TAD, x, y - 1, z) end
    end
  end
  local schedule, cancel = Timer.new(ctx, "frog_due", delay, hatch)
  local function is_spawn(e) local st = lce.block_state(e.level, e.x, e.y, e.z); return st and st.key == SPAWN end
  ctx.on("BlockPlace", function(e)   -- the placement cannot be refused: on bad ground it goes back
    if not ctx.live() or not is_spawn(e) then return end
    if def.can_survive(e.level, e.x, e.y, e.z) then
      schedule(e.level, e.x, e.y, e.z)
      return
    end
    lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
    if e.player and survival(e.player) then lce.give_item(e.player, SPAWN, 1) end
  end)
  ctx.on("BlockNeighbor", function(e)   -- FrogspawnBlock.updateShape: gone when it cannot survive
    if not ctx.live() or not is_spawn(e) then return end
    if not def.can_survive(e.level, e.x, e.y, e.z) and
       lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0) == 0 then cancel(e) end
  end)
  ctx.on("BlockTick", function(e)
    if ctx.live() and is_spawn(e) then schedule(e.level, e.x, e.y, e.z, true) end
  end)
  -- frog love mode, breeding and laying
  local love, pregnant = {}, {}   -- frog -> game time its love ends / true
  local loaded = {}               -- frog -> its saved love / pregnancy was read
  local function set_love(h, until_t)
    love[h] = until_t
    local left = until_t and until_t - now() or 0
    ET.set(h, "bp_love", left > 0 and math.floor(left) or nil)
  end
  local function set_preg(h, v) pregnant[h] = v; ET.set(h, "bp_preg", v and "1" or nil) end
  local function forget(e)
    if e.entity then love[e.entity], pregnant[e.entity], loaded[e.entity] = nil, nil, nil end
  end
  ctx.on("EntityDeath", forget)
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function() love, pregnant, loaded = {}, {}, {} end)
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.attacker then return end
    ids()
    local mine = e.attacker_item_id or 0
    if mine == slime then   -- Animal.mobInteract: food on an adult that is not on cooldown
      if key_of(e) ~= FROG then return end
      local age = lce.entity.get_age and lce.entity.get_age(e.entity) or 0
      if age ~= 0 or (love[e.entity] or 0) > now() then return end
      set_love(e.entity, now() + def.LOVE_TICKS)
      if survival(e.attacker) then lce.consume_held_item(e.attacker, 1) end
      return true
    elseif mine == water and mine > 0 then   -- a water bucket on a tadpole
      if key_of(e) ~= TAD then return end
      local age = TA.get(e)   -- the tadpole's age goes into the bucket's aux value
      if lce.entity.despawn(e.entity) ~= 0 then return end
      TA.age[e.entity] = nil
      if survival(e.attacker) then lce.consume_held_item(e.attacker, 1) end
      lce.give_item(e.attacker, BUCKET, 1, math.min(age, 24000))
      return true
    end
  end)
  ctx.on("ItemUseOn", function(e)   -- the bucket of tadpole: water and the tadpole
    if not ctx.live() then return end
    local id = lce.resolve_item(BUCKET)
    if not id or id <= 0 or e.item_id ~= id or not e.face or e.face < 0 or e.face > 5 then return end
    local s = STEP[e.face + 1]
    local x, y, z = e.x + s[1], e.y + s[2], e.z + s[3]
    local here = lce.get_block(e.level, x, y, z)
    if here ~= 0 and here ~= 8 and here ~= 9 then return end
    if here == 0 and lce.set_block(e.level, x, y, z, "minecraft:water", 0) ~= 0 then return true end
    local status, h = lce.spawn_entity(e.level, TAD, x, y, z)
    if status ~= 0 then
      if here == 0 then lce.set_block(e.level, x, y, z, "minecraft:air", 0) end
      return true
    end
    local ps = lce.player.state(e.player)
    local held = ps and ps.selected_slot and lce.player.get_slot(e.player, ps.selected_slot)
    TA.release(h, e.level, x, y, z, held and held.aux or 0)
    if survival(e.player) then lce.consume_held_item(e.player, 1) end
    lce.give_item(e.player, "minecraft:bucket", 1)
    return true
  end)
  local function find_spot(e)   -- the nearest water source with air above it (the block the spawn goes into)
    local best, bd = nil, 1e9
    local R = def.SEARCH
    local bx, by, bz = math.floor(e.x), math.floor(e.y), math.floor(e.z)
    for dx = -R, R do for dz = -R, R do for dy = -1, 1 do
      local x, y, z = bx + dx, by + dy, bz + dz
      if y > 0 and water_source(lce.get_block(e.level, x, y - 1, z)) and lce.get_block(e.level, x, y, z) == 0 then
        local d = dx * dx + dz * dz + dy * dy
        if d < bd then best, bd = {x, y, z}, d end
      end
    end end end
    return best
  end
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or (e.tick or 0) % 10 ~= 0 then return end
    if not loaded[e.entity] then   -- a frog from a saved world: read its love / pregnancy back (once)
      loaded[e.entity] = true
      if key_of(e) == FROG then
        local l = tonumber(ET.get(e.entity, "bp_love") or "")
        if l and l > 0 then love[e.entity] = now() + l end
        if ET.get(e.entity, "bp_preg") then pregnant[e.entity] = true end
      end
    end
    local lv, preg = love[e.entity], pregnant[e.entity]
    if not lv and not preg then return end
    local t = now()
    if lv and lv <= t then set_love(e.entity, nil); lv = nil end
    if lv then   -- walk to another frog in love within 8 blocks; breed when they meet
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 8, 16) or {}) do
        if n.key == FROG and n.entity ~= e.entity and (love[n.entity] or 0) > t then
          if (n.x - e.x) ^ 2 + (n.y - e.y) ^ 2 + (n.z - e.z) ^ 2 < 9 then
            set_love(e.entity, nil); set_love(n.entity, nil)
            lce.entity.set_age(e.entity, def.BREED_COOLDOWN); lce.entity.set_age(n.entity, def.BREED_COOLDOWN)
            set_preg(e.entity, true)   -- Frog.spawnChildFromBreeding: this one is pregnant
          else
            lce.entity.move_to(e.entity, n.x, n.y, n.z, 1.0)
          end
          break
        end
      end
    end
    if pregnant[e.entity] and (e.tick or 0) % 40 == 0 then   -- TryLaySpawnOnWaterNearTarget
      local spot = find_spot(e)
      if spot then
        if (spot[1] + 0.5 - e.x) ^ 2 + (spot[3] + 0.5 - e.z) ^ 2 <= 4 then
          if lce.set_block(e.level, spot[1], spot[2], spot[3], SPAWN, 0) == 0 then
            schedule(e.level, spot[1], spot[2], spot[3])
            set_preg(e.entity, nil)
          end
        else
          lce.entity.move_to(e.entity, spot[1] + 0.5, spot[2], spot[3] + 0.5, 1.0)
        end
      end
    end
  end)
end
return def
