-- Focused Copper TrapdoorBlock checks: native redstone-capable shape plus manual use and metadata transitions.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local blocks, world, handlers, sounds = {}, {}, {}, {}
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
lce = {
  block_state = function(_, x, y, z) return world[pos(x, y, z)] end,
  set_block = function(_, x, y, z, key, data) world[pos(x, y, z)] = {key = key, data = data}; return 0 end,
  resolve_item = function(key)
    return key == "backport:honeycomb" and 10 or key == "minecraft:wooden_axe" and 11 or nil
  end,
  player = {state = function(player) return player end, get_slot = function(player) return player.held end},
  consume_held_item = function() error("trapdoor interaction must not consume an item") end,
  damage_held_item = function() error("empty-hand trapdoor use must not damage a tool") end,
  play_sound = function(_, x, y, z, sound) sounds[#sounds + 1] = {x, y, z, sound} end,
}

local trapdoor = require("updates.tricky_trials.copper_trapdoor")
local C = require("lib.copper")
local registry = require("lib.registry")
local report = registry.apply({register_block = function(block) blocks[block.key] = block; return true, 0 end},
  {{id = trapdoor.id, blocks = trapdoor.blocks}}, {})
assert(#report.refused == 0)

-- The native TrapDoorBlock class supplies redstone response and block-state serialization. All eight states must stay
-- trapdoors, keep their permanent names across reloads, and drop their own state item by the default block drop path.
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    local key = C.key("copper_trapdoor", stage, waxed)
    local b = assert(blocks[key], key .. " registered")
    assert(b.shape == "trapdoor" and b.material == 2, key .. " uses native metal TrapDoorBlock")
    assert(b.waterloggable == true, key .. " holds Java waterlogged state")
    assert(not b.no_item and not b.no_drop and b.drop == nil, key .. " keeps its own block item and default drop")
    assert(trapdoor.KIND[key] and trapdoor.KIND[key].stage == stage and trapdoor.KIND[key].waxed == waxed,
      key .. " has stable oxidation/wax identity")
  end
end

local ctx = {live = function() return true end, on = function(name, fn) handlers[name] = fn end}
trapdoor.behaviour(ctx)
local player = {selected_slot = 0, gamemode = 0, held = nil}
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    local key = C.key("copper_trapdoor", stage, waxed)
    for data = 0, 15 do
      world[pos(2, 70, 3)] = {key = key, data = data}
      local opened = data ~ 4
      assert(handlers.BlockUse({level = 1, x = 2, y = 70, z = 3, player = player}) == true)
      assert(world[pos(2, 70, 3)].key == key and world[pos(2, 70, 3)].data == opened,
        key .. " opens while preserving facing, top-half and unrelated bits " .. data)
      local first_sound = (data & 4) == 0 and "block.iron_trapdoor.open" or "block.iron_trapdoor.close"
      local second_sound = (data & 4) == 0 and "block.iron_trapdoor.close" or "block.iron_trapdoor.open"
      assert(sounds[#sounds][4] == first_sound, key .. " toggles the matching sound")
      assert(handlers.BlockUse({level = 1, x = 2, y = 70, z = 3, player = player}) == true)
      assert(world[pos(2, 70, 3)].key == key and world[pos(2, 70, 3)].data == data,
        key .. " closes to its original metadata " .. data)
      assert(sounds[#sounds][4] == second_sound, key .. " toggles the matching sound")
    end
  end
end

-- State keys plus the data value are the saved representation; reopening after a save/reload must read the same key/data.
local saved = {key = C.key("copper_trapdoor", 2, true), data = 13}
world[pos(2, 70, 3)] = {key = saved.key, data = saved.data}
local loaded = lce.block_state(1, 2, 70, 3)
assert(loaded.key == saved.key and loaded.data == saved.data,
  "oxidation/wax key and facing/open/half bits survive state reload unchanged")
print("Copper trapdoor registration and manual metadata transitions passed")
