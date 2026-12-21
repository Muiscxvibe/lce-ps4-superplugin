-- Java 1.21.9 copper golem (CopperGolem; 12 health, speed 0.2, step height 1.0): the model, the walk / idle / chest animations and the four oxidation skins
-- are Java's (the Java pictures are private builds only; own stand-in skins otherwise), the weathering, waxing, scraping, building and statue rules are Java's.
-- One entity type per state (stage 0..3, plain / waxed: eight keys named like the copper families: backport:copper_golem, backport:waxed_exposed_copper_golem ...),
-- because the state must survive a save and the game saves the entity type: a change of state replaces the golem by the next type at the same place.
--   Building (CarvedPumpkinBlock.copperGolemFull): a carved pumpkin or jack o'lantern on a copper block removes both and spawns a golem with the block's oxidation
--     stage (the copper block comes back as a copper chest of that stage, copper_chest.lua).
--   Weathering (CopperGolem.updateWeathering): the first time it is seen a golem draws nextWeatheringTick = now + 504000..552000 ticks; at that tick it moves one
--     stage on and draws again; an oxidized golem standing in air turns into an oxidized statue with a random pose, 0.58 percent a tick (canTurnToStatue).
--   Honeycomb on an unwaxed golem waxes it (no more weathering), an axe takes the wax off first, else scrapes one stage (timer redrawn), a statue of the fresh stage
--     and an axe turn back into a golem (WeatheringCopperGolemStatueBlock.useItemOn; copper_golem_statue.lua).
-- The weathering timer and the carried stack are saved per golem (lib/entity_data.lua, entity scoreboard tags), so they survive a reload; a state change
-- hands both to the new entity. The golem's job (lib/golem_brain.lua): copper chests -> chests, Java's TransportItemsBetweenContainers numbers; the walking is
-- lce.entity.move_to (the native java:copper_golem behaviour), the container access happens here on the server tick.
-- Not done: the item shown in the golem's hand (the game has no hand model for a mod mob), the antenna item, shearing and the lightning scrape.
local C = require("lib.copper")
local Brain = require("lib.golem_brain")
local Tags = require("lib.golem_tags")
local Data = require("lib.entity_data")
local MS = require("lib.model_state")
local D = require("lib.blockdef")
local BD = require("lib.block_data")
local Levels = require("lib.levels")
local BASE = "copper_golem"
local STAGE_MODEL = {[0] = "copper_golem", "exposed_copper_golem", "weathered_copper_golem", "oxidized_copper_golem"}
local def = {
  id = "copper_golem", update = "copper_age", java = "1.21.9", title = "Copper golem", default = true,
  needs = {"copper", "honeycomb", "copper_chest", "copper_golem_statue"}, entities = {},
}
def.WEATHER_MIN, def.WEATHER_MAX = 504000, 552000
def.STATUE_CHANCE = 0.0058
local KIND = C.kinds({BASE})
def.KIND = KIND
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    local key = C.key(BASE, stage, waxed)
    def.entities[#def.entities + 1] = {key = key, name = "Copper Golem", no_name_tag = false, base_mob = "minecraft:pig", behaviour = "java:copper_golem", model = STAGE_MODEL[stage], category = 0,
      spawn_egg = stage == 0 and not waxed, max_health_milli = 12000, move_speed_milli = 200,
      sound_hurt = "backport:copper_golem_hurt#entity.pig.hurt", sound_death = "backport:copper_golem_death#entity.pig.death",
      drops = {{item = "backport:copper_ingot", min = 1, max = 3, looting_bonus = 1}}}   -- Java loot table: 1..3 copper ingots, +0..1 per Looting level
  end
end

-- Pure rules (tests) -------------------------------------------------------------------------------------------------------------------
function def.draw_next(now, roll) return now + def.WEATHER_MIN + math.floor(roll * (def.WEATHER_MAX - def.WEATHER_MIN + 1)) end
-- updateWeathering for one tick: state = {stage, waxed, next}; returns what happens: "age" (next stage), "statue", or nil.
function def.weather(state, now, rolls)
  if state.waxed then return nil end
  if state.stage < 3 and now >= state.next then return "age" end
  if state.stage == 3 and rolls.air and rolls.statue <= def.STATUE_CHANCE then return "statue" end
  return nil
end
-- HoneycombItem / AxeItem on a golem: the key it becomes (nil = nothing), and whether the tool is used up.
function def.interact(kind, item)   -- item: "honeycomb" | "axe"
  if item == "honeycomb" then return C.waxed(kind) end
  if item == "axe" then return C.scraped(kind) end
end

local function key_of_state(stage, waxed) return C.key(BASE, stage, waxed) end
def.key = key_of_state

local spawn_capture
-- Spawn a golem of a stage at a block position (the centre of the cell); returns the entity handle or nil.
-- lce.spawn_entity takes whole block coordinates and answers status, handle (the newest entity of that key within 1.5 blocks); the exact spot is a teleport.
-- Returns spawned (true), handle (nil when the game could not tell which entity it is).
local function spawn(level, key, x, y, z)
  if not lce.spawn_entity then return false end
  local bx, by, bz = math.floor(x) + 0.5, math.floor(y), math.floor(z) + 0.5
  local before, before_ok = {}, false
  if lce.world and lce.world.nearby then
    local nearby = lce.world.nearby(bx, by, bz, 1.5, 64)
    if type(nearby) == "table" then
      before_ok = #nearby < 64 -- a full result may have omitted an existing same-type entity
      for _, n in ipairs(nearby) do if n.key == key and n.entity then before[n.entity] = true end end
    end
  end
  local prev = spawn_capture
  local capture = {level = level, key = key, x = bx, y = by, z = bz}
  spawn_capture = capture
  local ok, status, h = pcall(lce.spawn_entity, level, key, math.floor(x), math.floor(y), math.floor(z))
  spawn_capture = prev
  if not ok or status ~= 0 or capture.removed then return false end
  -- EntitySpawn runs inside Level's synchronous add-entity listener. Its handle
  -- is exact; EntityDespawn lets us reject a spawn cancelled by another mod.
  if capture.entity then h = capture.entity
  elseif not before_ok then h = nil end
  if h and before[h] then h = nil end
  -- spawn_entity can create the mob but fail to return its handle when the
  -- immediate native nearby lookup is unavailable. Resolve it once more through
  -- the Lua world view before treating the replacement as usable.
  if not h and before_ok and lce.world and lce.world.nearby then
    local best, bd
    for _, n in ipairs(lce.world.nearby(bx, by, bz, 1.5, 64) or {}) do
      if n.key == key and n.entity then
        local d = (n.x - bx) ^ 2 + (n.y - by) ^ 2 + (n.z - bz) ^ 2
        if not before[n.entity] and d <= 2.25 and (bd == nil or d <= bd) then best, bd = n.entity, d end
      end
    end
    h = best
  end
  if h and lce.entity and lce.entity.teleport then pcall(lce.entity.teleport, h, x, y, z) end
  return true, h
end
def.spawn = spawn
function def.spawn_at(level, stage, bx, by, bz, waxed)
  local ok, h = spawn(level, key_of_state(stage, waxed or false), bx + 0.5, by, bz + 0.5)
  if ok then return h or true, h end
end

local function split_hand(str)
  if type(str) ~= "string" then return nil end
  local item, aux, count = str:match("^(%d+),(-?%d+),(%d+)$")
  if not item then return nil end
  return {item = tonumber(item), aux = tonumber(aux), count = tonumber(count)}
end
local function join_hand(h) return h and ("%d,%d,%d"):format(h.item, h.aux, h.count) or "" end

function def.behaviour(ctx)
  local tick, game_time = 0, 0
  local identified, jobs, pending = {}, {}, {}
  local ids, chest_ids, dest_ids
  ctx.on("EntitySpawn", function(ev)
    local p = spawn_capture
    if p and ev.level == p.level and ev.entity and ev.type == "pig" and
       math.abs(ev.x - p.x) < 0.01 and math.abs(ev.y - p.y) < 0.01 and math.abs(ev.z - p.z) < 0.01 then
      p.entity = ev.entity
    end
  end)
  ctx.on("EntityDespawn", function(ev)
    local p = spawn_capture
    if p and ev.entity and ev.entity == p.entity then p.removed = true end
    local job = ev.entity and jobs[ev.entity]
    if job then Brain.release(job) end
    if ev.entity and (job or identified[ev.entity]) then
      jobs[ev.entity], identified[ev.entity] = nil, nil
    end
  end)
  local function item_ids()
    if not ids then
      ids = {honeycomb = lce.resolve_item("backport:honeycomb"), axe = {}, pumpkin = 86, jack = 91}
      for _, k in ipairs(C.AXES) do local n = lce.resolve_item(k); if n and n > 0 then ids.axe[n] = true end end
    end
    return ids
  end
  local function block_sets()
    if not chest_ids then
      chest_ids, dest_ids = {}, {[54] = true, [146] = true}   -- BlockTags.COPPER_CHESTS; Blocks.CHEST and TRAPPED_CHEST
      for stage = 0, 3 do for _, waxed in ipairs({false, true}) do
        local id = lce.resolve_block(C.key("copper_chest", stage, waxed))
        if id and id > 0 then chest_ids[id] = true end
      end end
    end
    return chest_ids, dest_ids
  end
  local function kind_of_entity(e)
    local k = identified[e.entity]
    if k ~= nil then return k or nil end
    k = false
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 2, 8) or {}) do
        if n.entity == e.entity and KIND[n.key] then k = {key = n.key, kind = KIND[n.key]} end
      end
    end
    identified[e.entity] = k
    return k or nil
  end
  local function replace(e, key, next_override, hand_override)   -- the same place, the next state; the old golem leaves without drops, the new one inherits the timer and the hand
    local nx = next_override
    if nx == nil then nx = tonumber(Data.find(e.entity, "cg_next")) end
    local hand = hand_override or (jobs[e.entity] and jobs[e.entity].hand)
    if not hand then
      local held = lce.entity.get_held_item and lce.entity.get_held_item(e.entity)
      if held and held.count > 0 then hand = {item = held.item, aux = held.aux or 0, count = held.count}
      else hand = split_hand(Data.find(e.entity, "cg_hand")) end
    end
    local spawned, new = spawn(e.level, key, e.x, e.y, e.z)
    -- Without a handle the new mob cannot inherit the carried item/timer. Keep
    -- the old entity and its data instead of despawning it and silently losing
    -- that state. The caller then leaves the axe/honeycomb untouched.
    if spawned and new then
      local ok_next, next_saved = true, true
      if nx ~= nil then ok_next, next_saved = pcall(Data.put, new, "cg_next", tostring(nx)) end
      local ok_hand, hand_saved = pcall(Data.put, new, "cg_hand", hand and join_hand(hand) or nil)
      local held_saved = true
      if hand and lce.entity.set_held_item then
        local ok, status = pcall(lce.entity.set_held_item, new, hand.item, hand.aux, hand.count)
        held_saved = ok and status == 0
      end
      if not (ok_next and next_saved and ok_hand and hand_saved and held_saved) then
        -- The replacement is known, so roll it back when its persistent or
        -- native hand state could not be installed. Keep the old golem intact.
        if lce.entity.despawn then pcall(lce.entity.despawn, new) end
        return false, false
      end
      Data.put(e.entity, "cg_next", nil); Data.put(e.entity, "cg_hand", nil)
      pcall(lce.entity.despawn, e.entity)
      identified[e.entity], jobs[e.entity] = nil, nil
    end
    return spawned and new ~= nil, spawned and new == nil
  end
  local function make_env(e, job)
    local chests, dests = block_sets()
    local lvl = e.level
    local function slots_of(x, y, z)
      local n = lce.container.size(x, y, z)
      if not n then return nil end
      local t = {}
      for i = 0, n - 1 do
        local it = lce.container.get(x, y, z, i)
        t[i] = it and {item = it.item, aux = it.aux or 0, count = it.count} or {item = 0, aux = 0, count = 0}
      end
      local raw = lce.get_block(lvl, x, y, z)
      local block_id = raw and raw >= 0 and (raw & 0xfff) or nil
      local target = {x = x, y = y, z = z}
      if n > 27 then
        Tags.annotate_pair(lce, lvl, x, y, z, block_id, t, n,
          function(px, py, pz)
            local v = lce.get_block(lvl, px, py, pz)
            return v and v >= 0 and (v & 0xfff) or nil
          end,
          function(px, py, pz) return lce.container.size(px, py, pz) end)
      else
        Tags.annotate(lce, target, t, n)
      end
      return t, n
    end
    return {
      now = function() return game_time end,
      -- EntityTick carries the exact Level* as lightuserdata. Coordinates and
      -- container/NBT lookups are level-scoped by the callback, so keep brain
      -- targets and interaction locks scoped to that same level as well.
      dimension = function() return lvl end,
      position = function() return e.x, e.y, e.z end,
      get_block = function(x, y, z) local v = lce.get_block(lvl, x, y, z); if v and v >= 0 then return v & 0xfff end end,
      is_source = function(id) return chests[id] == true end,
      is_dest = function(id) return dests[id] == true end,
      slots = slots_of,
      set_slot = function(x, y, z, i, item, aux, count) return lce.container.set(x, y, z, i, item, aux, count) == 0 end,
      add = function(x, y, z, item, aux, count) return (lce.container.add(x, y, z, item, aux, count)) end,
      move_to = function(x, y, z, speed) local _, started = lce.entity.move_to(e.entity, x, y, z, speed); return started end,
      nav_done = function() return lce.entity.nav_done(e.entity) ~= false end,
      free_side = function(tx, ty, tz, gx, gz)   -- a standing cell next to the chest, the nearest to the golem (the chest's own cell when none is free)
        local best, bd = {tx, ty, tz}, nil
        for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
          local v = lce.get_block(lvl, tx + d[1], ty, tz + d[2])
          if v and v >= 0 and (v & 0xfff) == 0 then
            local dist = (tx + d[1] + 0.5 - gx) ^ 2 + (tz + d[2] + 0.5 - gz) ^ 2
            if bd == nil or dist < bd then best, bd = {tx + d[1], ty, tz + d[2]}, dist end
          end
        end
        return best[1], best[2], best[3]
      end,
      set_state = function(n) MS.set(e.entity, n) end,
      play = function(name) if lce.play_sound then pcall(lce.play_sound, lvl, math.floor(e.x), math.floor(e.y), math.floor(e.z), "backport:copper_golem_" .. name) end end,
    }
  end
  ctx.on("ServerTick", function(ev)
    tick = ev.tick or tick + 1
    if lce.world and lce.world.state then local st = lce.world.state(); if st and st.game_time then game_time = st.game_time end end
    for k, p in pairs(pending) do   -- a pumpkin put down on copper: look again a tick later, when the block is in the world
      if tick >= p.due then
        pending[k] = nil
        local i = item_ids()
        local px, py, pz = p.x, p.y, p.z
        local top = lce.get_block(p.level, px, py, pz)
        local below = lce.block_state(p.level, px, py - 1, pz)
        if top and top >= 0 and ((top & 0xfff) == i.pumpkin or (top & 0xfff) == i.jack) and below and (below.shared_key or below.key) == "backport:copper" and (below.variant or below.data or 0) // 4 == 0 then
          local stage = (below.variant or below.data or 0) % 4
          lce.set_block(p.level, px, py, pz, "minecraft:air", 0)
          lce.set_block(p.level, px, py - 1, pz, C.key("copper_chest", stage, false), 0)   -- replaceCopperBlockWithChest
          def.spawn_at(p.level, stage, px, py - 1, pz, false)
        end
      end
    end
  end)
  ctx.on("ItemUseOn", function(e)   -- a carved pumpkin or jack o'lantern set on the top of a block
    if not ctx.live() then return end
    local i = item_ids()
    local pumpkin, jack = lce.resolve_item("minecraft:pumpkin"), lce.resolve_item("minecraft:lit_pumpkin")
    if not (e.item_id == pumpkin or e.item_id == jack) then return end
    local fx = ({[2] = {0, 0, -1}, [3] = {0, 0, 1}, [4] = {-1, 0, 0}, [5] = {1, 0, 0}, [1] = {0, 1, 0}, [0] = {0, -1, 0}})[e.face]
    if not fx then return end
    pending[#pending + 1] = {level = e.level, x = e.x + fx[1], y = e.y + fx[2], z = e.z + fx[3], due = tick + 2}
  end)
  ctx.on("EntityDeath", function(e)
    if not e.entity then return end
    local job = jobs[e.entity]
    -- EntityDeath is global. Clearing a value tag rewrites the entire tag
    -- list, even when the key is absent. Never touch unrelated mobs.
    if not job and not identified[e.entity] then
      identified[e.entity] = nil
      return
    end
    if job and job.hand and lce.container and lce.container.drop then   -- the carried stack falls where the golem died (setGuaranteedDrop on the main hand)
      local cleared = not lce.entity.set_held_item   -- without the setter, the Lua drop is the only available path
      if lce.entity.set_held_item then
        local ok, status = pcall(lce.entity.set_held_item, e.entity, 0, 0, 0)
        cleared = ok and status == 0
      end
      -- If native equipment could not be cleared, let the game's guaranteed
      -- equipment drop own the stack; emitting a second drop would duplicate it.
      if cleared then
        local ok, status = pcall(lce.container.drop, math.floor(e.x or 0), math.floor(e.y or 0), math.floor(e.z or 0), job.hand.item, job.hand.aux, job.hand.count)
        if not ok or (status ~= 0 and status ~= true) then
          if lce.entity.set_held_item then
            local restore_ok, restore_status = pcall(lce.entity.set_held_item, e.entity, job.hand.item, job.hand.aux, job.hand.count)
            local restored = restore_ok and restore_status == 0
            if not restored then
              -- The slot is still empty, so make one best-effort manual drop.
              pcall(lce.container.drop, math.floor(e.x or 0), math.floor(e.y or 0), math.floor(e.z or 0), job.hand.item, job.hand.aux, job.hand.count)
            end
          else
            pcall(lce.container.drop, math.floor(e.x or 0), math.floor(e.y or 0), math.floor(e.z or 0), job.hand.item, job.hand.aux, job.hand.count)
          end
        end
      end
    end
    Data.put(e.entity, "cg_next", nil); Data.put(e.entity, "cg_hand", nil)
    identified[e.entity], jobs[e.entity] = nil, nil
  end)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity then return end
    local k = kind_of_entity(e)
    if not k then return end
    local job = jobs[e.entity]
    if not job then   -- first sight: load what was saved
      job = Brain.new()
      job.hand = split_hand(Data.find(e.entity, "cg_hand"))
      local held = lce.entity.get_held_item and lce.entity.get_held_item(e.entity)   -- the mob's main hand (saved and synced by the game)
      if held and held.count > 0 then job.hand = {item = held.item, aux = held.aux, count = held.count} end
      job.next = tonumber(Data.find(e.entity, "cg_next"))
      jobs[e.entity] = job
    end
    if not k.kind.waxed then   -- weathering (CopperGolem.updateWeathering): the timer is a game time, saved
      if not job.next or job.next < 0 then
        job.next = def.draw_next(game_time, math.random())
        Data.put(e.entity, "cg_next", tostring(job.next))
      end
      local air = false
      if k.kind.stage == 3 then local v = lce.get_block(e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z)); air = v ~= nil and v >= 0 and (v & 0xfff) == 0 end
      -- Java only asks for a random statue roll for an oxidized golem whose
      -- block position is air. Avoid perturbing the world RNG for younger
      -- stages or obstructed oxidized golems.
      local statue_roll = k.kind.stage == 3 and air and math.random() or 1
      local what = def.weather({stage = k.kind.stage, waxed = false, next = job.next}, game_time, {air = air, statue = statue_roll})
      if what == "age" then
        -- Java adds the next interval to the previous deadline. On reaching
        -- oxidized it stores 0 and does not draw another weather interval.
        local next_age = k.kind.stage == 2 and 0 or def.draw_next(job.next, math.random())
        local replaced, untracked_spawn = replace(e, C.key(BASE, k.kind.stage + 1, false), next_age, job.hand)
        if not replaced and untracked_spawn then
          -- The spawn succeeded but neither handle lookup found the new mob;
          -- keep the old golem's inventory and avoid spawning another copy on
          -- every tick while that handle service is unavailable.
          job.next = next_age
          Data.put(e.entity, "cg_next", tostring(next_age))
        end
        return
      end
      if what == "statue" then
        local data = (math.random(0, 3) << 2) | 0   -- a random pose, facing north
        local statue_key = C.key("copper_golem_statue", 3, false)
        local name
        if lce.nbt and lce.nbt.value then
          local name_ok, value = pcall(lce.nbt.value, {entity = e.entity}, "CustomName")
          if name_ok and type(value) == "string" then name = value end
        end
        local ok, status = pcall(lce.set_block, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), statue_key, data)
        if not ok or (status ~= 0 and status ~= true) then return end
        local state_ok, placed = false, nil
        if lce.block_state then state_ok, placed = pcall(lce.block_state, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z)) end
        if not state_ok or not placed or placed.key ~= statue_key then return end
        local dim = Levels.touch(e.level)
        if name and (not lce.store or BD.set(dim, math.floor(e.x), math.floor(e.y), math.floor(e.z), "copper_golem_statue_name", name) ~= true) then
          pcall(lce.set_block, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), "minecraft:air", 0)
          return
        end
        if not name and lce.store then BD.set(dim, math.floor(e.x), math.floor(e.y), math.floor(e.z), "copper_golem_statue_name", nil) end
        if job.hand then
          if not (lce.container and lce.container.drop) then
            pcall(lce.set_block, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), "minecraft:air", 0)
            if lce.store then BD.set(dim, math.floor(e.x), math.floor(e.y), math.floor(e.z), "copper_golem_statue_name", nil) end
            return
          end
          local drop_ok, drop_status = pcall(lce.container.drop, math.floor(e.x), math.floor(e.y), math.floor(e.z), job.hand.item, job.hand.aux, job.hand.count)
          if not drop_ok or (drop_status ~= 0 and drop_status ~= true) then
            pcall(lce.set_block, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), "minecraft:air", 0)
            if lce.store then BD.set(dim, math.floor(e.x), math.floor(e.y), math.floor(e.z), "copper_golem_statue_name", nil) end
            return
          end
          if lce.entity.set_held_item then pcall(lce.entity.set_held_item, e.entity, 0, 0, 0) end
        end
        pcall(lce.entity.despawn, e.entity)
        Data.put(e.entity, "cg_next", nil); Data.put(e.entity, "cg_hand", nil)
        return
      end
    end
    -- the job
    local before = join_hand(job.hand)
    local ok, err = pcall(Brain.tick, job, make_env(e, job))
    if not ok and ctx.log then ctx.log("copper golem job: " .. tostring(err)) end
    local after = join_hand(job.hand)
    if after ~= before then
      Data.put(e.entity, "cg_hand", after ~= "" and after or nil)
      if lce.entity.set_held_item then
        local h = job.hand
        pcall(lce.entity.set_held_item, e.entity, h and h.item or 0, h and h.aux or 0, h and h.count or 0)
      end
    end
  end)
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.source then return end
    local k = kind_of_entity(e)
    if not k then return end
    local ps = lce.player.state(e.source)
    local held = ps and lce.player.get_slot(e.source, ps.selected_slot)
    local i = item_ids()
    -- A failed player/slot lookup also returns nil. Only a confirmed
    -- empty hand may release the carried stack.
    if not held or held.item_id == nil then return end
    local id = held.item_id
    if id == 0 then
      if not (e.x and e.y and e.z) then return end
      local job = jobs[e.entity]
      local hand = job and job.hand or split_hand(Data.find(e.entity, "cg_hand"))
      if not hand or hand.count <= 0 or not lce.container or not lce.container.drop or not lce.entity.set_held_item then return end
      local ok, status = pcall(lce.entity.set_held_item, e.entity, 0, 0, 0)
      if not ok or status ~= 0 then return end
      local saved_ok, cleared = pcall(Data.put, e.entity, "cg_hand", nil)
      if not saved_ok or not cleared then
        pcall(lce.entity.set_held_item, e.entity, hand.item, hand.aux, hand.count)
        return
      end
      local dropped_ok, dropped_status = pcall(lce.container.drop, math.floor(e.x), math.floor(e.y), math.floor(e.z), hand.item, hand.aux, hand.count)
      if not dropped_ok or dropped_status ~= 0 then
        pcall(Data.put, e.entity, "cg_hand", join_hand(hand))
        pcall(lce.entity.set_held_item, e.entity, hand.item, hand.aux, hand.count)
        return
      end
      if job then job.hand = nil end
      return true
    end
    local nxt
    if id ~= 0 and id == i.honeycomb then nxt = def.interact(k.kind, "honeycomb")
    elseif id ~= 0 and i.axe[id] then nxt = def.interact(k.kind, "axe") end
    if not nxt then return end
    local next_override
    if id == i.honeycomb then next_override = -2  -- Java's IGNORE_WEATHERING_TICK sentinel while waxed
    else next_override = def.draw_next(game_time, math.random()) end -- scraping or removing wax restarts the weathering interval
    local new = replace(e, nxt, next_override)
    if new then
      if id == i.honeycomb then
        if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.consume_held_item(e.source, 1) end
      elseif ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.damage_held_item(e.source, 1) end
      return true
    end
  end)
end

return def
