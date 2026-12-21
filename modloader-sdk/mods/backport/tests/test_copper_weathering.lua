-- The Tricky Trials copper families use Java's shared neighbour-sensitive
-- ChangeOverTimeBlock rule, not the isolated-block shortcut.
local MOD = arg[1] or "mods/backport"
package.path = MOD .. "/scripts/?.lua;" .. MOD .. "/tests/?.lua;" .. package.path

local world, handlers, writes, consumed, damaged, loaded_chunks = {}, {}, {}, 0, 0, nil
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
lce = {
  block_state = function(_, x, y, z)
    assert(y >= 0 and y <= 255, "weathering must not query outside LCE build height")
    if loaded_chunks and not loaded_chunks[math.floor(x / 16) .. "," .. math.floor(z / 16)] then return nil end
    return world[pos(x, y, z)]
  end,
  set_block = function(_, x, y, z, key, data)
    writes[#writes + 1] = {key = key, data = data}
    world[pos(x, y, z)] = {key = key, data = data}
  end,
  resolve_item = function(key) return key == "backport:honeycomb" and 10 or key == "minecraft:wooden_axe" and 11 or nil end,
  player = {
    state = function(player) return player end,
    get_slot = function(player) return player.held end,
  },
  consume_held_item = function(_, n) consumed = consumed + n end,
  damage_held_item = function(_, n) damaged = damaged + n end,
}
local ctx = {live = function() return true end, on = function(name, fn) handlers[name] = fn end}
local copper = require("lib.copper")
local kind = copper.kinds({"copper_grate"})
copper.behaviour(ctx, kind)

local function tick(neighbour, x, y, chunks, second_roll)
  x, y = x or 0, y or 64
  world, writes = {}, {}
  loaded_chunks = chunks
  world[pos(x, y, 0)] = {key = "backport:exposed_copper_grate", data = 0}
  if neighbour then world[pos(x + 1, y, 0)] = neighbour end
  local original = math.random
  local rolls, index = {0, second_roll or 0.3}, 0
  math.random = function() index = index + 1; return rolls[index] end
  handlers.BlockTick({level = 0, x = x, y = y, z = 0})
  math.random = original
  loaded_chunks = nil
  return writes[1]
end

-- With no ageing neighbours, the second Java draw passes and the block ages.
local result = tick(nil)
assert(result and result.key == "backport:weathered_copper_grate", "isolated exposed copper ages")

-- One same-stage ageing neighbour makes f=1/2, so the second draw (0.3) fails
-- Java's f*f chance (0.25). The old helper incorrectly aged this block.
result = tick({key = "backport:exposed_copper_grate", data = 0})
assert(not result, "same-stage copper neighbour reduces oxidation odds")

-- A younger copper block of another family in Manhattan distance 4 vetoes ageing.
require("lib.weathering").register(function(st)
  if st and st.key == "backport:copper" then return 0 end
end)
result = tick({key = "backport:copper", data = 0})
assert(not result, "younger copper family blocks oxidation")

-- The scan reads through world coordinates across the 15/16 chunk boundary
-- when the adjacent chunk is loaded.
result = tick({key = "backport:exposed_copper_grate", data = 0}, 15, 64, {["0,0"] = true, ["1,0"] = true})
assert(not result, "same-stage copper in a loaded neighbouring chunk reduces oxidation odds")

-- Out-of-height neighbours are air in the LCE build. The host read stub errors
-- on invalid Y so this also catches accidental -1 / 256 block_state calls.
result = tick(nil, 0, 0, nil, 0)
assert(result and result.key == "backport:weathered_copper_grate", "oxidation at minimum build height safely ignores below-world cells")
result = tick(nil, 0, 255, nil, 0)
assert(result and result.key == "backport:weathered_copper_grate", "oxidation at maximum build height safely ignores above-world cells")

-- Axe use removes wax before scraping one oxidation stage; honeycomb restores
-- wax at the current stage. Both interactions preserve the block's data.
world = {[pos(0, 64, 0)] = {key = "backport:waxed_weathered_copper_grate", data = 7}}
local player = {selected_slot = 0, held = {item_id = 11}}
assert(handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player}) == true)
assert(world[pos(0, 64, 0)].key == "backport:weathered_copper_grate" and world[pos(0, 64, 0)].data == 7 and damaged == 1,
       "axe removes wax without changing oxidation stage or data")
assert(handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player}) == true)
assert(world[pos(0, 64, 0)].key == "backport:exposed_copper_grate" and world[pos(0, 64, 0)].data == 7 and damaged == 2,
       "next axe use scrapes one stage and preserves data")
player.gamemode = "creative"
assert(handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player}) == true)
assert(world[pos(0, 64, 0)].key == "backport:copper_grate" and world[pos(0, 64, 0)].data == 7 and damaged == 2,
       "creative axe scrapes but does not lose durability")
player.held = {item_id = 10}
assert(handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player}) == true)
assert(world[pos(0, 64, 0)].key == "backport:waxed_copper_grate" and world[pos(0, 64, 0)].data == 7 and consumed == 0,
       "creative honeycomb waxes the current stage without consuming an item")
player.gamemode = 0
world[pos(0, 64, 0)] = {key = "backport:weathered_copper_grate", data = 5}
assert(handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player}) == true)
assert(world[pos(0, 64, 0)].key == "backport:waxed_weathered_copper_grate" and world[pos(0, 64, 0)].data == 5 and consumed == 1,
       "survival honeycomb waxes the current stage, consumes one item, and preserves data")

-- Copper bulbs use a state-preserving special interaction path instead of lib.copper.
local bulb = require("updates.tricky_trials.copper_bulb")
bulb.behaviour(ctx)
player.gamemode = "creative"
world[pos(0, 64, 0)] = {key = "backport:weathered_copper_bulb_lit_powered", data = 0}
assert(handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player}) == true)
assert(world[pos(0, 64, 0)].key == "backport:waxed_weathered_copper_bulb_lit_powered" and consumed == 1,
       "creative honeycomb waxes a lit, powered bulb without consuming an item")
player.gamemode = 0
world[pos(0, 64, 0)] = {key = "backport:weathered_copper_bulb_lit_powered", data = 0}
assert(handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player}) == true)
assert(world[pos(0, 64, 0)].key == "backport:waxed_weathered_copper_bulb_lit_powered" and consumed == 2,
       "survival honeycomb waxes a lit, powered bulb and consumes one item")

-- HoneycombItem / AxeItem state transforms across WeatheringCopper stages:
-- waxing retains stage, unwaxing retains stage, scraping removes one stage,
-- and the first axe use on wax only removes the wax.
local before_consumed, before_damaged = consumed, damaged
copper.behaviour(ctx, kind) -- keep the shared family's handler under test after the bulb checks above
player.held = {item_id = 11}
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    local key = copper.key("copper_grate", stage, waxed)
    world[pos(0, 64, 0)] = {key = key, data = 13}
    local want = copper.key("copper_grate", waxed and stage or math.max(0, stage - 1), false)
    local changed = waxed or stage > 0
    local used = handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player})
    assert((used == true) == changed and world[pos(0, 64, 0)].key == want and world[pos(0, 64, 0)].data == 13,
           ("axe stage %d waxed=%s: expected %s"):format(stage, tostring(waxed), want))
  end
end
assert(damaged == before_damaged + 7, "axe damages only for 7 successful wax removal / scrape operations")

before_consumed = consumed
player.held = {item_id = 10}
player.gamemode = 0
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    local key = copper.key("copper_grate", stage, waxed)
    world[pos(0, 64, 0)] = {key = key, data = 9}
    local want = copper.key("copper_grate", stage, true)
    local changed = not waxed
    local used = handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player})
    assert((used == true) == changed and world[pos(0, 64, 0)].key == want and world[pos(0, 64, 0)].data == 9,
           ("honeycomb stage %d waxed=%s: expected %s"):format(stage, tostring(waxed), want))
  end
end
assert(consumed == before_consumed + 4, "survival honeycomb is consumed once for each of 4 wax transitions")

-- CopperBulbBlock.checkAndFlip changes only powered state on a falling edge;
-- each rising edge flips lit state. All oxidation and wax variants retain the
-- same transition graph (each state is represented by its own registered key).
bulb.behaviour(ctx) -- reinstall its handler after the copper-family transition matrix
local registered = {}
for _, b in ipairs(bulb.blocks) do registered[b.key] = b end
local redstone_power
lce.world = {redstone = function() return 0, redstone_power, 0 end}
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    for _, lit in ipairs({false, true}) do
      local unpowered_key = bulb.key_of(stage, waxed, lit, false)
      local powered_key = bulb.key_of(stage, waxed, not lit, true)
      local falling_key = bulb.key_of(stage, waxed, not lit, false)
      local unpowered_desc = assert(registered[unpowered_key], unpowered_key)
      local powered_desc = assert(registered[powered_key], powered_key)
      assert(unpowered_desc.when_powered == powered_key, unpowered_key .. " rising edge toggles light and marks powered")
      assert(powered_desc.when_unpowered == falling_key, powered_key .. " falling edge preserves light and clears powered")
      local stage_light = ({15, 12, 8, 4})[stage + 1]
      local unpowered_light, powered_light = lit and stage_light or nil, (not lit) and stage_light or nil
      assert(unpowered_desc.light_emission == unpowered_light and powered_desc.light_emission == powered_light,
             ("%s / %s emission expected=%s/%s got=%s/%s"):format(unpowered_key, powered_key, tostring(unpowered_light), tostring(powered_light),
               tostring(unpowered_desc.light_emission), tostring(powered_desc.light_emission)))
      assert(unpowered_desc.comparator and (unpowered_desc.comparator_output or 0) == (lit and 15 or 0) and
             powered_desc.comparator and (powered_desc.comparator_output or 0) == (not lit and 15 or 0),
             unpowered_key .. " comparator follows lit state")

      world[pos(0, 64, 0)] = {key = unpowered_key, data = 0}
      redstone_power = false
      handlers.BlockPlace({level = 0, x = 0, y = 64, z = 0})
      assert(world[pos(0, 64, 0)].key == unpowered_key, unpowered_key .. " steady-off signal does not toggle")
      redstone_power = true
      handlers.BlockPlace({level = 0, x = 0, y = 64, z = 0})
      assert(world[pos(0, 64, 0)].key == powered_key, unpowered_key .. " runtime rising edge")

      world[pos(0, 64, 0)] = {key = powered_key, data = 0}
      handlers.BlockPlace({level = 0, x = 0, y = 64, z = 0})
      assert(world[pos(0, 64, 0)].key == powered_key, powered_key .. " steady-on signal does not toggle")
      redstone_power = false
      handlers.BlockPlace({level = 0, x = 0, y = 64, z = 0})
      assert(world[pos(0, 64, 0)].key == falling_key, powered_key .. " runtime falling edge")
    end
  end
end

-- Bulb redstone state lives in the saved block variant, not a per-player or
-- per-world Lua latch. Reinstalling the handler (the host equivalent of a
-- fresh world session after unload) must respect a persisted powered state:
-- a steady signal cannot toggle it again, while the next rising edge can.
local persisted = bulb.key_of(2, true, false, true)
world[pos(3, 64, 0)] = {key = persisted, data = 0}
redstone_power = true
package.loaded["updates.tricky_trials.copper_bulb"] = nil
bulb = require("updates.tricky_trials.copper_bulb") -- fresh module state after a world/script restart
bulb.behaviour(ctx)
handlers.BlockPlace({level = 0, x = 3, y = 64, z = 0, player = {name = "player-one"}})
assert(world[pos(3, 64, 0)].key == persisted,
       "reloaded waxed bulb with persisted POWERED state does not toggle under steady signal")
redstone_power = false
handlers.BlockPlace({level = 0, x = 3, y = 64, z = 0, player = {name = "player-two"}})
assert(world[pos(3, 64, 0)].key == bulb.key_of(2, true, false, false),
       "falling edge clears persisted POWERED state without changing LIT")
redstone_power = true
handlers.BlockPlace({level = 0, x = 3, y = 64, z = 0, player = {name = "player-two"}})
assert(world[pos(3, 64, 0)].key == bulb.key_of(2, true, true, true),
       "next rising edge toggles once regardless of which player caused the update")

-- HoneycombItem and AxeItem keep CopperBulbBlock's lit/powered properties while
-- swapping wax and oxidation stage; an axe removes wax before oxidation.
player.gamemode = 0
player.held = {item_id = 11}
before_damaged = damaged
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    for _, lit in ipairs({false, true}) do
      for _, powered in ipairs({false, true}) do
        local key = bulb.key_of(stage, waxed, lit, powered)
        local target_stage = waxed and stage or math.max(0, stage - 1)
        local want = bulb.key_of(target_stage, false, lit, powered)
        local changed = waxed or stage > 0
        world[pos(0, 64, 0)] = {key = key, data = 0}
        local used = handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player})
        assert((used == true) == changed and world[pos(0, 64, 0)].key == want,
               ("bulb axe stage=%d waxed=%s lit=%s powered=%s => %s"):format(stage, tostring(waxed), tostring(lit), tostring(powered), want))
      end
    end
  end
end
assert(damaged == before_damaged + 28, "bulb axe damages only for 28 successful wax / stage transitions")

player.held = {item_id = 10}
before_consumed = consumed
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    for _, lit in ipairs({false, true}) do
      for _, powered in ipairs({false, true}) do
        local key = bulb.key_of(stage, waxed, lit, powered)
        local want = bulb.key_of(stage, true, lit, powered)
        world[pos(0, 64, 0)] = {key = key, data = 0}
        local used = handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player})
        assert((used == true) == (not waxed) and world[pos(0, 64, 0)].key == want,
               ("bulb honeycomb stage=%d waxed=%s lit=%s powered=%s => %s"):format(stage, tostring(waxed), tostring(lit), tostring(powered), want))
      end
    end
  end
end
assert(consumed == before_consumed + 16, "bulb survival honeycomb consumes once for 16 plain states")
lce.world = nil

print("copper weathering: ok")
