package.path = "mods/backport/scripts/?.lua;mods/backport/tests/?.lua;" .. package.path
local mock = require("mock_lce")
local T = require("updates.tricky_trials.trial_chamber")
local levels = require("lib.levels")
-- Real ticks advance by one. Checking equality only at multiples of five used to lose four openings out of five.
for initial = 0, 4 do
  local game = mock.new()
  lce = game.lce
  local e = {level = 1, x = 4, y = 64, z = 6, player = 11}
  game.place(4, 64, 6, T.vault_key("active", false), 0)
  local used, held = 0, true
  lce.player.state = function() return {name = "Alex", selected_slot = 0, x = 4, y = 64, z = 6} end
  lce.player.get_slot = function() return {item_id = 8} end
  lce.player.list = function() return {11} end
  lce.consume_held_item = function() if not held then return -1 end; used = used + 1; return 0 end
  lce.resolve_item = function(item) return item == "backport:trial_key" and 8 or 9 end
  lce.get_block = function() return 0 end
  local handlers = {}
  local function boot()
    levels.forget_all()
    T.behaviour({live = function() return true end, on = function(k, fn) handlers[k] = fn end})
  end
  boot()
  local put = lce.store.set
  lce.store.set = function() return false, -1 end
  assert(handlers.BlockUse(e) and used == 0)
  lce.store.set = function() error("oversized key") end
  assert(handlers.BlockUse(e) and used == 0)
  lce.store.set = put
  for tick = 1, initial do game.game_time = tick; handlers.ServerTick() end
  local random = math.random
  math.random = function() return 0 end -- emerald, arrow, golden apple
  assert(handlers.BlockUse(e))
  math.random = random
  assert(used == 1)
  local function run(t, finish)
    for i = t, finish do game.game_time = initial + i; handlers.ServerTick() end
  end
  run(1, 13); assert(#game.dropped == 0)
  run(14, 19); assert(#game.dropped == 1, "lost first payout at offset " .. initial)
  assert(game.dropped[1].key == "minecraft:emerald")
  handlers.WorldUnload()
  boot()
  game.game_time = initial + 1000
  handlers.BlockTick(e)
  run(1001, 1006)
  assert(#game.dropped == 2 and game.dropped[2].key == "minecraft:arrow")
  run(1007, 1040)
  assert(#game.dropped == 3 and game.dropped[3].key == "minecraft:golden_apple")
  run(1041, 1100)
  assert(handlers.BlockUse(e) and used == 1 and #game.dropped == 3)
  lce.player.state = function() return {name = "Bob", selected_slot = 0, x = 4, y = 64, z = 6} end
  held = false
  handlers.BlockUse(e)
  run(1101, 1200); assert(used == 1 and #game.dropped == 3)
end
print("Backport vaults: all five tick offsets, reload, late resume and key consumption passed")
