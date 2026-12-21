-- Exercise the entire bus: both the powder block and cauldron used to handle one bucket.
local root = "mods/backport/"
package.path = root .. "scripts/?.lua;" .. root .. "tests/?.lua;" .. package.path
local mock = require("mock_lce")
local L = mock.new({vanilla = mock.vanilla_names("tools/data/vanilla_195.json"), global = {["config.backport.enabled"] = true}})
lce = L.lce
local stock, snow, bucket = "minecraft:cauldron", "backport:powder_snow_cauldron", "backport:powder_snow_bucket"
local resolve, get, set = lce.resolve_item, lce.get_block, lce.set_block
local spent, writes, fail, fluid, mode, held
lce.resolve_item = function(k) return k == "minecraft:bucket" and 325 or resolve(k) end
lce.get_block = function(level, x, y, z)
  local b = L.world[x .. "," .. y .. "," .. z]
  if b and b.key == stock then return 118 | (b.data << 12) end
  return get(level, x, y, z)
end
lce.set_block = function(...)
  writes = writes + 1
  if fail then return -1 end
  return set(...)
end
lce.world.get_fluid = function(x, y, z) return y == 61 and fluid or 0 end
lce.player.state = function() return {gamemode = mode, selected_slot = 0} end
lce.player.get_slot = function() return {item_id = held} end
lce.consume_held_item = function(_, n) spent = spent + n; return 0 end
dofile(root .. "scripts/main.lua")
L.phase = "running"
assert(#L.refusals == 0 and BACKPORT.plan.is_active.powder_snow_cauldron)
local function use(key, data, empty)
  L.world, L.given, spent, writes = {}, {}, 0, 0
  L.place(0, 60, 0, key, data)
  held = lce.resolve_item(empty and "minecraft:bucket" or bucket)
  assert(held > 0)
  local e = {level = 1, player = 1, x = 0, y = 60, z = 0, face = 5, item_id = held, key = key}
  local handled = L.subs[empty and "BlockUse" or "ItemUseOn"](e)
  assert(BACKPORT.bus.errors == 0, table.concat(L.logs, "\n"):sub(-800))
  return L.world["0,60,0"], L.world["1,60,0"], handled
end
mode = "survival"
for _, key in ipairs({stock, snow}) do
  for data = 0, key == stock and 3 or 2 do
    local b, beside, handled = use(key, data)
    assert(not beside and writes == 1 and spent == 1 and #L.given == 1, ("writes=%d spent=%d returned=%d"):format(writes, spent, #L.given))
    assert(handled and b.key == snow and b.data == 2 and L.given[1].key == "minecraft:bucket")
  end
end
for data = 0, 2 do
  local b, beside, handled = use(snow, data, true)
  if data < 2 then assert(not handled and spent == 0 and writes == 0)
  else assert(handled and b.key == stock and b.data == 0 and spent == 1 and L.given[1].key == bucket) end
end
for _, id in ipairs({8, 9}) do
  fluid = id | (3 << 12)
  local b, beside, handled = use(stock, 1)
  assert(handled and not beside and b.key == stock and writes == 0 and spent == 0 and #L.given == 0)
end
fluid, fail = 0, true
for _, empty in ipairs({false, true}) do
  local b, beside, handled = use(empty and snow or stock, 2, empty)
  assert(handled and not beside and writes == 1 and spent == 0 and #L.given == 0)
end
fail, mode = false, "creative"
local b, beside = use(stock, 0)
assert(b.key == snow and not beside and spent == 0 and #L.given == 0)
mode = "survival"
b, beside = use("minecraft:stone", 0)
assert(b.key == "minecraft:stone" and beside.key == "backport:powder_snow" and spent == 1)
L.menu_set("feature.powder_snow_cauldron", false)
b, beside = use(stock, 0)
assert(b.key == stock and beside.key == "backport:powder_snow" and spent == 1)
print("Powder snow bucket and cauldron event dispatch passed")
