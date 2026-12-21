-- Run from modloader-sdk. Exercise registration of the tower and dispatch from the saved gravel data.
package.path = "mods/backport/scripts/?.lua;mods/backport/tests/?.lua;" .. package.path
local mock = require("mock_lce")
local game = mock.new({vanilla = mock.vanilla_names("tools/data/vanilla_195.json")})
lce = game.lce
local R = require("lib.registry")
local AR = require("updates.trails_tales.archaeology")
local mud = require("updates.wild.mud")
local caves = require("updates.caves_cliffs_2.java_caves")
local report = R.apply(lce, {AR, mud, caves}, {})
assert(#report.refused == 0, game.refusals[1])
local template = assert(game.structures["backport:trail_ruins_tower"])
local feature = assert(game.reg.worldgen[2])
assert(feature.key == "backport:trail_ruins" and feature.structure == template.key and feature.block == "backport:suspicious_gravel")
assert(game.reg.worldgen[1].key == "backport:java_caves")
assert(#template.blocks == 11 * 11 * 17 and template.palette[2] == "minecraft:gravel")
local gravel = 0
for i, c in ipairs(template.blocks) do
  if c == 1 then gravel = gravel + 1 end
  -- Native houses start four blocks above the courtyard, three blocks off centre.
  if i > 4 * 121 and math.abs((i - 1) % 11 - 5) >= 3 then assert(c == 0) end
end
assert(gravel > 50)
local biomes = {}
for _, b in ipairs(feature.biomes) do biomes[b] = true end
assert(biomes["minecraft:taiga"] and biomes["minecraft:birch_forest_mutated"] and biomes["minecraft:jungle"])
assert(not biomes["minecraft:plains"] and not biomes["minecraft:hell"])
for _, row in ipairs(report.rows) do
  if row.entry.key == feature.key then
    assert(R.available(row, {is_active = {archaeology = true, mud = true}}))
    assert(not R.available(row, {is_active = {archaeology = true}}))
    assert(not R.available(row, {is_active = {mud = true}}))
  end
end

local handlers = {}
AR.behaviour({live = function() return true end, on = function(n, fn) handlers[n] = fn end})
local function tick(n) for _ = 1, n do handlers.ServerTick() end end
local common, rare = "minecraft:brick", "backport:music_disc_relic"
lce.resolve_item = function(key) return key == "backport:brush" and 1 or key == common and 2 or key == rare and 3 or -1 end
for _, base in ipairs({4, 8}) do
  local pos = {level = 1, x = base, y = 64, z = 8, item_id = 1, player = 1}
  game.place(base, 64, 8, feature.block, base)
  assert(handlers.ItemUseOn(pos))
  assert(lce.block_state(1, base, 64, 8).data == base + 1)
  tick(40)
  assert(lce.block_state(1, base, 64, 8).data == base)
  assert(next(game.world_store))
  handlers.WorldUnload()
  require("lib.levels").forget_all()
  local old = math.random
  math.random = function() error("a reload must not reroll an existing find") end
  for i = 1, 10 do assert(handlers.ItemUseOn(pos)); tick(10) end
  math.random = old
  assert(next(game.world_store) == nil)
  assert(game.dropped[#game.dropped].key == (base == 4 and common or rare))
end
assert(#game.dropped == 2 and game.damaged == 2)
print("Trail ruins registration, biome settings, saved loot markers and excavation passed")
-- Main dispatch: disabling a mod feature must not skip its world cleanup, and the shared
-- dimension map remains available to all callbacks until the last one has finished.
local levels = require("lib.levels")
local flushed = false
local probe = {id = "probe", update = "trails_tales", behaviour = function(ctx)
  ctx.on("WorldUnload", function() flushed = levels.dim(1) == 0 end)
end}
local subset = {AR, mud, caves, probe}
package.loaded["lib.catalog"] = {FEATURES = {1, 2, 3, 4}, load = function(i) return subset[i] end}
local boot = mock.new({vanilla = mock.vanilla_names("tools/data/vanilla_195.json")})
lce = boot.lce
dofile("mods/backport/scripts/main.lua")
assert(not BACKPORT.plan.master and #BACKPORT.report.refused == 0)
levels.touch(1)
boot.subs.WorldUnload({})
assert(flushed and not levels.dim(1) and BACKPORT.bus.errors == 0)
print("Backport world cleanup order passed")
