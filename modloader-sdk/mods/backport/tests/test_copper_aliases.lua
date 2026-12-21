-- Block aliases (lce:block_alias) for the copper palette: every Java id that is a data value of backport:copper / backport:waxed_copper has its own
-- key, and ageing, scraping, waxing, unwaxing and lightning move between the right Java ids for every family and stage.
-- Run: lua54 tests/test_copper_aliases.lua <mod dir> <vanilla_195.json>   (from modloader-sdk)
local MOD, VANILLA = arg[1] or "mods/backport", arg[2] or "tools/data/vanilla_195.json"
package.path = MOD .. "/scripts/?.lua;" .. MOD .. "/tests/?.lua;" .. package.path
local Mock = require("mock_lce")

local L = Mock.new({vanilla = Mock.vanilla_names(VANILLA)})
_G.lce, _G.BACKPORT = L.lce, nil
dofile(MOD .. "/scripts/main.lua")
L.phase = "running"

local fails, checks = 0, 0
local function check(cond, msg) checks = checks + 1; if not cond then fails = fails + 1; print("FAIL " .. msg) end end

-- Java's chains (WeatheringCopper.NEXT_BY_BLOCK and HoneycombItem.WAXABLES), written out by id
local CHAINS = {
  {"copper_block", "exposed_copper", "weathered_copper", "oxidized_copper"},
  {"cut_copper", "exposed_cut_copper", "weathered_cut_copper", "oxidized_cut_copper"},
  {"chiseled_copper", "exposed_chiseled_copper", "weathered_chiseled_copper", "oxidized_chiseled_copper"},
}
local NEXT, PREV, FIRST, WAXED, UNWAXED, STAGE, IDS = {}, {}, {}, {}, {}, {}, {}
for _, chain in ipairs(CHAINS) do
  for i, id in ipairs(chain) do
    IDS[#IDS + 1] = id
    NEXT[id], PREV[id], FIRST[id], STAGE[id] = chain[i + 1], chain[i - 1], chain[1], i - 1
    local w = "waxed_" .. id
    WAXED[id], UNWAXED[w] = w, id
    IDS[#IDS + 1] = w
    STAGE[w] = i - 1
  end
end

-- ---- registration ----
local n = 0
for key, a in pairs(L.aliases) do n = n + 1 end
check(n == 22, "22 member keys (11 plain + 11 waxed; data 0 of each palette is the block itself), got " .. n)
for _, r in ipairs(L.refusals) do if r:find("alias", 1, true) then check(false, "alias refused: " .. r) end end
local seen = {}
for _, id in ipairs(IDS) do
  local key = "backport:" .. id
  local a = L.aliases[key]
  local waxed = id:sub(1, 6) == "waxed_"
  if id == "copper_block" or id == "waxed_copper_block" then
    check(a == nil, id .. ": data 0 is the shared block itself, not an alias")
    check(L.blocks[waxed and "backport:waxed_copper" or "backport:copper"], id .. ": shared block registered")
  else
    check(a ~= nil, id .. ": has its own key")
    if a then
      check(a.target == (waxed and "backport:waxed_copper" or "backport:copper"), id .. ": target palette block")
      local family = id:find("chiseled", 1, true) and 2 or id:find("cut_copper", 1, true) and 1 or 0
      check(a.data == family * 4 + STAGE[id], id .. ": data value " .. tostring(a.data))
      check(not seen[a.target .. a.data], id .. ": cell used twice")
      seen[a.target .. a.data] = true
    end
  end
end

-- ---- runtime: the world holds (palette block, data); block_state reports the member key and shared_key ----
local function java_key(id)
  if id == "copper_block" then return "backport:copper" end
  if id == "waxed_copper_block" then return "backport:waxed_copper" end
  return "backport:" .. id
end
local function id_at(x, y, z)   -- the Java id of the block at a cell, through the member key
  local st = lce.block_state(0, x, y, z)
  if not st then return nil end
  local key = st.key
  if key == "backport:copper" then return "copper_block" end
  if key == "backport:waxed_copper" then return "waxed_copper_block" end
  return key:gsub("^backport:", "")
end
do
  L.place(0, 64, 0, java_key("exposed_cut_copper"), 0)   -- an alias key placed: the world stores the palette cell
  local st = lce.block_state(0, 0, 64, 0)
  check(st.key == "backport:exposed_cut_copper" and st.shared_key == "backport:copper" and st.data == 5, "block_state of an alias cell reports the member and shared key")
end

local H = {}
local function install(modname)
  local h = {}
  require(modname).behaviour({live = function() return true end, on = function(name, fn) h[name] = fn end})
  H[#H + 1] = h
end
install("updates.caves_cliffs_1.copper_oxidation")
install("updates.caves_cliffs_1.copper_waxing")
local honeycomb, axe = lce.resolve_item("backport:honeycomb"), lce.resolve_item("minecraft:iron_axe")
local consumed, damaged = 0, 0
lce.player = {state = function(p) return p end, get_slot = function(p) return p.held end}
lce.consume_held_item = function(_, k) consumed = consumed + k end
lce.damage_held_item = function(_, k) damaged = damaged + k end
local function clear() for k in pairs(L.world) do L.world[k] = nil end end
local function use(id, held)
  clear()
  L.place(1, 64, 1, java_key(id), 0)
  local player = {selected_slot = 0, gamemode = 0, held = {item_id = held}}
  local handled
  for _, h in ipairs(H) do if h.BlockUse and h.BlockUse({level = 0, x = 1, y = 64, z = 1, player = player}) == true then handled = true end end
  return handled, id_at(1, 64, 1)
end
local function tick(id)
  clear()
  L.place(2, 64, 2, java_key(id), 0)
  local real = math.random
  math.random = function() return 0 end   -- both of Java's draws pass
  for _, h in ipairs(H) do if h.BlockTick then h.BlockTick({level = 0, x = 2, y = 64, z = 2}) end end
  math.random = real
  return id_at(2, 64, 2)
end

for _, id in ipairs(IDS) do
  local waxed = UNWAXED[id] ~= nil
  -- ageing (ChangeOverTimeBlock): the next Java id of the same family; waxed and oxidized stay
  local want = (not waxed and NEXT[id]) or id
  local aged = tick(id)
  check(aged == want, ("%s ages to %s, got %s"):format(id, want, tostring(aged)))
  -- honeycomb: waxes the same stage; waxed ones take no honeycomb
  local handled, now = use(id, honeycomb)
  if waxed then check(not handled and now == id, id .. ": honeycomb does nothing on waxed copper")
  else check(handled == true and now == WAXED[id], ("%s + honeycomb -> %s, got %s"):format(id, WAXED[id], tostring(now))) end
  -- axe: wax off first (same stage), else one stage back, nothing at the first stage
  handled, now = use(id, axe)
  if waxed then check(handled == true and now == UNWAXED[id], ("%s + axe -> %s, got %s"):format(id, UNWAXED[id], tostring(now)))
  elseif PREV[id] then check(handled == true and now == PREV[id], ("%s + axe -> %s, got %s"):format(id, PREV[id], tostring(now)))
  else check(not handled and now == id, id .. ": axe on the first stage does nothing") end
end

-- ---- lightning: the struck block goes back to its first stage; walks scrape unwaxed copper around it (waxed is left alone) ----
local W = require("lib.weathering")
local function strike(struck, around)
  clear()
  L.place(10, 64, 10, java_key(struck), 0)
  L.place(9, 63, 9, java_key(around), 0)   -- rng 0: every step looks at (x-1, y-1, z-1)
  W.strike(lce, 0, 10, 64, 10, function() return 0 end)
  return id_at(10, 64, 10), id_at(9, 63, 9)
end
for _, chain in ipairs(CHAINS) do
  local last = chain[4]
  local a, b = strike(last, last)
  check(a == chain[1], ("struck %s -> %s, got %s"):format(last, chain[1], tostring(a)))
  check(b == chain[1], ("walks scrape %s three stages to %s, got %s"):format(last, chain[1], tostring(b)))   -- 3 walks of 1 step: stage 3 -> 0
  a, b = strike("waxed_" .. last, "waxed_" .. last)
  check(a == "waxed_" .. last and b == "waxed_" .. last, "waxed " .. last .. " is never scraped")
  a, b = strike("waxed_" .. last, last)
  check(a == "waxed_" .. last and b == chain[1], "a struck waxed block still starts the walks")
end

print(("test_copper_aliases: %d checks, %d failures"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
