-- Oxidation and axe/honeycomb state changes must persist Java's weather clock
-- and the carried stack when they replace the copper golem entity.
local MOD = arg[1] or "mods/backport"
package.path = MOD .. "/scripts/?.lua;" .. package.path
local D = require("lib.entity_data")
local G = require("updates.copper_age.copper_golem")
local tags, held, entities, handlers = {}, {}, {}, {}
local time, next_id, gamemode, omit_spawn_handles, hide_spawn_handles, suppress_spawn_events, cancel_spawn = 0, 0, 0, false, false, false, false
local last_drop
local used, damaged, block_set_status, drop_status, dropped, random_calls, held_set_status = 0, 0, 0, 0, 0, 0, 0
local block = {key = "backport:copper_golem_statue", data = 0}
local block_under = 0
local fail_nbt_for, return_existing_handle
local nbt_values, merged_nbt, store_values, scheduled = {}, {}, {}, {}
local statue_item_ids = {}
for stage, prefix in ipairs({"", "exposed_", "weathered_", "oxidized_"}) do
  for _, wax in ipairs({"", "waxed_"}) do
    local key = "backport:" .. wax .. prefix .. "copper_golem_statue"
    statue_item_ids[key] = 1000 + stage * 10 + #wax
  end
end
entities.G = {key = "backport:copper_golem", x = 0.5, y = 64, z = 0.5, level = "L", alive = true}
held.G = {item = 7, aux = 2, count = 3}

lce = {
  resolve_item = function(k)
    if k == "backport:honeycomb" then return 100 end
    if k == "minecraft:wooden_axe" then return 271 end
    if k == "minecraft:pumpkin" then return 86 end
    if k == "minecraft:lit_pumpkin" then return 91 end
    if statue_item_ids[k] then return statue_item_ids[k] end
    return 0
  end,
  resolve_block = function(k) return statue_item_ids[k] or 900 end,
  store = {
    get = function(key) return store_values[key] end,
    set = function(key, value) store_values[key] = value; return true end,
  },
  schedule = function(_, fn) scheduled[#scheduled + 1] = fn; return true end,
  world = {
    state = function() return {game_time = time} end,
    nearby = function()
      local out = {}
      for id, e in pairs(entities) do if e.alive and not e.hidden then out[#out + 1] = {entity = id, key = e.key, x = e.x, y = e.y, z = e.z, living = e.living, player = e.player} end end
      return out
    end,
  },
  get_block = function() return block_under end,
  block_state = function() return block end,
  set_block = function(_, x, y, z, key, data)
    if block_set_status ~= 0 then return block_set_status end
    block = {key = key, data = data}; return 0
  end,
  entity = {
    get_held_item = function(id) return held[id] end,
    set_held_item = function(id, item, aux, count)
      if held_set_status ~= 0 then return held_set_status end
      held[id] = count > 0 and {item = item, aux = aux, count = count} or nil
      return 0
    end,
    teleport = function(id, x, y, z) entities[id].x, entities[id].y, entities[id].z = x, y, z end,
    despawn = function(id) if entities[id] then entities[id].alive = false end; return 0 end,
    move_to = function() return 0, false end,
    nav_done = function() return true end,
  },
  container = {
    size = function() return nil end,
    drop = function(...) last_drop = {...}; if drop_status == 0 then dropped = dropped + 1 end; return drop_status end,
  },
  nbt = {
    get = function(id) return tags[id] or "[]" end,
    value = function(target, path)
      local id = type(target) == "table" and (target.entity or target.player) or target
      if id and nbt_values[tostring(id) .. ":" .. path] ~= nil then return nbt_values[tostring(id) .. ":" .. path] end
      return nil, -3
    end,
    merge = function(target, snbt)
      local id = type(target) == "table" and target.entity or target
      if id == fail_nbt_for then return -1 end
      merged_nbt[tostring(id)] = snbt
      if type(id) == "string" then tags[id] = snbt end
      return 0
    end,
  },
  spawn_entity = function(_, key, x, y, z)
    next_id = next_id + 1
    local id = "G" .. next_id
    entities[id] = {key = key, x = x + 0.5, y = y, z = z + 0.5, level = "L", alive = true, hidden = hide_spawn_handles}
    if not suppress_spawn_events and handlers.EntitySpawn then
      handlers.EntitySpawn({entity = id, type = "pig", level = "L", x = x + 0.5, y = y, z = z + 0.5})
    end
    if cancel_spawn then
      entities[id].alive = false
      if handlers.EntityDespawn then handlers.EntityDespawn({entity = id}) end
    end
    if return_existing_handle then return 0, return_existing_handle end
    if omit_spawn_handles then return 0, nil end
    return 0, id
  end,
  player = {
    state = function() return {selected_slot = 0, gamemode = gamemode, yaw = 90} end,
    get_slot = function() return held.player end,
  },
  consume_held_item = function() used = used + 1; return 0 end,
  damage_held_item = function() damaged = damaged + 1; return 0 end,
}

local function start_behaviour()
  handlers = {}
  G.behaviour({live = function() return true end, on = function(name, fn) handlers[name] = fn end})
end
local function tick(id)
  local e = entities[id]
  handlers.EntityTick({entity = id, x = e.x, y = e.y, z = e.z, level = e.level})
end
local function interact(id, item, mode)
  gamemode = mode or 0
  held.player = {item_id = item}
  return handlers.EntityInteract({entity = id, source = "player", x = entities[id].x, y = entities[id].y, z = entities[id].z, level = "L"})
end

local random = math.random
math.random = function() random_calls = random_calls + 1; return 0 end
start_behaviour()
time = 100
handlers.ServerTick({tick = 1})
tick("G")
assert(D.find("G", "cg_next") == "504100", "the first weather deadline is written as a value tag")
assert(D.find("G", "cg_hand") == nil, "an empty hand is not written as a value")

-- Recreating behavior state models unloading and loading the entity: the saved
-- deadline must survive, and oxidation must schedule the following deadline.
start_behaviour()
time = 504100
handlers.ServerTick({tick = 2})
tick("G")
local aged = "G" .. next_id
assert(not entities.G.alive and entities[aged].key == "backport:exposed_copper_golem", "the due golem oxidizes one stage")
assert(D.find("G", "cg_next") == nil and D.find("G", "cg_hand") == nil, "the replaced entity releases its saved fields")
assert(D.find(aged, "cg_next") == "1008100", "oxidation redraws and persists the next weather deadline")
assert(D.find(aged, "cg_hand") == "7,2,3" and held[aged].count == 3, "oxidation carries both saved and native hand stacks")

-- Waxing stores Java's -2 no-weather sentinel; scraping off that wax restarts
-- a fresh interval and keeps the carried stack. A further scrape reduces one
-- oxidation stage and restarts the interval again.
assert(interact(aged, 100), "honeycomb changes an unwaxed golem")
local waxed = "G" .. next_id
assert(entities[waxed].key == "backport:waxed_exposed_copper_golem", "honeycomb waxes the current oxidation stage")
assert(D.find(waxed, "cg_next") == "-2", "waxed entity persists Java's IGNORE_WEATHERING_TICK")
assert(D.find(waxed, "cg_hand") == "7,2,3" and held[waxed].count == 3 and used == 1, "waxing preserves the carried stack and consumes honeycomb")

assert(interact(waxed, 271), "an axe removes wax")
local unwaxed = "G" .. next_id
assert(entities[unwaxed].key == "backport:exposed_copper_golem", "the first axe use only removes wax")
assert(D.find(unwaxed, "cg_next") == "1008100", "unwaxing starts a new oxidation interval")
assert(D.find(unwaxed, "cg_hand") == "7,2,3" and held[unwaxed].count == 3 and damaged == 1, "unwaxing preserves the carried stack and damages the axe")

assert(interact(unwaxed, 271), "an axe scrapes oxidized copper")
local scraped = "G" .. next_id
assert(entities[scraped].key == "backport:copper_golem", "the second axe use scrapes one oxidation stage")
assert(D.find(scraped, "cg_next") == "1008100", "scraping starts a new oxidation interval")
assert(D.find(scraped, "cg_hand") == "7,2,3" and held[scraped].count == 3 and damaged == 2, "scraping preserves the carried stack and damages the axe")

assert(not interact(scraped, 271), "a fresh unwaxed golem cannot be scraped further")
assert(next_id == 4 and damaged == 2, "a no-op scrape does not replace the golem or damage the axe")
handlers.EntityDeath({entity = "zombie"})
assert(tags.zombie == nil, "unrelated deaths must not cause even an empty tag write")
handlers.EntityDeath({entity = scraped})
assert(D.find(scraped, "cg_next") == nil and D.find(scraped, "cg_hand") == nil,
       "recognized golem deaths still release their weather and hand state")

-- Creative axe interactions still alter golem state but leave the axe intact.
entities.C = {key = "backport:weathered_copper_golem", x = 20.5, y = 64, z = 0.5, level = "L", alive = true}
held.C = {item = 9, aux = 1, count = 2}
local before_damage = damaged
assert(interact("C", 271, 1), "a creative axe still scrapes a golem")
local creative_result = "G" .. next_id
assert(entities[creative_result].key == "backport:exposed_copper_golem", "creative scrape changes one oxidation stage")
assert(damaged == before_damage, "creative golem scraping does not damage the axe")
assert(D.find(creative_result, "cg_hand") == "9,1,2" and held[creative_result].count == 2, "creative scraping preserves the carried stack")

-- Honeycomb follows Java's Player.useItem rules: creative mode changes the
-- golem state without consuming the honeycomb; survival consumes one.
entities.CH = {key = "backport:weathered_copper_golem", x = 21.5, y = 64, z = 0.5, level = "L", alive = true}
local before_used = used
assert(interact("CH", 100, 1), "creative honeycomb waxes a golem")
local creative_waxed = "G" .. next_id
assert(entities[creative_waxed].key == "backport:waxed_weathered_copper_golem" and used == before_used,
       "creative waxing preserves the honeycomb")
entities.SH = {key = "backport:weathered_copper_golem", x = 23.5, y = 64, z = 0.5, level = "L", alive = true}
assert(interact("SH", 100, 0), "survival honeycomb waxes a golem")
assert(used == before_used + 1, "survival waxing consumes one honeycomb")

-- EntitySpawn captures the exact entity synchronously, even when both nearby
-- lookups are empty.
entities.E = {key = "backport:weathered_copper_golem", x = 22.5, y = 64, z = 0.5, level = "L", alive = true}
held.E = {item = 12, aux = 3, count = 4}
omit_spawn_handles, hide_spawn_handles = true, true
assert(interact("E", 271), "EntitySpawn recovers a missing native handle")
local event_result = "G" .. next_id
assert(entities[event_result].key == "backport:exposed_copper_golem", "spawn event identifies the new entity")
assert(D.find(event_result, "cg_hand") == "12,3,4" and held[event_result].count == 4, "event-captured replacement inherits the carried stack")
omit_spawn_handles, hide_spawn_handles = false, false

-- If the spawn event is unavailable but nearby works, resolve the new mob
-- from the Lua nearby view and transfer its carried stack.
entities.F = {key = "backport:weathered_copper_golem", x = 25.5, y = 64, z = 0.5, level = "L", alive = true}
held.F = {item = 12, aux = 3, count = 4}
omit_spawn_handles, suppress_spawn_events = true, true
assert(interact("F", 271), "nearby lookup recovers a missing spawn handle")
local fallback_result = "G" .. next_id
assert(entities[fallback_result].key == "backport:exposed_copper_golem", "fallback handle identifies the replacement entity")
assert(D.find(fallback_result, "cg_hand") == "12,3,4" and held[fallback_result].count == 4, "fallback replacement carries the inventory")
omit_spawn_handles, suppress_spawn_events = false, false

-- A native handle that names a pre-existing matching golem is not the new mob;
-- compare the nearby set before and after spawning to select only the addition.
entities.P = {key = "backport:exposed_copper_golem", x = 37.5, y = 64, z = 0.5, level = "L", alive = true}
entities.R = {key = "backport:weathered_copper_golem", x = 37.5, y = 64, z = 0.5, level = "L", alive = true}
held.R = {item = 15, aux = 1, count = 3}
return_existing_handle, suppress_spawn_events = "P", true
assert(interact("R", 271), "nearby-set diff recovers the replacement instead of reusing an existing golem")
local diff_result = "G" .. next_id
assert(entities[diff_result].key == "backport:exposed_copper_golem" and entities.P.alive,
       "the pre-existing same-type golem stays in place while the new one is selected")
assert(D.find(diff_result, "cg_hand") and held[diff_result].count == 3, "the new entity receives the old carried stack")
return_existing_handle, suppress_spawn_events = nil, false

-- If neither view exposes the replacement, keep the old entity, data and
-- survival tool intact.
entities.N = {key = "backport:weathered_copper_golem", x = 30.5, y = 64, z = 0.5, level = "L", alive = true}
held.N = {item = 11, aux = 4, count = 5}
D.put("N", "cg_hand", "11,4,5")
D.put("N", "cg_next", "900000")
hide_spawn_handles = true
omit_spawn_handles, suppress_spawn_events = true, true
before_damage = damaged
assert(not interact("N", 271), "an unlocatable replacement is not reported as a completed scrape")
assert(entities.N.alive and entities.N.key == "backport:weathered_copper_golem", "the old entity remains when its replacement handle is unavailable")
assert(D.find("N", "cg_hand") == "11,4,5" and D.find("N", "cg_next") == "900000" and held.N.count == 5,
       "failed lookup does not clear saved inventory or timer")
assert(damaged == before_damage, "failed replacement does not damage the survival axe")
hide_spawn_handles = false
omit_spawn_handles, suppress_spawn_events = false, false

-- An EntitySpawn callback that is cancelled before lce.spawn_entity returns is
-- not a valid replacement, even if it briefly supplied a handle.
entities.V = {key = "backport:weathered_copper_golem", x = 33.5, y = 64, z = 0.5, level = "L", alive = true}
held.V = {item = 14, aux = 0, count = 2}
D.put("V", "cg_hand", "14,0,2")
D.put("V", "cg_next", "920000")
cancel_spawn, omit_spawn_handles = true, true
before_damage = damaged
assert(not interact("V", 271), "a cancelled replacement is rejected")
assert(entities.V.alive and D.find("V", "cg_hand") == "14,0,2" and held.V.count == 2,
       "a cancelled replacement leaves the original golem and carried stack intact")
assert(damaged == before_damage, "a cancelled replacement does not damage the survival axe")
cancel_spawn, omit_spawn_handles = false, false

-- If the replacement is locatable but its carried state cannot be written,
-- roll back the new entity and preserve the original.
entities.K = {key = "backport:weathered_copper_golem", x = 35.5, y = 64, z = 0.5, level = "L", alive = true}
held.K = {item = 13, aux = 0, count = 6}
D.put("K", "cg_hand", "13,0,6")
D.put("K", "cg_next", "910000")
fail_nbt_for = "G" .. (next_id + 1)
before_damage = damaged
assert(not interact("K", 271), "a state write refusal cancels the replacement")
local rolled_back = "G" .. next_id
assert(not entities[rolled_back].alive and entities.K.alive, "failed transfer despawns the new entity and retains the old one")
assert(D.find("K", "cg_hand") == "13,0,6" and D.find("K", "cg_next") == "910000" and held.K.count == 6,
       "failed transfer preserves the old stack and timer")
assert(damaged == before_damage, "failed transfer leaves the survival axe untouched")
fail_nbt_for = nil

-- Java advances an overdue weather clock from its previous deadline, and
-- reaching oxidized sets the deadline to zero without drawing another interval.
time = 700000
handlers.ServerTick({tick = 3})
entities.W = {key = "backport:exposed_copper_golem", x = 45.5, y = 64, z = 0.5, level = "L", alive = true}
D.put("W", "cg_next", "500000")
random_calls = 0
tick("W")
local weathered = "G" .. next_id
assert(entities[weathered].key == "backport:weathered_copper_golem", "exposed golem advances one stage")
assert(D.find(weathered, "cg_next") == "1004000", "late weather tick adds interval to the previous deadline")
assert(random_calls == 1, "non-oxidized aging draws only the next interval")

time = 800000
handlers.ServerTick({tick = 4})
entities.X = {key = "backport:weathered_copper_golem", x = 47.5, y = 64, z = 0.5, level = "L", alive = true}
D.put("X", "cg_next", "600000")
random_calls = 0
tick("X")
local oxidized = "G" .. next_id
assert(entities[oxidized] and entities[oxidized].key == "backport:oxidized_copper_golem",
       "weathered golem advances to oxidized")
assert(D.find(oxidized, "cg_next") == "0", "oxidized state saves Java's zero weather deadline")
assert(random_calls == 0, "reaching oxidized draws no further weather interval")

-- A failed statue write or refused carried-item drop keeps the oxidized golem
-- and hand. Successful conversion drops the stack once before despawning it.
time = 900000
handlers.ServerTick({tick = 5})
entities.O = {key = "backport:oxidized_copper_golem", x = 48.5, y = 64, z = 0.5, level = "L", alive = true}
D.put("O", "cg_next", "0")
block_under, random_calls = 1, 0
tick("O")
assert(entities.O.alive and random_calls == 0, "an obstructed oxidized golem skips the statue random roll")
block_under = 0
entities.S = {key = "backport:oxidized_copper_golem", x = 49.5, y = 64, z = 0.5, level = "L", alive = true}
held.S = {item = 17, aux = 3, count = 4}
D.put("S", "cg_hand", "17,3,4"); D.put("S", "cg_next", "0")
block_set_status, drop_status = -1, 0
local before_drops = dropped
tick("S")
assert(entities.S.alive and held.S.count == 4 and dropped == before_drops,
       "failed statue block write preserves the oxidized golem and held stack")
block_set_status, drop_status = 0, -1
tick("S")
assert(entities.S.alive and held.S.count == 4 and dropped == before_drops,
       "refused statue item drop preserves the golem and held stack")
assert(block.key == "minecraft:air", "refused statue drop rolls the statue block back")
drop_status = 0
tick("S")
assert(not entities.S.alive and dropped == before_drops + 1 and held.S == nil,
       "successful statue conversion drops the carried stack exactly once")
assert(block.key == "backport:oxidized_copper_golem_statue", "successful conversion leaves the statue block")

-- On death, manual item drop is used only after native equipment clearing
-- succeeds. Otherwise the game's guaranteed equipment drop remains the sole
-- owner of the carried stack.
entities.D = {key = "backport:waxed_copper_golem", x = 51.5, y = 64, z = 0.5, level = "L", alive = true}
held.D = {item = 18, aux = 0, count = 2}
D.put("D", "cg_hand", "18,0,2")
tick("D")
before_drops = dropped
held_set_status = -1
handlers.EntityDeath({entity = "D", x = 51, y = 64, z = 0})
assert(dropped == before_drops and held.D.count == 2, "failed native clear does not create a duplicate manual drop")
held_set_status = 0
entities.F2 = {key = "backport:waxed_copper_golem", x = 52.5, y = 64, z = 0.5, level = "L", alive = true}
held.F2 = {item = 20, aux = 0, count = 5}
D.put("F2", "cg_hand", "20,0,5")
tick("F2")
before_drops = dropped
drop_status = -1
handlers.EntityDeath({entity = "F2", x = 52, y = 64, z = 0})
assert(dropped == before_drops and held.F2.count == 5,
       "refused manual death drop restores native equipment for the game's guaranteed drop")
drop_status = 0
entities.E2 = {key = "backport:waxed_copper_golem", x = 53.5, y = 64, z = 0.5, level = "L", alive = true}
held.E2 = {item = 19, aux = 1, count = 3}
D.put("E2", "cg_hand", "19,1,3")
tick("E2")
before_drops = dropped
handlers.EntityDeath({entity = "E2", x = 53, y = 64, z = 0})
assert(dropped == before_drops + 1 and held.E2 == nil, "successful native clear transfers death drop exactly once")

-- Statue revival shares the same axe durability rule.
local Stat = require("updates.copper_age.copper_golem_statue")
local statue_handlers = {}
Stat.behaviour({live = function() return true end, on = function(name, fn) statue_handlers[name] = fn end})
local BlockData = require("lib.block_data")
local carried_name = [[{"text":"Copper guardian","color":"gold"}]]
assert(BlockData.set(0, 40, 64, 0, "copper_golem_statue_name", carried_name), "store statue custom name")
entities.ITEM = {key = "minecraft:item", x = 40.5, y = 64, z = 0.5, level = "L", alive = true, living = false}
nbt_values["ITEM:Item/id"] = statue_item_ids["backport:weathered_copper_golem_statue"]
statue_handlers.BlockBroken({level = "L", x = 40, y = 64, z = 0,
  block_id = statue_item_ids["backport:weathered_copper_golem_statue"], aux = 11})
assert(#scheduled == 1, "statue item metadata attaches after native drop creation")
scheduled[1]()
scheduled = {}
local item_tag = merged_nbt.ITEM or ""
assert(item_tag:find("BackportStatuePose:2b", 1, true), "dropped statue item retains pose")
assert(item_tag:find("BackportStatueName", 1, true) and item_tag:find("Copper guardian", 1, true),
       "dropped statue item retains custom name metadata")
assert(item_tag:find("display:{Name:", 1, true), "dropped statue item receives its custom display name")
entities.ITEM.alive = false
nbt_values["player:tag/BackportStatuePose"] = 3
nbt_values["player:tag/BackportStatueName"] = carried_name
block = {key = "backport:copper_golem_statue", data = 0}
statue_handlers.BlockPlace({player = "player", level = "L", x = 40, y = 64, z = 0})
assert(block.data == 13, "placing a statue item restores pose and computes player-facing direction")
assert(BlockData.get(0, 40, 64, 0, "copper_golem_statue_name") == carried_name,
       "placing a statue item restores its custom name metadata")
nbt_values["player:tag/display/Name"] = [[{"text":"Anvil rename"}]]
statue_handlers.BlockPlace({player = "player", level = "L", x = 40, y = 64, z = 0})
assert(BlockData.get(0, 40, 64, 0, "copper_golem_statue_name") == [[{"text":"Anvil rename"}]],
       "anvil-renamed item's display name supersedes its original Backport name field")
assert(item_tag:find('BlockStateTag:{pose:"weathered_copper_golem_statue"}', 1, true) == nil,
       "pose component uses the statue pose enum, not the block key")
assert(item_tag:find('BlockStateTag:{pose:"running"}', 1, true), "dropped statue item carries its native pose property")

-- Adjacent same-stage breaks in one tick are associated as a batch, so item
-- enumeration order cannot make their names cross.
local name_a, name_b = [[{"text":"Statue A"}]], [[{"text":"Statue B"}]]
BlockData.set(0, 70, 64, 0, "copper_golem_statue_name", name_a)
BlockData.set(0, 71, 64, 0, "copper_golem_statue_name", name_b)
entities.DROP_A = {key = "minecraft:item", x = 70.5, y = 64.2, z = 0.5, level = "L", alive = true, living = false}
entities.DROP_B = {key = "minecraft:item", x = 71.5, y = 64.2, z = 0.5, level = "L", alive = true, living = false}
nbt_values["DROP_A:Item/id"], nbt_values["DROP_B:Item/id"] = statue_item_ids["backport:weathered_copper_golem_statue"], statue_item_ids["backport:weathered_copper_golem_statue"]
for x = 70, 71 do
  statue_handlers.BlockBroken({level = "L", x = x, y = 64, z = 0,
    block_id = statue_item_ids["backport:weathered_copper_golem_statue"], aux = 4})
end
assert(#scheduled == 1, "same-tick statue breaks share one tag-association pass")
scheduled[1]()
scheduled = {}
assert((merged_nbt.DROP_A or ""):find("Statue A", 1, true) and not (merged_nbt.DROP_A or ""):find("Statue B", 1, true),
       "left statue name remains on its own dropped item")
assert((merged_nbt.DROP_B or ""):find("Statue B", 1, true) and not (merged_nbt.DROP_B or ""):find("Statue A", 1, true),
       "right statue name remains on its own dropped item")
entities.DROP_A.alive, entities.DROP_B.alive = false, false

-- A missing drop (for example, an unloaded chunk) is forgotten at break time
-- and cannot leak its metadata onto a later item at the old coordinates.
BlockData.set(0, 80, 64, 0, "copper_golem_statue_name", name_a)
statue_handlers.BlockBroken({level = "L", x = 80, y = 64, z = 0,
  block_id = statue_item_ids["backport:weathered_copper_golem_statue"], aux = 8})
assert(BlockData.get(0, 80, 64, 0, "copper_golem_statue_name") == nil,
       "broken statue metadata is detached from its now-empty position")
scheduled[1]()
scheduled = {}

entities.NM = {key = "backport:oxidized_copper_golem", x = 55.5, y = 64, z = 0.5, level = "L", alive = true}
D.put("NM", "cg_next", "0")
nbt_values["NM:CustomName"] = carried_name
tick("NM")
assert(block.key == "backport:oxidized_copper_golem_statue", "a named oxidized golem still becomes its statue")
assert(BlockData.get(0, 55, 64, 0, "copper_golem_statue_name") == carried_name,
       "golem custom name is saved with its statue block data")

local function use_statue(mode, key, item, data)
  gamemode = mode
  block = {key = key or "backport:copper_golem_statue", data = data or 0}
  held.player = {item_id = item or 271}
  return statue_handlers.BlockUse({player = "player", level = "L", x = 40, y = 64, z = 0})
end
local before_spawn, before_tool = next_id, damaged
block_set_status = -1
assert(not use_statue(0), "a refused statue removal does not start reanimation")
assert(next_id == before_spawn and block.key == "backport:copper_golem_statue" and damaged == before_tool,
       "failed statue removal leaves only the statue and axe untouched")
block_set_status = 0
cancel_spawn = true
assert(not use_statue(0, nil, nil, 13), "a cancelled golem spawn rejects statue recovery")
assert(block.key == "backport:copper_golem_statue" and block.data == 13 and damaged == before_tool,
       "failed reanimation restores the original statue state without axe damage")
cancel_spawn = false
for _, key in ipairs({"backport:exposed_copper_golem_statue", "backport:weathered_copper_golem_statue",
                      "backport:oxidized_copper_golem_statue", "backport:waxed_copper_golem_statue",
                      "backport:waxed_exposed_copper_golem_statue", "backport:waxed_weathered_copper_golem_statue",
                      "backport:waxed_oxidized_copper_golem_statue"}) do
  before_spawn, before_tool = next_id, damaged
  assert(not use_statue(0, key), key .. " is not reanimated by an axe")
  assert(block.key == key and next_id == before_spawn and damaged == before_tool,
         key .. " stays unchanged and does not consume axe durability")
end
for _, key in ipairs({"backport:copper_golem_statue", "backport:exposed_copper_golem_statue",
                      "backport:weathered_copper_golem_statue", "backport:oxidized_copper_golem_statue",
                      "backport:waxed_copper_golem_statue", "backport:waxed_exposed_copper_golem_statue",
                      "backport:waxed_weathered_copper_golem_statue", "backport:waxed_oxidized_copper_golem_statue"}) do
  before_spawn = next_id
  assert(not use_statue(0, key, 100, 7), key .. " passes honeycomb interaction")
  assert(block.key == key and block.data == 7 and next_id == before_spawn,
         key .. " does not wax, revive, or rotate on honeycomb use")
end
before_damage = damaged
local statue_revival_id = next_id + 1
assert(use_statue(1, nil, nil, 13) and block.key == "minecraft:air", "a creative axe revives the fresh statue")
assert(damaged == before_damage, "creative statue revival does not damage the axe")
assert((merged_nbt["G" .. statue_revival_id] or ""):find("CustomName:", 1, true),
       "reanimation applies the stored statue name to the copper golem")
before_damage = damaged
assert(use_statue(0) and block.key == "minecraft:air", "a survival axe revives the fresh statue")
assert(damaged == before_damage + 1, "survival statue revival damages the axe once")
-- Empty-hand interaction throws the held stack, preserving aux and count.
for _, e in pairs(entities) do e.alive = false end
entities.H = {key="backport:copper_golem",x=5.5,y=64,z=5.5,level="L",alive=true}
held.H = {item=77,aux=3,count=4}
D.put("H", "cg_hand", "77,3,4")
start_behaviour()
local before_drop=dropped
held.player = nil
assert(not handlers.EntityInteract({entity="H",source="player",x=5.5,y=64,z=5.5,level="L"}), "unreadable inventory must not drop the stack")
assert(dropped == before_drop and held.H.count == 4)
held.player = {item_id=0}
assert(handlers.EntityInteract({entity="H",source="player",x=5.5,y=64,z=5.5,level="L"}), "empty hand throws carried item")
assert(table.concat(last_drop, ",") == "5,64,5,77,3,4", "integer block coordinates, item, aux and count")
assert(dropped==before_drop+1 and held.H==nil and D.find("H","cg_hand")==nil, "drop keeps item count and aux and clears both hand states")
entities.H.alive=true; held.H={item=77,aux=3,count=4}; D.put("H", "cg_hand", "77,3,4")
drop_status=1
assert(not handlers.EntityInteract({entity="H",source="player",x=5.5,y=64,z=5.5,level="L"}), "failed item drop is not handled")
assert(held.H.count==4 and D.find("H","cg_hand")=="77,3,4", "failed drop restores native hand and preserves saved hand")
drop_status=0
math.random = random
print("copper golem saved oxidation and interaction state passed")
