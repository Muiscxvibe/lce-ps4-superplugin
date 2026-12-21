-- Java 1.21.4 creaking heart (CreakingHeartBlock + CreakingHeartBlockEntity; hardness 10, blast resistance 10 as the jar, axe, wood sound).
-- A pillar block, six blocks (data value = axis as for logs): uprooted / dormant / awake, each with and without Java's `natural` flag (the
-- natural ones are in pale oak trees, `backport:creaking_heart_natural_*`, no item; the item is the plain uprooted one).
--  * State (CreakingHeartBlock.updateState): rooted when both neighbours along the axis are pale oak logs / wood (stripped or not); rooted it is
--    awake while the world is "creaking active" (night: time 13000..23000) and dormant otherwise. Checked on a neighbour change and by the
--    block entity every 20 + nextInt(5) ticks.
--  * An awake heart (spawning monsters on, not Peaceful: not readable here, so ignored) with a non-spectator player within 32 blocks keeps
--    one creaking (SpawnUtil.trySpawnMob: 5 attempts, 16 blocks sideways, 8 vertically, on top of a collider that is not leaves).
--  * The creaking is bound to the heart (lib/creaking_link.lua). Hurt (a player, a living entity or a projectile; 8 ticks apart) it takes no
--    damage and tells the heart, which, while awake, spreads resin 2 to 3 times: a breadth-first walk from the heart over pale oak logs to
--    depth 2 (64 nodes), a log's six sides in random order, the first air cell gets a resin clump film on the face touching the log.
--  * The heart tears the creaking down when it is not awake (unless the creaking is named: not readable, ignored), when it is more than
--    34 blocks from the heart's bottom centre (Math.sqrt(distanceToSqr)), or when a player is stuck in it (not done). A heart that loses its
--    block removes the creaking.
--  * Loot (jar): Silk Touch the heart, else 1 to 3 resin clumps plus Fortune (limit 9). A natural heart broken by a player not in Creative
--    or Spectator gives 20 to 24 experience.
-- * Comparator (API 1.18 BlockAnalog): 15 - floor(min(distance, 32) / 32 * 15) to the linked creaking, 0 without one; the neighbours are
--   told again when it changes (checked with the 20-tick update, Java checks every tick).
-- Not here: the particles and sounds, waterlogged resin from spreading into a water source. When the host exposes
-- `lce:surface_structure`, new pale gardens grow baked Java pale-oak samples; only its natural template carries this heart.
local D = require("lib.blockdef")
local art = require("art.blocks")
local Link = require("lib.creaking_link")
local NaturalTrees = require("lib.natural_trees")
local KEY = {"backport:creaking_heart", "backport:creaking_heart_dormant", "backport:creaking_heart_awake",
             "backport:creaking_heart_natural", "backport:creaking_heart_natural_dormant", "backport:creaking_heart_natural_awake"}
local UPROOTED, DORMANT, AWAKE = KEY[1], KEY[2], KEY[3]
local CREAKING = "backport:creaking"
local RESIN, RESIN_FILM = "backport:resin_clump", "backport:resin_clump_film"
local AXIS_STEP = {[0] = {0, 1, 0}, [4] = {1, 0, 0}, [8] = {0, 0, 1}}
local RANGE = {player = 32, spawn_xz = 16, spawn_y = 8, attempts = 5, too_far = 34, update = 20, variance = 5, hurt_cooldown = 8}
local def = {id = "creaking_heart", update = "garden_awakens", java = "1.21.4", title = "Creaking heart", default = true,
             needs = {"pale_oak_wood", "pale_hanging_moss", "creaking", "resin_clump"}, textures = {}, blocks = {}}
local PALE_GARDEN, PALE_TREE, PALE_HEART_TREE = "backport:pale_garden", "backport:pale_garden_tree", "backport:pale_garden_heart_tree"
local PALE_TREE_FEATURE, PALE_HEART_FEATURE = "backport:pale_garden_tree_generation", "backport:pale_garden_heart_tree_generation"
if NaturalTrees.metadata_supported() then
  -- Retain the two original families and their aggregate attempt rates.
  -- The first five entries preserve their old identities and order.
  local pool = {}
  local function pale(i, heart)
    pool[#pool+1] = {tree = heart and "pale_oak_creaking" or "pale_oak",
      structure = heart and PALE_HEART_TREE or PALE_TREE, feature = heart and PALE_HEART_FEATURE or PALE_TREE_FEATURE,
      sample = i, rarity = heart and 96 or 10, variant = i ~= (heart and 10 or 1)}
  end
  pale(1); pale(10, true); pale(11); pale(8); pale(6)
  local data = require("lib.tree_data")
  for i = 1, #data.pale_oak.samples do
    if i ~= 1 and i ~= 11 and i ~= 8 and i ~= 6 then pale(i) end
  end
  for i = 1, #data.pale_oak_creaking.samples do
    if i ~= 10 then pale(i, true) end
  end
  NaturalTrees.grove(def, {key = PALE_GARDEN, name = "Pale Garden", temperature_milli = 700, rainfall_milli = 800,
    top_block = "minecraft:grass", filler_block = "minecraft:dirt", grass_rgb = 0x778272, foliage_rgb = 0x878d76,
    water_rgb = 0x76889d, sky_rgb = 0xb9b9b9, weight = 10}, pool)
end
local RGB = {0x5a4a46, 0x6a5a56, 0xd8742a}
for i, key in ipairs(KEY) do
  local state = (i - 1) % 3 + 1
  local top, side = "backport:creaking_heart" .. ({"", "_dormant", "_awake"})[state] .. "_top", "backport:creaking_heart" .. ({"", "_dormant", "_awake"})[state]
  if i <= 3 then
    def.textures[#def.textures + 1] = D.tex(side, art.plain(0x6e00 + i, RGB[state]))
    def.textures[#def.textures + 1] = D.tex(top, art.chiseled(RGB[state]))
  end
  local b = D.block(key, "Creaking Heart", {hardness = 10000, resistance = 10000, tool = "axe", material = 1, sound = 1,
    texture = {up = top, down = top, side = side}, tab = "minecraft:building_blocks",
    loot = {{item = RESIN, min = 1, max = 3, bonus = "uniform", bonus_mult = 1}}})
  b.placement = 2
  b.random_tick = true
  b.comparator_callback = true   -- API 1.18: BlockAnalog answers the comparator (Java getAnalogOutputSignal)
  if i > 1 then b.no_item = true; b.drop = UPROOTED end
  def.blocks[#def.blocks + 1] = b
end

local function is_night(t) t = t % 24000; return t >= 13000 and t < 23000 end
def.is_night, def.RANGE, def.AXIS_STEP, def.KEY = is_night, RANGE, AXIS_STEP, KEY
-- the key a heart should have: rooted (logs at both ends of its axis) and the time; `natural` keeps Java's flag
function def.wanted(rooted, night, natural)
  local base = not rooted and 1 or (night and 3 or 2)
  return KEY[base + (natural and 3 or 0)]
end
-- Java CreakingHeartBlockEntity.distanceToCreaking: the distance from the creaking to the heart's bottom centre
function def.distance(cx, cy, cz, h) return math.sqrt((cx - (h.x + 0.5)) ^ 2 + (cy - h.y) ^ 2 + (cz - (h.z + 0.5)) ^ 2) end
function def.too_far(d) return d > RANGE.too_far end
-- the comparator reading Java gives (documentation and tests; not wired)
function def.signal(d) if d == nil then return 0 end return 15 - math.floor(math.min(math.max(d, 0), 32) / 32 * 15) end

-- Java spreadResin: breadth-first from the heart (depth 2, 64 nodes) through pale oak logs; the first log, taking its six sides in random
-- order, with an air cell (or a resin clump film lacking that face) beside it gets the face. `at(x,y,z)` -> block id, `face_at` -> mask.
-- Pure: tested with a stub world. dirs: bit of the face touching the log, in Direction order D U N S W E (bits 1 2 4 8 16 32).
local DIRS = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
local OPP = {2, 1, 4, 3, 6, 5}
local function shuffled(rnd)
  local t = {1, 2, 3, 4, 5, 6}
  for i = 6, 2, -1 do local j = rnd(i); t[i], t[j] = t[j], t[i] end
  return t
end
function def.spread(h, w, rnd)
  rnd = rnd or function(n) return math.random(n) end
  local seen, queue, head = {[h.x .. "," .. h.y .. "," .. h.z] = true}, {{h.x, h.y, h.z, 0}}, 1
  local count = 0
  while queue[head] do
    local x, y, z, depth = table.unpack(queue[head]); head = head + 1
    count = count + 1
    if count > 64 then break end
    if w.is_log(x, y, z) then
      for _, i in ipairs(shuffled(rnd)) do
        local d = DIRS[i]
        local nx, ny, nz = x + d[1], y + d[2], z + d[3]
        local bit = 1 << (OPP[i] - 1)
        local cur = w.film(nx, ny, nz)            -- the film's face mask, or nil when the cell is not a film
        if (cur == nil and w.is_air(nx, ny, nz)) or (cur and cur & bit == 0) then
          w.set_film(nx, ny, nz, (cur or 0) | bit)
          return {nx, ny, nz}
        end
      end
    end
    if depth < 2 then
      for _, i in ipairs(shuffled(rnd)) do
        local d = DIRS[i]
        local nx, ny, nz = x + d[1], y + d[2], z + d[3]
        local k = nx .. "," .. ny .. "," .. nz
        if not seen[k] and w.is_log(nx, ny, nz) then seen[k] = true; queue[#queue + 1] = {nx, ny, nz, depth + 1} end
      end
    end
  end
  return nil
end

function def.behaviour(ctx)
  local tick = 0
  local log_ids
  local cool = {}     -- creaking -> tick of its last hurt
  local function logs()
    if not log_ids then
      log_ids = {}
      for _, k in ipairs({"pale_oak_log", "pale_oak_wood", "stripped_pale_oak_log", "stripped_pale_oak_wood"}) do
        local id = lce.resolve_block("backport:" .. k); if id and id > 0 then log_ids[id] = true end
      end
    end
    return log_ids
  end
  local function is_log(level, x, y, z)
    local v = lce.get_block(level, x, y, z)
    return v and v >= 0 and logs()[v & 0xfff] == true
  end
  local function state_of(level, x, y, z)
    local st = lce.block_state(level, x, y, z)
    if not st then return nil end
    for i, k in ipairs(KEY) do if st.key == k then return i, st.data & 12 end end
  end
  local function rooted(level, x, y, z, axis)
    local s = AXIS_STEP[axis] or AXIS_STEP[0]
    return is_log(level, x + s[1], y + s[2], z + s[3]) and is_log(level, x - s[1], y - s[2], z - s[3])
  end
  local function night()
    local w = lce.world and lce.world.state and lce.world.state()
    local t = w and (w.time_of_day or w.day_time)
    return t and is_night(t) or false
  end
  local function tear_down(h)
    if h.entity then
      pcall(lce.entity.despawn, h.entity)
      Link.unbind(h.entity)
      h.entity = nil
    end
  end
  local function track(level, x, y, z)
    local k = Link.key(x, y, z)
    if not Link.hearts[k] then Link.hearts[k] = {level = level, x = x, y = y, z = z, due = tick} end
    Link.hearts[k].level = level
    return Link.hearts[k]
  end
  local function refresh(level, x, y, z, is_night_now)
    local i, axis = state_of(level, x, y, z)
    if not i then return nil end
    local want = def.wanted(rooted(level, x, y, z, axis), is_night_now, i > 3)
    if want ~= KEY[i] then lce.set_block(level, x, y, z, want, axis) end
    return (i - 1) % 3 + 1, want
  end
  local function solid_below(level, x, y, z)
    local v = lce.get_block(level, x, y - 1, z)
    if not v or v < 0 then return false end
    local id = v & 0xfff
    return id ~= 0 and id ~= 8 and id ~= 9 and id ~= 10 and id ~= 11 and id ~= 18 and id ~= 161
  end
  local function try_spawn(h)
    for _ = 1, RANGE.attempts do
      local x = h.x + math.random(-RANGE.spawn_xz, RANGE.spawn_xz)
      local y = h.y + math.random(-RANGE.spawn_y, RANGE.spawn_y)
      local z = h.z + math.random(-RANGE.spawn_xz, RANGE.spawn_xz)
      if solid_below(h.level, x, y, z) and lce.get_block(h.level, x, y, z) == 0 and lce.get_block(h.level, x, y + 1, z) == 0 then
        if lce.spawn_entity(h.level, CREAKING, x, y, z) ~= nil then
          for _, n in ipairs(lce.world.nearby(x + 0.5, y, z + 0.5, 3, 8) or {}) do
            if n.key == CREAKING and not Link.bound[n.entity] then Link.bind(n.entity, h); return true end
          end
        end
      end
    end
    return false
  end
  local function player_near(h)   -- Level.getNearestPlayer(.., 32, false): spectators do not count, creative players do
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false and ps.gamemode ~= 3 and ps.gamemode ~= "spectator" then
        local d = (ps.x - h.x) ^ 2 + (ps.y - h.y) ^ 2 + (ps.z - h.z) ^ 2
        if d <= RANGE.player * RANGE.player then return true end
      end
    end
    return false
  end
  local MF = require("lib.multiface")
  local groups = {}
  for g = 0, MF.GROUPS - 1 do groups[MF.group_key(RESIN_FILM, g)] = g end
  local function world_of(h)
    local level = h.level
    return {
      is_log = function(x, y, z) return is_log(level, x, y, z) end,
      is_air = function(x, y, z) return lce.get_block(level, x, y, z) == 0 end,
      film = function(x, y, z) return MF.mask_of(groups, lce.block_state(level, x, y, z)) end,
      set_film = function(x, y, z, mask) local key, data = MF.place(RESIN_FILM, mask); lce.set_block(level, x, y, z, key, data) end,
    }
  end
  -- Creaking.hurtServer on a bound creaking: no damage; the heart is told (8 ticks apart)
  Link.hooks.hurt = function(h)
    local e = h.entity
    if e then
      if cool[e] and tick - cool[e] < RANGE.hurt_cooldown then return false end
      cool[e] = tick
    end
    local i = state_of(h.level, h.x, h.y, h.z)
    if i and (i - 1) % 3 + 1 == 3 then   -- awake: 2 to 3 spreads
      local w = world_of(h)
      for _ = 1, math.random(2, 3) do def.spread(h, w) end
    end
    return true
  end
  local key_set
  local function signal_of(h)
    if not h or not h.entity then return 0 end
    for _, n in ipairs(lce.world.nearby(h.x + 0.5, h.y, h.z + 0.5, 48, 64) or {}) do
      if n.entity == h.entity then return def.signal(def.distance(n.x, n.y, n.z, h)) end
    end
    return 0
  end
  ctx.on("BlockAnalog", function(e)
    if not ctx.live() then return end
    key_set = key_set or {}
    for _, k in ipairs(KEY) do key_set[k] = true end
    if key_set[e.key] then e.signal = signal_of(Link.hearts[Link.key(e.x, e.y, e.z)]) end
  end)
  ctx.on("BlockPlace", function(e)
    if not ctx.live() then return end
    if state_of(e.level, e.x, e.y, e.z) then track(e.level, e.x, e.y, e.z); refresh(e.level, e.x, e.y, e.z, night()) end
  end)
  ctx.on("BlockNeighbor", function(e)
    if not ctx.live() then return end
    if state_of(e.level, e.x, e.y, e.z) then track(e.level, e.x, e.y, e.z); refresh(e.level, e.x, e.y, e.z, night()) end
  end)
  ctx.on("BlockTick", function(e)   -- a random tick finds hearts the world loaded
    if not ctx.live() then return end
    if state_of(e.level, e.x, e.y, e.z) then track(e.level, e.x, e.y, e.z) end
  end)
  local by_id, natural_id
  ctx.on("BlockBroken", function(e)
    if not ctx.live() then return end
    if not by_id then
      by_id, natural_id = {}, {}
      for i, k in ipairs(KEY) do local id = lce.resolve_block(k); by_id[id] = true; natural_id[id] = i > 3 end
    end
    if by_id[e.block_id] then
      local k = Link.key(e.x, e.y, e.z)
      local h = Link.hearts[k]
      if h then tear_down(h); Link.hearts[k] = nil end
      if natural_id[e.block_id] and e.player then   -- tryAwardExperience: 20 to 24 unless Creative or Spectator
        local ps = lce.player.state(e.player)
        local gm = ps and ps.gamemode
        if gm ~= 1 and gm ~= 3 and gm ~= "creative" and gm ~= "spectator" then lce.player.add_xp(e.player, math.random(20, 24)) end
      end
    end
  end)
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    tick = tick + 1
    for k, h in pairs(Link.hearts) do
      h.ticker = (h.ticker or 0) - 1
      if h.ticker < 0 then
        h.ticker = RANGE.update + math.random(0, RANGE.variance - 1)
        local i = state_of(h.level, h.x, h.y, h.z)
        if not i then
          tear_down(h); Link.hearts[k] = nil
        else
          local state = refresh(h.level, h.x, h.y, h.z, night())
          if state == 1 then   -- uprooted: nothing keeps a creaking
            tear_down(h)
          else
            if h.entity then
              local near, found = lce.world.nearby(h.x + 0.5, h.y, h.z + 0.5, 48, 64) or {}, nil
              for _, n in ipairs(near) do if n.entity == h.entity then found = n end end
              if not found then Link.unbind(h.entity)
              elseif state ~= 3 or def.too_far(def.distance(found.x, found.y, found.z, h)) then tear_down(h) end
            end
            if not h.entity and state == 3 and player_near(h) then try_spawn(h) end
            local sig = signal_of(h)
            if sig ~= h.signal then   -- Java updateNeighbourForOutputSignal: a comparator beside the heart re-reads it
              h.signal = sig
              local st = lce.block_state(h.level, h.x, h.y, h.z)
              if st then lce.set_block(h.level, h.x, h.y, h.z, st.key, st.data) end
            end
          end
        end
      end
    end
  end)
end
return def
