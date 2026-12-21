-- CopperGrateBlock can hold water; TrapDoorBlock implements SimpleWaterloggedBlock with WATERLOGGED.
-- Copper grate/trapdoor waterlogging uses the separate LCE fluid layer,
-- not block metadata. DoorBlock has no Java waterlogged property, so scripts must not synthesize fluid state.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local blocks, world, fluids, handlers = {}, {}, {}, {}
local consumed, damaged, fluid_writes, fluid_reads = 0, 0, 0, 0
local function p(x, y, z) return x .. "," .. y .. "," .. z end
lce = {
  block_state = function(_, x, y, z) return world[p(x, y, z)] end,
  set_block = function(_, x, y, z, key, data) world[p(x, y, z)] = {key = key, data = data}; return 0 end,
  resolve_item = function(key) return key == "backport:honeycomb" and 10 or key == "minecraft:wooden_axe" and 11 or nil end,
  player = {state = function(player) return player end, get_slot = function(player) return player.held end},
  consume_held_item = function(_, n) consumed = consumed + n end,
  damage_held_item = function(_, n) damaged = damaged + n end,
  world = {
    get_fluid = function(x, y, z) fluid_reads = fluid_reads + 1; return fluids[p(x, y, z)] end,
    set_fluid = function() fluid_writes = fluid_writes + 1; error("copper state changes must not replace the fluid layer") end,
  },
}
local ctx = {live = function() return true end, on = function(name, fn) handlers[name] = fn end}
local registry = require("lib.registry")
local grate = require("updates.tricky_trials.copper_grate")
local trapdoor = require("updates.tricky_trials.copper_trapdoor")
local door = require("updates.tricky_trials.copper_door")
local defs = {}
for _, d in ipairs({grate, trapdoor, door}) do defs[#defs + 1] = {id = d.id, blocks = d.blocks} end
local report = registry.apply({register_block = function(b) blocks[b.key] = b; return true, 0 end}, defs, {})
assert(#report.refused == 0)
local function family(base, waterloggable)
  for stage = 0, 3 do
    for _, waxed in ipairs({false, true}) do
      local key = require("lib.copper").key(base, stage, waxed)
      local b = assert(blocks[key], key)
      assert((b.waterloggable == true) == waterloggable, key .. " fluid capability")
      if waterloggable then assert(not b.no_fluid, key .. " cannot both hold and reject fluid") end
    end
  end
end
family("copper_grate", true)
family("copper_trapdoor", true)
family("copper_door_block", false)

local C = require("lib.copper")
local player = {selected_slot = 0, gamemode = 0}
local function use(key, data, fluid, item)
  world[p(0, 64, 0)] = {key = key, data = data}
  fluids[p(0, 64, 0)] = fluid
  player.held = item and {item_id = item} or nil
  return handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player})
end

-- Both Java waterloggable families preserve source and flowing water through every wax transition.
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    local key = C.key("copper_grate", stage, waxed)
    local fluid = waxed and (8 | (2 << 12)) or 9
    grate.behaviour(ctx)
    local used = use(key, 6, fluid, waxed and 11 or 10)
    local want = C.key("copper_grate", stage, not waxed)
    assert(used == true and world[p(0, 64, 0)].key == want and world[p(0, 64, 0)].data == 6, key .. " wax/axe transition")
    assert(lce.world.get_fluid(0, 64, 0) == fluid, key .. " retains its separate fluid state")

    local trap_key = C.key("copper_trapdoor", stage, waxed)
    trapdoor.behaviour(ctx)
    used = use(trap_key, 13, fluid, waxed and 11 or 10)
    local trap_want = C.key("copper_trapdoor", stage, not waxed)
    assert(used == true and world[p(0, 64, 0)].key == trap_want and world[p(0, 64, 0)].data == 13, trap_key .. " wax/axe transition keeps facing/open/half data")
    assert(lce.world.get_fluid(0, 64, 0) == fluid, trap_key .. " retains its separate fluid state")
    player.held = nil
    assert(handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player}) == true)
    assert(world[p(0, 64, 0)].data == (13 ~ 4) and lce.world.get_fluid(0, 64, 0) == fluid,
           trap_key .. " open/close toggle preserves water and other metadata")
  end
end
assert(fluid_writes == 0, "state transforms never overwrite fluid")
assert(fluid_reads >= 24, "source and flowing layer reads are available")

-- Java DoorBlock has no waterlogged property; it uses normal block replacement without a fabricated fluid state.
door.behaviour(ctx)
local k = C.key("copper_door_block", 2, false)
world[p(0, 64, 0)], world[p(0, 65, 0)] = {key = k, data = 4}, {key = k, data = 10}
player.held = {item_id = 10}
handlers.BlockUse({level = 0, x = 0, y = 64, z = 0, player = player})
assert(world[p(0, 64, 0)].key == C.key("copper_door_block", 2, true) and world[p(0, 64, 0)].data == 4 and
       world[p(0, 65, 0)].key == C.key("copper_door_block", 2, true) and world[p(0, 65, 0)].data == 10,
       "door waxing replaces both halves with their own metadata")
assert(fluid_writes == 0, "door interaction does not manufacture waterlogging")
print("Copper grate/trapdoor fluid capability and transitions passed")
