-- Backport host tests (real Lua 5.4.8, mock lce). Run: lua54 tests/test_backport.lua <mod dir> <vanilla_195.json>
local MOD, VANILLA = arg[1], arg[2]
package.path = MOD .. "/scripts/?.lua;" .. MOD .. "/tests/?.lua;" .. package.path
local Mock = require("mock_lce")
local names = Mock.vanilla_names(VANILLA)

local checks, fails = 0, 0
local function check(cond, what)
  checks = checks + 1
  if not cond then fails = fails + 1; print("FAIL " .. what) end
end
local function eq(a, b, what) check(a == b, ("%s: got %s, want %s"):format(what, tostring(a), tostring(b))) end

do
  local tuff = require("updates.caves_cliffs_1.tuff").worldgen[1]
  check(tuff.per_chunk == 2 and tuff.size == 64, "Java tuff: two size-64 veins per chunk")
  check(tuff.min_anchor == "above_bottom" and tuff.min_y == 0 and tuff.max_y == 0, "Java tuff centres span the floor through Y 0")
end

-- Boot main.lua in a fresh mock. Returns the mock and the BACKPORT table main.lua leaves.
local function boot(opts)
  for k in pairs(package.loaded) do
    if k:match("^lib%.") or k:match("^updates%.") or k:match("^shared%.") or k:match("^art%.") or k == "main" then package.loaded[k] = nil end
  end
  opts = opts or {}
  opts.vanilla = names
  local L = Mock.new(opts)
  _G.lce, _G.BACKPORT = L.lce, nil
  dofile(MOD .. "/scripts/main.lua")
  L.phase = "running"
  return L, _G.BACKPORT
end
local function count(L, kind) return #(L.reg[kind] or {}) end
local function keys(L, kind)
  local out = {}
  for _, d in ipairs(L.reg[kind] or {}) do out[#out + 1] = d.key end
  table.sort(out)
  return table.concat(out, ",")
end
local ON = {["config.backport.enabled"] = true}
local function with(extra)
  local g = {}
  for k, v in pairs(ON) do g[k] = v end
  for k, v in pairs(extra or {}) do g[k] = v end
  return g
end

-- Every registered key of each kind, in order: what decides the ids.
local KINDS = {"texture", "effect", "item", "block", "potion", "recipe", "smelting", "brewing", "worldgen"}
local function registered(L)
  local out = {}
  for _, kind in ipairs(KINDS) do
    for _, d in ipairs(L.reg[kind] or {}) do out[#out + 1] = kind .. " " .. tostring(d.key) end
  end
  return table.concat(out, ",")
end
local function off_count(L, kind)
  local n = 0
  for k in pairs(L.off) do if k:sub(1, #kind + 1) == kind .. " " then n = n + 1 end end
  return n
end

-- What the catalog adds up to (so adding a feature does not mean editing numbers here): every feature file's own
-- content plus the shared palettes (copper: 1 block, 12 textures; tuff: 1 block, 5 textures).
local E = {}
do
  for k in pairs(package.loaded) do if k:match("^lib%.") or k:match("^updates%.") or k:match("^shared%.") or k:match("^art%.") then package.loaded[k] = nil end end
  _G.lce = Mock.new({vanilla = names}).lce
  local C, shared = require("lib.catalog"), require("shared.blocks")
  E = {item = 0, block = 0, itemless = 0, entity = 0, recipe = 0, smelting = 0, worldgen = 0, texture = 0, terrain = 0, features = #C.FEATURES, nether = 0}
  local used = {}
  E.opt_in = {}   -- "kind key" of content owned by default-off (opt-in) features
  for _, path in ipairs(C.FEATURES) do
    local d = C.load(path)
    if d.default == false then
      -- every feature turns on with the main switch (no default-off features): E.features keeps counting it
      for kind, list in pairs({item = d.items, block = d.blocks, late = d.late_blocks, worldgen = d.worldgen, recipe = d.recipes}) do
        for _, e in ipairs(list or {}) do E.opt_in[kind .. " " .. e.key] = true end
      end
    end
    E.item = E.item + #(d.items or {}); E.block = E.block + #(d.blocks or {}) + #(d.late_blocks or {}); E.recipe = E.recipe + #(d.recipes or {})
    E.recipe_sw = (E.recipe_sw or 0) + #(d.recipes or {}) - (d.stonecutting_count or 0)   -- stonecutting recipes are listed only: no switch
    E.entity = E.entity + #(d.entities or {})
    for _, b in ipairs(d.blocks or {}) do if b.no_item then E.itemless = E.itemless + 1 end end
    for _, b in ipairs(d.late_blocks or {}) do if b.no_item then E.itemless = E.itemless + 1 end end
    E.smelting = E.smelting + #(d.smelting or {}); E.worldgen = E.worldgen + #(d.worldgen or {})
    for _, t in ipairs(d.textures or {}) do E.texture = E.texture + 1; if t.atlas == "terrain" then E.terrain = E.terrain + 1 end end
    if d.update == "nether" or d.id == "shelves" or d.id == "spears" then E.nether = E.nether + 1 end   -- shelves need the nether woods, spears the netherite materials
    for _, u in ipairs(d.uses or {}) do used[u] = true end
  end
  for u in pairs(used) do
    local pal = shared[u]
    E.block = E.block + 1
    E.texture = E.texture + #pal.textures; E.terrain = E.terrain + #pal.textures
  end
  -- lib/java_parity.lua registers the pictures of Java's models and item icons (all terrain)
  local JT = 0
  for _ in pairs(require("lib.java_models").TEXTURES) do JT = JT + 1 end
  E.texture = E.texture + JT; E.terrain = E.terrain + JT
end

-- Keybinds other than gameplay controls (the Spectator chord): settings have no shortcut, they are in the Mods menu.
local GAMEPLAY_KEYS = {["backport:spectator"] = true, ["backport:spectator_next"] = true, ["backport:spectator_prev"] = true, ["backport:spectator_apply"] = true}
local function settings_key(keys)
  for k in pairs(keys) do if not GAMEPLAY_KEYS[k] then return k end end
  return nil
end

------------------------------------------------------------------------ 1. master off: registered, nothing available
do
  local L, B = boot()
  for kind, n in pairs({item = E.item, block = E.block, recipe = E.recipe, smelting = E.smelting, worldgen = E.worldgen, effect = 6, potion = 3, brewing = 3}) do
    eq(count(L, kind), n, "master off still registers every " .. kind)
  end
  eq(count(L, "entity"), E.entity, "master off still registers every mob")
  eq(off_count(L, "item"), E.item + E.block - E.itemless + E.entity + 3, "master off hides every item, block, mob egg and potion")
  eq(E.itemless, 10 + 24 + 15 + 7 + 10 + 8 + 83 + 4 + 63 + 18 + 119 + 3 + 3 + 5 + 6 + 12 + 8 + 6 + 68 + 8 + 14 + 34 + 65 - 118 - 59 - 111 - 30 + 39 + 1 + 15 + 2 + 39 + 6 + 26 + 1 + 4 + 1, "honey-level hives (10), lit / powered copper bulbs (24), powered targets (15), stair bases (3 tuff, 4 cut copper, 4 waxed cut copper), door blocks (10: the door item places them), powered lightning rods (8), sculk sensor phases (32) sculk blooms and shriekers (4) , veins (63) and trial spawner / vault states (18), shelf twins and left ends (26) have no item of their own, the dust plume picture block (1)")
  for kind, n in pairs({recipe = E.recipe_sw, smelting = E.smelting, worldgen = E.worldgen, brewing = 3}) do
    eq(off_count(L, kind), n, "master off switches off every " .. kind)
  end
  L.place(1, 64, 1, "backport:copper", 0)
  local real = math.random
  math.random = function() return 0.0 end
  L.subs.BlockTick({level = "lv", x = 1, y = 64, z = 1})
  math.random = real
  eq(L.world["1,64,1"].data, 0, "master off runs no behaviour")
  L.subs.PlayerJoin({player = "p1", name = "p1"})
  eq(#L.chats, 0, "master off sends no join message")
  eq(next(L.global), nil, "master off writes nothing to the store")
  check(L.commands.backport ~= nil and L.commands.backport.client == true, "/backport is a client command")
  check(settings_key(L.keybinds) == nil, "no shortcut: settings are in the Mods menu")
  eq(#L.refusals, 0, "master off: no refusals")
  eq(#B.plan.active, 0, "master off: nothing active")
  check(L.logs[#L.logs]:find("BACKPORT profile=", 1, true) ~= nil, "profile log line")
end

-- The first switched-off entry that does not belong to an opt-in feature (nil = everything default-on is on).
local function default_off(off)
  for k in pairs(off) do if not E.opt_in[k] then return k end end
  return nil
end

------------------------------------------------------------------------ 2. everything on
do
  local L, B = boot({global = with()})
  eq(default_off(L.off), nil, "all on: nothing is switched off")
  eq(#L.refusals, 0, "all on: no refusals (" .. table.concat(L.refusals, "; ") .. ")")
  eq(#B.plan.active, E.features, "all on: every feature active")
  eq(count(L, "item"), E.item, "items")
  eq(count(L, "block"), E.block, "blocks (own + copper and tuff palettes)")
  eq(count(L, "texture"), E.texture, "textures")
  local terrain = 0
  for _, t in ipairs(L.reg.texture) do if t.atlas == "terrain" then terrain = terrain + 1 end end
  eq(terrain, E.terrain, "terrain textures")
  eq(count(L, "recipe"), E.recipe, "recipes")
  eq(count(L, "smelting"), E.smelting, "smelting")
  eq(count(L, "worldgen"), E.worldgen, "worldgen features")
  eq(count(L, "effect"), 6, "effects")
  eq(count(L, "potion"), 3, "potions")
  eq(count(L, "brewing"), 3, "brewing")
  for _, ev in ipairs({"BlockTick", "BlockUse", "ServerTick", "EffectTick", "EntityDamage", "EntityDeath", "PlayerDeath", "PlayerJoin"}) do
    check(L.subs[ev] ~= nil, "subscribed " .. ev)
  end
  -- Order rule: a repair item is declared before the tools it repairs (the mock refuses otherwise), and every
  -- copper palette variant has its own texture.
  local copper
  for _, b in ipairs(L.reg.block) do if b.key == "backport:copper" then copper = b end end
  eq(copper and #copper.variants, 12, "copper palette has 12 states")
  check(copper and copper.random_tick == true, "copper palette random ticks")
  -- Saddle and name tag recipes produce stock items.
  local stock = 0
  for _, r in ipairs(L.reg.recipe) do if r.result == "minecraft:saddle" or r.result == "minecraft:name_tag" then stock = stock + 1 end end
  eq(stock, 4, "stock-output recipes (saddle + 3 name tags)")
  -- Joining players get the host profile.
  L.subs.PlayerJoin({player = "p1", name = "p1"})
  check(#L.chats == 1 and L.chats[1][2]:find(B.plan.hash, 1, true) ~= nil, "join chat carries the profile hash")
end

------------------------------------------------------------------------ 3. update and feature switches, needs
do
  local L, B = boot({global = with({["config.update.nether"] = false})})
  eq(#L.refusals, 0, "nether off: no refusals")
  eq(B.plan.state.netherite_tools.status, "off", "nether off -> netherite tools off")
  check(L.off["item backport:netherite_ingot"], "nether off hides the netherite ingot")
  check(not L.off["item backport:copper_ingot"], "nether off leaves copper alone")
  eq(#B.plan.active, E.features - E.nether, "nether off: the rest active")
end
do
  local L, B = boot({global = with({["config.feature.copper"] = false})})
  eq(#L.refusals, 0, "copper off: no refusals")
  for _, id in ipairs({"copper_tools", "copper_oxidation", "copper_nugget", "chiseled_copper"}) do
    eq(B.plan.state[id].status, "off", id .. " off without copper")
    eq(B.plan.state[id].reason, "needs copper", id .. " reason")
  end
  check(L.off["recipe backport:name_tag_copper"], "no copper-nugget name tag without the nugget")
end
do   -- config file (no in-game value) is honoured; an in-game value wins over it
  local L, B = boot({config = {["backport.enabled"] = true, ["feature.trial_potions"] = false}})
  eq(B.plan.state.trial_potions.status, "off", "config file turns a feature off")
  eq(#B.plan.active, E.features - 1, "config file master on")
  local L2, B2 = boot({config = {["backport.enabled"] = true, ["feature.trial_potions"] = false},
                       global = {["config.feature.trial_potions"] = true}})
  eq(B2.plan.state.trial_potions.status, "active", "in-game setting wins over the config file")
end

------------------------------------------------------------------------ 4. no limits, no budgets
do
  local text = registered(boot({global = with()}))
  eq(registered(boot({global = with({["config.budget.items"] = 0, ["config.budget.blocks"] = 0})})), text,
    "an old saved budget value changes nothing")
  local f = assert(io.open(MOD .. "/mod.json", "r"))
  check(not f:read("a"):find("budget", 1, true), "the manifest has no budget settings")
  f:close()
end

------------------------------------------------------------------------ 5. settings never change what is registered
do
  local all = registered(boot({global = with()}))
  eq(registered(boot()), all, "master off registers the same content in the same order")
  eq(registered(boot({global = with({["config.update.nether"] = false, ["config.feature.copper"] = false})})), all,
    "switched-off updates and features register the same content in the same order")
end
do   -- everything both ways in one session, with nothing registered after boot
  local L, B = boot()
  local all = registered(L)
  for round = 1, 2 do
    L.menu_set("backport.enabled", true)
    eq(default_off(L.off), nil, "turning the main switch on makes everything available at once")
    eq(#_G.BACKPORT.plan.active, E.features, "every feature active at once")
    L.menu_set("feature.netherite_tools", false)
    check(L.off["item backport:netherite_pickaxe"], "a tool is hidden at once")
    local upgrades = 0
    for _, r in ipairs(L.reg.recipe) do
      if r.key:find("upgrade", 1, true) then upgrades = upgrades + (L.off["recipe " .. r.key] and 1 or 0) end
    end
    eq(upgrades, 5, "its 5 upgrade recipes go off at once")
    check(not L.off["item backport:netherite_ingot"], "other netherite content stays on")
    L.menu_set("feature.netherite_tools", true)
    eq(default_off(L.off), nil, "and everything comes back at once")
    L.menu_set("feature.trial_potions", false)
    eq(off_count(L, "brewing"), 3, "brewing goes off at once")
    L.menu_set("feature.trial_potions", true)
    L.menu_set("feature.tuff", false)
    check(L.off["worldgen backport:tuff_blobs"], "tuff generation goes off at once")
    L.menu_set("feature.tuff", true)
    L.menu_set("feature.copper", false)
    check(L.off["smelting backport:copper_ingot_from_ore"], "copper smelting goes off at once")
    L.menu_set("feature.copper", true)
    L.menu_set("backport.enabled", false)
    eq(off_count(L, "recipe"), E.recipe_sw, "turning the main switch off turns every recipe off at once (round " .. round .. ")")
    eq(registered(L), all, "nothing was registered or removed while playing")
  end
end
do   -- an older plugin without switches: content only, so nothing that cannot be turned off runs
  local L, B = boot({global = with(), old_host = true})
  eq(count(L, "item"), E.item, "old host: items are registered")
  eq(count(L, "block"), E.block, "old host: blocks are registered")
  for _, kind in ipairs({"recipe", "smelting", "brewing", "worldgen"}) do
    eq(count(L, kind), 0, "old host: no " .. kind .. " that could not be turned off")
  end
  L.lce.store.set_config("backport.enabled", false)
  L.subs.PlayerJoin({player = "p1", name = "p1"})
  eq(#L.chats, 0, "old host: behaviours still follow the saved settings")
end

------------------------------------------------------------------------ 6. no HUD menu; saved settings act without one
do
  local L, B = boot({global = with()})
  check(settings_key(L.keybinds) == nil, "no shortcut with everything on")
  check(L.keybinds["backport:spectator"] ~= nil, "the Spectator chord is registered")
  check(L.keybinds["backport:spectator_next"] and L.keybinds["backport:spectator_prev"], "the Spectator teleport chords are registered")
  do
    local sp = require("updates.vp_leftovers.spectator")
    eq(sp.next_player({"a", "b", "c"}, "a", 1), "b", "spectator hop: next")
    eq(sp.next_player({"a", "b", "c"}, "a", -1), "c", "spectator hop: previous wraps")
    eq(sp.next_player({"a"}, "a", 1), nil, "spectator hop: alone")
    eq(sp.next_player({"a", "b"}, "z", 1), nil, "spectator hop: unknown player")
    -- the game mode switcher (Java GameModeSwitcherScreen)
    eq(sp.next_mode("creative"), "survival", "switcher order: creative -> survival")
    eq(sp.next_mode("adventure"), "spectator", "switcher order: adventure -> spectator")
    eq(sp.next_mode("spectator"), "creative", "switcher order wraps")
    eq(sp.default_selected("adventure", "creative"), "adventure", "switcher opens on the previous mode")
    eq(sp.default_selected(nil, "creative"), "survival", "no previous mode: survival from creative")
    eq(sp.default_selected(nil, "survival"), "creative", "no previous mode: creative otherwise")
    L.players[#L.players + 1] = {handle = "pp", name = "PP", state = {gamemode = "survival", health = 20, alive = true, dimension = 0, x = 1, y = 2, z = 3}, slots = {}, effects = {}}
    local chord, apply = L.keybinds["backport:spectator"].fn, L.keybinds["backport:spectator_apply"].fn
    local real_live = L.keybinds
    chord({pressed = true, player = "pp", pad = 1})
    check(L.hud[0x5b4d00 + 16 + 1].text:find("Creative", 1, true) and L.hud[0x5b4d00 + 16 + 1].text:find(">", 1, true), "first press opens on Creative (previous mode defaults from Survival)")
    chord({pressed = false, player = "pp", pad = 1})
    eq(#L.gamemodes, 0, "releasing the D-pad changes nothing")
    chord({pressed = true, player = "pp", pad = 1})
    check(L.hud[0x5b4d00 + 16 + 2].text:find(">", 1, true), "second press highlights Survival")
    chord({pressed = true, player = "pp", pad = 1}); chord({pressed = true, player = "pp", pad = 1})
    check(L.hud[0x5b4d00 + 16 + 4].text:find(">", 1, true) and L.hud[0x5b4d00 + 16 + 4].text:find("Spectator", 1, true), "four presses reach Spectator")
    check(L.hud[0x5b4d00 + 1] == nil, "another pad draws nothing")
    apply({pressed = true, player = "pp", pad = 1})
    eq(#L.gamemodes, 0, "touching the Touchpad does not apply")
    apply({pressed = false, player = "pp", pad = 1})
    eq(L.gamemodes[1] and L.gamemodes[1][2], "spectator", "releasing the Touchpad applies the highlighted mode")
    check(next(L.hud) == nil, "the overlay is gone after release")
    chord({pressed = true, player = "pp", pad = 1})
    check(L.hud[0x5b4d00 + 16 + 2].text:find(">", 1, true), "reopens on the previous mode (Survival)")
    apply({pressed = false, player = "pp", pad = 1})
    eq(L.gamemodes[2] and L.gamemodes[2][2], "survival", "releasing applies the previous mode: back to Survival")
    L.players[#L.players] = nil
  end
  eq(B.model, nil, "no settings screen model")
  check(not pcall(require, "lib.ui"), "the HUD settings screen is gone")
  local text = L.commands.backport.fn({})
  check(next(L.screens) == nil, "/backport opens no screen")
  check(type(text) == "string" and text:find(("ON, %d active"):format(E.features), 1, true) ~= nil, "/backport says what is on")
  check(text:find("Mods menu", 1, true) ~= nil, "/backport points to the Mods menu")
  L.menu_set("feature.netherite_tools", false)
  text = L.commands.backport.fn({})
  check(text:find(("ON, %d active"):format(E.features - 1), 1, true) ~= nil, "/backport follows a change at once")
  check(not text:lower():find("restart", 1, true), "/backport never asks for a restart")
  L.menu_set("feature.netherite_tools", true)
  eq(next(L.screens), nil, "still no screen")
  -- live behaviour switch: turning oxidation off stops it at once
  L.place(1, 64, 1, "backport:copper", 0)
  local real = math.random
  math.random = function() return 0.0 end
  L.subs.BlockTick({level = "lv", x = 1, y = 64, z = 1})
  eq(L.world["1,64,1"].data, 1, "oxidation ages fresh copper")
  L.menu_set("feature.copper_oxidation", false)
  L.subs.BlockTick({level = "lv", x = 1, y = 64, z = 1})
  eq(L.world["1,64,1"].data, 1, "oxidation off acts at once")
  L.menu_set("feature.copper_oxidation", true)
  L.subs.BlockTick({level = "lv", x = 1, y = 64, z = 1})
  eq(L.world["1,64,1"].data, 2, "oxidation back on acts at once")
  math.random = real
end

------------------------------------------------------------------------ 7. behaviours
do
  local L, B = boot({global = with()})
  local ox
  for _, d in ipairs(B.defs) do if d.id == "copper_oxidation" then ox = d end end
  eq(ox.next_stage(0, 0.0426), 1, "fresh copper ages below 0.0569*0.75")
  eq(ox.next_stage(0, 0.0427), nil, "fresh copper keeps above 0.0569*0.75")
  eq(ox.next_stage(1, 0.05), 2, "exposed ages below 0.0569")
  eq(ox.next_stage(3, 0.0), nil, "oxidized is final")
  eq(ox.next_stage(7, 0.0), nil, "oxidized cut copper is final")
  eq(ox.next_stage(8, 0.0), 9, "chiseled copper ages")
  -- ChangeOverTimeBlock neighbour rule (lib.weathering, Java getNextState): younger within Manhattan 4 stops it,
  -- otherwise f = (older + 1) / (older + same + 1) and the odds are f * f * (0.75 when fresh)
  do
    local W = require("lib.weathering")
    local function fresh_world() for k in pairs(L.world) do L.world[k] = nil end end
    fresh_world()
    L.place(0, 64, 0, "backport:copper", 1)
    check(W.changes("lv", 0, 64, 0, 1, 0.05, 0.99), "alone: only the first roll matters (f = 1)")
    check(not W.changes("lv", 0, 64, 0, 1, 0.06, 0.0), "alone: the first roll must be below 0.0569")
    check(not W.changes("lv", 0, 64, 0, 3, 0.0, 0.0), "oxidized never changes")
    L.place(4, 64, 0, "backport:copper", 0)
    check(not W.changes("lv", 0, 64, 0, 1, 0.0, 0.0), "a younger block at Manhattan 4 stops the change")
    fresh_world(); L.place(0, 64, 0, "backport:copper", 1); L.place(3, 64, 2, "backport:copper", 0)
    check(W.changes("lv", 0, 64, 0, 1, 0.0, 0.0), "a younger block at Manhattan 5 does not count")
    fresh_world(); L.place(0, 64, 0, "backport:copper", 1)
    for i = 1, 3 do L.place(i, 64, 0, "backport:copper", 1) end     -- 3 same-stage neighbours: f = 1/4, f*f = 1/16
    check(W.changes("lv", 0, 64, 0, 1, 0.0, 0.0624), "3 same neighbours: odds 1/16 (changes below)")
    check(not W.changes("lv", 0, 64, 0, 1, 0.0, 0.0626), "3 same neighbours: odds 1/16 (keeps above)")
    fresh_world(); L.place(0, 64, 0, "backport:copper", 0)
    L.place(1, 64, 0, "backport:copper", 2); L.place(0, 65, 0, "backport:copper", 3)
    check(W.changes("lv", 0, 64, 0, 0, 0.0, 0.7499), "2 older neighbours, fresh: f = 1, odds 0.75")
    check(not W.changes("lv", 0, 64, 0, 0, 0.0, 0.7501), "fresh keeps above 0.75 * f * f")
    fresh_world(); L.place(0, 64, 0, "backport:copper", 1); L.place(1, 64, 0, "backport:copper", 8)   -- chiseled stage 0: younger
    check(not W.changes("lv", 0, 64, 0, 1, 0.0, 0.0), "chiseled / cut copper count as ageing neighbours too")
    fresh_world()
  end
  eq(ox.scraped(0), nil, "fresh copper cannot be scraped")
  eq(ox.scraped(6), 5, "scraping weathered cut copper")
  -- axe scrape through BlockUse
  L.place(2, 64, 2, "backport:copper", 3)
  L.players[1] = {handle = "P", name = "Steve", effects = {}, slots = {[0] = {item_id = 279, count = 1}},
                  state = {name = "Steve", selected_slot = 0, health = 20, x = 0, y = 64, z = 0, alive = true}}
  eq(L.subs.BlockUse({level = "lv", x = 2, y = 64, z = 2, player = "P"}), true, "axe use is consumed")
  eq(L.world["2,64,2"].data, 2, "axe scrapes one stage")
  eq(L.damaged, 1, "axe takes 1 damage")
  L.players[1].slots[0] = {item_id = 1, count = 1}
  check(not L.subs.BlockUse({level = "lv", x = 2, y = 64, z = 2, player = "P"}), "no axe: click not consumed")
  eq(L.world["2,64,2"].data, 2, "no axe: unchanged")
  -- trial potions
  local tp
  for _, d in ipairs(B.defs) do if d.id == "trial_potions" then tp = d end end
  eq(tp.silverfish_count(0.5, 0.1), 0, "infested 90% nothing")
  eq(tp.silverfish_count(0.05, 0.2), 1, "infested 1 silverfish")
  eq(tp.silverfish_count(0.05, 0.9), 2, "infested 2 silverfish")
  -- Java placement: count 2 (roll < 0.5) / 3, 15 random cube cells, a web is not chosen above another chosen cell
  do
    local function rolls(list) local n = 0; return function() n = n + 1; return list[n] or 0.5 end end
    local ok = function(x, y, z) return y == 64 end
    local cells = tp.web_cells(0, 64, 0, ok, rolls({0.1, 0.0, 0.5, 0.0, 0.9, 0.5, 0.0, 0.5, 0.5, 0.5, 0.5, 0.0}))
    eq(#cells, 2, "weaving: 2 cobwebs for a low first roll")
    eq(table.concat(cells[1], ","), "-1,64,-1", "weaving: the first candidate is the cube corner picked by the rolls")
    cells = tp.web_cells(0, 64, 0, ok, rolls({0.9}))
    eq(#cells, 1, "weaving: 3 wanted but only the one cell (all draws hit the same cell) exists")
    eq(#tp.web_cells(0, 64, 0, function() return false end, rolls({0.1})), 0, "weaving: nothing without sturdy ground")
    local stacked = tp.web_cells(0, 64, 0, function(x, y, z) return y >= 63 and y <= 65 end, function() return 0.5 end)
    eq(#stacked, 1, "weaving: the same cell is never taken twice")
    check(tp.STURDY[1] and tp.STURDY[2] and not tp.STURDY[0] and not tp.STURDY[8], "stone is sturdy, air and water are not")
    check(tp.REPLACEABLE[0] and tp.REPLACEABLE[31] and not tp.REPLACEABLE[1], "air and tall grass are replaceable, stone is not")
  end
  local real = math.random
  math.random = function() return 0.0 end
  L.subs.ServerTick({tick = 1})
  L.subs.EffectTick({entity = "zombie", effect = "backport:infested", effect_id = 40})
  L.subs.EffectTick({entity = "zombie", effect = "backport:oozing", effect_id = 41})
  L.subs.EntityDamage({entity = "zombie", level = "lv", x = 5, y = 64, z = 5, amount = 2})
  eq(#L.spawned, 1, "infested hurt spawns a silverfish (roll 0)")
  eq(L.spawned[1] and L.spawned[1].key, "minecraft:silverfish", "silverfish key")
  L.subs.EntityDamage({entity = "skeleton", level = "lv", x = 5, y = 64, z = 5, amount = 2})
  eq(#L.spawned, 1, "no effect, no silverfish")
  L.subs.EntityDeath({entity = "zombie", level = "lv", x = 5, y = 64, z = 5})
  eq(#L.spawned, 3, "oozing death spawns two slimes")
  eq(#L.nbt, 2, "both slimes set to medium")
  eq(L.nbt[1] and L.nbt[1][2], "{Size:1}", "medium slime SNBT")
  L.subs.EntityDeath({entity = "zombie", level = "lv", x = 5, y = 64, z = 5})
  eq(#L.spawned, 3, "a dead entity is forgotten")
  -- players: hurt detection by health polling
  L.players[1].effects["backport:infested"] = true
  for t = 2, 8 do L.subs.ServerTick({tick = t}) end
  L.players[1].state.health = 15
  L.players[1].state.x, L.players[1].state.y, L.players[1].state.z = 0.5, 64.0, -3.7
  for t = 9, 12 do L.subs.ServerTick({tick = t}) end
  eq(#L.spawned, 4, "infested player hurt spawns a silverfish")
  -- weaving on a player death
  L.players[1].effects["backport:weaving"] = true
  for gx = 18, 22 do for gz = 18, 22 do L.place(gx, 69, gz, "minecraft:stone", 0) end end   -- sturdy ground under the player
  do local n = 0; math.random = function() n = n + 1; return (n * 0.37) % 1 end end
  L.subs.PlayerDeath({player = "P", level = "lv", x = 20.5, y = 70.0, z = 20.25})
  math.random = function() return 0.0 end
  local webs = 0
  for _, b in pairs(L.world) do if b.key == "minecraft:web" then webs = webs + 1 end end
  check(webs >= 2 and webs <= 3, "weaving places 2-3 cobwebs (" .. webs .. ")")
  math.random = real
  eq(B.bus.errors, 0, "no handler raised an error (" .. tostring(L.logs[#L.logs]) .. ")")
end

------------------------------------------------------------------------ 8. bus and hash
do
  local Bus = require("lib.bus")
  local logs = {}
  local b = Bus.new(function(s) logs[#logs + 1] = s end)
  local ran = 0
  b:on("X", "a", function() error("boom") end)
  b:on("X", "b", function() ran = ran + 1; return true end)
  b:on("X", "c", function() ran = ran + 1 end)
  local subs = {}
  eq(b:install(function(ev, fn) subs[ev] = fn; return true end), 1, "one subscription per event")
  eq(subs.X({}), true, "any true cancels")
  eq(ran, 2, "an error does not stop the other handlers")
  check(logs[1] and logs[1]:find("boom", 1, true) ~= nil, "handler error logged")
  local S = require("lib.settings")
  eq(S.hash({"b", "a"}), S.hash({"a", "b"}), "hash ignores order")
  check(S.hash({"a"}) ~= S.hash({"a", "b"}), "hash changes with the set")
end

------------------------------------------------------------------------ 8b. recipe grid
do
  local R = require("lib.registry")
  local g = R.grid3({"a", "b", "c", "d"}, 2, 2)
  eq(table.concat({tostring(g[1]), tostring(g[2]), tostring(g[3]), tostring(g[4]), tostring(g[5])}, ","), "a,b,false,c,d", "2x2 in the 3-wide grid")
  eq(#g, 5, "trailing empty cells dropped")
  local v = R.grid3({"x", "y"}, 1, 2)
  eq(tostring(v[1]) .. "," .. tostring(v[4]) .. "," .. #v, "x,y,4", "1x2 column")
end

------------------------------------------------------------------------ 9. catalog consistency
do
  local C = require("lib.catalog")
  local seen, groups = {}, {}
  for _, u in ipairs(C.UPDATES) do groups[u.id] = true end
  local L, B = boot({global = with()})
  for i, d in ipairs(B.defs) do
    eq(C.FEATURES[i], d.update .. "/" .. d.id, "feature file path matches its id and group")
    check(groups[d.update], d.id .. ": known update group")
    for _, need in ipairs(d.needs or {}) do check(seen[need], d.id .. ": needs " .. need .. " earlier in the catalog") end
    check(type(d.title) == "string" and #d.title <= 24, d.id .. ": short title")
    seen[d.id] = true
  end
end

------------------------------------------------------------------------ beehive: harvesting angers the bees
do
  local hive = require("updates.buzzy_bees.beehive")
  local saved = rawget(_G, "lce")
  local targets = {}
  local entries = {
    {key = "backport:bee", entity = "in", x = 10.5, y = 64.2, z = 20.5},     -- inside the hive at 10 64 20
    {key = "backport:bee", entity = "near", x = 15.0, y = 66.0, z = 25.0},
    {key = "backport:bee", entity = "far", x = 30.0, y = 64.0, z = 20.0},    -- outside the 8-block box
    {key = "backport:bee", entity = "busy", x = 12.0, y = 64.0, z = 20.0},   -- already has a target
    {key = "minecraft:pig", entity = "pig", x = 11.0, y = 64.0, z = 20.0},
  }
  _G.lce = {world = {nearby = function() return entries end},
            entity = {set_target = function(m, t) targets[m] = t; return 0 end,
                      get_target = function(m) if m == "busy" then return "someone" end return nil end}}
  eq(hive.anger_nearby_bees(nil, 10, 64, 20, "player"), 2, "harvest: bees in the box with no target are angered")
  check(targets["in"] == "player" and targets["near"] == "player" and not targets["far"] and not targets["busy"] and not targets["pig"],
        "harvest: only bees, inside the 8/6/8 box, without a target")
  targets = {}
  entries[1].x = 11.5   -- nobody inside the hive
  eq(hive.anger_nearby_bees(nil, 10, 64, 20, "player"), 0, "harvest: an empty hive angers nobody (hiveContainsBees)")
  _G.lce = saved
end

------------------------------------------------------------------------ dispenser: shears and bottles on a full hive
do   -- a hive broken with Silk Touch keeps its bees and honey level in the item (the pure parts; the world glue needs a console)
  local H = require("updates.buzzy_bees.beehive")
  eq(H.carry_tag(2, 5), "{BackportHive:{Bees:2s,Honey:5b}}", "hive item tag")
  eq(H.item_tag_merge(3, 0), "{Item:{tag:{BackportHive:{Bees:3s,Honey:0b}}}}", "hive item entity merge")
  local b, h = H.read_tag(3.0, 4); check(b == 3 and h == 4, "hive tag read back")
  b, h = H.read_tag(9, 9); check(b == 3 and h == 5, "at most 3 bees and honey level 5 (BeehiveBlockEntity.MAX_OCCUPANTS)")
  check(H.read_tag(nil, 2) == nil and H.read_tag(0, 2) == nil, "no bees, no restore")
end
do
  local D = require("updates.buzzy_bees.dispenser_hive")
  eq(D.default, true, "dispenser hive: on with the main switch")
  local world, drops, sets = {}, {}, {}
  local env = {ids = {shears = 11, bottle = 12, honey_bottle = 13},
               state = function(_, x, y, z) return world[x .. "," .. y .. "," .. z] end,
               set_block = function(_, x, y, z, key, data) sets[#sets + 1] = {x, y, z, key, data} end,
               drop_item = function(_, x, y, z, key, n) drops[#drops + 1] = {x, y, z, key, n} end}
  world["5,64,5"] = {key = "backport:beehive_honey_5", data = 3}
  world["6,64,5"] = {key = "backport:beehive_honey_4", data = 3}
  world["7,64,5"] = {key = "minecraft:stone", data = 0}
  local function ev(item, tx, aux, count) return {level = "L", item = item, tx = tx, ty = 64, tz = 5, aux = aux, count = count,
                                                  out_item = item, out_aux = aux, out_count = count, rem_item = 0, rem_aux = 0, rem_count = 0} end
  local e = ev(11, 5, 7, 1)
  check(D.shot(e, env), "shears on a full hive are handled")
  eq(#drops, 1, "shears: honeycomb dropped"); eq(drops[1][5], 3, "shears: 3 honeycomb"); eq(drops[1][4], "backport:honeycomb", "shears: honeycomb item")
  eq(e.out_aux, 8, "shears lose 1 durability"); eq(e.out_count, 1, "shears stay")
  eq(sets[1][4], "backport:beehive", "the hive is back at level 0"); eq(sets[1][5], 3, "same facing")
  e = ev(11, 5, 237, 1); check(D.shot(e, env), "last durability"); eq(e.out_count, 0, "shears break at 238 damage")
  e = ev(12, 5, 0, 4); check(D.shot(e, env), "a bottle on a full hive is handled")
  eq(e.out_count, 3, "one bottle used"); eq(e.rem_item, 13, "the honey bottle is the remainder"); eq(e.rem_count, 1, "one honey bottle")
  e = ev(12, 5, 0, 1); check(D.shot(e, env), "the last bottle")
  eq(e.out_item, 13, "the honey bottle takes the slot"); eq(e.out_count, 1, "one honey bottle in the slot"); eq(e.rem_count, 0, "no remainder")
  e = ev(11, 6, 0, 1); check(not D.shot(e, env), "a hive below level 5: stock behaviour")
  e = ev(12, 7, 0, 1); check(not D.shot(e, env), "another block: stock behaviour")
  e = ev(99, 5, 0, 1); check(not D.shot(e, env), "another item: stock behaviour")
  e = ev(11, 8, 0, 1); check(not D.shot(e, env), "no block state: stock behaviour")
end

------------------------------------------------------------------------ dispenser: horse saddle, armour and carpet
do
  local H = require("updates.vp_leftovers.dispenser_horse")
  eq(H.default, true, "dispenser horse: on with the main switch")
  local list = {{key = "minecraft:horse", entity = "far", x = 12.8, y = 64, z = 20.5}, {key = "minecraft:donkey", entity = "donkey", x = 10.6, y = 64, z = 20.4},
                {key = "minecraft:llama", entity = "llama", x = 10.5, y = 64, z = 20.5}, {key = "minecraft:pig", entity = "pig", x = 10.5, y = 64, z = 20.5}}
  local env = {ids = {saddle = 5, armor = {[6] = true}, carpet = 7}, nearby = function() return list end}
  local function ev(item) return {item = item, tx = 10, ty = 64, tz = 20, count = 3, out_count = 3} end
  local e = ev(5); check(H.shot(e, env), "a saddle goes to the donkey in the block (not the far horse, the llama or the pig)")
  eq(e.equip_entity, "donkey", "the donkey"); eq(e.equip_kind, 2, "horse saddle"); eq(e.out_count, 2, "one saddle used")
  check(not H.shot(ev(6), env), "horse armour: a donkey takes none, the horse is out of the box")
  list[1].x = 10.7; e = ev(6); check(H.shot(e, env), "horse armour on the horse in the block"); eq(e.equip_kind, 3, "body armour"); eq(e.equip_entity, "far", "the horse")
  e = ev(7); check(H.shot(e, env), "a carpet goes to the llama"); eq(e.equip_entity, "llama", "the llama"); eq(e.equip_kind, 3, "body armour")
  check(not H.shot(ev(8), env), "another item: stock"); list = {{key = "minecraft:pig", entity = "pig", x = 10.5, y = 64, z = 20.5}}
  check(not H.shot(ev(5), env), "no horse in front: stock")
end

------------------------------------------------------------------------ crafter: CrafterBlock.dispenseFrom
do
  local C = require("updates.tricky_trials.crafter")
  eq(C.blocks[1].storage_slots, 9, "crafter: the 3x3 inventory"); eq(#C.recipes[1].cells, 9, "crafter: 3x3 recipe"); eq(C.recipes[1].cells[5], "minecraft:crafting_table", "crafter: crafting table in the middle")
  eq(C.items[1].max_stack, 1, "crafter: the slot marker does not stack")
  local function new_env(slots, room_left)
    local E = {added = {}, dropped = {}, sets = {}, events = {}, slots = slots}
    E.get = function(x, y, z, s) return slots[s] end
    E.set = function(x, y, z, s, i, a, c) E.sets[#E.sets + 1] = {s, i, a, c} end
    E.add = function(x, y, z, i, a, c) E.added[#E.added + 1] = {x, y, z, i, a, c}; return room_left(c) end
    E.drop = function(x, y, z, i, a, c) E.dropped[#E.dropped + 1] = {x, y, z, i, a, c} end
    E.event = function(t, x, y, z, d) E.events[#E.events + 1] = {t, x, y, z, d} end
    E.remainder = function(item) return item == 9 and 10 or nil end
    E.marker = 99
    return E
  end
  local slots = {}
  for i = 0, 8 do slots[i] = {item = 0, aux = 0, count = 0} end
  slots[0] = {item = 5, aux = 0, count = 3}; slots[4] = {item = 6, aux = 2, count = 1}; slots[8] = {item = 9, aux = 0, count = 2}   -- 9 = a milk bucket
  slots[2] = {item = 99, aux = 0, count = 1}   -- a disabled slot
  local env = new_env(slots, function(c) return 0 end)
  env.match = function(cells)
    eq(#cells, 9, "crafter: nine cells"); check(cells[1] and cells[1].item == 5 and cells[2] == false and cells[5].item == 6, "crafter: filled cells carry their stacks, empty ones are false")
    eq(cells[3], false, "crafter: a disabled slot is empty to the recipe")
    return {item = 77, aux = 1, count = 4}
  end
  eq(C.craft(env, 10, 64, 20, 5), "crafted", "crafter: a recipe crafts")
  eq(env.added[1][1], 11, "crafter: the result goes into the block in front (east)"); eq(env.added[1][4], 77, "crafter: the result item"); eq(env.added[1][6], 4, "crafter: the result count")
  eq(#env.added, 2, "crafter: the empty bucket the milk leaves goes into the container too"); eq(env.added[2][4], 10, "crafter: the bucket"); eq(#env.dropped, 0, "crafter: nothing dropped while everything fits")
  eq(#env.sets, 3, "crafter: one item from every filled slot, the marker left alone"); for _, st in ipairs(env.sets) do check(st[1] ~= 2, "crafter: the disabled slot is never used up") end
  eq(env.events[1][1], 1049, "crafter: the craft sound"); eq(env.events[2][1], 2010, "crafter: the output puff"); eq(env.events[2][5], 5, "crafter: toward the facing")
  -- a container that only takes part of it: the rest is dropped (HopperBlockEntity.addItem returns the remainder)
  local env2 = new_env({[0] = {item = 5, aux = 0, count = 3}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0},
                        {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}},
                       function(c) return 1 end)
  env2.match = function() return {item = 77, aux = 0, count = 4} end
  eq(C.craft(env2, 10, 64, 20, 1), "crafted", "crafter: facing up"); eq(env2.dropped[1][2], 65, "crafter: the rest drops above"); eq(env2.dropped[1][6], 1, "crafter: the part that did not fit")
  -- nothing in front: it all drops
  local env3 = new_env({[0] = {item = 5, aux = 0, count = 1}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0},
                        {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}, {item = 0, aux = 0, count = 0}},
                       function() return nil end)
  env3.match = function() return {item = 77, aux = 0, count = 2} end
  C.craft(env3, 0, 64, 0, 3); eq(env3.dropped[1][6], 2, "crafter: no container in front, the whole result drops"); eq(env3.dropped[1][3], 1, "crafter: south is z + 1")
  eq(env3.sets[1][4], 0, "crafter: 1 -> 0 empties the slot")
  -- no recipe: the fail sound, no change
  local env4 = new_env({[0] = {item = 5, aux = 0, count = 1}}, function() return 0 end)
  for i = 1, 8 do env4.slots[i] = {item = 0, aux = 0, count = 0} end
  env4.match = function() return nil end
  eq(C.craft(env4, 0, 64, 0, 2), "nothing", "crafter: no recipe, no change"); eq(env4.events[1][1], 1050, "crafter: the fail sound"); eq(#env4.sets, 0, "crafter: nothing taken")
  eq(C.craft({get = function() return nil end}, 0, 64, 0, 2), "nothing", "crafter: an unreadable container does nothing")
  eq(C.craft(env, 0, 64, 0, 9), "nothing", "crafter: no direction")
  -- a pulse shorter than the 4-tick delay still crafts once (CrafterBlock.neighborChanged schedules the tick, tick() never looks at the signal)
  do
    local L = boot({global = with()})
    L.place(5, 64, 5, "backport:crafter", 5)
    local crafted = 0
    lce.container = lce.container or {}
    function lce.container.get(x, y, z, s) return {item = s == 0 and 5 or 0, aux = 0, count = s == 0 and 2 or 0} end
    function lce.container.set() end
    function lce.container.add() return 0 end
    function lce.container.level_event() end
    lce.recipe = lce.recipe or {}
    function lce.recipe.match() crafted = crafted + 1; return {item = 77, aux = 0, count = 1} end
    local id = lce.resolve_block("backport:crafter")
    L.power["5,64,5"] = true
    L.subs.BlockNeighbor({level = "lv", x = 5, y = 64, z = 5, block = id})
    eq(L.world["5,64,5"].data & 8, 8, "crafter pulse: the edge sets TRIGGERED")
    L.power["5,64,5"] = nil
    L.subs.BlockNeighbor({level = "lv", x = 5, y = 64, z = 5, block = id})
    eq(L.world["5,64,5"].data & 8, 0, "crafter pulse: the fall clears TRIGGERED")
    for t = 1, 6 do L.subs.ServerTick({tick = t}) end
    eq(crafted, 1, "crafter pulse: the scheduled tick still crafts, once")
  end
  -- the disabled-slot click (lce:container_click, the dispenser menu's click on the server)
  do
    local sets, state = {}, {key = "backport:crafter", data = 5}
    local saved = _G.lce
    _G.lce = {resolve_item = function(k) return k == "backport:crafter_slot_marker" and 900 or 0 end, resolve_block = function() return 77 end,
      block_state = function() return state end,
      container = {set = function(x, y, z, slot, item, aux, count) sets[#sets + 1] = {x, y, z, slot, item, aux, count}; return 0 end}}
    local handlers = {}
    C.behaviour({live = function() return true end, on = function(ev, fn) handlers[ev] = fn end})
    local click = handlers.ContainerClick
    check(click, "crafter: listens to ContainerClick")
    local function ev(t) local e = {has_container = true, level = "L", x = 3, y = 64, z = 4, slot = 2, container_slot = 2, button = 0, click_type = 0,
                                   item = 0, aux = 0, count = 0, carried = 0, carried_aux = 0, carried_count = 0}
      for k, v in pairs(t) do e[k] = v end return e end
    eq(click(ev({})), true, "crafter: an empty slot clicked with an empty cursor is swallowed")
    eq(sets[1][4], 2, "crafter: ... slot 2"); eq(sets[1][5], 900, "crafter: ... takes the marker"); eq(sets[1][7], 1, "crafter: ... one of it")
    eq(click(ev({item = 900, count = 1})), true, "crafter: a click on a disabled slot is swallowed")
    eq(sets[2][5], 0, "crafter: ... an empty-handed pickup click enables it again"); eq(sets[2][7], 0, "crafter: ... count 0")
    eq(click(ev({item = 900, count = 1, click_type = 1})), true, "crafter: a quick move of the marker is swallowed")
    eq(#sets, 2, "crafter: ... and changes nothing")
    eq(click(ev({item = 900, count = 1, carried = 5, carried_count = 2})), true, "crafter: an item on the cursor cannot go into a disabled slot")
    eq(#sets, 2, "crafter: ... and changes nothing")
    eq(click(ev({carried = 5, carried_count = 2})), nil, "crafter: an item put into an empty slot is the stock click")
    eq(click(ev({item = 5, count = 3})), nil, "crafter: a filled slot is the stock click")
    eq(click(ev({click_type = 1})), nil, "crafter: only a plain click toggles")
    eq(click(ev({has_container = false})), nil, "crafter: the player's own slots are the stock click")
    eq(click(ev({container_slot = 9})), nil, "crafter: only the nine crafter slots")
    state = {key = "minecraft:dispenser", data = 5}
    eq(click(ev({})), nil, "crafter: a dispenser's click is the stock click")
    _G.lce = saved
    eq(#sets, 2, "crafter: nothing else was written")
  end
end

------------------------------------------------------------------------ dispenser: water bottles and mud
do
  local W, Mud = require("updates.caves_cliffs_1.dispenser_water_bottle"), require("updates.wild.dispenser_mud")
  eq(W.default, true, "dispenser water: on with the main switch"); eq(Mud.default, true, "dispenser mud: on with the main switch")
  local world, sets = {}, {}
  local env = {ids = {bottle = 12, potion = 13}, state = function(_, x) return world[x] end,
               set_block = function(_, x, y, z, key, data) sets[#sets + 1] = {x, key, data} end}
  world[1] = {key = "minecraft:water", data = 0}; world[2] = {key = "minecraft:flowing_water", data = 3}
  world[3] = {key = "minecraft:dirt", data = 0}; world[4] = {key = "minecraft:dirt", data = 2}; world[5] = {key = "minecraft:waterlily", data = 0}
  local function ev(item, tx, aux, count) return {level = "L", item = item, tx = tx, ty = 64, tz = 0, aux = aux, count = count,
        out_item = item, out_aux = aux, out_count = count, rem_item = 0, rem_aux = 0, rem_count = 0} end
  local e = ev(12, 1, 0, 3); check(W.shot(e, env), "bottle on water"); eq(e.out_count, 2, "one bottle used"); eq(e.rem_item, 13, "water bottle is the remainder"); eq(e.rem_aux, 0, "aux 0")
  e = ev(12, 2, 0, 1); check(W.shot(e, env), "flowing water too"); eq(e.out_item, 13, "the water bottle takes the slot"); eq(e.out_count, 1, "one"); eq(e.rem_count, 0, "no remainder")
  check(not W.shot(ev(12, 5, 0, 1), env), "a waterlily is not water"); check(not W.shot(ev(12, 3, 0, 1), env), "dirt is not water"); check(not W.shot(ev(13, 1, 0, 1), env), "a potion is not a bottle")
  e = ev(13, 3, 0, 2); check(Mud.shot(e, env), "water bottle on dirt"); eq(sets[1][2], "backport:mud", "dirt became mud"); eq(e.rem_item, 12, "glass bottle returned"); eq(e.out_count, 1, "one bottle used")
  e = ev(13, 3, 0, 1); check(Mud.shot(e, env), "last water bottle"); eq(e.out_item, 12, "the glass bottle takes the slot")
  check(not Mud.shot(ev(13, 4, 0, 1), env), "podzol is not convertible"); check(not Mud.shot(ev(13, 3, 16, 1), env), "other potions are not water")
  eq(#sets, 2, "only the two dirt shots set blocks")
end

------------------------------------------------------------------------ hand mud and moss bone meal (API 1.32 stock-item ItemUseOn)
do
  local H = require("updates.wild.hand_mud")
  local log = {}
  local st = {key = "minecraft:dirt", data = 0}
  local env = {potion = 373, state = function() return st end, set_block = function(_, x, y, z, k) log[#log + 1] = "set " .. k end,
    held = function() return {item_id = 373, aux = 0} end, creative = function() return false end,
    consume = function(_, n) log[#log + 1] = "consume " .. n end, give = function(_, k) log[#log + 1] = "give " .. k end,
    play = function() log[#log + 1] = "play" end}
  local function ev(face, item) return {item_id = item or 373, face = face, player = {}, level = "L", x = 1, y = 2, z = 3} end
  check(H.use(ev(1), env), "water bottle on dirt top"); eq(log[1], "set backport:mud", "mud"); eq(log[3], "consume 1", "bottle used"); eq(log[4], "give minecraft:glass_bottle", "glass bottle back")
  log = {}; check(H.use(ev(2), env), "on the side too")
  log = {}; check(not H.use(ev(0), env), "not on the underside (Java refuses DOWN)")
  check(not H.use(ev(1, 351), env), "not another stock item")
  st = {key = "minecraft:dirt", data = 2}; check(not H.use(ev(1), env), "podzol is not convertible")
  st = {key = "backport:rooted_dirt", data = 0}; check(H.use(ev(1), env), "rooted dirt converts")
  env.held = function() return {item_id = 373, aux = 16} end; check(not H.use(ev(1), env), "other potions are not water")
  env.held = function() return {item_id = 373, aux = 0} end; env.creative = function() return true end
  log = {}; check(H.use(ev(1), env), "creative"); eq(#log, 2, "creative uses nothing (set + play)")

  -- moss bone meal: a floor of moss with air above; every placed cell is a vegetation block on the moss, the floor stays
  local L = boot()
  local Mo = require("updates.caves_cliffs_1.moss_bonemeal")
  for x = -5, 5 do for z = -5, 5 do L.place(x, 63, z, "backport:moss_block", 0) end end
  local allowed = {["backport:azalea"] = true, ["backport:flowering_azalea"] = true, ["backport:moss_carpet"] = true}
  local placed = 0
  for _ = 1, 40 do L.world["0,64,0"] = nil; check(Mo.bonemeal("L", 0, 63, 0), "bone meal on moss") end
  for x = -5, 5 do for z = -5, 5 do
    local b = L.world[x .. ",64," .. z]
    if b then placed = placed + 1; check(allowed[b.key] or b.key == "minecraft:tallgrass" or b.key == "minecraft:double_plant", "vegetation key " .. b.key) end
    check(L.world[x .. ",63," .. z].key == "backport:moss_block", "moss floor stays")
    if math.abs(x) > 3 or math.abs(z) > 3 then check(not b, "nothing beyond radius 3") end
  end end
  check(placed > 5, "vegetation grew")
  L.place(0, 64, 0, "backport:moss_carpet", 0); check(not Mo.bonemeal("L", 0, 63, 0), "no bone meal when the cell above is not air")
end

------------------------------------------------------------------------ dispenser: saddle on a pig
do
  local Sd = require("updates.vp_leftovers.dispenser_saddle")
  eq(Sd.default, true, "dispenser saddle: on with the main switch")
  local PIG = 0x2d680003
  local list = {}
  local env = {ids = {saddle = 5}, nearby = function() return list end}
  local function ev(item, count) return {item = item, tx = 10, ty = 64, tz = 20, count = count, out_count = count} end
  list = {{type_mask = PIG, entity = "far", x = 12.4, y = 64, z = 20.5}, {type_mask = PIG, entity = "near", x = 10.6, y = 64, z = 20.4},
          {type_mask = 0x2d680004, entity = "cow", x = 10.5, y = 64, z = 20.5}, {type_mask = PIG, entity = "above", x = 10.5, y = 65.2, z = 20.5}}
  local e = ev(5, 3); check(Sd.shot(e, env), "a pig in the block in front")
  eq(e.equip_entity, "near", "the pig in the box (not the far one, the cow or the one above)"); eq(e.equip_kind, 1, "pig saddle"); eq(e.out_count, 2, "one saddle used")
  check(not Sd.shot(ev(6, 1), env), "another item: stock"); list = {{type_mask = PIG, entity = "far", x = 12.4, y = 64, z = 20.5}}
  check(not Sd.shot(ev(5, 1), env), "no pig in front: stock")
end

------------------------------------------------------------------------ copper bulb: Java's checkAndFlip
do
  local bulb = require("updates.tricky_trials.copper_bulb")
  local K = bulb.KIND
  local off = K["backport:copper_bulb"]
  eq(bulb.flip(off, false), nil, "bulb: no signal, no change")
  eq(bulb.flip(off, true), "backport:copper_bulb_lit_powered", "bulb: a rising edge lights it and marks it powered")
  for _, blk in ipairs(bulb.blocks) do   -- the native swaps are checkAndFlip
    local k = bulb.KIND[blk.key]
    eq(blk.when_powered, bulb.flip(k, true), "bulb swap on power: " .. blk.key)
    eq(blk.when_unpowered, bulb.flip(k, false), "bulb swap off power: " .. blk.key)
  end
  eq(bulb.flip(K["backport:copper_bulb_lit_powered"], true), nil, "bulb: holding the signal does nothing")
  eq(bulb.flip(K["backport:copper_bulb_lit_powered"], false), "backport:copper_bulb_lit", "bulb: the falling edge keeps the light")
  eq(bulb.flip(K["backport:copper_bulb_lit"], true), "backport:copper_bulb_powered", "bulb: the next rising edge turns it off")
  eq(bulb.flip(K["backport:waxed_oxidized_copper_bulb"], true), "backport:waxed_oxidized_copper_bulb_lit_powered", "bulb: waxed / oxidized keep their kind")
  eq(bulb.aged(K["backport:copper_bulb_lit"], 0.0), "backport:exposed_copper_bulb_lit", "bulb: ageing keeps the light")
  eq(bulb.aged(K["backport:copper_bulb"], 0.05), nil, "bulb: fresh copper ages at 0.0569 x 0.75")
  eq(bulb.aged(K["backport:exposed_copper_bulb"], 0.05), "backport:weathered_copper_bulb", "bulb: later stages at 0.0569")
  eq(bulb.aged(K["backport:waxed_copper_bulb"], 0.0), nil, "bulb: waxed bulbs never age")
  eq(bulb.aged(K["backport:oxidized_copper_bulb"], 0.0), nil, "bulb: oxidized is the last stage")
  local lit, unlit
  for _, b in ipairs(bulb.blocks) do
    if b.key == "backport:weathered_copper_bulb_lit" then lit = b end
    if b.key == "backport:weathered_copper_bulb" then unlit = b end
  end
  check(lit and lit.light_emission == 8 and lit.comparator_output == 15 and lit.no_item and lit.drop == "backport:weathered_copper_bulb",
        "bulb: lit weathered gives light 8, comparator 15, drops the unlit item")
  check(unlit and not unlit.light_emission and unlit.comparator and not unlit.comparator_output and not unlit.no_item, "bulb: unlit has comparator 0 and an item")
end


------------------------------------------------------------------------ lightning rod (Java 1.17) and the lightning half of WeatheringCopper
do
  local rod = require("updates.caves_cliffs_1.lightning_rod")
  local W = require("lib.weathering")
  local K = rod.KIND
  eq(#rod.blocks, 16, "rod: 4 stages x plain / waxed x unpowered / powered")
  local by = {}
  for _, b in ipairs(rod.blocks) do by[b.key] = b end
  local fresh, on = by["backport:lightning_rod"], by["backport:lightning_rod_on"]
  check(fresh and on, "rod: fresh rod and its powered state exist")
  check(fresh.rod and fresh.placement == 4 and fresh.family == "backport:lightning_rod" and fresh.redstone_signal == 0 and not fresh.no_item and fresh.random_tick,
        "rod: an axis block, the unpowered half of its family, an item, ages")
  check(on.rod and on.redstone_signal == 15 and on.no_item and on.drop == "backport:lightning_rod" and on.family == fresh.family, "rod: the powered half gives 15 and drops the rod")
  check(fresh.hardness_milli == 3000 and fresh.resistance_milli == 6000 and fresh.harvest_tool == "pickaxe" and fresh.harvest_tier == 2, "rod: Java hardness 3, resistance 6, stone pickaxe")
  check(not by["backport:waxed_oxidized_lightning_rod"].random_tick and not by["backport:oxidized_lightning_rod"].random_tick and by["backport:exposed_lightning_rod"].random_tick,
        "rod: waxed and oxidized rods do not age")
  -- RodBlock: 6..10 by 16 along the facing; one set per facing D U N S W E
  eq(#fresh.variant_boxes, 6, "rod: one box set per facing")
  local function box(set) return table.concat(fresh.variant_boxes[set][1], ",") end
  eq(box(1), "6,0,6,10,16,10", "rod: down box"); eq(box(2), "6,0,6,10,16,10", "rod: up box")
  eq(box(3), "6,6,0,10,10,16", "rod: north box"); eq(box(4), "6,6,0,10,10,16", "rod: south box")
  eq(box(5), "0,6,6,16,10,10", "rod: west box"); eq(box(6), "0,6,6,16,10,10", "rod: east box")
  eq(#rod.recipes, 5, "rod: one crafting recipe and four waxing recipes")
  local r1 = rod.recipes[1]
  check(r1.result == "backport:lightning_rod" and r1.width == 1 and r1.height == 3 and r1.cells[1] == "backport:copper_ingot" and r1.cells[2] == r1.cells[1] and r1.cells[3] == r1.cells[1],
        "rod: 3 copper ingots in a column")
  eq(rod.aged(K["backport:lightning_rod_on"], 0.0), "backport:exposed_lightning_rod_on", "rod: ageing keeps the power")
  eq(rod.aged(K["backport:lightning_rod"], 0.05), nil, "rod: fresh copper ages at 0.0569 x 0.75")
  eq(rod.aged(K["backport:waxed_lightning_rod"], 0.0), nil, "rod: waxed rods never age")
  eq(rod.previous(K["backport:weathered_lightning_rod_on"]), "backport:exposed_lightning_rod_on", "rod: one stage younger keeps the power")
  eq(rod.previous(K["backport:lightning_rod"]), nil, "rod: a fresh rod has no younger stage")
  eq(rod.first(K["backport:oxidized_lightning_rod_on"]), "backport:lightning_rod_on", "rod: getFirst")
  local E = {}
  for _, ev in ipairs({"LightningStrike", "BlockTick", "BlockUse"}) do E[ev] = true end

  -- shared.weathering on a fake world: the struck block goes back to fresh, the walks scrape the copper around it
  local world = {}
  local function key(x, y, z) return x .. "," .. y .. "," .. z end
  local fake = {
    block_state = function(_, x, y, z) return world[key(x, y, z)] end,
    set_block = function(_, x, y, z, k, d) world[key(x, y, z)] = {key = k, data = d, variant = d}; return 0 end,
  }
  local saved = _G.lce
  _G.lce = fake
  local handlers = {}
  W.providers = {}
  rod.behaviour({live = function() return true end, on = function(ev, fn) handlers[ev] = fn end})
  require("updates.caves_cliffs_1.copper_oxidation").behaviour({live = function() return true end, on = function() end})
  check(handlers.LightningStrike and handlers.BlockTick and handlers.BlockUse, "rod: listens to LightningStrike, BlockTick and BlockUse")
  local function seq(...) local q, i = {...}, 0; return function(n) i = i + 1; local v = q[i]; assert(v and v < n, "rng(" .. n .. ") got " .. tostring(v) .. " at " .. i); return v end end
  world = {[key(5, 70, 5)] = {key = "backport:oxidized_lightning_rod_on", data = 4}}
  -- rng(3) = 0 -> 3 walks; each walk is rng(8) = 0 -> 1 step, then the step's trials (three rng(3) each: offsets - 1)
  local function q(t, ...) for _, v in ipairs({...}) do t[#t + 1] = v end return t end
  local self_trial, miss = {1, 1, 1}, {}
  for _ = 1, 10 do q(miss, 1, 1, 1) end
  -- a struck rod: every trial lands on itself (an unwaxed rod: copper), so each walk takes one step and stops
  local rng = q({0}, 0, 1, 1, 1, 0, 1, 1, 1, 0, 1, 1, 1)
  check(W.strike(fake, nil, 5, 70, 5, seq(table.unpack(rng))), "weathering: a struck rod starts the walks")
  eq(world[key(5, 70, 5)].key, "backport:lightning_rod_on", "weathering: the struck oxidized rod is fresh again, still powered")
  eq(world[key(5, 70, 5)].data, 4, "weathering: and keeps its axis")
  -- a waxed rod is not changed but the walks go on; the copper block east of it (palette stage 2) loses a stage (offsets +1, 0, 0)
  world = {[key(5, 70, 5)] = {key = "backport:waxed_oxidized_lightning_rod", data = 0}, [key(6, 70, 5)] = {key = "backport:copper", data = 2}}
  rng = q({0}, 0, 2, 1, 1); q(rng, 0); for _ = 1, 10 do q(rng, 1, 1, 1) end; q(rng, 0); for _ = 1, 10 do q(rng, 1, 1, 1) end
  check(W.strike(fake, nil, 5, 70, 5, seq(table.unpack(rng))), "weathering: a waxed rod still starts the walks")
  eq(world[key(5, 70, 5)].key, "backport:waxed_oxidized_lightning_rod", "weathering: waxed copper is not scraped")
  eq(world[key(6, 70, 5)].data, 1, "weathering: the walk scrapes one stage off the copper it steps on")
  -- an oxidized copper block above fresh copper: the struck block is fresh again, the walk steps on the fresh block (up) and changes nothing
  world = {[key(5, 70, 5)] = {key = "backport:copper", data = 3}, [key(5, 71, 5)] = {key = "backport:copper", data = 0}}
  rng = q({0}, 0, 1, 2, 1, 0, 1, 1, 1, 0, 1, 1, 1)
  W.strike(fake, nil, 5, 70, 5, seq(table.unpack(rng)))
  eq(world[key(5, 70, 5)].data, 0, "weathering: a struck oxidized copper block is fresh again")
  eq(world[key(5, 71, 5)].data, 0, "weathering: fresh copper stays fresh")
  eq(W.strike(fake, nil, 9, 70, 9, seq()), false, "weathering: an air block (or any other) is not struck copper")
  -- the strike event runs the walk once however many features listen (they share the event table)
  world = {[key(5, 70, 5)] = {key = "backport:weathered_lightning_rod", data = 0}}
  local ev = {level = 1, x = 5, y = 70, z = 5}
  handlers.LightningStrike(ev); local after = world[key(5, 70, 5)].key
  eq(after, "backport:lightning_rod", "weathering: the event handler applies it"); check(ev.weathered, "weathering: and marks the event handled")
  world = {[key(5, 70, 5)] = {key = "backport:weathered_lightning_rod", data = 0}}
  handlers.LightningStrike(ev); eq(world[key(5, 70, 5)].key, "backport:weathered_lightning_rod", "weathering: a second listener does nothing")
  -- a feature that is off provides nothing
  W.providers = {}
  rod.behaviour({live = function() return false end, on = function() end})
  eq(W.strike(fake, nil, 5, 70, 5, seq()), false, "weathering: an inactive feature's blocks are not scraped")
  _G.lce = saved
  W.providers = {}
end


------------------------------------------------------------------------ sculk sensors and the vibration system (lib/vibrations.lua)
do
  local V = require("lib.vibrations")
  local sensor = require("updates.wild.sculk_sensor")
  eq(#sensor.blocks, 17 * 5, "sculk: inactive, cooldown and 15 active strengths for the sensor and for each of the calibrated sensor's four facings")
  check(sensor.KIND["backport:calibrated_sculk_sensor_east_active_5"].kind.back == 4 and sensor.KIND["backport:calibrated_sculk_sensor_south"].kind.back == 2 and sensor.KIND["backport:calibrated_sculk_sensor"].kind.back == 3, "sculk: the calibrated sensor reads the block behind it (opposite of its facing)")
  local by = {}
  for _, b in ipairs(sensor.blocks) do by[b.key] = b end
  local on7 = by["backport:sculk_sensor_active_7"]
  check(on7 and on7.redstone_signal == 7 and #on7.variants == 16 and on7.comparator_output[11] == 10 and on7.no_item and on7.drop == "backport:sculk_sensor",
        "sculk: an active block gives its strength and the comparator reads the frequency (the variant)")
  check(by["backport:sculk_sensor"].comparator and not by["backport:sculk_sensor"].no_item and by["backport:sculk_sensor"].boxes[1][5] == 8, "sculk: the item is the inactive block, half height")
  eq(sensor.recipes[1].cells[2], "backport:amethyst_shard", "sculk: calibrated = a sensor between three shards")
  eq(V.FREQ.step, 1, "vibration: step 1"); eq(V.FREQ.block_destroy, 12, "vibration: block_destroy 12"); eq(V.FREQ.explode, 15, "vibration: explode 15")
  eq(V.FREQ.entity_damage, 7, "vibration: damage 7"); eq(V.FREQ.container_open, 10, "vibration: container_open 10"); eq(V.FREQ.lightning_strike, 14, "vibration: lightning 14")
  eq(V.strength(0, 8), 15, "vibration: strength at the sensor"); eq(V.strength(4, 8), 8, "vibration: halfway"); eq(V.strength(8, 8), 1, "vibration: at the edge, at least 1")

  local world, log = {}, {}
  local function put(x, y, z, key, data) world[x .. "," .. y .. "," .. z] = {key = key, data = data or 0} end
  local env
  env = {
    listener = function(_, x, y, z) local b = world[x .. "," .. y .. "," .. z]; local d = b and sensor.KIND[b.key]
      return d and {range = d.kind.range, active_ticks = d.kind.active, calibrated = d.kind.calibrated} end,
    can_activate = function(_, x, y, z) return sensor.KIND[world[x .. "," .. y .. "," .. z].key].phase == "inactive" end,
    input = function() return env.signal or 0 end,
    occluder = function(_, x, y, z) local b = world[x .. "," .. y .. "," .. z]; return b ~= nil and b.key == "wool" end,
    alive = function() return true end,
    activate = function(_, x, y, z, f, p) local d = sensor.KIND[world[x .. "," .. y .. "," .. z].key]; put(x, y, z, sensor.key_of(d.kind, "active", p), f); log[#log + 1] = ("on %d f%d p%d"):format(V_tick or 0, f, p); return true end,
    cooldown = function(_, x, y, z) local d = sensor.KIND[world[x .. "," .. y .. "," .. z].key]; put(x, y, z, sensor.key_of(d.kind, "cooldown")); return true end,
    deactivate = function(_, x, y, z) local d = sensor.KIND[world[x .. "," .. y .. "," .. z].key]; put(x, y, z, sensor.key_of(d.kind, "inactive")); return true end,
  }
  local function phase(x, y, z) return sensor.KIND[world[x .. "," .. y .. "," .. z].key].phase end
  local function run(n) for _ = 1, n do V.step(env) end end
  V.reset(); world = {}; put(0, 64, 0, "backport:sculk_sensor"); V.register(1, 0, 64, 0)
  eq(V.emit(env, 1, "step", 3.5, 64.5, 0.5), 1, "sculk: a step 3 blocks away is heard")
  eq(V.emit(env, 1, "step", 9.5, 64.5, 0.5), 0, "sculk: 9 blocks is out of range"); eq(V.emit(env, 1, "not_an_event", 1.5, 64.5, 0.5), 0, "sculk: only game events with a frequency")
  eq(V.emit(env, 1, "block_place", 0.5, 64.5, 0.5), 0, "sculk: the sensor's own cell is not heard")
  run(2); eq(phase(0, 64, 0), "inactive", "sculk: the vibration is still travelling (3 ticks)")
  run(1); eq(phase(0, 64, 0), "active", "sculk: it arrives after floor(distance) ticks")
  eq(world["0,64,0"].data, 1, "sculk: the frequency is the variant"); eq(world["0,64,0"].key, "backport:sculk_sensor_active_" .. V.strength(3, 8), "sculk: strength from the distance")
  eq(V.emit(env, 1, "step", 1.5, 64.5, 0.5), 0, "sculk: an active sensor hears nothing")
  run(29); eq(phase(0, 64, 0), "active", "sculk: active for 30 ticks")
  run(1); eq(phase(0, 64, 0), "cooldown", "sculk: then cooldown")
  eq(V.emit(env, 1, "step", 1.5, 64.5, 0.5), 0, "sculk: a cooling sensor hears nothing")
  run(9); eq(phase(0, 64, 0), "cooldown", "sculk: cooldown lasts 10 ticks"); run(1); eq(phase(0, 64, 0), "inactive", "sculk: and it listens again (40 ticks in all)")
  -- wool between event and sensor
  put(1, 64, 0, "wool"); eq(V.emit(env, 1, "step", 5.5, 64.5, 0.5), 0, "sculk: wool in the way stops the vibration"); world["1,64,0"] = nil
  eq(V.emit(env, 1, "block_destroy", 0.5, 66.5, 4.5), 1, "sculk: air does not")
  run(5); eq(world["0,64,0"].data, 12, "sculk: a block break is frequency 12")
  -- the closest of two simultaneous vibrations wins
  V.reset(); world = {}; put(0, 64, 0, "backport:sculk_sensor"); V.register(1, 0, 64, 0)
  V.emit(env, 1, "step", 4.5, 64.5, 0.5); V.emit(env, 1, "entity_die", 4.9, 64.5, 0.5); run(4)
  eq(world["0,64,0"].data, 1, "sculk: of vibrations arriving together the closest is chosen (floor ties: the nearer one)") 
  -- calibrated: range 16, only the frequency on its input (0 = everything)
  V.reset(); world = {}; put(0, 64, 0, "backport:calibrated_sculk_sensor"); V.register(1, 0, 64, 0)
  eq(V.emit(env, 1, "step", 12.5, 64.5, 0.5), 1, "calibrated: hears 12 blocks")
  env.signal = 6; V.reset(); V.register(1, 0, 64, 0)
  eq(V.emit(env, 1, "step", 4.5, 64.5, 0.5), 0, "calibrated: frequency 1 is not the 6 on its input")
  eq(V.emit(env, 1, "entity_interact", 4.5, 64.5, 0.5), 1, "calibrated: frequency 6 is")
  run(4); eq(world["0,64,0"].data, 6, "calibrated: it activated with frequency 6"); run(10); eq(phase(0, 64, 0), "cooldown", "calibrated: active for 10 ticks")
  env.signal = nil
  -- a listener that was removed is forgotten
  V.reset(); world = {}; put(0, 64, 0, "backport:sculk_sensor"); V.register(1, 0, 64, 0); world["0,64,0"] = nil
  eq(V.emit(env, 1, "step", 1.5, 64.5, 0.5), 0, "sculk: a broken sensor hears nothing"); eq(next(V.state().listeners[1]), nil, "sculk: and is dropped from the registry")
  -- a refused change is retried; work on a level out of reach waits
  V.reset(); world = {}; put(0, 64, 0, "backport:sculk_sensor"); V.register(1, 0, 64, 0)
  local reach = false; local alive0 = env.alive; env.alive = function() return reach end
  V.emit(env, 1, "step", 1.5, 64.5, 0.5); run(3); eq(phase(0, 64, 0), "inactive", "sculk: nothing happens while the level is out of reach")
  reach = true; run(1); eq(phase(0, 64, 0), "active", "sculk: it happens once the level is reachable"); env.alive = alive0
end


------------------------------------------------------------------------ sculk catalyst / shrieker / vein, darkness, warden
do
  local G = require("updates.wild.sculk_growth")
  local Wd = require("updates.wild.warden")
  local function seq(...) local q, i = {...}, 0; return function(n) i = i + 1; local v = q[i]; assert(v and v < n, "rng(" .. n .. ") got " .. tostring(v)); return v end end
  eq(#G.blocks, 2 + 4 + 4, "sculk: catalyst + bloom, four shriekers, 4 vein blocks (63 face sets as data values)")
  do local k, d = G.vein_key(5); eq(G.vein_mask({key = k, data = d}), 5, "sculk: vein key/data <-> faces") end
  do local k, d = G.vein_key(37); eq(k, "backport:sculk_vein_2", "set 37 is group 2"); eq(d, 5, "... data 5") end
  check(G.SHRIEK_KIND["backport:sculk_shrieker_can_summon_shrieking"].can_summon and G.SHRIEK_KIND["backport:sculk_shrieker_can_summon_shrieking"].shrieking, "sculk: shrieker states")
  -- SculkBlock.attemptUseCharge
  local charge, grew = G.use_charge(0, false, true, seq())
  eq(charge, 0, "spread: no charge, nothing happens")
  charge, grew = G.use_charge(25, false, true, seq(0, 3, 5))        -- decay roll 0, growth roll 3 < 25, 1-in-11 roll 5: a sensor
  check(charge == 15 and grew == "sensor", "spread: a growth costs 10 charge")
  charge, grew = G.use_charge(25, false, true, seq(0, 3, 0))
  check(charge == 15 and grew == "shrieker", "spread: 1 in 11 growths is a shrieker")
  charge, grew = G.use_charge(5, false, true, seq(0, 9))            -- 9 >= 5: no growth, still pays the cost
  check(charge == 0 and grew == nil, "spread: a failed growth roll still costs 10 (to 0)")
  charge = G.use_charge(25, true, true, seq(0, 0))                  -- close to the catalyst: decays by 1 on the 1-in-5
  eq(charge, 24, "spread: within 4 blocks of the catalyst there is no growth")
  charge = G.use_charge(25, true, true, seq(0, 3))
  eq(charge, 25, "spread: and usually no decay")
  -- warning levels
  local t = G.new_tracker()
  check(G.tracker_warn(t) and t.level == 1 and t.cooldown == 200, "warden: the first shriek raises the level and starts the 200 tick cooldown")
  check(not G.tracker_warn(t), "warden: not again during the cooldown")
  for _ = 1, 200 do G.tracker_tick(t) end
  for i = 2, 4 do check(G.tracker_warn(t) and t.level == i, "warden: level " .. i); t.cooldown = 0 end
  check(not G.tracker_warn(t) and t.level == 4, "warden: level 4 is the top")
  t.since = 11999; G.tracker_tick(t); eq(t.level, 3, "warden: the level falls every 12000 ticks")
  eq(G.xp_for("minecraft:zombie", seq()), 5, "xp: a zombie gives 5"); eq(G.xp_for("minecraft:cow", seq(1)), 2, "xp: an animal gives 1-3"); eq(G.xp_for("minecraft:villager", seq()), 0, "xp: a villager none")
  -- the warden's anger and sonic boom
  local st = Wd.new_state()
  Wd.hear(st, "alex", 10); eq(Wd.tick_anger(st), nil, "warden: 10 anger is not enough")
  for _ = 1, 8 do Wd.hear(st, "alex", 10) end; eq(Wd.tick_anger(st), "alex", "warden: above 80 it targets the player")
  st.anger.alex = 50; eq(Wd.tick_anger(st), "alex", "warden: and keeps the target until anger is below 40")
  st.anger.alex = 39; eq(Wd.tick_anger(st), nil, "warden: below 40 it lets go")
  st.anger = {alex = 100}; st.target = "alex"
  eq(Wd.tick_boom(st, 2), nil, "boom: not within 3 blocks"); check(st.boom == nil, "boom: not started")
  Wd.tick_boom(st, 10); check(st.boom == 0, "boom: started at 10 blocks")
  local fired
  for i = 1, Wd.BOOM_WINDUP do if Wd.tick_boom(st, 10) == "boom" then fired = i end end
  eq(fired, 34, "boom: lands on tick 34")
  for _ = 1, Wd.BOOM_TOTAL - Wd.BOOM_WINDUP do Wd.tick_boom(st, 10) end
  check(st.boom == nil and st.rest == Wd.BOOM_REST, "boom: rests 100 ticks after the 60")
  local ps = Wd.new_state()
  Wd.pose_start(ps, "emerge")
  local id, ended = Wd.pose_tick(ps); check(id == 1 and not ended, "warden: emerge is model state 1")
  for _ = 1, 132 do Wd.pose_tick(ps) end; id, ended = Wd.pose_tick(ps); check(id == 0 and ended and ps.pose == nil, "warden: the pose ends after 134 ticks")
  Wd.pose_start(ps, "roar"); eq(Wd.pose_tick(ps), 3, "warden: roar is state 3"); check(Wd.FROZEN.roar and not Wd.FROZEN.attack, "warden: it stands still while roaring, not while attacking")
  local MS = require("lib.model_state")
  local id, kd, st = MS.decode(MS.encode(1234, 0, 3)); check(id == 1234 and kd == 0 and st == 3, "model_state: payload round trip")
  check(MS.decode(MS.encode(5, 0, 16)) == nil and MS.decode(MS.encode(5, 2, 31)) == nil and MS.decode(MS.encode(5, 8, 0)) == nil and MS.decode(MS.encode(5, 7, 10)) == nil and select(3, MS.decode(MS.encode(5, 7, 9))) == 9 and select(2, MS.decode(MS.encode(5, 4, 255))) == 4, "model_state: out of range values are refused")
  check(MS.decode("x") == nil and MS.decode(MS.encode(5, 0, 3):sub(1, 5)) == nil, "model_state: short payloads are refused")
  -- tall worlds for remote players: the Lua side only moves the plugin's byte strings
  do
    local TN = require("lib.tall_net")
    local Bus = require("lib.bus")
    local saved = {lce.tall_net_recv, lce.tall_net_hello, lce.tall_net_serve, lce.tall_net_pop, lce.tall_net_request, lce.register_channel, lce.send_payload, lce.send_to_server}
    local b0 = Bus.new(function() end)
    lce.tall_net_recv = nil
    check(TN.install(b0) == false and #b0.order == 0, "tall_net: without the plugin nothing is subscribed")
    local sent, recvd, served = {}, {}, {}
    lce.register_channel = function() return 0 end
    lce.send_payload = function(p, ch, d) sent[#sent + 1] = {p, ch, d}; return 0 end
    lce.send_to_server = function(ch, d) sent[#sent + 1] = {"server", ch, d}; return 0 end
    lce.tall_net_recv = function(d) recvd[#recvd + 1] = d; return true end
    lce.tall_net_hello = function() return "H" end
    lce.tall_net_serve = function(r) served[#served + 1] = r; return {"c1", "c2"} end
    local tiles = {"t1", "t2"}
    lce.tall_net_pop = function() return table.remove(tiles, 1) end
    local req = {"0123456789"}
    lce.tall_net_request = function() return table.remove(req, 1) end
    local b = Bus.new(function() end)
    check(TN.install(b) == true, "tall_net: installs with the plugin")
    b:dispatch("PlayerJoin", {player = "P1"})
    check(#sent == 1 and sent[1][1] == "P1" and sent[1][2] == "backport:tall" and sent[1][3] == "H", "tall_net: HELLO goes to the joining player")
    b:dispatch("CustomPayload", {channel = "other:x", data = "0123456789", player = "P2"})
    b:dispatch("CustomPayload", {channel = "backport:tall", data = "short", player = "P2"})
    b:dispatch("CustomPayload", {channel = "backport:tall", data = "0123456789", player = "P2"})
    sent = {}
    b:dispatch("ServerTick", {})
    check(#served == 1 and sent[1][1] == "P2" and sent[1][3] == "c1" and sent[2][3] == "c2", "tall_net: a request is answered to its sender only")
    check(#sent == 2, "tall_net (legacy shim): no tile broadcast any more, the core transport sends them")
    b:dispatch("ClientPayload", {channel = "backport:tall", data = "frame"})
    b:dispatch("ClientPayload", {channel = "other:x", data = "frame2"})
    check(#recvd == 1 and recvd[1] == "frame", "tall_net: only its own channel is handed to the plugin")
    sent = {}
    b:dispatch("ClientTick", {})
    check(#sent == 0, "tall_net (legacy shim): the client's requests belong to the core transport")
    lce.tall_net_recv, lce.tall_net_hello, lce.tall_net_serve, lce.tall_net_pop, lce.tall_net_request, lce.register_channel, lce.send_payload, lce.send_to_server = table.unpack(saved, 1, 8)
  end
  -- creaking: it freezes while a player within 12 blocks looks at it; breeze shooting cycle; wind push; Bad Omen -> Trial Omen length
  local Cr = require("updates.garden_awakens.creaking")
  local vx, vy, vz = Cr.view(0, 0); check(math.abs(vz - 1) < 1e-9 and math.abs(vx) < 1e-9, "creaking: yaw 0 looks south")
  vx = Cr.view(90, 0); check(vx < -0.99, "creaking: yaw 90 looks west")
  check(Cr.can_move(0.5, 64, 5.5, {{x = 0.5, y = 65.6, z = 0.5, yaw = 0, pitch = 0}}) == false, "creaking: a player looking at it within range freezes it")
  check(Cr.can_move(0.5, 64, 5.5, {{x = 0.5, y = 65.6, z = 0.5, yaw = 180, pitch = 0}}), "creaking: it moves when the player looks away")
  check(Cr.can_move(0.5, 64, 20.5, {{x = 0.5, y = 65.6, z = 0.5, yaw = 0, pitch = 0}}), "creaking: out of the 12 block range it moves")
  local Br = require("updates.tricky_trials.breeze")
  local bs, fired, jumps, shots = {}, 0, 0, 0
  for _ = 1, 400 do local st, act = Br.step(bs, 100); if act == "fire" then fired = fired + 1 end if act == "jump" then jumps = jumps + 1 end if st == Br.STATE.shoot then shots = shots + 1 end end
  check(fired >= 3 and fired <= 5 and jumps >= 2, "breeze: shoot, rest, leap, repeat (" .. fired .. " shots, " .. jumps .. " leaps)")
  local jx, jy, jz = Br.jump_velocity(10, 0, 10, 45); check(math.abs(jx - jy) < 1e-9 and jz == 0 and math.abs(jx - 1.0 * math.cos(math.rad(45))) < 1e-9, "breeze: leap speed min(1.4, 0.06 * d + 0.4) at the angle")
  eq(Br.step({}, 1e6), 0, "breeze: out of range it does not shoot")
  local Wn = require("lib.wind")
  local px, py, pz = Wn.push(0, 0, 0, 1.5, 0, 0, 3.0); check(math.abs(px - 0.75 * 1.22) < 1e-9 and py == 0, "wind: knockback (1 - d / 2r) * 1.22 away from the centre")
  eq(Wn.push(0, 0, 0, 7, 0, 0, 3.0), 0, "wind: nothing beyond 2 * radius")
  local fl = Wn.new_flights(); Wn.launch(fl, "L", 0, 5, 0, 1, 0, 0, 0.7, 3.0, "me")
  local bursts = 0; for _ = 1, 30 do bursts = bursts + Wn.step(fl, function(_, x) return x >= 6 end, function() return {} end) end
  check(bursts == 1 and #fl == 0, "wind: a charge flies at 0.7 per tick and bursts on the first solid block")
  Wn.launch(fl, "L", 0, 5, 0, 1, 0, 0, 0.7, 3.0, "me"); for _ = 1, 150 do Wn.step(fl, function() return false end, function() return {} end) end
  eq(#fl, 0, "wind: a charge that hits nothing is gone after 100 ticks")
  local Bg = require("updates.tricky_trials.bogged")
  local dr = Bg.shear_drops(function(n) return 0 end); check(#dr == 2 and dr[1] == "minecraft:brown_mushroom", "bogged: shearing gives 2 mushrooms (2 rolls of brown or red)")
  local ED = require("lib.entity_data"); check(ED.get("ent1", "sheared") == nil, "entity_data: no NBT access, no flag")
  local Mc = require("updates.tricky_trials.mace")
  eq(Mc.damage_bonus(1), 4, "mace: 4 per block for the first 3"); eq(Mc.damage_bonus(3), 12, "mace: 12 at 3 blocks"); eq(Mc.damage_bonus(8), 22, "mace: 22 at 8 blocks (12 + 2 x 5)"); eq(Mc.damage_bonus(10), 24, "mace: 1 per block after 8")
  check(math.abs(Mc.knockback_power(1.5, 4) - 1.4) < 1e-9 and math.abs(Mc.knockback_power(1.5, 6) - 2.8) < 1e-9 and Mc.knockback_power(4, 4) == 0, "mace: knockback (3.5 - d) * 0.7, doubled above 5 blocks, none beyond 3.5")
  local lv = Mc.parse_enchants("[{id:16s,lvl:2s},{lvl:5s,id:100s}]"); check(lv[16] == 2 and lv[100] == 5, "mace: enchant list parse")
  local ex, red = Mc.breach_extra(10, 20, 0, 4); check(math.abs(red - (20 - 10 / 2) / 25) < 1e-9 and math.abs(ex - 10 * red * 0.6) < 1e-9, "mace: breach IV removes 60% of the armour reduction")
  eq(Mc.breach_extra(10, 0, 0, 3), 0, "mace: breach does nothing without armour")
  local px, py = Wn.push(0, 0, 0, 0, 1.62, 0, 3.5, 1.2); check(px == 0 and math.abs(py - (1 - 1.62 / 7) * 1.2) < 1e-9, "mace: wind burst launches the attacker up by (1 - d / 7) * multiplier")
  local Om = require("updates.tricky_trials.ominous_bottle")
  eq(Om.trial_omen_ticks(0), 18000, "ominous: Bad Omen I gives 18000 ticks of Trial Omen"); eq(Om.trial_omen_ticks(4), 90000, "ominous: Bad Omen V gives 5 x 18000")
  eq(#Om.items, 5, "ominous: five bottle levels")
  local ds = Wd.new_state()
  local dug; for i = 1, 1300 do if Wd.tick_dig(ds, false) == "dig" then dug = i break end end
  eq(dug, 1200, "warden: it digs after 1200 quiet ticks")
  Wd.hear(ds, nil, 0); ds.dig_cd = 5; Wd.hear(ds, "x", 1); eq(ds.dig_cd, 1200, "warden: a disturbance restarts the dig cooldown")
  ds.dig_cd = 3; for _ = 1, 50 do Wd.tick_dig(ds, true) end; eq(ds.dig_cd, 1200, "warden: a target keeps it above ground")
  eq(Wd.POSE_TICKS.dig, 100, "warden: Digging duration 100 ticks")
  eq(Wd.entities[1].max_health_milli, 500000, "warden: 500 health"); eq(Wd.entities[1].attack_damage_milli, 30000, "warden: 30 attack damage")
  local Dk = require("updates.wild.darkness")
  eq(Dk.effects[1].key, "backport:darkness", "darkness: registered")
  check(math.abs(Dk.scale(0, 1) - 0.45) < 1e-9 and Dk.scale(20, 1) < 1e-9 and Dk.scale(80, 1) > 0.449, "darkness: LightTexture.calculateDarknessScale (cos, 0.45, zero in the troughs)")
  eq(Dk.alpha(0, 1), 0x60, "darkness: full dimming is the viewport tint's maximum alpha"); eq(Dk.alpha(0, 0.5), 0x30, "darkness: gamma scales it")
end

do   -- Swift Sneak: leggings enchantment, registered only when its feature is (or was) on; walk speed scaled while sneaking
  local off = boot()
  check(not (off.enchantments and off.enchantments["backport:swift_sneak"]), "swift sneak: master off registers no enchantment")
  eq(next(off.global), nil, "swift sneak: master off writes no mark")
  local L = boot({global = ON})
  local e = L.enchantments and L.enchantments["backport:swift_sneak"]
  check(e ~= nil, "swift sneak: registered when on")
  eq(e.max_level, 3, "swift sneak: max level 3"); eq(e.applies_to, 512, "swift sneak: leggings only"); eq(e.treasure, true, "swift sneak: treasure")
  eq(e.weight, 1, "swift sneak: weight 1")
  eq(L.global["backport.ever.ench.backport:swift_sneak"], true, "swift sneak: ever mark")
  local after = boot({global = {["config.backport.enabled"] = false, ["backport.ever.ench.backport:swift_sneak"] = true}})
  check(after.enchantments and after.enchantments["backport:swift_sneak"], "swift sneak: stays registered after being switched off")
  _G.lce = L.lce   -- the later boots replaced it
  local S = require("updates.wild.swift_sneak")
  check(math.abs(S.speed_for(0.1, 1) - 0.15) < 1e-9 and math.abs(S.speed_for(0.1, 2) - 0.2) < 1e-9 and math.abs(S.speed_for(0.1, 3) - 0.25) < 1e-9, "swift sneak: 0.3 + 0.15 * level over 0.3")
  check(S.is_ours(0.15) and S.is_ours(0.25) and not S.is_ours(0.1) and not S.is_ours(0.13), "swift sneak: recognises its own speeds")
  eq(S.level_of("{ench:[{id:101s,lvl:2s}]}", 101), 2, "swift sneak: level read from the item tag")
  L.players[1] = {handle = "P", name = "Steve", effects = {}, slots = {[37] = {item_id = 300, count = 1, tag = "{ench:[{id:" .. L.lce.enchantment_info("backport:swift_sneak").id .. "s,lvl:3s}]}"}},
                  state = {name = "Steve", sneaking = true, health = 20, x = 0, y = 64, z = 0, alive = true}}
  L.subs.ServerTick({})
  check(math.abs(L.players[1].walk_speed - 0.25) < 1e-9, "swift sneak: level 3 sneaking walks at 2.5x")
  L.subs.ServerTick({}); check(math.abs(L.players[1].walk_speed - 0.25) < 1e-9, "swift sneak: applied once, not compounded")
  L.players[1].state.sneaking = false
  L.subs.ServerTick({}); check(math.abs(L.players[1].walk_speed - 0.1) < 1e-9, "swift sneak: speed restored when sneaking stops")
  L.players[1].walk_speed = 0.2
  L.subs.ServerTick({}); check(math.abs(L.players[1].walk_speed - 0.1) < 1e-9, "swift sneak: a speed left saved by a crash is reset")
end


do   -- Soul Speed: Java's soul_speed.json numbers and requirement term, the walk speed ability, boot wear
  local L = boot({global = ON})
  local e = L.enchantments and L.enchantments["backport:soul_speed"]
  check(e ~= nil, "soul speed: registered when on")
  eq(e.max_level, 3, "soul speed: max level 3"); eq(e.applies_to, 1024, "soul speed: boots only"); eq(e.treasure, true, "soul speed: treasure"); eq(e.weight, 1, "soul speed: weight 1")
  eq(e.min_cost, 10, "soul speed: min cost 10"); eq(e.min_step, 10, "soul speed: +10 per level"); eq(e.max_cost, 25, "soul speed: max cost 25"); eq(e.max_step, 10, "soul speed: max +10")
  _G.lce = L.lce
  local S = require("updates.nether.soul_speed")
  local function near(a, b) return math.abs(a - b) < 1e-9 end
  check(near(S.ratio(1), 1.405) and near(S.ratio(2), 1.51) and near(S.ratio(3), 1.615), "soul speed: 0.0405 + 0.0105 per level above the first over the 0.1 base")
  check(near(S.SAND_COMP, 0.454 / 0.7816), "soul speed: soul sand compensation is the ratio of the two steady speeds")
  check(near(S.multiplier(1, true), 1.405 / S.SAND_COMP) and S.multiplier(1, true) > S.multiplier(1, false), "soul speed: soul sand walkers are scaled up further")
  -- the requirement term: no vehicle, not flying, (active and (affected or airborne)) or (inactive and affected)
  check(S.requirement(false, false, false, true, true) == true, "soul speed: starts on a soul block")
  check(S.requirement(false, false, false, false, true) == false, "soul speed: not on ordinary ground")
  check(S.requirement(false, false, false, false, false) == false, "soul speed: a jump alone does not start it")
  check(S.requirement(true, false, false, false, false) == true, "soul speed: stays on in the air")
  check(S.requirement(true, false, false, false, true) == false, "soul speed: ends on landing on ordinary ground")
  check(S.requirement(true, true, false, true, true) == false and S.requirement(true, false, true, true, true) == false, "soul speed: flying or riding ends it")
  check(S.wears(true, true) and not S.wears(false, true) and not S.wears(true, false), "soul speed: boots wear on the ground over soul blocks only")
  local sand = L.lce.resolve_block("minecraft:soul_sand")
  local real_random = math.random; math.random = function() return 0.99 end   -- no wear while the walk speed is checked
  local ench = "{ench:[{id:" .. L.lce.enchantment_info("backport:soul_speed").id .. "s,lvl:2s}]}"
  L.players[1] = {handle = "P", name = "Alex", effects = {}, slots = {[36] = {item_id = 301, count = 1, tag = ench}},
                  state = {name = "Alex", health = 20, x = 0.5, y = 64, z = 0.5, alive = true, on_ground = true, riding = false, block_below = sand}}
  L.subs.ServerTick({})
  check(near(L.players[1].walk_speed, 0.1 * S.multiplier(2, true)), "soul speed: level 2 on soul sand scales the walk speed")
  L.subs.ServerTick({}); check(near(L.players[1].walk_speed, 0.1 * S.multiplier(2, true)), "soul speed: applied once, not compounded")
  L.players[1].state.x = 1.5; L.players[1].state.block_below = 0   -- steps on ordinary ground: location changed, active but grounded
  L.subs.ServerTick({}); check(near(L.players[1].walk_speed, 0.1), "soul speed: ordinary ground ends it and restores the base")
  L.players[1].state.on_ground = false; L.players[1].state.x = 2.5
  L.subs.ServerTick({}); check(near(L.players[1].walk_speed, 0.1), "soul speed: a jump on ordinary ground does not start it")
  L.players[1].state.block_below = sand; L.players[1].state.on_ground = true; L.players[1].state.x = 3.5
  L.subs.ServerTick({}); check(near(L.players[1].walk_speed, 0.1 * S.multiplier(2, true)), "soul speed: started again on soul sand")
  L.players[1].state.on_ground = false; L.players[1].state.block_below = 0; L.players[1].state.x = 4.5
  L.subs.ServerTick({}); check(near(L.players[1].walk_speed, 0.1 * S.multiplier(2, false)), "soul speed: in the air it stays on, without the sand compensation")
  L.players[1].state.riding = true; L.players[1].state.x = 5.5
  L.subs.ServerTick({}); check(near(L.players[1].walk_speed, 0.1), "soul speed: riding ends it")
  L.players[1].slots[36] = nil
  L.players[1].walk_speed = 0.1 * S.multiplier(1, false)
  L.subs.ServerTick({}); check(near(L.players[1].walk_speed, 0.1), "soul speed: a speed a crash left behind is reset")
  -- boot wear: chance 0.04 * level per location change on soul blocks
  L.players[1].slots[36] = {item_id = 301, count = 1, tag = ench}; L.players[1].state.riding = false; L.players[1].state.on_ground = true; L.players[1].state.block_below = sand
  math.random = function() return 0.0 end
  L.players[1].state.x = 7.5; L.subs.ServerTick({})
  eq(#L.slot_damage, 1, "soul speed: boots are damaged on a location change over soul sand"); eq(L.slot_damage[1][2], 36, "soul speed: the boots slot")
  math.random = function() return 0.99 end
  L.players[1].state.x = 8.5; L.subs.ServerTick({}); math.random = real_random
  eq(#L.slot_damage, 1, "soul speed: no damage when the 0.08 roll fails")
  -- swift sneak and soul speed share the ability without stomping each other
  local W = require("lib.walk_speed")
  L.players[1].walk_speed = nil
  W.set("P", "Alex", "swift_sneak", 1.5); W.set("P", "Alex", "soul_speed", 2.0)
  check(near(L.players[1].walk_speed, 0.3), "walk speed: multipliers of two sources multiply")
  W.set("P", "Alex", "swift_sneak", nil); check(near(L.players[1].walk_speed, 0.2), "walk speed: clearing one source keeps the other")
  W.set("P", "Alex", "soul_speed", nil); check(near(L.players[1].walk_speed, 0.1), "walk speed: clearing the last restores the base")
end

do   -- Bundles: Java's BundleContents rules, the encoding in the item NBT, and the click flows against a small fake inventory
  local L = boot({global = ON})
  _G.lce = L.lce
  local B = require("updates.bundles_of_bravery.bundle")
  local function fr(w) return w[1] .. "/" .. w[2] end
  eq(fr(B.item_weight({max = 64})), "1/64", "bundle: a 64-stack item weighs 1/64"); eq(fr(B.item_weight({max = 16})), "1/16", "bundle: a 16-stack item weighs 1/16")
  eq(fr(B.item_weight({max = 1})), "1/1", "bundle: an unstackable item weighs 1"); eq(fr(B.item_weight({max = 64, inner = {1, 2}})), "9/16", "bundle: a bundle weighs 1/16 plus its contents")
  local e = {}
  eq(B.try_insert(e, {id = 1, aux = 0, count = 64, max = 64}), 64, "bundle: 64 of a 64-stack item fill it"); eq(B.try_insert(e, {id = 2, aux = 0, count = 1, max = 64}), 0, "bundle: a full bundle takes nothing")
  e = {}
  eq(B.try_insert(e, {id = 1, aux = 0, count = 40, max = 64}), 40, "bundle: first stack")
  eq(B.try_insert(e, {id = 2, aux = 0, count = 5, max = 16}), 5, "bundle: second stack (5/16 = 20/64)")
  eq(B.try_insert(e, {id = 3, aux = 0, count = 1, max = 1}), 0, "bundle: an unstackable item needs the whole bundle empty (weight 1 > 4/64 free)")
  eq(B.try_insert(e, {id = 4, aux = 0, count = 64, max = 64}), 4, "bundle: only the room left is inserted (floor(4/64 / (1/64)) = 4)")
  eq(e[1].id, 4, "bundle: a new stack goes to the front"); eq(B.fullness(e), 64, "bundle: 64/64")
  e = {}
  B.try_insert(e, {id = 1, aux = 0, count = 3, max = 64}); B.try_insert(e, {id = 2, aux = 0, count = 3, max = 64}); B.try_insert(e, {id = 1, aux = 0, count = 2, max = 64})
  eq(#e, 2, "bundle: a matching stack merges"); eq(e[1].id, 1, "bundle: and moves to the front"); eq(e[1].count, 5, "bundle: the counts add up")
  B.try_insert(e, {id = 1, aux = 3, count = 1, max = 64, tag = "{ench:[]}"}); eq(#e, 3, "bundle: another damage or tag is another stack")
  local one = B.remove_one(e); eq(one.id, 1, "bundle: the first stack comes out"); eq(one.aux, 3, "bundle: the most recent one first"); eq(#e, 2, "bundle: removed")
  e = {}
  B.try_insert(e, {id = 7, aux = 12, count = 9, max = 64, tag = '{display:{Name:"a;b,c"}}'}); B.try_insert(e, {id = 8, aux = 0, count = 1, max = 1, inner = {3, 64}})
  local back = B.decode(B.encode(e))
  eq(#back, 2, "bundle: encoding round trip count"); eq(back[2].tag, '{display:{Name:"a;b,c"}}', "bundle: a tag with separators survives (length prefixed)")
  eq(back[1].id .. "/" .. fr(back[1].inner), "8/3/64", "bundle: the inner weight of a bundle survives"); eq(back[2].count, 9, "bundle: counts survive")
  eq(B.snbt_string('a"b\\c'), '"a\\"b\\\\c"', "bundle: SNBT strings escape quotes and backslashes")
  eq(#B.items, 17, "bundle: plain plus 16 dyed items"); eq(#B.recipes, 1 + 16 * 16, "bundle: a recipe for the plain bundle and every source to every other colour")
  -- the click flows
  local st = {slots = {}, cursor = nil, tags = {}}
  local ids = {bundle = L.lce.resolve_item("backport:bundle"), red = L.lce.resolve_item("backport:red_bundle")}
  check(ids.bundle > 0, "bundle: item registered")
  L.players[1] = {handle = "P", name = "Steve", effects = {}, slots = {}, state = {name = "Steve", selected_slot = 0, health = 20, alive = true}}
  local P = L.players[1]
  local function key_of(id) return id end
  local lcep = L.lce.player
  lcep.SLOT = lcep.SLOT or {CURSOR = 0x7020, CRAFT_GRID = 0x7000, CRAFT_RESULT = 0x7010}
  local function tag_text(t) return t and t.tag or nil end
  function lcep.get_slot(h, slot) local sl = P.slots[slot]; if not sl then return {item_id = 0, count = 0, aux = 0, has_tag = false}, 0 end
    return {item_id = sl.item_id, count = sl.count, aux = sl.aux or 0, has_tag = sl.tag ~= nil, max_stack = sl.max or 64, max_damage = 0}, 0 end
  function lcep.get_cursor() local c = P.cursor; if not c then return {item_id = 0, count = 0, aux = 0, has_tag = false}, 0 end
    return {item_id = c.item_id, count = c.count, aux = c.aux or 0, has_tag = c.tag ~= nil, max_stack = c.max or 64, max_damage = 0}, 0 end
  function lcep.set_cursor(h, item, count, aux) if item == nil then P.cursor = nil else P.cursor = {item_id = item, count = count, aux = aux or 0, max = P.maxof and P.maxof[item] or 64} end return true, 0 end
  function lcep.set_slot(h, slot, item, count, aux) P.slots[slot] = {item_id = item, count = count, aux = aux or 0, max = P.maxof and P.maxof[item] or 64}; return 0 end
  function lcep.clear_slot(h, slot) P.slots[slot] = nil; return 0 end
  local function stack_of(t) if type(t) == "table" and t.slot == L.lce.player.SLOT.CURSOR then return P.cursor end return P.slots[t.slot] end
  function L.lce.nbt.merge(t, snbt)
    local s = stack_of(t); if not s then return -3 end
    local b = snbt:match('^{Bundle:"(.*)"}$')
    if b then s.bundle = b:gsub('\\"', '"'):gsub("\\\\", "\\"); s.tag = s.tag or "{}"; s.has_tag = true
    elseif snbt:find("^{display:{Lore") then s.lore = snbt; s.tag = s.tag or "{}"
    else s.tag = snbt end
    return 0
  end
  function L.lce.nbt.value(t, path) local s = stack_of(t); if s and path == "Bundle" and s.bundle then return s.bundle, 0 end return nil, -3 end
  function L.lce.nbt.get(t, path) local s = stack_of(t); if not s then return nil, -3 end return s.tag or "{}", 0 end
  local function click(button, slot_idx, carried_stack)
    local sl = P.slots[slot_idx]
    return L.subs.InventoryClick({player = "P", menu = "inventory", slot = 9 + slot_idx, container_slot = slot_idx, has_container = false, button = button, click_type = 0,
      item = sl and sl.item_id or 0, aux = sl and sl.aux or 0, count = sl and sl.count or 0,
      carried = P.cursor and P.cursor.item_id or 0, carried_aux = P.cursor and P.cursor.aux or 0, carried_count = P.cursor and P.cursor.count or 0})
  end
  P.slots[10] = {item_id = ids.bundle, count = 1, max = 1}
  P.cursor = {item_id = 300, count = 30, aux = 0, max = 64}
  eq(click(0, 10), true, "bundle: left click with items on the cursor swallows the click")
  eq(P.cursor, nil, "bundle: all 30 fit and the cursor is empty")
  local ent = B.decode(P.slots[10].bundle); eq(#ent, 1, "bundle: stored in the item"); eq(ent[1].count, 30, "bundle: 30 stored")
  eq(P.slots[10].lore, '{display:{Lore:["Fullness: 30/64","30 items"]}}', "bundle: tooltip lore")
  P.cursor = {item_id = 301, count = 64, aux = 0, max = 64}
  click(0, 10); eq(P.cursor.count, 30, "bundle: only the room left (34) goes in"); eq(B.fullness(B.decode(P.slots[10].bundle)), 64, "bundle: full")
  P.cursor = nil; click(1, 10)   -- right click with an empty cursor: the first stack (the one just added) comes out
  eq(P.cursor.item_id, 301, "bundle: the most recently inserted stack comes out first"); eq(P.cursor.count, 34, "bundle: all of it")
  P.slots[11] = {item_id = 302, count = 20, max = 64}; P.cursor = {item_id = ids.bundle, count = 1, max = 1, bundle = P.slots[10].bundle, tag = "{}"}
  P.slots[10].bundle = B.encode({{id = 300, aux = 0, count = 10, max = 64}})
  click(0, 11)   -- a bundle on the cursor, left click on an item: it moves in
  eq(P.slots[11], nil, "bundle: the whole stack moved from the slot"); eq(#B.decode(P.cursor.bundle), 2, "bundle: now two stacks in the cursor bundle")
  P.cursor.bundle = B.encode({{id = 300, aux = 0, count = 5, max = 64}}); P.slots[12] = nil
  click(1, 12)   -- a bundle on the cursor, right click on an empty slot
  eq(P.slots[12] and P.slots[12].item_id, 300, "bundle: the first stack was put into the empty slot"); eq(P.slots[12].count, 5, "bundle: with its count")
  eq(#B.decode(P.cursor.bundle), 0, "bundle: and left the bundle")
  eq(L.subs.InventoryClick({player = "P", menu = "chest", slot = 3, container_slot = 3, has_container = true, button = 0, click_type = 0, item = 0, count = 0, carried = ids.bundle, carried_count = 1}), false,
     "bundle: chest slots are left to the stock click")
end


do   -- Recovery compass: Java's needle angle, 32 needle items, the last death per player
  local L = boot({global = ON})
  _G.lce = L.lce
  local R = require("updates.wild.recovery_compass")
  eq(#R.items, 33, "recovery compass: 32 needle items and the echo shard"); eq(#R.textures, 33, "recovery compass: a picture each")
  eq(R.frame_for(0, 0, 0, 0, 10), 0, "recovery compass: target straight ahead (facing south, target south)")
  eq(R.frame_for(0, 0, 0, -10, 0), 8, "recovery compass: target to the right (facing south, target west) is a quarter turn clockwise")
  eq(R.frame_for(0, 0, 0, 0, -10), 16, "recovery compass: target behind"); eq(R.frame_for(0, 0, 0, 10, 0), 24, "recovery compass: target to the left")
  eq(R.frame_for(0, 0, 90, -10, 0), 0, "recovery compass: facing west, target west is ahead")
  eq(R.frame_for(5, 5, 180, 5, 15), 16, "recovery compass: facing north, target south is behind")
  -- the tick: a death is stored, the compass takes the needle of its angle
  local stored = {}
  function L.lce.store.player_set(ev, k, v) stored[ev.name .. k] = v; return true, 0 end
  function L.lce.store.player_get(ev, k, d) local v = stored[ev.name .. k]; if v == nil then return d end return v end
  L.players[1] = {handle = "P", name = "Alex", effects = {}, slots = {}, state = {name = "Alex", health = 20, x = 0, y = 64, z = 0, yaw = 0, alive = true, dimension = "overworld"}}
  local ids = {}; for k = 0, 31 do ids[k] = L.lce.resolve_item(R.frame_key(k)) end
  check(ids[0] > 0 and ids[31] > 0 and ids[0] ~= ids[31], "recovery compass: the frame items resolve")
  L.players[1].slots[3] = {item_id = ids[0], count = 1, aux = 0}
  L.subs.PlayerDeath({name = "Alex", x = -10, y = 64, z = 0, dimension = "overworld", player = "P"})
  check(stored["Alexbackport_death"] and stored["Alexbackport_death"].x == -10, "recovery compass: the death is stored per player")
  for _ = 1, R.TICKS do L.subs.ServerTick({}) end
  eq(L.players[1].slots[3].item_id, ids[8], "recovery compass: the needle swings to the death (a quarter turn)")
  L.players[1].state.yaw = 90   -- turns west: now ahead
  for _ = 1, R.TICKS do L.subs.ServerTick({}) end
  eq(L.players[1].slots[3].item_id, ids[0], "recovery compass: and back as the holder turns")
  L.players[1].state.dimension = "nether"
  local seen = {}
  for _ = 1, 8 do for _ = 1, R.TICKS do L.subs.ServerTick({}) end; seen[L.players[1].slots[3].item_id] = true end
  local n = 0; for _ in pairs(seen) do n = n + 1 end
  check(n > 1, "recovery compass: in another dimension the needle spins")
end

do   -- Goat horn: an instrument picked on first use, a 7 second cooldown, the mod sound plays
  local L = boot({global = ON})
  _G.lce = L.lce
  local G = require("updates.caves_cliffs_1.goat")
  eq(#G.INSTRUMENTS, 8, "goat horn: Java's eight instruments"); eq(G.COOLDOWN, 140, "goat horn: 7 seconds")
  L.players[1] = {handle = "P", name = "Alex", effects = {}, slots = {}, state = {name = "Alex", health = 20, x = 1, y = 64, z = 2, selected_slot = 0, alive = true}}
  local horn = L.lce.resolve_item("backport:goat_horn")
  local n0 = #L.sounds
  L.subs.ItemUse({item_id = horn, player = "P", level = "lv"})
  eq(#L.sounds, n0 + 1, "goat horn: using it plays a sound"); check(L.sounds[#L.sounds]:find("^backport:goat_horn_"), "goat horn: the mod's horn sound")
  L.subs.ItemUse({item_id = horn, player = "P", level = "lv"}); eq(#L.sounds, n0 + 1, "goat horn: cooling down")
  for _ = 1, 140 do L.subs.ServerTick({}) end
  L.subs.ItemUse({item_id = horn, player = "P", level = "lv"}); eq(#L.sounds, n0 + 2, "goat horn: works again after 140 ticks")
end

do   -- Spyglass: right click looks through it (zoom x10 for this player, the scope on that pane), another right click, another slot or leaving ends it
  local L = boot({global = ON})
  _G.lce = L.lce
  local S = require("updates.caves_cliffs_1.spyglass")
  eq(S.FACTOR, 10, "spyglass: field of view x 0.1 is a zoom of 10")
  eq(S.recipes[1].cells[1], "backport:amethyst_shard", "spyglass: amethyst shard on top"); eq(S.recipes[1].cells[3], "backport:copper_ingot", "spyglass: two copper ingots below")
  eq(S.recipes[1].width, 1, "spyglass: one wide"); eq(S.recipes[1].height, 3, "spyglass: three tall")
  L.players[1] = {handle = "P", name = "Alex", effects = {}, slots = {}, state = {name = "Alex", health = 20, x = 1, y = 64, z = 2, selected_slot = 2, alive = true, local_pad = 1}}
  local spy = L.lce.resolve_item("backport:spyglass")
  L.players[1].slots[2] = {item_id = spy, count = 1, aux = 0}
  L.subs.ItemUse({item_id = spy, player = "P", level = "lv"})
  eq(L.zoom.P, 10, "spyglass: using it zooms x10"); check(L.hud[S.SCOPE_ID + 1] and L.hud[S.SCOPE_ID + 1].kind == "scope", "spyglass: the scope is on the player's own pad")
  L.subs.ServerTick({}); eq(L.zoom.P, 10, "spyglass: still looking while it is held")
  L.subs.ItemUse({item_id = spy, player = "P", level = "lv"})
  eq(L.zoom.P, 10, "spyglass: a second use while looking changes nothing (no toggle: Java ends it on release)")
  L.subs.ItemRelease({item_id = spy, player = "P"}); eq(L.zoom.P, nil, "spyglass: letting go ends the zoom"); eq(L.hud[S.SCOPE_ID + 1], nil, "spyglass: and the scope")
  L.subs.ItemUse({item_id = spy, player = "P", level = "lv"}); eq(L.zoom.P, 10, "spyglass: looks again")
  check(S.items[1].bow == true, "spyglass: a bow-class item (held use)")
  check(not L.subs.ItemRelease({item_id = spy + 1, player = "P"}), "spyglass: another item's release is not ours"); eq(L.zoom.P, 10, "spyglass: and changes nothing")
  eq(L.subs.ItemRelease({item_id = spy, player = "P"}), true, "spyglass: letting go takes the shot over (nothing is shot)")
  eq(L.zoom.P, nil, "spyglass: letting go ends the zoom"); eq(L.hud[S.SCOPE_ID + 1], nil, "spyglass: and the scope")
  L.subs.ItemUse({item_id = spy, player = "P", level = "lv"}); eq(L.zoom.P, 10, "spyglass: looks once more")
  L.players[1].state.selected_slot = 4; L.players[1].slots[4] = nil
  L.subs.ServerTick({}); eq(L.zoom.P, nil, "spyglass: putting it away ends the zoom"); eq(L.hud[S.SCOPE_ID + 1], nil, "spyglass: and removes the scope")
  L.players[1].state.selected_slot = 2
  L.subs.ItemUse({item_id = spy, player = "P", level = "lv"}); L.players[1].state.alive = false
  L.subs.ServerTick({}); eq(L.zoom.P, nil, "spyglass: dying ends the zoom")
  L.players[1].state.alive = true; L.players[1].state.local_pad = nil
  L.subs.ItemUse({item_id = spy, player = "P", level = "lv"}); eq(L.zoom.P, nil, "spyglass: a player of another console is not zoomed here (no payload channel in this host)")
  -- a player of another console: the server sends (entity id, factor) and that console zooms itself
  local sent = {}
  L.lce.entity_id = function(h) return h == "P" and 41 or nil end
  L.lce.send_payload = function(to, ch, data) sent[#sent + 1] = {to, ch, data}; return 0 end
  L.subs.ItemUse({item_id = spy, player = "P", level = "lv"})
  eq(#sent, 1, "spyglass: the use is sent to the clients"); eq(sent[1][2], "backport:zoom", "spyglass: on its own channel"); eq(sent[1][1], nil, "spyglass: to every client")
  local ZN = require("lib.zoom_net"); local id, f = ZN.decode(sent[1][3]); eq(id, 41, "spyglass: the player's entity id"); eq(f, 10, "spyglass: the factor")
  L.subs.ItemRelease({item_id = spy, player = "P"})
  eq(#sent, 2, "spyglass: letting go is sent too"); id, f = ZN.decode(sent[2][3]); eq(id, 41, "spyglass: the same player"); eq(f, 0, "spyglass: factor 0 = end")
  check(ZN.decode("abc") == nil and ZN.decode(string.pack("<i4B", -1, 5)) == nil and ZN.decode(string.pack("<i4B", 3, 200)) == nil, "zoom_net: bad payloads are ignored")
  -- the client side: the payload zooms the local player with that entity id and draws the scope on the pad it answers with
  local calls = {}
  L.lce.player.set_zoom_id = function(id2, factor) calls[#calls + 1] = {id2, factor}; if id2 == 41 then return 0, 2 end return -10, nil end
  L.subs.ClientPayload({channel = "backport:zoom", data = ZN.encode(41, 10)})
  eq(calls[1][1], 41, "zoom_net client: set_zoom_id with the entity id"); eq(calls[1][2], 10, "zoom_net client: and the factor")
  check(L.hud[S.SCOPE_ID + 2] and L.hud[S.SCOPE_ID + 2].kind == "scope", "zoom_net client: the scope on the pad the console answered")
  L.subs.ClientPayload({channel = "backport:zoom", data = ZN.encode(41, 0)})
  eq(calls[2][2], nil, "zoom_net client: a factor of 0 ends it"); eq(L.hud[S.SCOPE_ID + 2], nil, "zoom_net client: and removes the scope")
  L.subs.ClientPayload({channel = "backport:zoom", data = ZN.encode(99, 10)}); eq(L.hud[S.SCOPE_ID + 0], nil, "zoom_net client: another player's zoom draws nothing here")
  L.subs.ClientPayload({channel = "other", data = ZN.encode(41, 10)}); eq(#calls, 3, "zoom_net client: other channels are not ours")
end

do   -- Parched and camel husk (mounts_of_mayhem): Java's numbers, the husk jockey roll
  local P = require("updates.mounts_of_mayhem.parched")
  eq(P.WEAKNESS_TICKS, 600, "parched: its arrows give Weakness for 600 ticks (Parched.getArrow)")
  eq(P.entities[1].max_health_milli, 16000, "parched: 16 health"); eq(P.entities[1].spawn_weight, 50, "parched: desert weight 50"); eq(P.entities[1].min_group, 4, "parched: groups of 4")
  local C = require("updates.mounts_of_mayhem.camel_husk")
  eq(C.entities[1].max_health_milli, 32000, "camel husk: 32 health"); eq(C.entities[1].move_speed_milli, 90, "camel husk: speed 0.09")
  check(C.entities[1].goals == nil, "camel husk: no breeding goal (CamelHusk.canMate is false)")
  check(C.entities[1].drops[1].min == 2 and C.entities[1].drops[1].max == 3, "camel husk: rotten flesh 2 to 3")
  check(C.tries(0, 9) and not C.tries(0, 10) and not C.tries(1, 0), "camel husk: a lone first husk tries at 1 in 10")
  local L = boot({global = ON})
  _G.lce = L.lce
  -- the weakness of a parched arrow
  local added = {}
  L.lce.add_effect = function(target, d) added[#added + 1] = {target, d}; return true end
  L.spawned[#L.spawned + 1] = {key = "backport:parched", x = 0, y = 64, z = 0, id = 501}
  L.subs.EntityDamage({entity = "victim", attacker = "ent501", projectile = true, x = 0, y = 64, z = 0})
  eq(#added, 1, "parched: an arrow hit adds an effect"); eq(added[1][2].effect, "minecraft:weakness", "parched: Weakness"); eq(added[1][2].duration_ticks, 600, "parched: 30 seconds")
  L.subs.EntityDamage({entity = "victim", attacker = "ent501", projectile = false, x = 0, y = 64, z = 0}); eq(#added, 1, "parched: a melee hit adds nothing")
  L.spawned[#L.spawned + 1] = {key = "backport:parched", x = 0, y = 64, z = 0, id = 502}
  L.subs.EntityDamage({entity = "ent502", attacker = "ent501", projectile = true, x = 0, y = 64, z = 0}); eq(#added, 2, "parched: the effect is requested for every victim; a parched refuses Weakness in the engine (java:parched, test_parched195)")
  -- the husk jockey: a lone husk that rolls a hit gets a camel husk, rides it, and a parched rides it too
  local mounts, spawns = {}, {}
  local rolled = {}
  L.lce.spawn_entity = function(level, key, x, y, z) spawns[#spawns + 1] = key; return 0, "H" .. #spawns end
  L.lce.entity = L.lce.entity or {}
  L.lce.entity.mount = function(r, v) mounts[#mounts + 1] = {r, v}; return 0 end
  local controls, vehicles = {}, {}
  L.lce.entity.ride_control = function(r) controls[#controls + 1] = r; return 0 end
  L.lce.entity.get_vehicle = function(r) return vehicles[r] end
  L.lce.world.nearby = function() return {} end
  L.lce.nbt = {get = function(e) return rolled[e] and '["backport:husk_rolled"]' or "[]" end,
               merge = function(e, snbt) rolled[e] = true; return 0 end}
  local real_random = math.random
  math.random = function(a, b) return 0 end
  L.subs.EntitySpawn({entity = "husk1", type = "husk", x = 3, y = 70, z = 3, level = "lv"})
  math.random = real_random
  eq(spawns[1], "backport:camel_husk", "camel husk: spawned under the husk"); eq(spawns[2], "backport:parched", "camel husk: and a parched")
  eq(#mounts, 2, "camel husk: both ride it"); eq(mounts[1][1], "husk1", "camel husk: the husk is the first rider"); eq(mounts[1][2], "H1", "camel husk: on the camel husk")
  eq(C.entities[1].behaviour, "java:camel_husk", "camel husk: the native camel husk behaviour (mob rider control, despawn)")
  eq(#controls, 2, "camel husk: both riders get the mob-controls-its-vehicle behaviour"); eq(controls[1], "husk1", "camel husk: the husk first"); eq(controls[2], "H2", "camel husk: then the parched")
  local n = #spawns
  L.subs.EntitySpawn({entity = "husk1", type = "husk", x = 3, y = 70, z = 3, level = "lv"})   -- the same husk again (a reload): no second roll
  eq(#spawns, n, "camel husk: a husk rolls once")
  rolled["husk2"] = true; math.random = function() return 0 end
  L.subs.EntitySpawn({entity = "husk2", type = "husk", x = 3, y = 70, z = 3, level = "lv"}); math.random = real_random
  eq(#spawns, n, "camel husk: a husk saved as rolled does not roll again")
  -- a reloaded husk riding a camel husk gets its controls back a little later; one riding something else, or nothing, does not
  vehicles["husk2"] = "C2"; L.lce.world.nearby = function() return {{entity = "C2", key = "backport:camel_husk"}} end
  local c0 = #controls
  math.random = function() return 99 end   -- no jockey roll here: the roll was real and spawned in 1 run of 10
  L.subs.EntitySpawn({entity = "husk2b", type = "husk", x = 3, y = 70, z = 3, level = "lv"})   -- unknown husk: it has no tag and is rolled as a new one
  math.random = real_random
  rolled["husk4"] = true; vehicles["husk4"] = "C2"
  L.subs.EntitySpawn({entity = "husk4", type = "husk", x = 3, y = 70, z = 3, level = "lv"})
  local function run_scheduled() local q = L.scheduled; L.scheduled = {}; for _, t in ipairs(q) do check(t.delay == C.ADOPT_DELAY or t.delay > 0, "scheduled with a delay"); t.fn() end end
  run_scheduled()
  check(#controls > c0 and controls[#controls] == "husk4", "camel husk: a reloaded husk riding a camel husk is adopted")
  rolled["husk5"] = true; vehicles["husk5"] = "C9"
  local c1 = #controls
  L.subs.EntitySpawn({entity = "husk5", type = "husk", x = 3, y = 70, z = 3, level = "lv"})
  run_scheduled()
  eq(#controls, c1, "camel husk: a husk riding something else is left alone")
  L.lce.world.nearby = function() return {{entity = "husk9", key = "minecraft:husk"}} end
  math.random = function() return 0 end
  L.subs.EntitySpawn({entity = "husk3", type = "husk", x = 3, y = 70, z = 3, level = "lv"}); math.random = real_random
  eq(#spawns, n, "camel husk: only the first husk of a group tries")
  L.subs.EntitySpawn({entity = "z1", type = "zombie", x = 3, y = 70, z = 3, level = "lv"}); eq(#spawns, n, "camel husk: zombies are not husks")
end

do   -- Wolf variants (armored_paws): Java's biome rules, the saved skin, the draw hook refresh
  local W = require("updates.armored_paws.wolf_variants")
  local cases = {forest = 7, ["minecraft:old_growth_pine_taiga"] = 4, old_growth_spruce_taiga = 8, snowy_taiga = 5, grove = 3, jungle = 6, sparse_jungle = 6, bamboo_jungle = 6,
                 savanna = 2, windswept_savanna = 2, savanna_plateau = 2, badlands = 9, wooded_badlands = 9, eroded_badlands = 9, taiga = 1, plains = 1, flower_forest = 1, birch_forest = 1, [""] = 1}
  for k, want in pairs(cases) do eq(W.pick(k), want, "wolf variants: " .. k .. " -> skin " .. want) end
  eq(W.pick(nil), 1, "wolf variants: no biome gives the pale wolf"); eq(#W.NAMES, 9, "wolf variants: nine skins")
  local L = boot({global = ON})
  _G.lce = L.lce
  local tags = {}
  L.lce.nbt = {get = function(e, path) return tags[e] and '["' .. table.concat(tags[e], '","') .. '"]' or "[]" end,
               merge = function(e, snbt) tags[e] = {}; for t in snbt:gmatch('"(.-)"') do tags[e][#tags[e] + 1] = t end; return 0 end}
  local ED = require("lib.entity_data")
  eq(ED.find("w1", "wv"), nil, "entity data: no value yet"); ED.put("w1", "wv", 7); eq(ED.find("w1", "wv"), "7", "entity data: a stored value"); ED.put("w1", "wv", 3); eq(ED.find("w1", "wv"), "3", "entity data: replaced")
  ED.set("w1", "other", true); eq(ED.find("w1", "wv"), "3", "entity data: other flags do not disturb it")
  local skins = {}
  L.lce.entity_id = function(e) return e == "wolfA" and 41 or e == "wolfB" and 42 or nil end
  L.lce.entity_model_param_id = function(id, kind, value) skins[id] = {kind, value}; return 0 end
  L.lce.send_payload = function() return 0 end
  L.lce.biome_info = function(id) return {key = id == 4 and "minecraft:forest" or "minecraft:plains"} end
  L.lce.world.biome_at = function(x, z) return x < 0 and 4 or 1 end
  L.lce.world.nearby = function() return {{entity = "wolfA", key = "minecraft:wolf", x = -5, y = 64, z = 0}, {entity = "wolfB", key = "minecraft:wolf", x = 5, y = 64, z = 0}, {entity = "cowC", key = "minecraft:cow", x = 0, y = 64, z = 0}} end
  L.players[1] = {handle = "P", name = "Alex", effects = {}, slots = {}, state = {name = "Alex", health = 20, x = 0, y = 64, z = 0, selected_slot = 0, alive = true}}
  for _ = 1, W.REFRESH_TICKS do L.subs.ServerTick({}) end
  eq(skins[41] and skins[41][1], 7, "wolf variants: sent as the skin parameter"); eq(skins[41][2], 7, "wolf variants: a forest wolf is woods")
  eq(skins[42][2], 1, "wolf variants: a plains wolf is pale"); eq(skins[43], nil, "wolf variants: the cow is not a wolf")
  eq(ED.find("wolfA", "wv"), "7", "wolf variants: the skin is saved with the wolf")
  -- a baby takes a parent's skin
  eq(W.inherit({}, function() return 0 end), nil, "wolf variants: no parents near, no inherited skin")
  eq(W.inherit({6}, function() return 1 end), 6, "wolf variants: one parent: its skin")
  eq(W.inherit({3, 8}, function(n) return 0 end), 3, "wolf variants: two parents: the first by one roll"); eq(W.inherit({3, 8}, function(n) return 1 end), 8, "wolf variants: or the other")
  L.lce.entity = L.lce.entity or {}
  local ages = {babyW = -24000, wolfA = 100, wolfB = 100}
  L.lce.entity.get_age = function(e) return ages[e] end
  tags["wolfA"] = {"backport:wv7"}; tags["wolfB"] = {"backport:wv2"}; tags["babyW"] = nil
  L.lce.entity_id = function(e) return e == "babyW" and 43 or e == "wolfA" and 41 or 42 end
  L.lce.world.nearby = function() return {{entity = "babyW", key = "minecraft:wolf", x = 0, y = 64, z = 0}, {entity = "wolfA", key = "minecraft:wolf", x = 1, y = 64, z = 0}, {entity = "wolfB", key = "minecraft:wolf", x = 2, y = 64, z = 0}} end
  skins = {}; for _ = 1, W.REFRESH_TICKS do L.subs.ServerTick({}) end
  check(skins[43] and (skins[43][2] == 7 or skins[43][2] == 2), "wolf variants: a baby takes a parent's skin, not the biome's")
  check(tonumber(ED.find("babyW", "wv")) == skins[43][2], "wolf variants: and keeps it")
  tags["wolfB"] = {"backport:wv4"}; skins = {}; L.lce.world.biome_at = function() return 1 end
  local W2 = W
  eq(tonumber(ED.find("wolfB", "wv")), 4, "wolf variants: a saved skin is read back")
end

do   -- Strider (nether): lava float, cold skin, Fire Resistance, the lava-lake spawner
  local St = require("updates.nether.strider")
  local mx, my, mz = St.float_motion(1, -0.4, 0.2); check(mx == 0.5 and math.abs(my - (-0.2 + 0.05)) < 1e-9 and mz == 0.1, "strider: Java's floatStrider (motion x 0.5, plus 0.05 up)")
  check(St.is_warm(10, 0) and St.is_warm(0, 11) and not St.is_warm(0, 87) and not St.is_warm(1, 1), "strider: warm in lava or standing on it, cold on netherrack")
  local col = {[30] = 87, [31] = 87, [32] = 11, [33] = 11, [34] = 0}
  eq(St.find_surface(function(y) return col[y] or 0 end, 20, 60), 34, "strider: the surface is the air cell above the lava")
  eq(St.find_surface(function(y) return 87 end, 20, 60), nil, "strider: no lava in the column")
  eq(St.find_surface(function(y) return y <= 40 and 11 or 11 end, 20, 40), nil, "strider: lava all the way up has no surface")
  eq(St.entities[1].max_health_milli, 20000, "strider: 20 health"); eq(St.entities[1].move_speed_milli, 175, "strider: speed 0.175")
  eq(St.entities[1].drops[1].item, "minecraft:string", "strider: string"); check(St.entities[1].drops[1].min == 2 and St.entities[1].drops[1].max == 5, "strider: 2 to 5")
  local L = boot({global = ON})
  _G.lce = L.lce
  L.spawned[#L.spawned + 1] = {key = "backport:strider", x = 0, y = 33, z = 0, id = 601}
  local blocks, variants, motions, effects = {}, {}, {}, {}
  L.lce.get_block = function(level, x, y, z) return blocks[x .. "," .. y .. "," .. z] or 0 end
  L.lce.entity = L.lce.entity or {}
  L.lce.entity.set_variant = function(e, v) variants[#variants + 1] = {e, v}; return 0 end
  L.lce.entity.get_motion = function(e) return 0.2, -0.1, 0.4 end
  L.lce.set_motion = function(e, x, y, z) motions[#motions + 1] = {x, y, z}; return 0 end
  L.lce.add_effect = function(e, d) effects[#effects + 1] = d; return true end
  blocks["0,33,0"] = 11
  L.subs.EntityTick({entity = "ent601", x = 0.5, y = 33.1, z = 0.5, level = "lv"})
  eq(#motions, 1, "strider: floats in lava"); check(motions[1][1] == 0.1 and math.abs(motions[1][2] - 0) < 1e-9 and motions[1][3] == 0.2, "strider: halved and pushed up")
  check(variants[1][2] == 0, "strider: warm skin in lava"); eq(effects[1].effect, "minecraft:fire_resistance", "strider: Fire Resistance")
  blocks["0,33,0"] = nil; blocks["0,32,0"] = 87
  L.subs.EntityTick({entity = "ent601", x = 0.5, y = 33.1, z = 0.5, level = "lv"})
  eq(#motions, 1, "strider: no float out of lava"); eq(variants[2][2], 1, "strider: the cold skin out of lava")
  L.subs.EntityTick({entity = "ent601", x = 0.5, y = 33.1, z = 0.5, level = "lv"}); eq(#variants, 2, "strider: a skin is set once per change"); eq(#effects, 1, "strider: Fire Resistance is renewed later, not every tick")
  eq(St.jockey_kind(0, 5), "piglin", "strider: 1 in 30 a zombified piglin jockey"); eq(St.jockey_kind(7, 0), "baby", "strider: else 1 in 10 a baby strider jockey"); eq(St.jockey_kind(7, 3), nil, "strider: else none")
  check(St.baby_zombie(0.04) and not St.baby_zombie(0.05), "strider: the piglin jockey is a baby 5 percent of the time (Zombie.getSpawnAsBabyOdds)")
  eq(St.items[1].max_damage, 100, "warped fungus on a stick: durability 100"); check(St.recipes[1].cells[1].item == "minecraft:fishing_rod" and St.recipes[1].cells[4] == "backport:warped_fungus", "warped fungus on a stick: fishing rod and fungus")
  local attrs, mstate = {}, {}
  L.lce.entity.set_attribute = function(e, n, v) attrs[#attrs + 1] = {n, v}; return 0 end
  L.lce.send_payload = function(to, ch, data) mstate[#mstate + 1] = data; return 0 end
  L.lce.entity_id = function(e) return 601 end
  blocks["0,33,0"] = nil; blocks["0,32,0"] = 87; variants = {}
  L.subs.EntityDeath({entity = "ent601"})
  L.subs.EntityTick({entity = "ent601", x = 0.5, y = 33.1, z = 0.5, level = "lv"})
  check(attrs[1] and attrs[1][1] == "movement_speed" and math.abs(attrs[1][2] - 0.175 * 0.66) < 1e-9, "strider: 34 percent slower out of lava (Strider SUFFOCATING_MODIFIER -0.34)")
  check(#mstate >= 1, "strider: the shiver state goes to the clients")
  local spawns2, mounts2, ages = {}, {}, {}
  L.lce.spawn_entity = function(level, key, x, y, z) spawns2[#spawns2 + 1] = key; return 0, "J" .. #spawns2 end
  L.lce.entity.mount = function(r, v) mounts2[#mounts2 + 1] = {r, v}; return 0 end
  L.lce.entity.get_age = function() return 0 end; L.lce.entity.set_age = function(e, a2) ages[e] = a2; return 0 end
  L.lce.entity.set_held_item = function() return 0 end
  L.spawned[#L.spawned + 1] = {key = "backport:strider", x = 0, y = 33, z = 0, id = 603}
  local real = math.random; math.random = function(a2, b2) if a2 == 0 and b2 == 29 then return 0 end if not a2 then return real() end return real(a2, b2) end
  L.subs.EntitySpawn({entity = "ent603", type = "pig", x = 0, y = 33, z = 0, level = "lv"}); math.random = real
  eq(spawns2[1], "minecraft:zombie_pigman", "strider: a zombified piglin spawns for the jockey"); eq(mounts2[1] and mounts2[1][2], "ent603", "strider: and rides it")
  L.spawned[#L.spawned + 1] = {key = "backport:strider", x = 0, y = 33, z = 0, id = 604}
  math.random = function(a2, b2) if a2 == 0 and b2 == 29 then return 5 elseif a2 == 0 and b2 == 9 then return 0 end if not a2 then return real() end return real(a2, b2) end
  L.subs.EntitySpawn({entity = "ent604", type = "pig", x = 0, y = 33, z = 0, level = "lv"}); math.random = real
  eq(spawns2[#spawns2], "backport:strider", "strider: a baby strider jockey"); eq(ages["J" .. #spawns2], -24000, "strider: aged -24000")
  L.spawned[#L.spawned + 1] = {key = "minecraft:pig", x = 0, y = 33, z = 0, id = 602}
  local n = #motions; L.subs.EntityTick({entity = "ent602", x = 0.5, y = 33.1, z = 0.5, level = "lv"}); eq(#motions, n, "strider: other mobs are left alone")
  -- steering: the native behaviour and the steering item are in the descriptor; using the stick while riding a strider boosts it
  eq(St.entities[1].behaviour, "java:strider", "strider: the native steering behaviour"); eq(St.entities[1].steer_item, "backport:warped_fungus_on_a_stick", "strider: warped fungus on a stick steers it")
  check(not St.broke(nil) and St.broke({item_id = 0, count = 0}) and not St.broke({item_id = 9, count = 1}) and not St.broke({item_id = 7, count = 1}), "strider: only a confirmed empty slot can receive the replacement rod")
  check(St.creative(1) and St.creative("creative") and not St.creative(0), "strider: creative players keep the stick whole")
  local stick = L.lce.resolve_item("backport:warped_fungus_on_a_stick")
  L.players[1] = {handle = "P", name = "Alex", effects = {}, slots = {[0] = {item_id = stick, count = 1, aux = 0, tag = '{ench:[{id:34,lvl:3}]}', has_tag = true}}, state = {name = "Alex", health = 20, x = 0, y = 33, z = 0, selected_slot = 0, alive = true, riding = true, gamemode = 0}}
  L.lce.player.SLOT = L.lce.player.SLOT or {OFFHAND = 40}
  local boosts, vehicle, running = {}, "ent601", false
  L.lce.entity.vehicle = function(e) return vehicle end
  L.lce.entity.boost = function(e) boosts[#boosts + 1] = e; local started = not running; running = true; return started, 0 end
  L.slot_damage = {}
  L.subs.ItemUse({item_id = stick, player = "P", hand = 0, level = "lv"})
  eq(#boosts, 1, "strider: using the stick on a strider boosts it"); eq(boosts[1], "ent601", "strider: the boosted mount is the vehicle")
  check(#L.slot_damage == 1 and L.slot_damage[1][2] == 0 and L.slot_damage[1][3] == 1, "strider: the stick takes 1 damage (Java's consumeItemDamage)")
  L.subs.ItemUse({item_id = stick, player = "P", hand = 0, level = "lv"})
  eq(#boosts, 2, "strider: asked again while boosting"); eq(#L.slot_damage, 1, "strider: a refused boost (still running) costs nothing")
  running = false; L.players[1].state.gamemode = 1
  L.subs.ItemUse({item_id = stick, player = "P", hand = 0, level = "lv"}); eq(#boosts, 3, "strider: a creative player boosts"); eq(#L.slot_damage, 1, "strider: and the stick takes no damage")
  L.players[1].state.gamemode = 0; running = false; vehicle = "ent602"   -- a pig is not a strider
  L.subs.ItemUse({item_id = stick, player = "P", hand = 0, level = "lv"}); eq(#boosts, 3, "strider: the stick does nothing on another mount")
  vehicle = "ent601"; L.players[1].state.riding = false
  L.subs.ItemUse({item_id = stick, player = "P", hand = 0, level = "lv"}); eq(#boosts, 3, "strider: nobody riding, nothing to boost")
  L.players[1].state.riding = true; running = false
  L.lce.player.damage_slot = function(h, slot, n2) L.players[1].slots[slot] = nil; return true, 0 end   -- the last point of durability: the stack breaks
  L.subs.ItemUse({item_id = stick, player = "P", hand = 0, level = "lv"})
  local rod = L.players[1].slots[0]
  check(rod and rod.item_id == "minecraft:fishing_rod" and rod.count == 1 and rod.aux == 0, "strider: a broken stick becomes a fishing rod (Java's hurtAndConvertOnBreak)")
  eq(rod and rod.tag, '{ench:[{id:34,lvl:3}]}', "strider: and keeps its tag")
end

do   -- Chest boats (wild): items, recipes, the chest window and its saved stacks, a broken boat's chest
  local C = require("updates.wild.chest_boats")
  eq(#C.items, 11, "chest boats: five boats and six chest boats"); eq(#C.recipes, 11, "chest boats: and their recipes")
  eq(C.items[1].boat, 0, "chest boats: the oak chest boat places an oak boat"); eq(C.items[1].max_stack, 1, "chest boats: one to a stack")
  local by = {}; for _, it in ipairs(C.items) do by[it.key] = it end
  eq(by["backport:dark_oak_chest_boat"].boat, 5, "chest boats: dark oak is boat type 5"); eq(by["backport:acacia_boat"].boat, 4, "chest boats: acacia is boat type 4")
  local r = C.recipes[1]; check(r.shapeless and r.cells[1] == "minecraft:boat" and r.cells[2] == "minecraft:chest", "chest boats: the oak chest boat is a boat and a chest")
  local rb; for _, x in ipairs(C.recipes) do if x.key == "backport:spruce_boat" then rb = x end end
  check(rb and rb.width == 3 and rb.height == 2 and rb.cells[1].aux == 1 and rb.cells[2] == false and rb.cells[5].item == "minecraft:planks", "chest boats: a spruce boat is five spruce planks in a U")
  local i, a2, n = C.unpack_slot(C.pack_slot(310, 3, 5)); check(i == 310 and a2 == 3 and n == 5, "chest boats: a stack packs into a tag and back")
  check(C.unpack_slot("x") == nil and C.unpack_slot("1,2") == nil, "chest boats: a bad tag is ignored")
  local ti, ta, tn, tt = C.unpack_slot(C.pack_slot(276, 12, 1, '{display:{Name:"Blade \\ 100%"},ench:[{id:16s,lvl:3s}]}'))
  check(ti == 276 and ta == 12 and tn == 1 and tt == '{display:{Name:"Blade \\ 100%"},ench:[{id:16s,lvl:3s}]}', "chest boats: a stack keeps its tag through the entity tag (quotes, backslashes and % escaped)")
  check(not C.pack_slot(1, 0, 2, '{}'):find(";") and not C.pack_slot(1, 0, 2):find(";"), "chest boats: no tag, no suffix")
  eq(C.items_snbt({["0"] = C.pack_slot(310, 0, 7), ["5"] = C.pack_slot(276, 12, 1, "{ench:[{id:16s,lvl:3s}]}")}), "{Items:[{Slot:0b,id:310s,Count:7b,Damage:0s},{Slot:5b,id:276s,Count:1b,Damage:12s,tag:{ench:[{id:16s,lvl:3s}]}}]}", "chest boats: the chest block's Items list carries the tags")
  local air = {["5,64,5"] = true, ["5,65,5"] = true}
  local cx, cy, cz = C.spill_cell(function(x, y, z) return air[x .. "," .. y .. "," .. z] == true end, 5.4, 64.5, 5.2); check(cx == 5 and cy == 64 and cz == 5, "chest boats: the chest goes on the boat's own cell when it is free")
  air = {["5,66,5"] = true}; cx, cy, cz = C.spill_cell(function(x, y, z) return air[x .. "," .. y .. "," .. z] == true end, 5, 64, 5); check(cx == 5 and cy == 66 and cz == 5, "chest boats: or up to three above")
  air = {["6,64,5"] = true}; cx, cy, cz = C.spill_cell(function(x, y, z) return air[x .. "," .. y .. "," .. z] == true end, 5, 64, 5); check(cx == 6 and cy == 64 and cz == 5, "chest boats: or beside it")
  eq(C.spill_cell(function() return false end, 5, 64, 5), nil, "chest boats: no room, no cell")
  -- the flow: use the item, the boat appears, it gets a chest; sneak-click opens the window; a broken boat leaves a chest block
  local L = boot({global = ON})
  _G.lce = L.lce
  local tags, boatsList, spawned, mounts, screens, blocks, sets, container = {}, {}, {}, {}, {}, {}, {}, {}
  local slot_tags = {}
  L.lce.nbt = {get = function(e) if type(e) == "table" and e.screen then return slot_tags[e.slot] end return tags[e] and '["' .. table.concat(tags[e], '","') .. '"]' or "[]" end,
               merge = function(e, snbt)
                 if type(e) == "table" and e.screen then slot_tags[e.slot] = snbt; return 0 end
                 if type(e) == "table" and e.x then sets[#sets + 1] = {e.x, e.y, e.z, "items", snbt}; return 0 end
                 tags[e] = {}; for t in snbt:gmatch('"(.-)"') do tags[e][#tags[e] + 1] = t end; return 0 end}
  L.lce.world.nearby = function(x, y, z, r)
    local out = {}
    for _, b in ipairs(boatsList) do out[#out + 1] = {entity = b, key = "minecraft:boat", x = 10, y = 63, z = 10} end
    for _, sp in ipairs(spawned) do out[#out + 1] = {entity = sp.h, key = sp.key, x = 10, y = 63.3, z = 10} end
    return out
  end
  L.lce.spawn_entity = function(level, key, x, y, z) local h = "car" .. (#spawned + 1); spawned[#spawned + 1] = {h = h, key = key}; return 0, h end
  L.lce.entity = L.lce.entity or {}; L.lce.entity.mount = function(r, v) mounts[#mounts + 1] = {r, v}; return 0 end; L.lce.entity.despawn = function(e) end
  L.lce.get_block = function(level, x, y, z) return blocks[x .. "," .. y .. "," .. z] or 0 end
  L.lce.set_block = function(level, x, y, z, key, data) sets[#sets + 1] = {x, y, z, key}; return 0 end
  L.lce.container = {set = function(x, y, z, slot, item, aux, count) container[#container + 1] = {slot, item, aux, count}; return 0 end}
  L.lce.schedule = function(d, fn) fn(); return 0 end
  L.lce.extension_version = function(name, major, minor)
    if name == "lce:screens" and major == 1 and minor <= 1 then return 1, 1 end
  end
  local slots, sid = {}, 0
  L.lce.screen = {open = function(d) sid = sid + 1; screens[sid] = d; screens[sid].closed = false; slots = {}; return sid end,
                  set = function(id, slot, item, aux, count)
                    if screens[id] and screens[id].closed and not screens[id].closing then return -10 end
                    slots[slot] = {item = item, aux = aux, count = count}; return 0
                  end,
                  get = function(id, slot)
                    if screens[id] and screens[id].closed and not screens[id].closing then return nil, -10 end
                    return slots[slot], 0
                  end}
  L.players[1] = {handle = "P", name = "Alex", effects = {}, slots = {}, state = {name = "Alex", health = 20, x = 10, y = 64, z = 10, selected_slot = 0, alive = true, sneaking = true}}
  local chest_boat = L.lce.resolve_item("backport:birch_chest_boat")
  L.subs.ItemUse({item_id = chest_boat, player = "P", level = "lv"})
  boatsList[#boatsList + 1] = "boatA"
  for _ = 1, 4 do L.subs.ServerTick({}) end
  check(tags["boatA"] and tags["boatA"][1] == "backport:cbbirch", "chest boats: the new boat is marked with its wood")
  eq(spawned[1] and spawned[1].key, "backport:boat_chest", "chest boats: a chest is spawned"); eq(mounts[1] and mounts[1][2], "boatA", "chest boats: and rides the boat")
  L.players[1].state.sneaking = false
  L.subs.EntityInteract({entity = "boatA", attacker = "P", level = "lv", x = 10, y = 63, z = 10})
  check(screens[1] == nil, "chest boats: a click without sneaking only rides")
  L.players[1].state.sneaking = true
  L.subs.EntityInteract({entity = "boatA", attacker = "P", level = "lv", x = 10, y = 63, z = 10})
  check(screens[1] and screens[1].slots == 27 and screens[1].stock_clicks == true, "chest boats: sneaking opens the 27 slot stock chest window")
  L.lce.screen.set(1, 4, 310, 0, 7); slots[4] = {item = 310, aux = 0, count = 7}; slot_tags[4] = '{display:{Name:"Boat Loot"}}'
  screens[1].on_click({}); screens[1].closed, screens[1].closing = true, true
  screens[1].on_close({screen = 1, player = "P", reason = 0})
  screens[1].closing = false
  eq(tags["boatA"] and table.concat(tags["boatA"], "|"):match("backport:cbi4=310,0,7") ~= nil, true, "chest boats: the stack is saved in the boat's tags")
  slots = {}
  L.subs.EntityInteract({entity = "boatA", attacker = "P", level = "lv", x = 10, y = 63, z = 10})
  check(slots[4] and slots[4].item == 310 and slots[4].count == 7, "chest boats: and comes back when the window opens again")
  eq(slot_tags[4], '{display:{Name:"Boat Loot"}}', "chest boats: with its tag merged back through lce:nbt")
  check(L.subs.EntityInteract({entity = "other", attacker = "P", level = "lv"}) ~= true, "chest boats: a plain boat is left alone")
  -- the boat is broken (gone from a loaded chunk): a chest block with the stacks
  for _ = 1, 20 do L.subs.ServerTick({}) end   -- the contents are snapshotted
  boatsList = {}
  for _ = 1, 20 do L.subs.ServerTick({}) end
  check(sets[1] and sets[1][4] == "minecraft:chest", "chest boats: a broken boat leaves a chest block"); local isn; for _, st in ipairs(sets) do if st[4] == "items" then isn = st[5] end end
  check(isn and isn:find("id:310s,Count:7b", 1, true) and isn:find("Boat Loot", 1, true), "chest boats: the chest block holds its stacks, tag included")
end

do   -- Smithing templates and armour trims (trails_tales): the tag, the recipes, the hotbar smithing
  local T = require("updates.trails_tales.armor_trims")
  eq(#T.PATTERNS, 18, "trims: eighteen patterns"); eq(#T.MATERIALS, 11, "trims: eleven materials"); eq(#T.items, 18, "trims: a template each"); eq(#T.recipes, 18, "trims: and its duplication")
  local r = T.recipes[1]; check(r.count == 2 and r.cells[1].item == "minecraft:diamond" and r.cells[2] == "backport:sentry_armor_trim_smithing_template" and r.cells[5] == "minecraft:cobblestone", "trims: Java's duplication: 7 diamonds, the template and its stone give two")
  for i = 1, 18 do for m = 1, 11 do local p2, m2 = T.decode(T.encode(i, m)); check(p2 == i and m2 == m, "trims: tag round trip " .. i .. "/" .. m) end end
  check(T.decode(0) == nil and T.decode(18 * 16 + 1) == nil and T.decode(12) == nil and T.decode("x") == nil, "trims: bad tags are not trims")
  eq(T.plan(nil, true, 1), nil, "trims: no template"); eq(select(2, T.plan(3, false, 1)), "armor", "trims: the base must be armor"); eq(select(2, T.plan(3, true, nil)), "material", "trims: and a material is needed")
  eq(select(2, T.plan(3, true, 2, T.encode(3, 2))), "same", "trims: the same trim again does nothing"); eq(T.plan(3, true, 2, T.encode(1, 1)), T.encode(3, 2), "trims: a different one replaces it")
  local L = boot({global = ON})
  _G.lce = L.lce
  L.lce.resolve_block = function(k) return k == "minecraft:smithing_table" and 358 or 0 end
  L.lce.get_block = function() return 358 end
  local consumed = 0
  L.lce.consume_held_item = function(p, n) consumed = consumed + n; return 0 end
  local tpl, gold, leggings = L.lce.resolve_item("backport:coast_armor_trim_smithing_template"), L.lce.resolve_item("minecraft:gold_ingot"), L.lce.resolve_item("minecraft:iron_leggings")
  check(tpl and gold, "trims: the items resolve")
  local fake = {}
  L.lce.resolve_item = (function(orig) return function(k) local r = orig(k); if r and r > 0 then return r end fake[k] = fake[k] or 7000 + (function() local n = 0; for _ in pairs(fake) do n = n + 1 end return n end)(); return fake[k] end end)(L.lce.resolve_item)
  gold = L.lce.resolve_item("minecraft:gold_ingot"); leggings = L.lce.resolve_item("minecraft:iron_leggings")
  L.players[1] = nil
  L.players[1] = {handle = "P", name = "Alex", effects = {}, slots = {[0] = {item_id = tpl, count = 2, aux = 0}, [1] = {item_id = leggings, count = 1, aux = 0}, [2] = {item_id = gold, count = 3, aux = 0}},
                  state = {name = "Alex", health = 20, x = 0, y = 64, z = 0, selected_slot = 0, alive = true, gamemode = 0}}
  L.lce.nbt.value = function() return nil end
  L.subs.ItemUseOn({item_id = tpl, player = "P", level = "lv", x = 1, y = 64, z = 1})
  local tag = L.players[1].slots[1].tag or ""
  check(tag:find("LceTrim:" .. T.encode(3, 6), 1, true) ~= nil, "trims: coast with gold is tag " .. T.encode(3, 6) .. " (" .. tag .. ")")
  check(tag:find("Coast Armor Trim", 1, true) and tag:find("Gold Material", 1, true), "trims: the lore names pattern and material")
  eq(consumed, 1, "trims: one template used"); eq(L.players[1].slots[2].count, 2, "trims: and one material")
  L.players[1].slots[1] = {item_id = 5, count = 1, aux = 0}; L.players[1].slots[1].tag = nil
  local before = consumed
  L.subs.ItemUseOn({item_id = tpl, player = "P", level = "lv", x = 1, y = 64, z = 1})
  eq(consumed, before, "trims: a base that is not armor changes nothing"); check(L.players[1].slots[1].tag == nil, "trims: and gets no tag")
  L.lce.get_block = function() return 1 end
  L.players[1].slots[1] = {item_id = leggings, count = 1, aux = 0}
  L.subs.ItemUseOn({item_id = tpl, player = "P", level = "lv", x = 1, y = 64, z = 1}); eq(consumed, before, "trims: only on a smithing table")
  -- the window: template, armor and material in three slots, the result in the fourth
  L.lce.get_block = function() return 358 end
  local win, wslots, wtags, cursor, curtag = nil, {}, {}, nil, nil
  L.lce.extension_version = function(name, major, minor)
    if name == "lce:screens" and major == 1 and minor <= 1 then return 1, 1 end
  end
  L.lce.screen = {open = function(d) win = d; return 5 end, set = function(id, slot, item, aux, count) wtags[slot] = nil; if count == 0 then wslots[slot] = nil else wslots[slot] = {item = item, aux = aux, count = count} end; return 0 end,
                  get = function(id, slot) return wslots[slot] end}
  L.lce.nbt.merge = function(t, snbt) if t.screen then wtags[t.slot] = (wtags[t.slot] or "") .. snbt elseif t.slot == 0x7020 then curtag = (curtag or "") .. snbt else local p = L.players[1].slots[t.slot]; if p then p.tag = snbt end end return 0 end
  L.lce.nbt.get = function(t) if t.screen then return wtags[t.slot] end return nil end
  L.lce.nbt.value = function() return nil end
  L.lce.player.get_cursor = function() return cursor or {item_id = 0, count = 0}, 0 end
  L.lce.player.set_cursor = function(h, item, count, aux)
    if not item then cursor = {item_id = 0, count = 0, aux = 0}; curtag = ""
    else cursor = {item = item, item_id = item, count = count, aux = aux or 0}; curtag = "" end
    return true, 0
  end
  L.lce.schedule = function(d, fn) fn(); return 0 end
  L.subs.ItemUseOn({item_id = tpl, player = "P", level = "lv", x = 1, y = 64, z = 1})
  check(win and win.slots == 4 and win.stock_clicks == true and win.return_items == true and
    win.preview_slots and #win.preview_slots == 1 and win.preview_slots[1] == 3,
    "trims: four slots, protected result and stock input movement")
  wslots[0] = {item = tpl, aux = 0, count = 2}; wslots[1] = {item = leggings, aux = 0, count = 1}; wslots[2] = {item = gold, aux = 0, count = 3}
  eq(win.on_click({area = 0, index = 2}), false, "trims: the input slots move items the stock way"); check(wslots[3] and wslots[3].item == leggings and (wtags[3] or ""):find("LceTrim:" .. T.encode(3, 6), 1, true), "trims: the result slot shows the piece with its trim")
  eq(win.on_click({area = 0, index = 3}), true, "trims: taking the result is the mod's craft")
  check(cursor and cursor.item == leggings and cursor.count == 1 and (curtag or ""):find("LceTrim:" .. T.encode(3, 6), 1, true), "trims: the piece with its trim lands on the cursor")
  eq(wslots[0].count, 1, "trims: one template used"); eq(wslots[2].count, 2, "trims: and one material"); check(wslots[1] == nil, "trims: and the base is gone")
  eq(win.on_click({area = 0, index = 5}), true, "trims: locked cells are swallowed")
  L.lce.screen = nil
end

------------------------------------------------------------------------ trial spawner and vault (tricky_trials/trial_chamber.lua)
do
  local T = require("updates.tricky_trials.trial_chamber")
  local function seq(...) local q, i = {...}, 0; return function(n) i = i + 1; local v = q[i]; assert(v and v < n, "rng(" .. n .. ") got " .. tostring(v)); return v end end
  eq(#T.blocks, 12 + 8, "trial: six spawner states and four vault states, each plain and ominous")
  eq(#T.items, 2, "trial: trial key and ominous trial key")
  local function ty(id) for _, t in ipairs(T.TYPES) do if t.id == id then return t end end end
  local cfg = T.config(ty("melee/zombie"), false)
  local total, sim = T.mob_limits(cfg, 1); check(total == 6 and sim == 3, "spawner: 6 mobs, 3 at a time for one player")
  total, sim = T.mob_limits(cfg, 3); check(total == 10 and sim == 4, "spawner: +2 mobs and +0.5 simultaneous per extra player")
  total, sim = T.mob_limits(T.config(ty("melee/spider"), true), 1); check(total == 12 and sim == 4, "spawner: ominous spider numbers (total 12, 4 at a time)")
  total, sim = T.mob_limits(T.config(ty("breeze"), false), 1); check(total == 2 and sim == 1, "spawner: breeze type is 2 mobs, 1 at a time")
  total, sim = T.mob_limits(T.config(ty("slow_ranged/skeleton"), false), 2); check(total == 8 and sim == 6 and T.config(ty("slow_ranged/skeleton"), false).ticks_between == 160, "spawner: slow ranged (4 + 2 per extra player, every 160 ticks)")
  eq(#T.TYPES, 14, "spawner: Java's 14 chamber types")
  local snbt = T.equipment_snbt("melee", function(n) return 0 end)
  check(snbt and snbt:find("id:267s", 1, true) and snbt:find("id:302s", 1, true) and snbt:find("DropChances:[0f,0f,0f,0f,0f]", 1, true), "spawner: ominous melee gear (iron sword, chainmail, no drops)")
  check(T.equipment_snbt("ranged", function(n) return n - 1 end):find("id:261s", 1, true), "spawner: ranged spawners carry a bow")
  eq(T.equipment_snbt(nil, function() return 0 end), nil, "spawner: types without an equipment table get none")
  local m = T.pick_mob(ty("small_melee/slime"), false, function(n) return 3 end); check(m.size == 2, "spawner: weighted slime sizes (3:1)")
  local s = {state = "inactive", spawned = 0, alive = 0, detected = 0}
  eq(T.spawner_step(s, 0, 0, cfg), "waiting_for_players", "spawner: inactive wakes up"); s.state = "waiting_for_players"
  eq(T.spawner_step(s, 0, 0, cfg), "waiting_for_players", "spawner: waits for a player"); eq(T.spawner_step(s, 0, 1, cfg), "active", "spawner: a player within 14 starts it")
  local now, spawns = 0, 0
  while s.spawned < 6 do
    local st, act = T.spawner_step(s, now, 1, cfg); s.state = st
    if act == "spawn" then s.spawned, s.alive, spawns = s.spawned + 1, s.alive + 1, spawns + 1 end
    check(s.alive <= 3, "spawner: never more than 3 alive"); if s.alive == 3 then s.alive = 2 end   -- one dies
    now = now + 1
    if now > 1000 then break end
  end
  eq(spawns, 6, "spawner: spawns exactly the total"); s.alive = 1
  eq(T.spawner_step(s, now, 1, cfg), "active", "spawner: waits for the last mob"); s.alive = 0
  eq(T.spawner_step(s, now, 1, cfg), "waiting_for_reward_ejection", "spawner: all dead"); s.state = "waiting_for_reward_ejection"
  eq(T.spawner_step(s, now + 39, 1, cfg), "waiting_for_reward_ejection", "spawner: 40 ticks before ejecting"); eq(T.spawner_step(s, now + 40, 1, cfg), "ejecting_reward", "spawner: then ejects")
  s.state = "ejecting_reward"
  local st, act = T.spawner_step(s, now + 40, 1, cfg); eq(act, "eject", "spawner: one reward per player"); eq(T.spawner_step(s, now + 69, 1, cfg), "ejecting_reward", "spawner: 30 ticks apart")
  eq(T.spawner_step(s, now + 70, 1, cfg), "cooldown", "spawner: then cooldown"); s.state = "cooldown"
  eq(T.spawner_step(s, now + 35999, 1, cfg), "cooldown", "spawner: 36000 ticks of cooldown"); eq(T.spawner_step(s, now + 36000, 1, cfg), "waiting_for_players", "spawner: ready again")
  eq(T.spawner_reward(false, seq(2, 0)), "backport:trial_key", "spawner: a key 3 times in 10 ... "); eq(T.spawner_reward(true, seq(0)), "backport:ominous_trial_key", "spawner: ominous key")
  eq(T.spawner_reward(false, seq(5, 0, 0)), "minecraft:cooked_chicken", "spawner: otherwise a consumable")
  -- vault: 14 unlocking ticks, an item every 20, then back to active
  eq(T.vault_step(0, 3), "unlocking", "vault: unlocking"); eq(T.vault_step(13, 3), "unlocking", "vault: 14 ticks")
  local ph, n = T.vault_step(14, 3); check(ph == "ejecting" and n == 1, "vault: the first item")
  ph, n = T.vault_step(34, 3); check(ph == "ejecting" and n == 2, "vault: the second 20 ticks later"); eq(T.vault_step(15, 3), "ejecting", "vault: ejecting in between")
  eq(T.vault_step(14 + 3 * 20 + 20, 3), "active", "vault: active again")
  local loot = T.vault_loot(false, seq(0, 0, 0, 0, 0, 0, 99))
  check(#loot >= 3 and loot[1] == "minecraft:emerald", "vault: a rare roll first, then 1-3 common, 25% unique")
  eq(#T.vault_loot(false, seq(9, 0, 0, 0, 0, 0, 99)), 3, "vault: rare/common + a common + no unique"); eq(#T.vault_loot(true, seq(0, 0, 2, 0, 0, 0, 0, 0)), 5, "vault: ominous: rare, 3 common, unique (75%)")
end

do   -- slabs: SlabBlock.canBeReplaced
  local S = require("lib.slabs")
  eq(S.merged(0, 1), 2, "slab: the top of a bottom slab makes a double"); eq(S.merged(1, 0), 2, "slab: the underside of a top slab")
  eq(S.merged(0, 0), nil, "slab: under a bottom slab places a new one"); eq(S.merged(2, 1), nil, "slab: a double takes no more")
  eq(S.merged(0, 2), nil, "slab: a side click places beside it")
end

------------------------------------------------------------------------ wood sets (lib/woodset.lua)
do
  local function by_key(def, field) local m = {} for _, e in ipairs(def[field] or {}) do m[e.key or e.item] = e end return m end
  local nether, cherry = require("updates.nether.nether_wood"), require("updates.trails_tales.cherry_wood")
  local mangrove, bamboo = require("updates.wild.mangrove_wood"), require("updates.trails_tales.bamboo_wood")
  eq(#nether.blocks, 24, "nether wood: 12 blocks per wood, unchanged"); eq(#nether.recipes, 26, "nether wood: 13 recipes per wood, unchanged")
  eq(#(nether.fuels or {}), 0, "nether wood does not burn: no fuel")
  local nb = by_key(nether, "blocks")
  check(nb["backport:crimson_planks"].flammability == nil, "nether wood is not flammable")
  eq(nb["backport:crimson_stem"].strip_to, "backport:stripped_crimson_stem", "nether stems still strip")
  local cb, cf = by_key(cherry, "blocks"), by_key(cherry, "fuels")
  eq(#cherry.blocks, 15, "cherry: 12 wood blocks + door block + leaves")
  eq(cb["backport:cherry_planks"].flammability, 20, "cherry planks burn odds 20"); eq(cb["backport:cherry_log"].flammability, 5, "logs 5")
  eq(cb["backport:cherry_leaves"].flammability, 60, "leaves 60"); check(cb["backport:cherry_leaves"].transparent, "leaves see through")
  eq(cb["backport:cherry_leaves"].hardness_milli, 200, "leaves 0.2")
  eq(cf["backport:cherry_planks"].burn_ticks, 300, "planks fuel 300"); eq(cf["backport:cherry_slab"].burn_ticks, 150, "slab fuel 150")
  eq(cf["backport:cherry_button"].burn_ticks, 100, "button fuel 100"); check(cf["backport:cherry_trapdoor"] and not cf["backport:cherry_leaves"], "trapdoor burns, leaves do not")
  check(cb["backport:cherry_trapdoor"].flammability == nil, "trapdoors are not flammable (Java)")
  eq(cb["backport:cherry_wood"].strip_to, "backport:stripped_cherry_wood", "cherry wood strips")
  eq(#mangrove.blocks, 17, "mangrove: wood set, door, leaves, roots, muddy roots")
  eq(by_key(mangrove, "blocks")["backport:mangrove_roots"].hardness_milli, 700, "roots 0.7")
  local bb, bf = by_key(bamboo, "blocks"), by_key(bamboo, "fuels")
  eq(#bamboo.blocks, 14, "bamboo: block, stripped, planks set (7), door and mosaic (3)")
  check(bb["backport:bamboo_block"] and bb["backport:stripped_bamboo_block"] and bb["backport:bamboo_mosaic_slab"], "bamboo keys")
  eq(bb["backport:bamboo_block"].placement, 2, "block of bamboo is placed along an axis")
  eq(bf["backport:bamboo_mosaic_slab"].burn_ticks, 150, "mosaic slab fuel 150")
  local from_block
  for _, r in ipairs(bamboo.recipes) do if r.key == "backport:bamboo_planks_from_block" then from_block = r end end
  eq(from_block and from_block.count, 2, "a block of bamboo makes 2 planks")
  local L, B = boot({global = with()})
  local nslabs = 0
  for _, d in ipairs(B.defs) do   -- every slab a feature lists is a registered half-slab block that its behaviour merges
    for _, k in ipairs(d.SLABS or {}) do
      nslabs = nslabs + 1
      check(L.blocks[k] and L.blocks[k].placement == 3 and #L.blocks[k].variants == 3, "slab " .. k .. " is a registered 3-state half slab")
    end
    if d.SLABS then check(type(d.behaviour) == "function", d.id .. ": slabs need their behaviour") end
  end
  check(nslabs >= 19, "slab families registered (" .. nslabs .. ")")
  eq(count(L, "fuel"), #(cherry.fuels) + #(mangrove.fuels) + #(bamboo.fuels) + #(require("updates.garden_awakens.pale_oak_wood").fuels) + #(require("updates.wilderness_bound.poplar_wood").fuels) + #(require("updates.trails_tales.bamboo_plant").fuels), "every burning block has a fuel row")
end

------------------------------------------------------------------------ blocks read from the Java 26.3 jar
do
  local function blocks(path) local m = {} for _, b in ipairs(require(path).blocks) do m[b.key] = b end return m end
  local cs, ores, raw = blocks("updates.chaos_cubed.cinnabar_sulfur"), blocks("updates.caves_cliffs_1.deepslate_ores"), blocks("updates.caves_cliffs_1.raw_metals")
  eq(cs["backport:chiseled_sulfur"].resistance_milli, 6000, "sulfur 1.5 / 6"); eq(cs["backport:cinnabar_brick_slab"].placement, 3, "brick slab is a half slab")
  eq(ores["backport:deepslate_gold_ore"].harvest_tier, 3, "deepslate gold ore needs an iron pickaxe")
  local rl = ores["backport:deepslate_redstone_ore"].loot[1]
  check(rl.item == "minecraft:redstone" and rl.min == 4 and rl.max == 5 and rl.bonus == "uniform" and rl.bonus_mult == 1, "redstone ore: 4-5 plus uniform Fortune bonus")
  local cl = ores["backport:deepslate_copper_ore"].loot[1]
  check(cl.item == "backport:raw_copper" and cl.min == 2 and cl.max == 5 and cl.bonus == "ore_drops", "copper ore: 2-5 raw copper with ore_drops")
  eq(ores["backport:deepslate_lapis_ore"].drop_aux, 4, "lapis drops dye data 4")
  eq(ores["backport:deepslate_diamond_ore"].loot[1].item, "minecraft:diamond", "diamond ore drops a diamond")
  eq(raw["backport:raw_gold_block"].harvest_tier, 3, "raw gold block needs an iron pickaxe")
  local cut = require("updates.caves_cliffs_1.cut_copper_steps")
  eq(select(1, cut.shift("backport:cut_copper_slab", 1, 1)), "backport:exposed_cut_copper_slab", "a cut copper slab ages")
  eq(select(2, cut.shift("backport:cut_copper_stairs", 5, 1)), 5, "stairs keep their facing when they age")
  eq(cut.shift("backport:oxidized_cut_copper_slab", 0, 1), nil, "oxidized is the last stage")
  eq(cut.shift("backport:cut_copper_slab", 0, -1), nil, "fresh cannot be scraped")
  do
    local g = require("updates.caves_cliffs_1.amethyst_geode")
    local w = g.worldgen[1]
    eq(w.kind, 7, "geode is the native Java geode feature")
    eq(#w.geode_blocks, 9, "geode: filling, four layers, four bud blocks")
    eq(w.geode_blocks[1], "minecraft:air", "geode filling is air")
    eq(w.rarity, 24, "geode: one chunk in 24")
  end
  local wax = require("updates.caves_cliffs_1.copper_waxing")
  local k, d = wax.waxed("backport:copper", 5)
  check(k == "backport:waxed_copper" and d == 5, "honeycomb waxes a palette block keeping its stage and family")
  k, d = wax.unwaxed("backport:waxed_copper", 9)
  check(k == "backport:copper" and d == 9, "an axe takes the wax off a chiseled block, same stage")
  k, d = wax.waxed("backport:weathered_cut_copper_stairs", 6)
  check(k == "backport:waxed_weathered_cut_copper_stairs" and d == 6, "waxed stairs keep their facing")
  eq(wax.waxed("backport:waxed_cut_copper_slab", 0), nil, "waxed blocks cannot be waxed again")
  eq(wax.unwaxed("backport:cut_copper_slab", 0), nil, "unwaxed blocks have no wax to remove")
  local L = boot({global = with()})
  check(L.blocks["backport:waxed_copper"] and not L.blocks["backport:waxed_copper"].random_tick, "waxed copper never ages")
  check(L.blocks["backport:waxed_exposed_cut_copper_slab"], "waxed cut copper slabs exist")
  local base = L.blocks["backport:polished_tuff_stairs"].base
  check(L.blocks[base] and L.blocks[base].no_item, "tuff stairs stand on a hidden base block")
  for _, name in ipairs({"backport:beehive", "backport:bee_nest", "backport:target", "backport:pale_moss_block"}) do
    check((L.blocks[name].flammability or 0) >= 20, name .. " burns")
  end
end
-- blocks agent B: facing-6 boxes, walls, doors, copper trapdoors and grates (tests/test_blocks_b.lua)
dofile(MOD .. "/tests/test_blocks_b.lua")({check = check, eq = eq, boot = boot, with = with})

------------------------------------------------------------------------ loot, fire, plants (API 1.13)
do
  local Loot, Trees = require("lib.loot"), require("lib.trees")
  eq(table.concat(Loot.chance({0.05, 0.0625, 0.083333336, 0.1}), ","), "50000,62500,83333,100000", "table_bonus chances in parts per million")
  local e = Loot.parse_ench("[{id:33s,lvl:1s},{id:35s,lvl:3s}]")
  eq(e[Loot.SILK_TOUCH], 1, "silk touch parsed"); eq(e[Loot.FORTUNE], 3, "fortune parsed")
  eq(next(Loot.parse_ench(nil)), nil, "no tag, no enchantments")
  local cells, h = Trees.plan({base = 5, extra = 0, canopy = Trees.OAK}, function(a) return a and a or 0.9 end)
  local logs, leaves = 0, 0
  for _, c in ipairs(cells) do if c[4] == "log" then logs = logs + 1 else leaves = leaves + 1 end end
  eq(logs, 5, "a 5 tall trunk"); check(leaves > 20, "a leaf canopy (" .. leaves .. ")"); eq(h, 5, "height")
  local L, B = boot({global = with()})
  local cherry = L.blocks["backport:cherry_leaves"]
  -- Java: Silk Touch or shears -> the leaves, else the sapling; sticks with neither (API 1.39 conditions)
  eq(#cherry.loot, 4, "cherry leaves: silk, shears, sapling, sticks"); eq(cherry.loot[1].when, "silk", "silk first"); eq(cherry.loot[2].when, "shears", "then shears")
  eq(cherry.loot[3].item, "backport:cherry_sapling", "then the sapling"); check(cherry.loot[3].alt and cherry.loot[2].alt and not cherry.loot[1].alt and not cherry.loot[4].alt, "the first three are one chain")
  eq(cherry.loot[3].chance_ppm[1], 50000, "sapling 5 percent"); eq(cherry.loot[4].chance_ppm[5], 100000, "sticks 10 percent at Fortune 4")
  eq(cherry.ignite_odds, 30, "leaves ignite 30"); eq(cherry.flammability, 60, "leaves burn 60")
  eq(#L.blocks["backport:mangrove_leaves"].loot, 3, "mangrove leaves: silk, shears, sticks (no sapling item)")
  check(L.blocks["backport:sculk"].no_drop and L.blocks["backport:reinforced_deepslate"].no_drop, "sculk and reinforced deepslate drop nothing")
  eq(L.blocks["backport:cherry_log"].ignite_odds, 5, "logs ignite 5")
  local sap = L.blocks["backport:cherry_sapling"]
  check(sap.cross and sap.no_collision and sap.random_tick and sap.material == 6, "a sapling is a cross plant that random-ticks")
  check(L.blocks["backport:cherry_sapling_stage1"].no_item and L.blocks["backport:cherry_sapling_stage1"].drop == "backport:cherry_sapling", "stage 1 drops the sapling")
  -- soil: a sapling on stone goes back to the player, on dirt it stays
  L.players[1] = {handle = "P", name = "Steve", effects = {}, slots = {}, state = {name = "Steve", selected_slot = 0, gamemode = "survival", health = 20, alive = true}}
  L.place(5, 64, 5, "minecraft:stone"); L.place(5, 65, 5, "backport:cherry_sapling")
  L.subs.BlockPlace({level = "lv", x = 5, y = 65, z = 5, player = "P"})
  check(L.world["5,65,5"] == nil and L.given[#L.given] and L.given[#L.given].key == "backport:cherry_sapling", "a sapling on stone is refused and returned")
  L.place(7, 64, 7, "minecraft:dirt"); L.place(7, 65, 7, "backport:cherry_sapling")
  L.subs.BlockPlace({level = "lv", x = 7, y = 65, z = 7, player = "P"})
  check(L.world["7,65,7"] ~= nil, "a sapling on dirt stays")
  L.place(7, 64, 7, "minecraft:stone")   -- the dirt goes
  local drops = #L.dropped
  L.subs.BlockNeighbor({level = "lv", x = 7, y = 65, z = 7, face = 0})
  check(L.world["7,65,7"] == nil and #L.dropped == drops + 1, "a plant whose soil goes drops itself")
  eq(B.bus.errors, 0, "no handler raised an error")
  -- big dripleaf tilt: 10 ticks unstable, 10 partial, 10 full, 100 and it rights itself
  L.world = {}
  L.place(1, 65, 1, "backport:big_dripleaf")
  L.subs.BlockStepOn({level = "lv", x = 1, y = 65, z = 1, entity = "e"})
  eq(L.world["1,65,1"].key, "backport:big_dripleaf_unstable", "stepping on a dripleaf makes it unstable")
  for _ = 1, 10 do L.subs.ServerTick({}) end
  eq(L.world["1,65,1"].key, "backport:big_dripleaf_partial", "10 ticks later it is partial")
  for _ = 1, 10 do L.subs.ServerTick({}) end
  eq(L.world["1,65,1"].key, "backport:big_dripleaf_full", "10 more and it is fully tilted")
  for _ = 1, 100 do L.subs.ServerTick({}) end
  eq(L.world["1,65,1"].key, "backport:big_dripleaf", "100 more and it rights itself")
  -- glow lichen: the item on the top of a block puts a film on the down face of the cell above, and on another face adds to it
  L.world = {}
  L.place(5, 64, 5, "minecraft:stone")
  L.subs.ItemUseOn({level = "lv", x = 5, y = 64, z = 5, face = 1, item_id = lce.resolve_item("backport:glow_lichen"), player = "P"})
  eq(L.world["5,65,5"] and L.world["5,65,5"].key, "backport:glow_lichen_0", "a film on the down face: block group 0 (sets 0..15)")
  eq(L.world["5,65,5"].data, 1, "set 1 (bit 1) is data 1")
  L.place(6, 65, 5, "minecraft:stone")
  L.subs.ItemUseOn({level = "lv", x = 6, y = 65, z = 5, face = 4, item_id = lce.resolve_item("backport:glow_lichen"), player = "P"})
  eq(L.world["5,65,5"].key, "backport:glow_lichen_2", "the east face (bit 32) is added: set 33 is group 2 ...")
  eq(L.world["5,65,5"].data, 1, "... data 1")
  local GL = require("updates.caves_cliffs_1.glow_lichen")
  eq(#GL.blocks, 4, "a film family is 4 block ids (64 states), not 63 blocks")
  -- shelf mushroom boxes turn with the facing; the straw bed sleeps only at night and wakes to morning
  local SM = require("updates.wilderness_bound.shelf_mushroom")
  local fb = {}
  for _, b in ipairs(SM.blocks) do fb[b.key] = b end
  eq(table.concat(fb["backport:shelf_mushroom_0_north"].boxes[1], ","), "3,9,9,13,11,16", "Java's small shelf, north")
  eq(table.concat(fb["backport:shelf_mushroom_0_east"].boxes[1], ","), "0,9,3,7,11,13", "turned a quarter: the wall is at x = 0")
  eq(table.concat(fb["backport:shelf_mushroom_0_south"].boxes[1], ","), "3,9,0,13,11,7", "half a turn: the wall is at z = 0")
  local SB = require("updates.wilderness_bound.straw_bed")
  check(SB.is_night(14000) and not SB.is_night(6000) and not SB.is_night(23500), "night is 13000..23000")
  eq(SB.morning(14000), 24000, "sleeping skips to the next morning")
  -- creaking heart: state by roots and time, the link to a creaking
  local CH = require("updates.garden_awakens.creaking_heart")
  eq(CH.wanted(false, true), "backport:creaking_heart", "no logs at both ends: uprooted, day or night")
  eq(CH.wanted(true, false), "backport:creaking_heart_dormant", "rooted by day: dormant")
  eq(CH.wanted(true, true), "backport:creaking_heart_awake", "rooted at night: awake")
  check(CH.is_night(13000) and CH.is_night(22999) and not CH.is_night(23000) and not CH.is_night(12999), "night is 13000..22999")
  eq(CH.wanted(true, true, true), "backport:creaking_heart_natural_awake", "the natural flag is kept")
  eq(CH.wanted(false, false, true), "backport:creaking_heart_natural", "natural and uprooted")
  eq(CH.signal(nil), 0, "no creaking: comparator 0")
  eq(CH.signal(0), 15, "creaking at the heart: 15")
  eq(CH.signal(16), 8, "16 blocks: 15 - floor(7.5) = 8")
  eq(CH.signal(40), 0, "beyond 32: 0")
  check(CH.too_far(34.5) and not CH.too_far(34), "tear down beyond 34 blocks")
  check(math.abs(CH.distance(0.5, 1, 0.5, {x = 0, y = 0, z = 0}) - 1) < 1e-9, "distance is to the heart's bottom centre")
  do   -- spreadResin: logs 1 and 2 above the heart; only (0,2,0) has a free side that is air; BFS reaches depth 2
    local logs, films, placed = {["0,1,0"] = true, ["0,2,0"] = true}, {}, nil
    local w = {is_log = function(x, y, z) return logs[x .. "," .. y .. "," .. z] == true end,
               is_air = function(x, y, z) return not logs[x .. "," .. y .. "," .. z] and not (x == 0 and y == 0 and z == 0) end,
               film = function(x, y, z) return films[x .. "," .. y .. "," .. z] end,
               set_film = function(x, y, z, m) films[x .. "," .. y .. "," .. z] = m end}
    local at = CH.spread({x = 0, y = 0, z = 0}, w, function(n) return 1 end)
    check(at ~= nil, "resin spreads from a heart beside logs")
    local cnt = 0; for _ in pairs(films) do cnt = cnt + 1 end
    eq(cnt, 1, "one film per spread")
    local k, m = next(films)
    check(m == 1 or m == 2 or m == 4 or m == 8 or m == 16 or m == 32, "a single face bit")
    eq(CH.spread({x = 50, y = 0, z = 0}, w, function(n) return 1 end), nil, "no logs near the heart: nothing spreads")
  end
  local AR = require("updates.trails_tales.archaeology")
  eq(AR.dusted(0), 0, "no strokes: dusted 0"); eq(AR.dusted(2), 1, "2 strokes: 1"); eq(AR.dusted(5), 2, "5 strokes: 2"); eq(AR.dusted(9), 3, "9 strokes: 3")
  eq(AR.roll("desert_well", function(n) return 1 end), "backport:arms_up_pottery_sherd", "first weighted entry (Java: arms up sherd, weight 2)")
  eq(AR.roll("desert_well", function(n) return 5 end), "minecraft:brick", "after the two sherds (weight 2 + 2)")
  eq(AR.roll("desert_well", function(n) return n end), "backport:suspicious_stew_saturation", "last weighted entry, last stew effect")
  eq(AR.roll("trail_ruins_rare", function(n) return 1 end), "backport:burn_pottery_sherd", "the rare trail table holds the seven sherds")
  eq(AR.roll("trail_ruins_rare", nil, function() return false end), nil, "without any registered items the rare trail pool has nothing to give")
  eq(AR.roll("ocean_ruin_cold", function(n) return 1 end, function(k) return k ~= "backport:blade_pottery_sherd" end), "backport:explorer_pottery_sherd", "missing items leave the pool")
  local PS = require("updates.caves_cliffs_1.powder_snow")
  check(math.abs(PS.stuck_y(-0.2) + 0.3) < 1e-9, "falling motion x 1.5"); eq(PS.stuck_y(100), 3, "clamped")
  eq(#PS.frost_elements(0), 0, "no frost when not frozen")
  eq(PS.outline_alpha_milli(0), 0, "no outline when not frozen")
  eq(PS.outline_alpha_milli(70), 500, "the outline alpha is frozen / 140 (Java getPercentFrozen)")
  eq(PS.outline_alpha_milli(140), 1000, "fully frozen: alpha 1")
  eq(PS.outline_alpha_milli(999), 1000, "the outline alpha never exceeds 1")
  do
    local half, full = PS.frost_elements(0.5), PS.frost_elements(1)
    eq(#full, 16, "four layers of four strips")
    check((full[1].color & 0xff) > (half[1].color & 0xff), "frozen to the top: the outer frost is stronger")
    eq(full[1].anchor, "top", "the first strip hugs the top edge"); eq(full[3].anchor, "left", "the third the left edge")
    eq(full[1].color >> 8, 0xcfe9ff, "the frost colour")
    check(PS.frost_elements(1, 2)[1].id ~= full[1].id and PS.frost_elements(1, 2)[1].id == PS.frost_id(2, 0), "each local pad has its own element ids")
  end
  eq(PS.step(0, true), 1, "one tick in powder snow: 1 frozen tick"); eq(PS.step(140, true), 140, "frozen ticks stop at 140")
  eq(PS.step(10, false), 8, "outside they go down by 2"); eq(PS.step(1, false), 0, "never below 0")
  eq(PS.damage(139, 40, false), 0, "not yet fully frozen"); eq(PS.damage(140, 40, false), 1, "fully frozen: 1 damage every 40 ticks")
  eq(PS.damage(140, 41, false), 0, "between the beats nothing"); eq(PS.damage(140, 80, true), 5, "blazes, magma cubes and striders take 5")
  local SS = require("updates.chaos_cubed.sulfur_spike")
  do   -- a hanging tip (down tip = state 5) under a sulfur block grows one piece down on the good roll; wrong roll or wrong root: nothing
    local world = {["0,0,0"] = 5, ["0,1,0"] = "sulfur", ["0,2,0"] = "solid"}
    local function get(dx, dy, dz) return world[dx .. "," .. dy .. "," .. dz] or "air" end
    local plan = SS.plan_growth(get, 0.0, 0.25)
    check(plan and #plan == 1 and plan[1][2] == -1 and plan[1][4] == 5, "a sulfur stalactite grows a tip below")
    eq(SS.plan_growth(get, 0.5, 0.25), nil, "the 0.0114 chance is not met")
    world["0,1,0"] = "solid"
    eq(SS.plan_growth(get, 0.0, 0.25), nil, "no sulfur above: no growth (water is not needed, sulfur is)")
    world["0,1,0"] = "sulfur"; world["0,-1,0"] = 6; world["0,-2,0"] = 6; world["0,-3,0"] = 5   -- more than 2 pieces down to the tip
    eq(SS.plan_growth(get, 0.0, 0.25), nil, "the tip is searched through 2 pieces only")
  end
  local RA = require("updates.nether.respawn_anchor")
  eq(#RA.RESPAWN_OFFSETS, 25, "8 + 8 + 8 + 1 respawn offsets")
  do   -- Java getScaledChargeLevel(state, 15) for charge 0..4, and the beehive honey level
    local want = {[0] = 0, 3, 7, 11, 15}
    for i = 0, 4 do
      local b; for _, blk in ipairs(RA.blocks) do if blk.key == RA.KEY[i + 1] then b = blk end end
      check(b and b.comparator and (b.comparator_output or 0) == want[i], "respawn anchor charge " .. i .. " reads " .. want[i])
    end
    local hv = require("updates.buzzy_bees.beehive")
    for _, blk in ipairs(hv.blocks) do check(blk.comparator and (blk.comparator_output or 0) == blk.hive_level, "hive comparator = honey level: " .. blk.key) end
  end
  check(RA.RESPAWN_OFFSETS[1][1] == 0 and RA.RESPAWN_OFFSETS[1][3] == -1 and RA.RESPAWN_OFFSETS[25][2] == 1, "north first, straight up last")
  do   -- open floor everywhere: the first offset (north) wins; with the north cell blocked it is the west one
    local world = {}
    for dx = -2, 2 do for dz = -2, 2 do world[dx .. ",-1," .. dz] = 7 end end
    local function block(dx, dy, dz) return world[dx .. "," .. dy .. "," .. dz] or 0 end
    local o = RA.stand_up(block)
    check(o and o[1] == 0 and o[2] == 0 and o[3] == -1, "the north cell is the first safe spot")
    world["0,0,-1"] = 1
    o = RA.stand_up(block)
    check(o and o[1] == -1 and o[2] == 0 and o[3] == 0, "north blocked: west")
    for dx = -1, 1 do for dz = -1, 1 do if dx ~= 0 or dz ~= 0 then world[dx .. ",0," .. dz] = 1 end end end
    check(RA.stand_up(block) == nil or RA.stand_up(block)[2] ~= 0, "walled in: only the cells above or below are left")
  end
  local PC = require("updates.caves_cliffs_1.powder_snow_cauldron")
  do
    local r = PC.bucket_on({kind = "cauldron", data = 0}, "powder_snow_bucket")
    check(r and r.data == 2 and r.give == "minecraft:bucket", "a powder snow bucket fills an empty cauldron to level 3")
    eq(PC.bucket_on({kind = "cauldron", data = 2}, "powder_snow_bucket").data, 2, "powder snow replaces the water")
    r = PC.bucket_on({kind = "snow_cauldron", level = 3}, "bucket")
    check(r and r.give == "backport:powder_snow_bucket", "an empty bucket takes a full powder snow cauldron")
    eq(PC.bucket_on({kind = "snow_cauldron", level = 2}, "bucket"), nil, "lower levels cannot be bucketed")
    check(PC.snows("rain", 12, true) and not PC.snows("clear", 12, true) and not PC.snows("rain", 1, true) and not PC.snows("rain", 12, false), "snow: weather, cold biome, open sky")
    eq(PC.next_level(1, 0.05), 2, "a 0.1 roll adds a level"); eq(PC.next_level(1, 0.5), 1, "no level on a bad roll"); eq(PC.next_level(3, 0.0), 3, "full stays full")
    eq(PC.content_height(1), 9, "level 1 content at 9 / 16"); eq(PC.content_height(3), 15, "level 3 content at 15 / 16")
  end
  local PSU = require("updates.chaos_cubed.potent_sulfur")
  local ST = PSU.STATE
  eq(PSU.valid_state("air", "magma", ST.dormant), ST.dry, "no water source above: dry")
  eq(PSU.valid_state("water_source", "lava_source", ST.wet), ST.continuous, "lava below: continuous")
  eq(PSU.valid_state("water_source", "magma", ST.wet), ST.dormant, "magma below: dormant to start")
  eq(PSU.valid_state("water_source", "magma", ST.erupting), ST.erupting, "magma below keeps an eruption going")
  eq(PSU.valid_state("water_source", "other", ST.dormant), ST.wet, "water above, nothing hot below: wet")
  do
    local function rnd(a, b) return a end   -- the low roll
    eq(PSU.countdown(ST.dormant, 3, rnd), 10 * 2 + 15, "dormant: 10 * (h - 1) + 15..30")
    eq(PSU.countdown(ST.erupting, 3, rnd), 2 + 1, "erupting: (h - 1) + 1..2")
    local cd, new = PSU.wait_step(ST.dormant, -1, 1, rnd)   -- h = 1: 0 + 15 seconds, one already counted
    check(cd == 14 and new == nil, "a dormant geyser starts counting")
    cd, new = PSU.wait_step(ST.dormant, 1, 1, rnd)
    check(cd == 0 and new == ST.erupting, "dormant -> erupting when the countdown reaches 0")
    cd, new = PSU.wait_step(ST.erupting, 1, 1, rnd)
    check(cd == 0 and new == ST.dormant, "erupting -> dormant when the countdown reaches 0")
    check(PSU.launches(0.0, 2) and PSU.launches(0.49, 2) and not PSU.launches(0.5, 2), "launch while the upward motion is below 0.3 + 0.1 h")
    eq(PSU.column_length(3), 18, "the column is 6 * h blocks")
  end
  local Link = require("lib.creaking_link")
  local hurt
  Link.hooks.hurt = function(h) hurt = h.x end
  local heart = {x = 7, y = 64, z = 7}
  Link.hearts["7,64,7"] = heart
  Link.bind("creaking-1", heart)
  check(Link.bound["creaking-1"] == "7,64,7" and heart.entity == "creaking-1", "a creaking is bound to its heart")
  check(Link.hurt("creaking-1") and hurt == 7, "a hit on a bound creaking reaches the heart")
  Link.unbind("creaking-1")
  check(not Link.hurt("creaking-1") and heart.entity == nil, "an unbound creaking is not the heart's concern")
  local resin = require("updates.garden_awakens.resin_clump")
  eq(#resin.blocks, 4, "resin clump film: 4 block ids x 16 states (63 face sets)")
  -- baked Java trees: a cherry sapling grows a branching tree, four pale oak saplings in a 2x2 grow the mega tree, one does not
  local Data = require("lib.tree_data")
  for _, name in ipairs({"cherry", "poplar", "mangrove", "azalea", "pale_oak"}) do check(#Data[name].samples >= 20, name .. ": baked samples") end
  L.world = {}
  L.place(0, 64, 0, "minecraft:dirt"); L.place(0, 65, 0, "backport:cherry_sapling_stage1")
  check(Trees.grow_named("lv", 0, 65, 0, "cherry", function() return 1 end), "a cherry tree grows")
  local logs, leaves = 0, 0
  for _, b in pairs(L.world) do
    if b.key == "backport:cherry_log" then logs = logs + 1 elseif b.key == "backport:cherry_leaves_natural" then leaves = leaves + 1 end
  end
  check(logs >= 8 and leaves > 100, ("Java's cherry tree: %d logs, %d leaves"):format(logs, leaves))
  eq(L.world["0,65,0"].key, "backport:cherry_log", "the trunk stands where the sapling was")
  -- leaf decay (Java distance 7): a natural leaf with no log within 6 leaves goes and drops its loot; one near a log stays
  local nat = "backport:cherry_leaves_natural"
  L.world = {}
  L.place(10, 65, 10, nat)
  local before = #L.dropped
  L.subs.BlockTick({level = "lv", x = 10, y = 65, z = 10})
  check(L.world["10,65,10"] == nil, "a leaf with no log nearby decays")
  L.world = {}
  L.place(10, 65, 10, nat); L.place(10, 66, 10, nat); L.place(10, 67, 10, "backport:cherry_log")
  L.subs.BlockTick({level = "lv", x = 10, y = 65, z = 10})
  check(L.world["10,65,10"] ~= nil, "a leaf two blocks from a log (distance 2) stays")
  L.world = {}
  for i = 0, 6 do L.place(10 + i, 65, 10, nat) end
  L.place(17, 65, 10, "backport:cherry_log")
  L.subs.BlockTick({level = "lv", x = 10, y = 65, z = 10})
  check(L.world["10,65,10"] == nil, "a leaf 7 blocks from a log (distance 8) decays")
  L.world = {}
  for i = 0, 5 do L.place(10 + i, 65, 10, nat) end
  L.place(16, 65, 10, "backport:cherry_log")
  L.subs.BlockTick({level = "lv", x = 10, y = 65, z = 10})
  check(L.world["10,65,10"] ~= nil, "six leaves then a log: the first is at distance 6 and stays")
  L.world = {}
  local PS = require("updates.garden_awakens.pale_oak_sapling").SAPLINGS["backport:pale_oak_sapling_stage1"]
  for _, c in ipairs({{3, 3}, {4, 3}, {3, 4}, {4, 4}}) do L.place(c[1], 64, c[2], "minecraft:dirt") end
  L.place(3, 65, 3, "backport:pale_oak_sapling_stage1")
  check(PS.tree("lv", 3, 65, 3) == false and L.world["3,65,3"] ~= nil, "a lone pale oak sapling does not grow")
  for _, c in ipairs({{3, 4}, {4, 3}, {4, 4}}) do L.place(c[1], 65, c[2], "backport:pale_oak_sapling") end
  check(PS.tree("lv", 4, 65, 4) == true, "four pale oak saplings grow")
  local pale = 0
  for _, b in pairs(L.world) do if b.key == "backport:pale_oak_log" then pale = pale + 1 end end
  check(pale >= 20, "a 2x2 pale oak trunk (" .. pale .. " logs)")
end

print(("backport host tests: %d checks, %d failures"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
