-- Java 1.19 sculk catalyst, sculk shrieker and sculk vein, and the sculk spreading and shrieking they run.
--  * Catalyst (SculkCatalystBlock, hardness 3, light 6): when a mob dies within 8 blocks it adds cursors with the mob's experience
--    as charge (SculkSpreader: at most 32 cursors) and blooms for 8 ticks. A cursor stands on sculk or a vein and walks to a
--    neighbour; on sculk it can grow a sensor / shrieker on top (SculkBlock.attemptUseCharge: growthSpawnCost 10, decay 1 and 5,
--    nothing within 4 blocks of the catalyst; 1 in 11 growths is a shrieker that can summon), and it converts replaceable blocks next to
--    it into sculk, with veins on the free faces. Approximation: the converting rule is simplified (no multiface spreader, a
--    cursor converts one neighbouring block per step for 1 charge).
--  * Shrieker (SculkShriekerBlock): a player stepping on it, or a sensor clicking within 8 blocks because of a player, makes it
--    shriek for 90 ticks and gives Darkness to every player within 40 blocks. A shrieker that can summon (made by the spreader, not
--    by the player) also raises that player's warning level (+1 at most every 200 ticks, -1 per 12000 ticks); at 4 it summons a
--    warden within 20 blocks and the level resets.
--  * Vein: the 63 face sets as data values of 4 blocks (MultifaceBlock, lib/multiface.lua); the spreader adds a face to the vein already in the air cell.
-- Not yet: the sounds and particles, the shrieker's waterlogging and its vibration range of 8 for non-sensor events, growing
-- sculk at world generation.
local art = require("art.blocks")
local D = require("lib.blockdef")
local V = require("lib.vibrations")
local Levels = require("lib.levels")
local BD = require("lib.block_data")

local CAT, CAT_BLOOM = "backport:sculk_catalyst", "backport:sculk_catalyst_bloom"
local SHRIEK = {[0] = "backport:sculk_shrieker", "backport:sculk_shrieker_can_summon", "backport:sculk_shrieker_shrieking",
                "backport:sculk_shrieker_can_summon_shrieking"}
local VEIN, SCULK, SENSOR = "backport:sculk_vein", "backport:sculk", "backport:sculk_sensor"
local def = {
  id = "sculk_growth", update = "wild", java = "1.19", title = "Sculk growth", default = true,
  needs = {"sculk", "sculk_sensor", "darkness"}, textures = {}, blocks = {}, models = {},
}
local function tex(k, rgb, how) def.textures[#def.textures + 1] = D.tex("backport:" .. k, art[how or "tiles"](rgb)) end
tex("sculk_catalyst_top", 0x0f2b33); tex("sculk_catalyst_side", 0x12333b, "polished"); tex("sculk_catalyst_bottom", 0x0b1e24)
tex("sculk_catalyst_top_bloom", 0x2e8fa0, "chiseled"); tex("sculk_catalyst_side_bloom", 0x2a8090, "polished")
tex("sculk_shrieker_top", 0xd8d2bd, "polished"); tex("sculk_shrieker_side", 0xc9c2a8, "polished"); tex("sculk_shrieker_bottom", 0x0b1e24)
tex("sculk_shrieker_inner_top", 0x0d2a30); tex("sculk_shrieker_can_summon_inner_top", 0x2e8fa0, "chiseled")
tex("sculk_vein", 0x1a5560, "chiseled")

local function face_tex(top, side, bottom) return {up = top, down = bottom, side = side} end
-- catalyst
for _, bloom in ipairs({false, true}) do
  local key = bloom and CAT_BLOOM or CAT
  local suffix = bloom and "_bloom" or ""
  local b = D.block(key, "Sculk Catalyst", {hardness = 3000, resistance = 3000, tool = false, material = 3, sound = 6, light = 6,
    texture = face_tex("backport:sculk_catalyst_top" .. suffix, "backport:sculk_catalyst_side" .. suffix, "backport:sculk_catalyst_bottom"),
    tab = "minecraft:decorations"})
  b.random_tick = true
  if bloom then b.no_item = true; b.drop = CAT end
  D.silk_only(b, CAT)   -- Java sculk_catalyst loot: only with Silk Touch
  def.blocks[#def.blocks + 1] = b
end

-- shrieker: template_sculk_shrieker.json (bottom slab 8 high + a smaller top slab), collision 8 high
local function shrieker_model(can_summon)
  return ([[{"textures": {"bottom": "backport:sculk_shrieker_bottom", "side": "backport:sculk_shrieker_side",
    "top": "backport:sculk_shrieker_top", "inner_top": "%s", "particle": "backport:sculk_shrieker_bottom"},
  "elements": [
   {"from": [0, 0, 0], "to": [16, 8, 16], "faces": {
     "north": {"uv": [0, 8, 16, 16], "texture": "#side", "cullface": "north"}, "east": {"uv": [0, 8, 16, 16], "texture": "#side", "cullface": "east"},
     "south": {"uv": [0, 8, 16, 16], "texture": "#side", "cullface": "south"}, "west": {"uv": [0, 8, 16, 16], "texture": "#side", "cullface": "west"},
     "up": {"uv": [0, 0, 16, 16], "texture": "#inner_top"}, "down": {"uv": [0, 0, 16, 16], "texture": "#bottom", "cullface": "down"}}},
   {"from": [1, 8, 1], "to": [15, 15, 15], "faces": {
     "north": {"uv": [1, 1, 15, 8], "texture": "#side"}, "east": {"uv": [1, 1, 15, 8], "texture": "#side"},
     "south": {"uv": [1, 1, 15, 8], "texture": "#side"}, "west": {"uv": [1, 1, 15, 8], "texture": "#side"},
     "up": {"uv": [1, 1, 15, 15], "texture": "#top"}}},
   {"from": [1, 14.98, 1], "to": [15, 14.98, 15], "faces": {"down": {"uv": [1, 1, 15, 15], "texture": "#top"}}},
   {"from": [1, 8, 14.98], "to": [15, 15, 14.98], "faces": {"north": {"uv": [1, 1, 15, 8], "texture": "#side"}}},
   {"from": [1, 8, 1.02], "to": [15, 15, 1.02], "faces": {"south": {"uv": [1, 1, 15, 8], "texture": "#side"}}},
   {"from": [14.98, 8, 1], "to": [14.98, 15, 15], "faces": {"west": {"uv": [1, 1, 15, 8], "texture": "#side"}}},
   {"from": [1.02, 8, 1], "to": [1.02, 15, 15], "faces": {"east": {"uv": [1, 1, 15, 8], "texture": "#side"}}}]}]]):format(
    can_summon and "backport:sculk_shrieker_can_summon_inner_top" or "backport:sculk_shrieker_inner_top")
end
local SHRIEK_KIND = {}   -- block key -> {can_summon, shrieking}
for n = 0, 3 do
  local key, can, shr = SHRIEK[n], n % 2 == 1, n >= 2
  local b = D.block(key, "Sculk Shrieker", {hardness = 3000, resistance = 3000, tool = false, material = 3, sound = 6,
    texture = "backport:sculk_shrieker_side", tab = "minecraft:decorations"})
  b.boxes = {{0, 0, 0, 16, 8, 16}}
  b.random_tick = true
  if n > 0 then b.no_item = true; b.drop = SHRIEK[0] end
  D.silk_only(b, SHRIEK[0])   -- Java sculk_shrieker loot: only with Silk Touch
  def.blocks[#def.blocks + 1] = b
  def.models[#def.models + 1] = {block = key, layer = "cutout", json = shrieker_model(can), item = "cube"}
  SHRIEK_KIND[key] = {can_summon = can, shrieking = shr}
end
def.SHRIEK, def.SHRIEK_KIND = SHRIEK, SHRIEK_KIND

-- vein: MultifaceBlock. One block per set of faces (6 bits D U N S W E = 1 2 4 8 16 32, 63 blocks): a plane (Java's block/sculk_vein.json,
-- 0.1 inside the cell) for each face and a 1/16 thin box for each, so a vein can sit on several faces of one cell.
local VEIN_BIT = {D = 1, U = 2, N = 4, S = 8, W = 16, E = 32}
local VEIN_BOX = {{0, 0, 0, 16, 1, 16}, {0, 15, 0, 16, 16, 16}, {0, 0, 0, 16, 16, 1}, {0, 0, 15, 16, 16, 16}, {0, 0, 0, 1, 16, 16}, {15, 0, 0, 16, 16, 16}}
local VEIN_PLANE = {   -- D U N S W E: from / to of the plane inside the cell and the two faces it shows
  {{0, 0.1, 0}, {16, 0.1, 16}, "down", "up"}, {{0, 15.9, 0}, {16, 15.9, 16}, "up", "down"},
  {{0, 0, 0.1}, {16, 16, 0.1}, "north", "south"}, {{0, 0, 15.9}, {16, 16, 15.9}, "south", "north"},
  {{0.1, 0, 0}, {0.1, 16, 16}, "west", "east"}, {{15.9, 0, 0}, {15.9, 16, 16}, "east", "west"},
}
local MF = require("lib.multiface")
local VEIN_GROUP = {}   -- block key -> group: 4 blocks x 16 data values hold the 63 face sets (block ids above 1024 are item aliases in 1.95)
local function vein_key(mask) return MF.place(VEIN, mask) end   -- -> key, data
local function vein_mask(st) return MF.mask_of(VEIN_GROUP, st) end
local function vein_json(mask)
  local els = {}
  for i = 1, 6 do
    if mask & (1 << (i - 1)) ~= 0 then
      local p = VEIN_PLANE[i]
      els[#els + 1] = ([[{"from": [%s, %s, %s], "to": [%s, %s, %s], "faces": {"%s": {"uv": [16, 0, 0, 16], "texture": "#sculk_vein"},
        "%s": {"uv": [0, 0, 16, 16], "texture": "#sculk_vein"}}}]]):format(p[1][1], p[1][2], p[1][3], p[2][1], p[2][2], p[2][3], p[3], p[4])
    end
  end
  return '{"textures": {"particle": "backport:sculk_vein", "sculk_vein": "backport:sculk_vein"}, "elements": [' .. table.concat(els, ",") .. "]}"
end
for g = 0, MF.GROUPS - 1 do
  local key = MF.group_key(VEIN, g)
  local b = D.block(key, "Sculk Vein", {hardness = 200, resistance = 200, tool = false, material = 3, sound = 6, texture = "backport:sculk_vein",
    tab = "minecraft:decorations"})
  b.variants, b.variant_boxes = {}, {}
  for v = 0, 15 do
    local mask = g * 16 + v
    b.variants[v + 1] = v == 0 and {} or {name = "Sculk Vein"}
    b.variant_boxes[v + 1] = MF.boxes(mask)
    def.models[#def.models + 1] = {block = key, layer = "cutout", variant = v, json = vein_json(mask ~= 0 and mask or 1)}
  end
  b.no_collision = true
  b.no_item = true; b.no_drop = true; b.drop = SENSOR   -- (the drop is ignored: Java veins drop nothing)
  def.blocks[#def.blocks + 1] = b
  VEIN_GROUP[key] = g
end
def.VEIN, def.VEIN_BIT, def.VEIN_GROUP, def.vein_key, def.vein_mask = VEIN, VEIN_BIT, VEIN_GROUP, vein_key, vein_mask

-- ---------------------------------------------------------------------------------- pure rules (host-tested)
def.MAX_CURSORS = 32
def.GROWTH_SPAWN_COST, def.DECAY_RATE, def.ADDITIONAL_DECAY, def.NO_GROWTH_RADIUS = 10, 1, 5, 4
def.WARN_COOLDOWN, def.WARN_DECAY, def.MAX_WARNING, def.SHRIEK_TICKS = 200, 12000, 4, 90
-- SculkBlock.attemptUseCharge on a sculk cell: returns the charge left and what grew (nil, "sensor" or "shrieker"). rng(n) = 0..n-1.
function def.use_charge(charge, near_catalyst, can_place_growth, rng, decay_penalty)
  if charge == 0 or rng(def.DECAY_RATE) ~= 0 then return charge, nil end
  if not near_catalyst and can_place_growth then
    local grew
    if rng(def.GROWTH_SPAWN_COST) < charge then grew = rng(11) == 0 and "shrieker" or "sensor" end   -- getRandomGrowthState: 1 in 11 a shrieker
    return math.max(0, charge - def.GROWTH_SPAWN_COST), grew
  end
  if rng(def.ADDITIONAL_DECAY) ~= 0 then return charge, nil end
  return charge - (near_catalyst and 1 or (decay_penalty or 1)), nil
end
-- WardenSpawnTracker: the warning level of one player
function def.new_tracker() return {level = 0, cooldown = 0, since = 0} end
function def.tracker_tick(t)
  if t.cooldown > 0 then t.cooldown = t.cooldown - 1 end
  t.since = t.since + 1
  if t.since >= def.WARN_DECAY then t.since = 0; if t.level > 0 then t.level = t.level - 1 end end
end
function def.tracker_warn(t)   -- true when it raised the level
  if t.cooldown > 0 or t.level >= def.MAX_WARNING then return false end
  t.cooldown, t.since, t.level = def.WARN_COOLDOWN, 0, t.level + 1
  return true
end
-- the experience a dying mob gives (LivingEntity.getBaseExperienceReward): monsters 5, animals 1-3, the rest by kind
local XP = {zombie = 5, skeleton = 5, creeper = 5, spider = 5, cave_spider = 5, enderman = 5, slime = 4, witch = 5, blaze = 10, ghast = 5,
  zombie_pigman = 5, pig_zombie = 5, magma_cube = 4, silverfish = 5, guardian = 10, villager = 0, iron_golem = 0, bat = 0, squid = 1,
  pig = 1, cow = 1, sheep = 1, chicken = 1, horse = 1, wolf = 1, ocelot = 1, rabbit = 1, mooshroom = 1, bee = 1, goat = 1}
function def.xp_for(key, rng)
  local name = tostring(key or ""):match("([^:]+)$")
  local v = XP[name]
  if v == nil then return 1 end
  if v == 1 then return 1 + rng(3) end   -- animals: 1-3
  return v
end
def.XP = XP

-- ---------------------------------------------------------------------------------- behaviour
local STEP6 = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
-- stock block ids a catalyst's spreader may turn into sculk (the sculk_replaceable tag, 1.95 ids): stone, grass, dirt, cobblestone, sand,
-- gravel, sandstone, mycelium, netherrack, end stone, clay, ores, ...
local REPLACEABLE = {}
for _, id in ipairs({1, 2, 3, 4, 12, 13, 14, 15, 16, 21, 24, 56, 73, 82, 87, 110, 121, 129}) do REPLACEABLE[id] = true end
def.REPLACEABLE = REPLACEABLE

function def.behaviour(ctx)
  local spreaders = {}     -- catalyst "x,y,z" -> {level, x, y, z, cursors, bloom_until}
  local shriekers = {}     -- "x,y,z" -> {level, x, y, z, until}
  local trackers = {}      -- player name -> tracker
  local tick = 0
  local function rng(n) return math.random(0, n - 1) end
  local function k3(x, y, z) return x .. "," .. y .. "," .. z end
  local function kind_at(level, x, y, z)
    if y < 0 or y > 255 then return nil end
    return lce.block_state(level, x, y, z)
  end
  local function is_air(level, x, y, z)
    if y < 0 or y > 255 then return false end
    local enc = lce.get_block(level, x, y, z)
    return enc ~= nil and enc >= 0 and (enc & 0xfff) == 0
  end
  local function stock_id(level, x, y, z)
    if y < 0 or y > 255 then return nil end
    local enc = lce.get_block(level, x, y, z)
    return enc ~= nil and enc >= 0 and (enc & 0xfff) or nil
  end

  -- ---- shriekers
  local function find_player(name) return name and lce.player.find and lce.player.find(name) or name end
  local function darkness_around(x, y, z)
    for _, p in ipairs(lce.player.list() or {}) do
      local st = lce.player.state(p)
      if st and st.alive ~= false and (st.x - x) ^ 2 + (st.y - y) ^ 2 + (st.z - z) ^ 2 <= 40 * 40 then
        pcall(lce.player.add_effect, p, "backport:darkness", 13, 0)   -- 260 ticks
      end
    end
  end
  local function summon_warden(level, x, y, z)
    for _ = 1, 20 do   -- SpawnUtil.trySpawnMob(WARDEN, TRIGGERED, 20 attempts, 5 horizontal, 6 vertical, ON_TOP_OF_COLLIDER): free spot, ground below
      local px, pz = x + rng(11) - 5, z + rng(11) - 5
      for dy = 6, -6, -1 do
        local py = y + dy
        if is_air(level, px, py, pz) and is_air(level, px, py + 1, pz) and is_air(level, px, py + 2, pz) and not is_air(level, px, py - 1, pz) then
          return lce.spawn_entity(level, "backport:warden", px, py, pz) == 0
        end
      end
    end
    return false
  end
  local function shriek(level, x, y, z, can_summon, player_name)
    local st = kind_at(level, x, y, z)
    local kind = st and SHRIEK_KIND[st.key]
    if not kind or kind.shrieking then return false end
    local tracker = player_name and trackers[player_name]
    if not tracker and player_name then
      tracker = lce.store.get("warden_tracker:" .. player_name) or def.new_tracker()   -- warning levels persist per player
      trackers[player_name] = tracker
    end
    if kind.can_summon and tracker then def.tracker_warn(tracker) end
    lce.set_block(level, x, y, z, SHRIEK[(kind.can_summon and 1 or 0) + 2], 0)
    shriekers[k3(x, y, z)] = {level = level, x = x, y = y, z = z, at = tick + def.SHRIEK_TICKS}
    darkness_around(x + 0.5, y + 0.5, z + 0.5)
    if kind.can_summon and tracker and tracker.level >= def.MAX_WARNING then
      if summon_warden(level, x, y, z) then tracker.level, tracker.cooldown, tracker.since = 0, 0, 0 end
    end
    return true
  end
  def.shriek = shriek
  V.on_click(function(level, x, y, z, src)   -- a sensor clicked: shriekers within 8 blocks hear it when a player caused it
    if not ctx.live() or not src then return end
    for key, s in pairs(def.known or {}) do
      if s.level == level and (s.x - x) ^ 2 + (s.y - y) ^ 2 + (s.z - z) ^ 2 <= 64 then shriek(level, s.x, s.y, s.z, nil, src) end
    end
  end)
  def.known = {}
  ctx.on("BlockStepOn", function(e)
    if not ctx.live() then return end
    local st = kind_at(e.level, e.x, e.y, e.z)
    if not (st and SHRIEK_KIND[st.key]) then return end
    local p = e.player and lce.player.state(e.player)
    if p and p.name and p.gamemode ~= 3 then shriek(e.level, e.x, e.y, e.z, nil, p.name) end   -- ServerPlayer only
  end)

  -- ---- catalysts and the spreader
  local function bloom(level, x, y, z, on)
    lce.set_block(level, x, y, z, on and CAT_BLOOM or CAT, 0)
  end
  local function add_cursors(s, x, y, z, charge)
    while charge > 0 and #s.cursors < def.MAX_CURSORS do
      local c = math.min(charge, 1000)
      s.cursors[#s.cursors + 1] = {x = x, y = y, z = z, charge = c, delay = 1}
      charge = charge - c
    end
  end
  def.add_cursors = add_cursors
  local function learn(level, x, y, z)
    local key = k3(x, y, z)
    local st = kind_at(level, x, y, z)
    if st and (st.key == CAT or st.key == CAT_BLOOM) then
      if not spreaders[key] then
        local saved = BD.get(Levels.touch(level), x, y, z, "cursors")   -- cursors still walking when the world was saved
        spreaders[key] = {level = level, x = x, y = y, z = z, cursors = saved or {}}
        if saved then BD.set(Levels.touch(level), x, y, z, "cursors", nil) end
      end
    elseif st and SHRIEK_KIND[st.key] then
      def.known[key] = {level = level, x = x, y = y, z = z}
    end
  end
  local function save_all()
    for name, t in pairs(trackers) do lce.store.set("warden_tracker:" .. name, t) end
    for _, s in pairs(spreaders) do
      if #s.cursors > 0 then BD.set(Levels.touch(s.level), s.x, s.y, s.z, "cursors", s.cursors) end
    end
  end
  ctx.on("WorldUnload", function() if ctx.live() then save_all(); spreaders, trackers = {}, {} end end)
  ctx.on("BlockPlace", function(e) if ctx.live() then learn(e.level, e.x, e.y, e.z) end end)
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    learn(e.level, e.x, e.y, e.z)
    local st = kind_at(e.level, e.x, e.y, e.z)
    if st and st.key == CAT_BLOOM and not (spreaders[k3(e.x, e.y, e.z)] or {}).bloom_until then bloom(e.level, e.x, e.y, e.z, false) end
    if st and SHRIEK_KIND[st.key] and SHRIEK_KIND[st.key].shrieking and not shriekers[k3(e.x, e.y, e.z)] then   -- saved mid-shriek
      lce.set_block(e.level, e.x, e.y, e.z, SHRIEK[SHRIEK_KIND[st.key].can_summon and 1 or 0], 0)
    end
  end)
  ctx.on("BlockBroken", function(e)
    if not ctx.live() then return end
    local key = k3(e.x, e.y, e.z)
    spreaders[key] = nil; def.known[key] = nil; shriekers[key] = nil
  end)
  ctx.on("EntityDeath", function(e)   -- SculkCatalystBlockEntity: a mob died within 8 blocks
    if not ctx.live() or not e.level then return end
    local ex, ey, ez = e.x or 0, e.y or 0, e.z or 0
    local key
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(ex, ey, ez, 1, 4) or {}) do if n.entity == e.entity then key = n.key end end
    end
    local xp = def.xp_for(key, rng)
    if xp <= 0 then return end
    for ck, s in pairs(spreaders) do
      if s.level == e.level and (s.x - ex) ^ 2 + (s.y - ey) ^ 2 + (s.z - ez) ^ 2 <= 64 then
        local st = kind_at(s.level, s.x, s.y, s.z)
        if st and (st.key == CAT or st.key == CAT_BLOOM) then
          add_cursors(s, s.x, s.y + 1, s.z, xp)
          s.bloom_until = tick + 8
          bloom(s.level, s.x, s.y, s.z, true)
        else spreaders[ck] = nil end
      end
    end
  end)

  -- one cursor step (SculkSpreader.ChargeCursor.update, simplified): grow / decay on sculk, convert a neighbour, move
  local function cursor_step(s, c)
    if c.delay > 0 then c.delay = c.delay - 1; return true end
    local level = s.level
    local here = kind_at(level, c.x, c.y, c.z)
    if here and here.key == SCULK then
      local near = (c.x - s.x) ^ 2 + (c.y - s.y) ^ 2 + (c.z - s.z) ^ 2 < def.NO_GROWTH_RADIUS ^ 2
      local can_grow = is_air(level, c.x, c.y + 1, c.z)
      local charge, grew = def.use_charge(c.charge, near, can_grow, rng, 1 + math.floor(math.sqrt((c.x - s.x) ^ 2 + (c.y - s.y) ^ 2 + (c.z - s.z) ^ 2) / 4))
      c.charge = charge
      if grew == "sensor" then lce.set_block(level, c.x, c.y + 1, c.z, SENSOR, 0); V.register(level, c.x, c.y + 1, c.z)
      elseif grew == "shrieker" then lce.set_block(level, c.x, c.y + 1, c.z, SHRIEK[1], 0); def.known[k3(c.x, c.y + 1, c.z)] = {level = level, x = c.x, y = c.y + 1, z = c.z} end
    end
    if c.charge <= 0 then return false end
    -- convert a replaceable neighbour into sculk (1 charge), put a vein on a free face of sculk
    local order = {}
    for i = 1, 6 do order[#order + 1] = i end
    for i = 6, 2, -1 do local j = rng(i) + 1; order[i], order[j] = order[j], order[i] end
    local moved = false
    for _, i in ipairs(order) do
      local d = STEP6[i]
      local nx, ny, nz = c.x + d[1], c.y + d[2], c.z + d[3]
      local id = stock_id(level, nx, ny, nz)
      local nst = kind_at(level, nx, ny, nz)
      if nst and (nst.key == SCULK or vein_mask(nst)) then
        if not moved and rng(2) == 0 then c.x, c.y, c.z = nx, ny, nz; moved = true end
      elseif id and REPLACEABLE[id] and c.charge > 0 then
        lce.set_block(level, nx, ny, nz, SCULK, 0)
        c.charge = c.charge - 1
        if not moved then c.x, c.y, c.z = nx, ny, nz; moved = true end
      elseif id == 0 and here and here.key == SCULK and rng(4) == 0 then
        -- a vein on the face of this sculk block that touches the air cell: the vein sits in the air cell, on its side next to the block
        local face = ({[1] = 2, [2] = 1, [3] = 4, [4] = 3, [5] = 6, [6] = 5})[i]   -- D U N S W E index of the air cell's face toward the block
        local cur = kind_at(level, nx, ny, nz)
        local vk, vd = vein_key((vein_mask(cur) or 0) | (1 << (face - 1)))
        lce.set_block(level, nx, ny, nz, vk, vd)
      end
    end
    c.delay = 1
    return c.charge > 0
  end
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    tick = tick + 1
    if tick % 1200 == 0 then save_all() end
    for _, t in pairs(trackers) do def.tracker_tick(t) end
    local reach = {}
    local function alive(level)
      local a = reach[level]
      if a == nil then local ok, enc = pcall(lce.get_block, level, 0, 0, 0); a = ok and enc ~= nil and enc >= 0; reach[level] = a end
      return a
    end
    for key, sh in pairs(shriekers) do
      if sh.at <= tick and alive(sh.level) then
        local st = kind_at(sh.level, sh.x, sh.y, sh.z)
        if st and SHRIEK_KIND[st.key] then lce.set_block(sh.level, sh.x, sh.y, sh.z, SHRIEK[SHRIEK_KIND[st.key].can_summon and 1 or 0], 0) end
        shriekers[key] = nil
      end
    end
    for _, s in pairs(spreaders) do
      if alive(s.level) then
        if s.bloom_until and s.bloom_until <= tick then
          s.bloom_until = nil
          local st = kind_at(s.level, s.x, s.y, s.z)
          if st and st.key == CAT_BLOOM then bloom(s.level, s.x, s.y, s.z, false) end
        end
        local keep = {}
        for _, c in ipairs(s.cursors) do if cursor_step(s, c) then keep[#keep + 1] = c end end
        s.cursors = keep
      end
    end
  end)
end

return def
