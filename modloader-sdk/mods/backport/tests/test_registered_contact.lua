-- Run the complete Backport catalog and event bus including the Java model/icon pass.
local root = "mods/backport/"
package.path = root .. "scripts/?.lua;" .. root .. "tests/?.lua;" .. package.path
local mock = require("mock_lce")
local L = mock.new({vanilla = mock.vanilla_names("tools/data/vanilla_195.json"), global = {["config.backport.enabled"] = true}})
lce = L.lce
dofile(root .. "scripts/main.lua")
L.phase = "running"
assert(#L.refusals == 0 and BACKPORT.plan.master)
assert(not L.commands.bplight, "light diagnostics are opt-in")
local ids = {["minecraft:grass"] = lce.resolve_block("minecraft:grass")}
for key in pairs(L.blocks) do ids[key] = lce.resolve_block(key) end
local state = lce.block_state
lce.block_state = function(...)
  local b = state(...)
  if b then b.id = ids[b.key] end
  return b
end
local tick, hits = 0, {}
lce.world = {
  state = function() return {game_time = tick} end,
  nearby = function() return {{entity = 1, player = true}, {entity = 2, player = true}} end,
}
lce.entity = {get_motion = function() return 0.1, 0, 0 end}
lce.player.state = function(p) return {gamemode = "survival", pitch = p == 1 and 30 or -30} end
for _, name in ipairs({"damage_entity", "add_effect", "set_motion", "set_fire"}) do
  lce[name] = function(p) hits[name] = p end
end
local function contact(p, key, variant, source)
  tick = tick + 20
  hits = {}
  L.place(p, 60, 0, key, variant)
  local id = ids[source or key]
  assert(id > 0, key)
  L.subs.BlockEntityInside({level = 1, entity = p, player = p, x = p, y = 60, z = 0, block_id = id})
  assert(BACKPORT.bus.errors == 0, key .. " callback error")
end
local ordinary = 0
local hazard = {
  ["backport:soul_fire"] = "set_fire", ["backport:wither_rose"] = "add_effect",
  ["backport:powder_snow"] = "set_motion", ["backport:powder_snow_cauldron"] = "set_fire",
}
for i, key in ipairs(require("updates.vp_leftovers.sweet_berries").STAGE) do
  hazard[key] = i == 1 and "set_motion" or "damage_entity"
end
for p = 1, 2 do
  contact(p, "minecraft:grass", 0)
  assert(not next(hits))
  assert(ids["backport:short_dry_grass"] and ids["backport:tall_dry_grass"])
  for key, b in pairs(L.blocks) do
    if not hazard[key] then
      for variant = 0, (b.variants and #b.variants or 1) - 1 do
        contact(p, key, variant)
        assert(not next(hits), key .. " variant " .. variant)
        ordinary = ordinary + 1
      end
    end
  end
  local checked = 0
  for key, b in pairs(L.blocks) do
    if key == "backport:soul_lantern" or key:match("copper_lantern$") then
      local icon = key:gsub("^backport:waxed_", "backport:"):gsub("^backport:", "backport:icon_")
      assert(not b.no_item and b.texture == icon and b.placement == 3 and #b.variants == 2, key)
      assert(b.light_emission == (key == "backport:soul_lantern" and 10 or 15), key)
      L.place(p, 59, 0, "minecraft:stone")
      L.place(p, 61, 0, "minecraft:stone")
      L.place(p, 60, 0, key, 2 - p)
      L.subs.BlockPlace({level = 1, player = p, x = p, y = 60, z = 0, block_id = lce.resolve_block(key)})
      local placed = lce.block_state(1, p, 60, 0)
      assert(placed and placed.key == key and placed.data == p - 1, key)
      contact(p, key, placed.data)
      assert(not next(hits), key)
      checked = checked + 1
    end
  end
  assert(checked == 9)
  for key, expected in pairs(hazard) do
    -- Another callback may have changed this cell between the original contact and the current world read.
    contact(p, key, 0, "backport:short_dry_grass")
    assert(not next(hits), "stale grass event produced " .. key .. " effects")
    -- A nearby hazard must not leak its effect to the adjacent grass cell (or
    -- to a harmless Backport grass block). The callback identifies the exact
    -- current cell and its ID; it must not scan or reuse a neighboring ID.
    for _, ground in ipairs({"minecraft:grass", "backport:short_dry_grass"}) do
      tick = tick + 20
      hits = {}
      L.place(p, 60, 0, ground, 0)
      L.place(p + 1, 60, 0, key, 0)
      L.subs.BlockEntityInside({level = 1, entity = p, player = p, x = p, y = 60, z = 0, block_id = ids[ground]})
      assert(not next(hits), ground .. " adjacent to " .. key .. " must remain harmless")
    end
    contact(p, key, 0)
    assert(hits[expected] == p, key .. " contact must affect only the touching player")
  end
end
print(ordinary .. " harmless player/block-state contacts, lanterns, hazards and stale callbacks passed")
