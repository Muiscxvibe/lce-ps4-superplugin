-- Java 1.21 trial spawner, vault, trial key and ominous trial key (Java's TrialSpawner / VaultBlockEntity state machines and loot).
--  * Trial spawner: INACTIVE -> WAITING_FOR_PLAYERS -> ACTIVE (a survival player within 14 blocks) -> WAITING_FOR_REWARD_EJECTION (40
--    ticks, once every mob it made is dead) -> EJECTING_REWARD (one reward per detected player, 30 ticks apart: key 3, consumables 7)
--    -> COOLDOWN (36000 ticks) -> WAITING_FOR_PLAYERS. Mobs: total 6 (+2 per extra player), 3 at a time (+0.5 per extra player), one
--    every 20 ticks, in a 4 block range (trial_chamber/melee/zombie/normal.json). Ominous: total 12 etc. (ominous.json).
--  * Vault: ACTIVE while a player is within 4 blocks; a trial key (ominous key for an ominous vault) opens it once per player:
--    UNLOCKING 14 ticks, EJECTING one item per 20 ticks, then ACTIVE again. The loot is Java's chests/trial_chambers/reward tables.
--  * Per-block data (lib/block_data.lua): the spawner's state and deadlines in game ticks, the vault's rewarded players and its pending
--    loot, so both survive a reload; mobs a spawner made before the reload are forgotten (the spawner counts them dead).
-- Differences: a bare Java spawner has no mobs until its NBT says so, this one takes one of Java's 14 trial chamber types by its position
-- (def.TYPES, from the jar's trial_spawner configs: zombie, husk, spider, skeleton, stray, bogged, breeze, baby zombie, cave spider,
-- silverfish, slime, and the slow ranged variants); the ominous state is entered
-- by a player with the Trial Omen effect. Unavailable loot entries are skipped without rerolling (tipped arrows use plain arrows).
-- Vaults eject one item per roll and have no display item or particles. The vault faces the player (front picture).
local art = require("art.blocks")
local items = require("art.items")
local A = require("lib.art")
local D = require("lib.blockdef")
local F = require("lib.facing4")
local Levels = require("lib.levels")
local BD = require("lib.block_data")

local def = {
  id = "trial_chamber", update = "tricky_trials", java = "1.21", title = "Trial chamber", default = true,
  textures = {}, items = {}, blocks = {}, effects = {{key = "backport:trial_omen", name = "Trial Omen", color_rgb = 0x16a6a6, beneficial = false}},
}
local KEY, OKEY = "backport:trial_key", "backport:ominous_trial_key"
local function key_art(body, edge)
  local rows = {"................", "......xxxx......", ".....xbbbbx.....", ".....xb..bx.....", ".....xb..bx.....", ".....xbbbbx.....", "......xbbx......",
                "......xbbx......", "......xbbx......", "......xbbbbx....", "......xbbx......", "......xbbbbx....", "......xbbx......", "......xxxx......",
                "................", "................"}
  return A.paint(rows, {x = edge, b = body})
end
def.textures[#def.textures + 1] = {key = KEY, atlas = "items", art = key_art(0xd8b24cff, 0x6b4f12ff)}
def.textures[#def.textures + 1] = {key = OKEY, atlas = "items", art = key_art(0x36a8a8ff, 0x0d4040ff)}
def.items[#def.items + 1] = {key = KEY, name = "Trial Key", texture = KEY, creative_tab = "minecraft:materials"}
def.items[#def.items + 1] = {key = OKEY, name = "Ominous Trial Key", texture = OKEY, creative_tab = "minecraft:materials"}

-- ------------------------------------------------------------------------------------------------ blocks
local function tex(k, rgb, how) def.textures[#def.textures + 1] = D.tex("backport:" .. k, art[how or "tiles"](rgb)) end
local SP = {"inactive", "waiting_for_players", "active", "waiting_for_reward_ejection", "ejecting_reward", "cooldown"}
local SP_LIGHT = {inactive = 0, waiting_for_players = 4, active = 8, waiting_for_reward_ejection = 8, ejecting_reward = 8, cooldown = 0}
local SP_PICTURE = {inactive = "inactive", waiting_for_players = "inactive", active = "active", waiting_for_reward_ejection = "active",
                    ejecting_reward = "ejecting_reward", cooldown = "inactive"}
tex("trial_spawner_bottom", 0x2b3a3d)
for _, om in ipairs({"", "_ominous"}) do
  local tint = om == "" and 1 or 2
  tex("trial_spawner_side_inactive" .. om, tint == 1 and 0x3c4a4c or 0x2d4a52, "polished"); tex("trial_spawner_side_active" .. om, tint == 1 and 0x5a8890 or 0x3aa0a8, "polished")
  tex("trial_spawner_top_inactive" .. om, tint == 1 and 0x3c4a4c or 0x2d4a52); tex("trial_spawner_top_active" .. om, tint == 1 and 0x5a8890 or 0x3aa0a8, "chiseled")
  tex("trial_spawner_top_ejecting_reward" .. om, tint == 1 and 0xd8c060 or 0x60d8e0, "chiseled")
end
local function sp_key(state, ominous) return "backport:trial_spawner_" .. state .. (ominous and "_ominous" or "") end
local SPAWNER = {}   -- key -> {state, ominous}
for _, om in ipairs({false, true}) do
  for _, st in ipairs(SP) do
    local suffix = om and "_ominous" or ""
    local pic = SP_PICTURE[st]
    local side = "backport:trial_spawner_side_" .. (pic == "inactive" and "inactive" or "active") .. suffix
    local top = "backport:trial_spawner_top_" .. pic .. suffix
    local key = sp_key(st, om)
    local b = D.block(key, "Trial Spawner", {hardness = 50000, resistance = 50000, tier = 1, material = 0, sound = 5, light = SP_LIGHT[st],
      texture = {up = top, down = "backport:trial_spawner_bottom", side = side}, tab = "minecraft:decorations"})
    b.random_tick = true
    if not (st == "inactive" and not om) then b.no_item = true; b.drop = sp_key("inactive", false) end
    b.no_drop, b.no_silk_touch = true, true   -- Java: no loot table, so nothing drops, even with Silk Touch (the oracle checks it)
    def.blocks[#def.blocks + 1] = b
    SPAWNER[key] = {state = st, ominous = om}
  end
end
local VS = {"inactive", "active", "unlocking", "ejecting"}
for _, om in ipairs({"", "_ominous"}) do
  tex("vault_top" .. om, om == "" and 0x3a4044 or 0x2d4a52); tex("vault_bottom" .. om, 0x2b3033)
  tex("vault_side_off" .. om, om == "" and 0x424a4e or 0x34525a, "polished"); tex("vault_side_on" .. om, om == "" and 0x5a7a80 or 0x3aa0a8, "polished")
  tex("vault_front_off" .. om, om == "" and 0x424a4e or 0x34525a, "chiseled"); tex("vault_front_on" .. om, om == "" and 0x7aa0a8 or 0x4ad0d8, "chiseled")
  tex("vault_front_ejecting" .. om, om == "" and 0xe8d070 or 0x70e8f0, "chiseled"); tex("vault_top_ejecting" .. om, om == "" and 0xe8d070 or 0x70e8f0, "chiseled")
end
local function vault_key(state, ominous) return "backport:vault_" .. state .. (ominous and "_ominous" or "") end
local VAULT = {}
for _, om in ipairs({false, true}) do
  for _, st in ipairs(VS) do
    local o = om and "_ominous" or ""
    local on = st ~= "inactive"
    local front = "backport:vault_front_" .. (st == "ejecting" and "ejecting" or on and "on" or "off") .. o
    local key = vault_key(st, om)
    local b = D.block(key, "Vault", {hardness = 50000, resistance = 50000, tier = 1, material = 0, sound = 5, light = on and 12 or 6,   -- Java VaultState: inactive 6, active / unlocking / ejecting 12 (oracle)
      texture = {up = "backport:vault_top" .. (st == "ejecting" and "_ejecting" or "") .. o, down = "backport:vault_bottom" .. o, side = "backport:vault_side_" .. (on and "on" or "off") .. o,
                 north = front}, tab = "minecraft:decorations"})
    F.mark(b)   -- faces the player: data 0..3 = north, east, south, west, the model turned as Java's blockstate (lib/facing4.lua)
    b.drop_base = true -- facing is a placement state; Vault has one inactive item
    b.random_tick = true
    if not (st == "inactive" and not om) then b.no_item = true; b.drop = vault_key("inactive", false) end
    b.no_drop, b.no_silk_touch = true, true   -- Java: no loot table, so nothing drops, even with Silk Touch
    def.blocks[#def.blocks + 1] = b
    VAULT[key] = {state = st, ominous = om}
  end
end
def.SPAWNER, def.VAULT, def.sp_key, def.vault_key = SPAWNER, VAULT, sp_key, vault_key

-- ------------------------------------------------------------------------------------------------ Java's rules (host-tested)
-- chests/trial_chambers/reward*: weighted entries {item, weight}
local COMMON = {{"minecraft:arrow", 4}, {"minecraft:tipped_arrow", 4}, {"minecraft:emerald", 4}, {"minecraft:wind_charge", 3}, {"minecraft:iron_ingot", 3},
                {"backport:honey_bottle", 3}, {"minecraft:ominous_bottle", 2}, {"minecraft:wind_charge", 1}, {"minecraft:diamond", 1}}
local RARE = {{"minecraft:emerald", 3}, {"minecraft:shield", 3}, {"minecraft:bow", 3}, {"minecraft:crossbow", 2}, {"minecraft:iron_axe", 2},
              {"minecraft:iron_chestplate", 2}, {"minecraft:golden_carrot", 2}, {"minecraft:book", 4}, {"minecraft:diamond_chestplate", 1}, {"minecraft:diamond_axe", 1}}
local UNIQUE = {{"minecraft:golden_apple", 4}, {"backport:bolt_armor_trim_smithing_template", 3}, {"minecraft:guster_banner_pattern", 2},
                {"backport:music_disc_precipice", 2}, {"minecraft:trident", 1}}
local O_COMMON = {{"minecraft:emerald", 5}, {"minecraft:wind_charge", 4}, {"minecraft:tipped_arrow", 3}, {"minecraft:diamond", 2}, {"minecraft:ominous_bottle", 1}}
def.LOOT = {common = COMMON, rare = RARE, unique = UNIQUE, ominous_common = O_COMMON}
local function pick(list, rng)
  local total = 0
  for _, e in ipairs(list) do total = total + e[2] end
  local r = rng(total)
  for _, e in ipairs(list) do r = r - e[2]; if r < 0 then return e[1] end end
end
-- the vault's reward: one roll of rare (8) or common (2); 1-3 rolls of common; a 25% roll of unique (ominous: rare/common/unique 75%)
function def.vault_loot(ominous, rng)
  local out = {}
  local function add(k)
    -- The bottle amplifier is zero-based in Java, while Backport registers a separate item for each level I..V.
    if k == "minecraft:ominous_bottle" then
      local level = ominous and (3 + rng(3)) or (1 + rng(2))
      k = "backport:ominous_bottle_" .. level
    end
    out[#out + 1] = k
  end
  if not ominous then
    add(pick(rng(10) < 8 and RARE or COMMON, rng))
    for _ = 1, 1 + rng(3) do add(pick(COMMON, rng)) end
    if rng(100) < 25 then add(pick(UNIQUE, rng)) end
  else
    add(pick(rng(10) < 8 and def.O_RARE or O_COMMON, rng))
    for _ = 1, 1 + rng(3) do add(pick(O_COMMON, rng)) end
    if rng(100) < 75 then add(pick(def.O_UNIQUE, rng)) end
  end
  return out
end
-- chests/trial_chambers/reward_ominous_rare / _unique, read from the 26.3 jar
def.O_RARE = {{"minecraft:emerald_block", 5}, {"minecraft:iron_block", 4}, {"minecraft:crossbow", 4}, {"minecraft:golden_apple", 3},
              {"minecraft:diamond_axe", 3}, {"minecraft:diamond_chestplate", 3}, {"minecraft:book", 6}, {"minecraft:diamond_block", 1}}
def.O_UNIQUE = {{"minecraft:enchanted_golden_apple", 3}, {"backport:flow_armor_trim_smithing_template", 3}, {"minecraft:flow_banner_pattern", 2},
                {"backport:music_disc_creator", 1}, {"backport:heavy_core", 1}}
-- loot_tables_to_eject: key 3, consumables 7
local CONSUMABLES = {{"minecraft:cooked_chicken", 3}, {"minecraft:bread", 3}, {"minecraft:baked_potato", 2}, {"minecraft:cooked_beef", 1}}
local O_CONSUMABLES = {{"minecraft:cooked_beef", 3}, {"minecraft:baked_potato", 3}, {"minecraft:golden_carrot", 2}, {"minecraft:cooked_chicken", 1}}
function def.spawner_reward(ominous, rng)
  if rng(10) < 3 then return ominous and OKEY or KEY end
  return pick(ominous and O_CONSUMABLES or CONSUMABLES, rng)
end
-- TrialSpawnerConfig defaults (Java: spawn_range 4, total 6, simultaneous 2, +2 / +1 per extra player, 40 ticks between spawns, 14 block player
-- range, 36000 ticks cooldown) and the trial chamber spawner types of data/minecraft/trial_spawner/trial_chamber/*/{normal,ominous}.json: the
-- numbers a type leaves out are the defaults. The ominous mobs also carry an equipment table in Java (not applied here). A chamber spawner
-- gets its type from the room; a bare spawner here takes one by its position.
def.TRIAL_OMEN_PER_LEVEL = 18000   -- TrialSpawnerStateData.TRIAL_OMEN_PER_BAD_OMEN_LEVEL
local BASE = {spawn_range = 4, total = 6, simultaneous = 2, total_per_player = 2, simultaneous_per_player = 1, ticks_between = 40, cooldown = 36000, player_range = 14}
def.TYPES = {
  {id = "breeze", normal = {total = 2, simultaneous = 1, total_per_player = 1, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {total = 4, total_per_player = 1, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:breeze", 1}}, ominous_mobs = {{"minecraft:breeze", 1}}},
  {id = "melee/husk", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:husk", 1}}, ominous_mobs = {{"minecraft:husk", 1}}},
  {id = "melee/spider", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {total = 12, simultaneous = 4, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:spider", 1}}, ominous_mobs = {{"minecraft:spider", 1}}},
  {id = "melee/zombie", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:zombie", 1}}, ominous_mobs = {{"minecraft:zombie", 1}}},
  {id = "ranged/poison_skeleton", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:bogged", 1}}, ominous_mobs = {{"minecraft:bogged", 1}}},
  {id = "ranged/skeleton", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:skeleton", 1}}, ominous_mobs = {{"minecraft:skeleton", 1}}},
  {id = "ranged/stray", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:stray", 1}}, ominous_mobs = {{"minecraft:stray", 1}}},
  {id = "slow_ranged/poison_skeleton", normal = {simultaneous = 4, simultaneous_per_player = 2, ticks_between = 160}, ominous = {simultaneous = 4, simultaneous_per_player = 2, ticks_between = 160},
   mobs = {{"minecraft:bogged", 1}}, ominous_mobs = {{"minecraft:bogged", 1}}},
  {id = "slow_ranged/skeleton", normal = {simultaneous = 4, simultaneous_per_player = 2, ticks_between = 160}, ominous = {simultaneous = 4, simultaneous_per_player = 2, ticks_between = 160},
   mobs = {{"minecraft:skeleton", 1}}, ominous_mobs = {{"minecraft:skeleton", 1}}},
  {id = "slow_ranged/stray", normal = {simultaneous = 4, simultaneous_per_player = 2, ticks_between = 160}, ominous = {simultaneous = 4, simultaneous_per_player = 2, ticks_between = 160},
   mobs = {{"minecraft:stray", 1}}, ominous_mobs = {{"minecraft:stray", 1}}},
  {id = "small_melee/baby_zombie", normal = {simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:zombie", 1, baby = true}}, ominous_mobs = {{"minecraft:zombie", 1, baby = true}}},
  {id = "small_melee/cave_spider", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {total = 12, simultaneous = 4, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:cave_spider", 1}}, ominous_mobs = {{"minecraft:cave_spider", 1}}},
  {id = "small_melee/silverfish", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {total = 12, simultaneous = 4, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:silverfish", 1}}, ominous_mobs = {{"minecraft:silverfish", 1}}},
  {id = "small_melee/slime", normal = {simultaneous = 3, simultaneous_per_player = 0.5, ticks_between = 20}, ominous = {total = 12, simultaneous = 4, simultaneous_per_player = 0.5, ticks_between = 20},
   mobs = {{"minecraft:slime", 3, size = 1}, {"minecraft:slime", 1, size = 2}}, ominous_mobs = {{"minecraft:slime", 3, size = 1}, {"minecraft:slime", 1, size = 2}}},
}
function def.config(t, ominous)
  local out = {}
  for k, v in pairs(BASE) do out[k] = v end
  for k, v in pairs(t[ominous and "ominous" or "normal"]) do out[k] = v end
  return out
end
-- Ominous spawners equip what they spawn (the ominous configs' "equipment" tables: equipment/trial_chamber_melee / _ranged, slot_drop_chances 0):
-- the armour set of equipment/trial_chamber (chainmail 4 : iron 2 : diamond 1, each of helmet and chestplate with 50 %, Protection, Fire Protection and
-- Projectile Protection IV; the copper trims do not exist in 1.95) and one weapon of the kind. Items are 1.95 numeric ids (1.8 ids), enchantments
-- their ids (0 protection, 1 fire protection, 4 projectile protection, 16 sharpness, 19 knockback, 48 power, 49 punch).
def.EQUIP_OF = {["melee/husk"] = "melee", ["melee/zombie"] = "melee", ["ranged/poison_skeleton"] = "ranged", ["ranged/skeleton"] = "ranged",
  ["ranged/stray"] = "ranged", ["slow_ranged/poison_skeleton"] = "ranged", ["slow_ranged/skeleton"] = "ranged", ["slow_ranged/stray"] = "ranged",
  ["small_melee/baby_zombie"] = "melee"}
def.ARMOUR = {{w = 4, helmet = 302, chest = 303}, {w = 2, helmet = 306, chest = 307}, {w = 1, helmet = 310, chest = 311}}
def.ARMOUR_ENCH = "ench:[{id:0s,lvl:4s},{id:1s,lvl:4s},{id:4s,lvl:4s}]"
def.WEAPONS = {
  melee = {{w = 4, id = 267}, {w = 1, id = 267, ench = "{id:16s,lvl:1s}"}, {w = 1, id = 267, ench = "{id:19s,lvl:1s}"}, {w = 1, id = 276}},
  ranged = {{w = 2, id = 261}, {w = 1, id = 261, ench = "{id:48s,lvl:1s}"}, {w = 1, id = 261, ench = "{id:49s,lvl:1s}"}},
}
local function weighted(list, rnd)
  local sum = 0
  for _, e in ipairs(list) do sum = sum + e.w end
  local roll = rnd(sum)
  for _, e in ipairs(list) do roll = roll - e.w; if roll < 0 then return e end end
  return list[1]
end
-- SNBT to merge into the mob, or nil: kind = def.EQUIP_OF[type id]; slots 0 hand, 1 boots, 2 leggings, 3 chestplate, 4 helmet
function def.equipment_snbt(kind, rnd)
  if not kind then return nil end
  local function item(id, ench) return ("{id:%ds,Count:1b,Damage:0s,tag:{%s}}"):format(id, ench) end
  local armour = weighted(def.ARMOUR, rnd)
  local w = weighted(def.WEAPONS[kind], rnd)
  local hand = item(w.id, w.ench and ("ench:[" .. w.ench .. "]") or "")
  if not w.ench then hand = ("{id:%ds,Count:1b,Damage:0s}"):format(w.id) end
  local chest = rnd(2) == 0 and item(armour.chest, def.ARMOUR_ENCH) or "{}"
  local helmet = rnd(2) == 0 and item(armour.helmet, def.ARMOUR_ENCH) or "{}"
  return "{Equipment:[" .. hand .. ",{},{}," .. chest .. "," .. helmet .. "],DropChances:[0f,0f,0f,0f,0f]}"
end
function def.type_at(x, z) return def.TYPES[((x * 31 + z * 17) % #def.TYPES) + 1] end
-- a weighted mob of the type: returns {key, weight, baby, size}
function def.pick_mob(t, ominous, rnd)
  local list = ominous and t.ominous_mobs or t.mobs
  local sum = 0
  for _, m in ipairs(list) do sum = sum + m[2] end
  local roll = rnd(sum)
  for _, m in ipairs(list) do roll = roll - m[2]; if roll < 0 then return m end end
  return list[1]
end
function def.mob_limits(cfg, players)
  local extra = math.max(0, players - 1)
  return math.floor(cfg.total + extra * cfg.total_per_player), math.floor(cfg.simultaneous + extra * cfg.simultaneous_per_player)
end
-- the state machine of one spawner: s = {state, spawned, alive, next_spawn, ejections_left, eject_at, cooldown_end}; env gives
-- now, players (count within range), cfg. Returns the new state and what to do ("spawn" / "eject" / nil).
function def.spawner_step(s, now, players, cfg)
  local total, sim = def.mob_limits(cfg, math.max(players, s.detected or 0))
  if s.state == "inactive" then return "waiting_for_players" end
  if s.state == "waiting_for_players" then
    if players > 0 then s.detected = players; return "active" end
    return s.state
  end
  if s.state == "active" then
    if players > (s.detected or 0) then s.detected = players; total, sim = def.mob_limits(cfg, s.detected) end
    if s.spawned >= total and s.alive <= 0 then
      s.eject_at, s.ejections_left = now + 40, s.detected or 1
      s.cooldown_end = now + cfg.cooldown
      return "waiting_for_reward_ejection"
    end
    if s.spawned < total and s.alive < sim and now >= (s.next_spawn or 0) then
      s.next_spawn = now + cfg.ticks_between
      return "active", "spawn"
    end
    return "active"
  end
  if s.state == "waiting_for_reward_ejection" then
    if now >= s.eject_at then return "ejecting_reward" end
    return s.state
  end
  if s.state == "ejecting_reward" then
    if s.ejections_left <= 0 then return now >= s.eject_at and "cooldown" or s.state end
    if now >= s.eject_at then s.ejections_left = s.ejections_left - 1; s.eject_at = now + 30; return "ejecting_reward", "eject" end
    return s.state
  end
  if s.state == "cooldown" then
    if now >= (s.cooldown_end or 0) then s.spawned, s.alive, s.detected = 0, 0, 0; return "waiting_for_players" end
    return s.state
  end
  return s.state
end
-- the vault: UNLOCKING 14 ticks, then one item every 20 ticks, then 20 more; returns what happens at tick t since the key went in
function def.vault_step(t, n_items)
  if t < 14 then return "unlocking" end
  local k = t - 14
  if k < n_items * 20 and k % 20 == 0 then return "ejecting", math.floor(k / 20) + 1 end
  if k < n_items * 20 + 20 then return "ejecting" end
  return "active"
end

-- ------------------------------------------------------------------------------------------------ behaviour
function def.behaviour(ctx)
  local spawners, vaults = {}, {}   -- "dim:x,y,z" -> runtime
  local mob_deaths = {}
  local function rng(n) return math.random(0, n - 1) end
  local function pk(dim, x, y, z) return dim .. ":" .. x .. "," .. y .. "," .. z end
  local function now_ticks() local ok, st = pcall(lce.world.state); return ok and st and st.game_time or 0 end
  local function dim_of(level) return Levels.touch(level) end
  local function learn(level, x, y, z)
    local st = lce.block_state(level, x, y, z)
    if not st then return end
    local dim = dim_of(level)
    if SPAWNER[st.key] then
      local k = pk(dim, x, y, z)
      if not spawners[k] then
        local saved = BD.entry(dim, x, y, z) or {}
        spawners[k] = {level = level, dim = dim, x = x, y = y, z = z,
          s = saved.sp or {state = SPAWNER[st.key].state, spawned = 0, alive = 0, detected = 0}, tracked = {}}
      end
    elseif VAULT[st.key] then
      local k = pk(dim, x, y, z)
      if not vaults[k] then
        local saved = BD.entry(dim, x, y, z) or {}
        local vault = saved.vault or {}
        vaults[k] = {level = level, dim = dim, x = x, y = y, z = z,
                     rewarded = vault.rewarded or saved.rewarded or {}, opening = vault.opening}
      end
    end
  end
  local function save(r, field, value) return BD.set(r.dim, r.x, r.y, r.z, field, value) end
  local function save_vault(r)
    -- A full store returns false. A single column over the encoded size limit raises a Lua error.
    local ok, saved = pcall(save, r, "vault", {rewarded = r.rewarded, opening = r.opening})
    return ok and saved
  end
  ctx.on("BlockPlace", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if st and VAULT[st.key] and F.data(st) == 0 then   -- Java: the vault faces the player (the opposite of the placing direction)
      local look = F.look(e)
      if look and F.opposite(look) ~= 0 then lce.set_block(e.level, e.x, e.y, e.z, st.key, F.opposite(look)) end
    end
    learn(e.level, e.x, e.y, e.z)
  end)
  ctx.on("BlockTick", function(e) if ctx.live() then learn(e.level, e.x, e.y, e.z) end end)
  local own_ids
  ctx.on("BlockBroken", function(e)
    if not ctx.live() then return end
    local dim = dim_of(e.level)
    local k = pk(dim, e.x, e.y, e.z)
    if not own_ids then
      own_ids = {}
      for _, tbl in ipairs({SPAWNER, VAULT}) do for key in pairs(tbl) do local id = lce.resolve_block(key); if id and id > 0 then own_ids[id] = true end end end
    end
    local mine = spawners[k] or vaults[k] or own_ids[e.block_id or e.block]   -- only a spawner's or vault's own data: other blocks (shelves, bookshelves) keep theirs for their drops
    spawners[k], vaults[k] = nil, nil
    if mine then BD.remove(dim, e.x, e.y, e.z) end
  end)
  ctx.on("WorldUnload", function() spawners, vaults, mob_deaths = {}, {}, {} end)
  local function players_near(level, x, y, z, range, survival_only)
    local n, names = 0, {}
    for _, p in ipairs(lce.player.list() or {}) do
      local st = lce.player.state(p)
      if st and st.alive ~= false and (not survival_only or (st.gamemode ~= 1 and st.gamemode ~= 3))
         and (st.x - x - 0.5) ^ 2 + (st.y - y - 0.5) ^ 2 + (st.z - z - 0.5) ^ 2 <= range * range then
        n = n + 1; names[#names + 1] = st.name
      end
    end
    return n, names
  end
  local function drop(level, x, y, z, key, count)
    local want = key
    if key == "minecraft:tipped_arrow" then want = "minecraft:arrow" end
    local id = lce.resolve_item and lce.resolve_item(want)
    if not id or id <= 0 then return true end -- disabled or missing item, keep this roll empty
    local status = lce.drop_item(level, x, math.min(y + 1, 255), z, want, count or 1)
    return status == 0 or status == nil
  end
  -- spawners
  local function set_state(r, state)
    local cur = lce.block_state(r.level, r.x, r.y, r.z)
    if not cur or not SPAWNER[cur.key] then return false end
    if r.s.state ~= state then
      r.s.state = state
      lce.set_block(r.level, r.x, r.y, r.z, sp_key(state, r.ominous or SPAWNER[cur.key].ominous), 0)
      save(r, "sp", r.s)
    end
    return true
  end
  local function spawn_mob(r)
    local t = def.type_at(r.x, r.z)
    local pick = def.pick_mob(t, r.ominous, rng)
    local kind = pick[1]:gsub("^minecraft:(breeze)$", "backport:%1"):gsub("^minecraft:(bogged)$", "backport:%1")
    for _ = 1, 12 do
      local px, pz = r.x + rng(9) - 4, r.z + rng(9) - 4
      local py = r.y + rng(3) - 1
      local enc = lce.get_block(r.level, px, py, pz)
      local below = lce.get_block(r.level, px, py - 1, pz)
      local above = lce.get_block(r.level, px, py + 1, pz)
      if enc and enc >= 0 and (enc & 0xfff) == 0 and above and (above & 0xfff) == 0 and below and below >= 0 and (below & 0xfff) ~= 0 then
        if lce.spawn_entity(r.level, kind, px, py, pz) == 0 then
          for _, n in ipairs(lce.world.nearby(px + 0.5, py + 0.5, pz + 0.5, 2, 4) or {}) do
            if n.key == kind and not mob_deaths[n.entity] then r.tracked[n.entity] = true; r.s.alive = r.s.alive + 1; break end
          end
          if pick.baby or pick.size then   -- IsBaby / Size of the spawn potential
            for _, n in ipairs(lce.world.nearby(px + 0.5, py + 0.5, pz + 0.5, 2, 4) or {}) do
              if n.key == kind and lce.nbt and lce.nbt.merge then pcall(lce.nbt.merge, n.entity, pick.baby and "{IsBaby:1b}" or ("{Size:" .. (pick.size or 1) .. "}")) break end
            end
          end
          if r.ominous then   -- the ominous configs' equipment tables
            local snbt = def.equipment_snbt(def.EQUIP_OF[t.id], rng)
            if snbt and lce.nbt and lce.nbt.merge then
              for _, n in ipairs(lce.world.nearby(px + 0.5, py + 0.5, pz + 0.5, 2, 4) or {}) do
                if n.key == kind then pcall(lce.nbt.merge, n.entity, snbt) break end
              end
            end
          end
          r.s.spawned = r.s.spawned + 1
          return true
        end
      end
    end
    return false
  end
  ctx.on("EntityDeath", function(e)
    if not ctx.live() then return end
    for _, r in pairs(spawners) do
      if r.tracked[e.entity] then r.tracked[e.entity] = nil; r.s.alive = math.max(0, r.s.alive - 1) end
    end
  end)
  local function tick_spawner(r)
    local cfg = def.config(def.type_at(r.x, r.z), r.ominous)
    local now = now_ticks()
    local players, names = players_near(r.level, r.x, r.y, r.z, cfg.player_range, true)
    if r.s.state == "waiting_for_players" or r.s.state == "active" or r.s.state == "inactive" then
      -- Trial Omen turns a spawner ominous when a player with the effect is near
      for _, nm in ipairs(names) do
        local ok, has = pcall(lce.player.has_effect, nm, "backport:trial_omen")
        if ok and not has then   -- Bad Omen -> Trial Omen (TrialSpawnerStateData.findPlayerWithOminousEffect): 18000 ticks per Bad Omen level
          -- (level = amplifier + 1), the Bad Omen is removed
          local ph = lce.player.find and lce.player.find(nm)
          local info = ph and lce.player.effect_info and lce.player.effect_info(ph, "backport:bad_omen")
          if info and lce.player.add_effect(ph, "backport:trial_omen", def.TRIAL_OMEN_PER_LEVEL * (info.amplifier + 1) / 20, 0) then
            lce.player.remove_effect(ph, "backport:bad_omen"); has = true
          end
        end
        if ok and has and not r.ominous then r.ominous = true; local c = lce.block_state(r.level, r.x, r.y, r.z); if c then lce.set_block(r.level, r.x, r.y, r.z, sp_key(r.s.state, true), 0) end end
      end
    end
    local was = r.s.state
    local nxt, action = def.spawner_step(r.s, now, players, cfg)
    if action == "spawn" then spawn_mob(r) end
    if action == "eject" then
      drop(r.level, r.x, r.y, r.z, def.spawner_reward(r.ominous, rng), 1)
    end
    if nxt ~= was then set_state(r, nxt) end
  end
  -- vaults
  local function vault_set(r, state, ominous)
    local cur = lce.block_state(r.level, r.x, r.y, r.z)
    if cur and VAULT[cur.key] and VAULT[cur.key].state ~= state then lce.set_block(r.level, r.x, r.y, r.z, vault_key(state, ominous), cur.data) end
  end
  local function vault_ominous(r) local c = lce.block_state(r.level, r.x, r.y, r.z); return c and VAULT[c.key] and VAULT[c.key].ominous end
  local function tick_vault(r, now)
    local cur = lce.block_state(r.level, r.x, r.y, r.z)
    local info = cur and VAULT[cur.key]
    if not info then return end
    local opening = r.opening
    if opening then
      -- The scan is every fifth tick. An exact 14 + 20*n comparison skips most openings.
      -- Resume at the first unpaid entry even after a long pause or world reload.
      if now < opening.due then return end
      local n = opening.dropped + 1
      if n > #opening.items then
        r.opening = nil
        if not save_vault(r) then r.opening = opening; return end
        vault_set(r, "active", info.ominous)
      else
        vault_set(r, "ejecting", info.ominous)
        local due = opening.due
        opening.dropped = n
        opening.due = now + (n == #opening.items and 40 or 20)
        if not save_vault(r) then
          opening.dropped, opening.due = n - 1, due
          return
        end
        if not drop(r.level, r.x, r.y, r.z, opening.items[n], 1) then
          opening.dropped, opening.due = n - 1, due
          save_vault(r)
        end
      end
      return
    elseif info.state == "unlocking" or info.state == "ejecting" then
      -- Older packages saved the block state but never wrote a pending item list.
      vault_set(r, "active", info.ominous)
      return
    end
    local near = players_near(r.level, r.x, r.y, r.z, info.state == "inactive" and 4.0 or 4.5, true)
    if near > 0 and info.state == "inactive" then vault_set(r, "active", info.ominous)
    elseif near == 0 and info.state == "active" then vault_set(r, "inactive", info.ominous) end
  end
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local cur = lce.block_state(e.level, e.x, e.y, e.z)
    local info = cur and VAULT[cur.key]
    if not info or info.state ~= "active" then return end
    learn(e.level, e.x, e.y, e.z)
    local r = vaults[pk(dim_of(e.level), e.x, e.y, e.z)]
    if not r or r.opening then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id ~= lce.resolve_item(info.ominous and OKEY or KEY) then return end
    if r.rewarded[ps.name] then return true end   -- a player gets one reward per vault (Java: the vault refuses, the key is kept)
    -- Reserve the entire queue and player record in one store operation before spending the key.
    r.rewarded[ps.name] = true
    r.opening = {due = now_ticks() + 14, items = def.vault_loot(info.ominous, rng), dropped = 0}
    if not save_vault(r) then
      r.rewarded[ps.name], r.opening = nil, nil
      return true
    end
    local status = lce.consume_held_item(e.player, 1)
    if status and status ~= 0 then
      r.rewarded[ps.name], r.opening = nil, nil
      save_vault(r)
      return true
    end
    vault_set(r, "unlocking", info.ominous)
    return true
  end)
  local ticks = 0
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    ticks = ticks + 1
    if ticks % 5 ~= 0 then return end
    local reach = {}
    local now = now_ticks()
    for _, r in pairs(spawners) do
      local a = reach[r.level]
      if a == nil then local ok, enc = pcall(lce.get_block, r.level, 0, 0, 0); a = ok and enc ~= nil and enc >= 0; reach[r.level] = a end
      if a then tick_spawner(r) end
    end
    for _, r in pairs(vaults) do
      local a = reach[r.level]
      if a == nil then local ok, enc = pcall(lce.get_block, r.level, 0, 0, 0); a = ok and enc ~= nil and enc >= 0; reach[r.level] = a end
      if a then tick_vault(r, now) end
    end
  end)
end

return def
