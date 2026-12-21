-- Java's ChangeOverTimeBlock neighbour rule for EVERY Backport ageing family (lib/weathering.lua):
--   * the census: every registered ageing block (all of Java's WeatheringCopper list) is seen as a neighbour by every other family, waxed ones are not;
--   * every family's random tick goes through the rule: a younger neighbour within Manhattan 4 stops the change, same / older ones set the odds
--     f = (older + 1) / (older + same + 1), chance f * f * (0.75 fresh, else 1) after the outer roll 0.05688889;
--   * door: only the lower half ticks, both halves are neighbours; chest: not the right half, not while open.
-- Run: lua54 tests/test_copper_neighbours.lua <mod dir> <vanilla_195.json>   (from modloader-sdk)
local MOD, VANILLA = arg[1] or "mods/backport", arg[2] or "tools/data/vanilla_195.json"
package.path = MOD .. "/scripts/?.lua;" .. MOD .. "/tests/?.lua;" .. package.path
local Mock = require("mock_lce")
local L = Mock.new({vanilla = Mock.vanilla_names(VANILLA)})
_G.lce, _G.BACKPORT = L.lce, nil
dofile(MOD .. "/scripts/main.lua")
L.phase = "running"
local W = require("lib.weathering")
W.clear_readers()   -- the census alone decides section 1 (features that add readers cannot hide a missing family)

local fails, checks = 0, 0
local function check(cond, msg) checks = checks + 1; if not cond then fails = fails + 1; print("FAIL " .. msg) end end
local function clear() for k in pairs(L.world) do L.world[k] = nil end end

-- ---- 1. the census ----
local PREFIX = {"", "exposed_", "weathered_", "oxidized_"}
local FAMILY = {copper_door_block = 1, copper_trapdoor = 1, copper_grate = 1, copper_bars = 1, copper_chain = 1, copper_lantern = 1, copper_chest = 1,
  copper_golem_statue = 1, cut_copper_stairs = 1, cut_copper_slab = 1, lightning_rod = 1, copper_bulb = 1}
local function parse(key)   -- registered key -> waxed, stage, base (nil when it is not a copper ageing family)
  local name = key:match("^backport:(.*)$")
  local waxed = false
  if name:sub(1, 6) == "waxed_" then waxed, name = true, name:sub(7) end
  local stage = 0
  for i = 2, 4 do if name:sub(1, #PREFIX[i]) == PREFIX[i] then stage, name = i - 1, name:sub(#PREFIX[i] + 1) end end
  for _, suf in ipairs({"_lit_powered", "_lit", "_powered", "_on"}) do
    if name:sub(-#suf) == suf and FAMILY[name:sub(1, -#suf - 1)] then name = name:sub(1, -#suf - 1); break end
  end
  if FAMILY[name] then return waxed, stage, name end
end
local counted, ticking = {}, {}
for _, b in ipairs(L.reg.block) do
  local waxed, stage, base = parse(b.key)
  if base then
    L.place(0, 64, 0, b.key, 0)
    local got = W.stage_of(0, 0, 64, 0)
    check(got == (not waxed and stage or nil), ("%s: census stage %s, want %s"):format(b.key, tostring(got), tostring(not waxed and stage or nil)))
    counted[base] = (counted[base] or 0) + 1
  elseif b.random_tick and b.key ~= "backport:copper" then
    -- anything else that ages on random ticks must be an ageing block: a family the census misses fails here
    if b.key:find("copper", 1, true) or b.key:find("lightning_rod", 1, true) then check(false, b.key .. " ticks but is not in the census") end
  end
end
for base in pairs(FAMILY) do check((counted[base] or 0) >= 8, base .. ": registered blocks counted (" .. tostring(counted[base]) .. ")") end
for _, palette in ipairs({"backport:copper", "backport:waxed_copper"}) do
  for data = 0, 11 do
    L.place(0, 64, 0, palette, data)
    local got = W.stage_of(0, 0, 64, 0)
    check(got == (palette == "backport:copper" and data % 4 or nil), ("%s data %d census %s"):format(palette, data, tostring(got)))
  end
end
L.place(0, 64, 0, "backport:exposed_cut_copper", 0)   -- through its member key
check(W.stage_of(0, 0, 64, 0) == 1, "a palette member key is counted at its stage")
clear()

-- ---- 2. every family's tick goes through the rule ----
local H = {}
local function install(mod, before)
  local m = require(mod)
  if before then before(m) end
  m.behaviour({live = function() return true end, on = function(name, fn) H[#H + 1] = {name = name, fn = fn} end})
end
install("updates.caves_cliffs_1.copper_oxidation")
install("updates.caves_cliffs_1.cut_copper_steps")
install("updates.tricky_trials.copper_door")
install("updates.tricky_trials.copper_trapdoor")
install("updates.tricky_trials.copper_grate")
install("updates.tricky_trials.copper_bulb")
install("updates.copper_age.copper_chest", function(m) m.swap = function(e, st, key) lce.set_block(e.level, e.x, e.y, e.z, key, st.data); return true end end)
install("updates.copper_age.copper_golem_statue")
install("updates.caves_cliffs_1.lightning_rod")
install("updates.copper_age.copper_bars")
install("updates.copper_age.copper_lantern_chain")
local function tick(x, y, z)
  local rolls, i = ROLLS, 0
  local real = math.random
  math.random = function() i = i + 1; return rolls[i] or 0 end
  for _, h in ipairs(H) do if h.name == "BlockTick" then h.fn({level = 0, x = x, y = y, z = z}) end end
  math.random = real
end

-- {name, key base, data of the block, extra cells placed with it}
local TICKERS = {
  {"copper block", "backport:copper", 1, 0},   -- palette: exposed copper block is data 1
  {"cut copper", "backport:copper", 5, 4},
  {"chiseled copper", "backport:copper", 9, 8},
  {"cut copper stairs", "backport:exposed_cut_copper_stairs", 0, "backport:weathered_cut_copper_stairs"},
  {"cut copper slab", "backport:exposed_cut_copper_slab", 0, "backport:weathered_cut_copper_slab"},
  {"door (lower half)", "backport:exposed_copper_door_block", 0, "backport:weathered_copper_door_block"},
  {"trapdoor", "backport:exposed_copper_trapdoor", 0, "backport:weathered_copper_trapdoor"},
  {"grate", "backport:exposed_copper_grate", 0, "backport:weathered_copper_grate"},
  {"bulb", "backport:exposed_copper_bulb", 0, "backport:weathered_copper_bulb"},
  {"chest", "backport:exposed_copper_chest", 2, "backport:weathered_copper_chest"},
  {"golem statue", "backport:exposed_copper_golem_statue", 0, "backport:weathered_copper_golem_statue"},
  {"lightning rod", "backport:exposed_lightning_rod", 0, "backport:weathered_lightning_rod"},
  {"bars", "backport:exposed_copper_bars", 0, "backport:weathered_copper_bars"},
  {"chain", "backport:exposed_copper_chain", 0, "backport:weathered_copper_chain"},
  {"lantern", "backport:exposed_copper_lantern", 0, "backport:weathered_copper_lantern"},
}
-- every family as a neighbour of every ticking family (stage 0 = younger, 1 = same, 2 = older, waxed younger)
local function neighbour_key(fam, stage)   -- the unwaxed block of a family at a stage, as {key, data}
  local table_ = {
    {"backport:copper", 0, 1, 2}, {"backport:copper", 4, 5, 6}, {"backport:copper", 8, 9, 10},
    "backport:cut_copper_stairs", "backport:cut_copper_slab", "backport:copper_door_block", "backport:copper_trapdoor", "backport:copper_grate",
    "backport:copper_bulb", "backport:copper_chest", "backport:copper_golem_statue", "backport:lightning_rod", "backport:copper_bars",
    "backport:copper_chain", "backport:copper_lantern",
  }
  local e = table_[fam]
  if type(e) == "table" then return e[1], e[stage + 2] end
  return "backport:" .. PREFIX[stage + 1] .. e:sub(10), (e:find("chest") and 2 or 0)
end
local NFAM = 15
local function put(x, y, z, fam, stage, waxed)
  local key, data = neighbour_key(fam, stage)
  if waxed then key = key == "backport:copper" and "backport:waxed_copper" or key:gsub("^backport:", "backport:waxed_") end
  L.place(x, y, z, key, data)
end

for ti, t in ipairs(TICKERS) do
  local name, key, data = t[1], t[2], t[3]
  local palette = key == "backport:copper"
  local next_key = palette and key or key:gsub("^backport:exposed_", "backport:weathered_")
  local next_data = palette and data + 1 or data
  local function place_self() L.place(0, 64, 0, key, data) end
  local function result()
    local st = lce.block_state(0, 0, 64, 0)
    return st.key == (palette and (L.alias_at["backport:copper|" .. next_data] or key) or next_key) and st.data == next_data
  end
  local function trial(setup, r1, r2)
    clear(); place_self(); if setup then setup() end
    ROLLS = {r1, r2}
    tick(0, 64, 0)
    return result()
  end
  -- isolated: both draws pass, ages; the outer roll 0.05688889 and the odds 1 (f = 1)
  check(trial(nil, 0, 0.99), name .. ": isolated exposed ages (odds 1)")
  check(not trial(nil, 0.0569, 0), name .. ": outer roll 0.05688889 is the limit")
  check(trial(nil, 0.05688, 0), name .. ": just below the outer roll ages")
  for fam = 1, NFAM do
    -- a younger neighbour at Manhattan 4 stops it, at 5 it does not; waxed copper never counts
    check(not trial(function() put(4, 64, 0, fam, 0) end, 0, 0), name .. ": younger family " .. fam .. " at distance 4 stops ageing")
    check(trial(function() put(5, 64, 0, fam, 0) end, 0, 0), name .. ": younger family " .. fam .. " at distance 5 is outside")
    check(trial(function() put(2, 64, 2, fam, 0, true) end, 0, 0), name .. ": waxed younger family " .. fam .. " is not a neighbour")
    -- one same-stage neighbour: f = 1/2, chance 0.25
    check(not trial(function() put(1, 64, 1, fam, 1) end, 0, 0.3), name .. ": same-stage family " .. fam .. " gives f*f = 0.25 (0.3 fails)")
    check(trial(function() put(1, 64, 1, fam, 1) end, 0, 0.2), name .. ": same-stage family " .. fam .. " gives f*f = 0.25 (0.2 passes)")
    -- one older neighbour: f = 2/2 = 1
    check(trial(function() put(0, 66, 2, fam, 2) end, 0, 0.99), name .. ": older family " .. fam .. " leaves the odds at 1")
  end
  -- two same + one older: f = 2/4, chance 0.25
  check(not trial(function() put(1, 64, 0, 1, 1); put(0, 64, 1, 2, 1); put(0, 65, 0, 3, 2) end, 0, 0.26) and
        trial(function() put(1, 64, 0, 1, 1); put(0, 64, 1, 2, 1); put(0, 65, 0, 3, 2) end, 0, 0.24), name .. ": 2 same + 1 older: f*f = 0.25")
end

-- fresh copper: chance modifier 0.75 (stage 0 palette block, isolated)
do
  clear(); L.place(0, 64, 0, "backport:copper", 0); ROLLS = {0, 0.7}; tick(0, 64, 0)
  check(lce.block_state(0, 0, 64, 0).data == 1, "fresh copper: second roll 0.7 < 0.75 ages")
  clear(); L.place(0, 64, 0, "backport:copper", 0); ROLLS = {0, 0.76}; tick(0, 64, 0)
  check(lce.block_state(0, 0, 64, 0).data == 0, "fresh copper: second roll 0.76 >= 0.75 does not")
end

-- ---- 3. door halves (WeatheringCopperDoorBlock) ----
do
  local lower, upper = "backport:exposed_copper_door_block", 8
  clear(); L.place(0, 64, 0, lower, 0); L.place(0, 65, 0, lower, 8)
  ROLLS = {0, 0}; tick(0, 65, 0)
  check(lce.block_state(0, 0, 64, 0).key == lower and lce.block_state(0, 0, 65, 0).key == lower, "the upper half of a door does not tick")
  ROLLS = {0, 0}; tick(0, 64, 0)
  check(lce.block_state(0, 0, 64, 0).key == "backport:weathered_copper_door_block" and lce.block_state(0, 0, 65, 0).key == "backport:weathered_copper_door_block" and
        lce.block_state(0, 0, 65, 0).data == 8, "the lower half ages and both halves change, each keeping its data")
  -- the upper half of a younger door is a neighbour of a block 4 away from it
  clear(); L.place(0, 64, 0, "backport:exposed_copper_grate", 0); L.place(0, 64, 4, "backport:copper_door_block", 8)
  ROLLS = {0, 0}; tick(0, 64, 0)
  check(lce.block_state(0, 0, 64, 0).key == "backport:exposed_copper_grate", "the upper half of a younger door stops other copper")
end

-- ---- 4. chests (WeatheringCopperChestBlock) ----
do
  local k, nk = "backport:exposed_copper_chest", "backport:weathered_copper_chest"
  -- facing north (2): clockwise is east (+x): the chest with its partner to the east is the LEFT half and ticks; the west one is the RIGHT half
  clear(); L.place(0, 64, 0, k, 2); L.place(1, 64, 0, k, 2)
  ROLLS = {0, 0}; tick(1, 64, 0)
  check(lce.block_state(0, 1, 64, 0).key == k, "the right half of a double chest does not tick")
  ROLLS = {0, 0.2}; tick(0, 64, 0)   -- left half, one same-stage neighbour (the right half): f = 1/2
  check(lce.block_state(0, 0, 64, 0).key == nk, "the left half of a double chest ticks (f*f = 0.25, 0.2 passes)")
  clear(); L.place(0, 64, 0, k, 2); L.place(0, 64, 1, k, 2)   -- north-facing chests along z are not partners: both are single chests and tick
  ROLLS = {0, 0.2}; tick(0, 64, 1)
  check(lce.block_state(0, 0, 64, 1).key == nk, "a chest in front of / behind another is a single chest and ticks")
  -- open chests do not age: the player's click then ContainerOpen
  local chest = require("updates.copper_age.copper_chest")
  clear(); L.place(0, 64, 0, k, 2)
  local player = {}
  for _, h in ipairs(H) do if h.name == "BlockUse" then pcall(h.fn, {level = 0, x = 0, y = 64, z = 0, player = player}) end end
  for _, h in ipairs(H) do if h.name == "ContainerOpen" then h.fn({player = player, menu = "chest", level = 0}) end end
  ROLLS = {0, 0}; tick(0, 64, 0)
  check(lce.block_state(0, 0, 64, 0).key == k, "a chest a player has open does not age")
  for _, h in ipairs(H) do if h.name == "ContainerClose" then h.fn({player = player, menu = "chest", level = 0}) end end
  ROLLS = {0, 0}; tick(0, 64, 0)
  check(lce.block_state(0, 0, 64, 0).key == nk, "the chest ages again once it is closed")
end

print(("test_copper_neighbours: %d checks, %d failures"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
