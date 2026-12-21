-- Run from modloader-sdk with build/host/backport/lua54.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local T = require("updates.tricky_trials.trial_chamber")
local AR = require("updates.trails_tales.archaeology")
local registered = {}
for _, feature in ipairs({"tricky_trials.creator_discs", "trails_tales.relic_disc", "trails_tales.armor_trims",
                          "tricky_trials.ominous_bottle", "buzzy_bees.honey"}) do
  for _, item in ipairs(require("updates." .. feature).items) do registered[item.key] = true end
end
local function sequence(...)
  local values, i = {...}, 0
  return function(n)
    i = i + 1
    local value = values[i]
    assert(value and value >= 0 and value < n, "unexpected roll " .. i .. " of " .. n)
    return value
  end
end

-- 26.3 rare trail ruins pool: seven sherds, four templates, one disc. Disabled items leave the pool.
local relic = "backport:music_disc_relic"
for i, name in ipairs({"wayfinder", "raiser", "shaper", "host", "relic"}) do
  local item = name == "relic" and relic or "backport:" .. name .. "_armor_trim_smithing_template"
  assert(registered[item] and AR.roll("trail_ruins_rare", function(n) assert(n == 12); return i + 7 end) == item, name)
end
assert(AR.roll("trail_ruins_rare", function(n) assert(n == 1); return n end, function(k) return k == relic end) == relic)
assert(AR.roll("trail_ruins_rare", nil, function() return false end) == nil)

-- Unique loot boundaries, including the random chance gate. Vault RNG is zero-based.
local function unique(om, gate, roll)
  return T.vault_loot(om, sequence(0, 0, 0, 0, gate, roll))[3]
end
for i = 4, 6 do assert(unique(false, 24, i) == "backport:bolt_armor_trim_smithing_template") end
for i = 3, 5 do assert(unique(true, 74, i) == "backport:flow_armor_trim_smithing_template") end
assert(unique(false, 25, 9) == nil and unique(true, 75, 8) == nil)
assert(unique(false, 24, 10) == "backport:music_disc_precipice")
assert(unique(true, 74, 9) == "backport:heavy_core")
for level = 1, 5 do
  local om = level >= 3
  local loot = T.vault_loot(om, sequence(0, 0, 0, om and 14 or 21, level - (om and 3 or 1), 99))
  assert(loot[2] == "backport:ominous_bottle_" .. level and registered[loot[2]])
end
local honey = T.vault_loot(false, sequence(0, 0, 0, 18, 99))[2]
assert(honey == "backport:honey_bottle" and registered[honey])

-- Open actual vaults and run the delayed ejection path. Unregistered items cannot drop.
local function open(om, roll, expected, disabled)
  local handlers, drops, tick, used = {}, {}, 0, 0
  local block = {key = "backport:vault_active" .. (om and "_ominous" or ""), data = 0}
  local trial_key = om and "backport:ominous_trial_key" or "backport:trial_key"
  lce = {
    world = {state = function() return {game_time = tick, dimension = 0} end},
    store = {get = function() end, set = function() return true end},
    get_block = function() return 1 end, block_state = function() return block end,
    set_block = function(_, _, _, _, key) block.key = key end,
    player = {state = function() return {name = "Alex", selected_slot = 0} end, get_slot = function() return {item_id = 1} end},
    consume_held_item = function() used = used + 1 end,
    resolve_item = function(k)
      if k == trial_key then return 1 end
      return registered[k] and k ~= disabled and 2 or -1
    end,
    drop_item = function(_, _, _, _, key, count) assert(count == 1); drops[#drops + 1] = key end,
  }
  T.behaviour({live = function() return true end, on = function(name, f) handlers[name] = f end})
  local old, rng = math.random, sequence(0, 0, 0, 0, 0, roll)
  math.random = function(lo, hi) assert(lo == 0); return rng(hi + 1) end
  assert(handlers.BlockUse({player = 1, level = 1, x = 1, y = 1, z = 1}))
  math.random = old
  for _, t in ipairs({14, 34, 54}) do
    tick = t
    for _ = 1, 5 do handlers.ServerTick() end
  end
  assert(used == 1 and #drops == (expected and 1 or 0) and drops[1] == expected, tostring(expected))
end
open(false, 9, "backport:music_disc_precipice")
open(true, 8, "backport:music_disc_creator")
open(false, 4, "backport:bolt_armor_trim_smithing_template")
open(true, 3, "backport:flow_armor_trim_smithing_template")
open(true, 8, nil, "backport:music_disc_creator")
print("Backport structure loot: rare archaeology, normal and ominous vault rewards passed")
