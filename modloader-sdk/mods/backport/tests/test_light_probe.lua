-- A complete debug boot. Commands run in the sender's frame without an explicit level.
package.path = "mods/backport/scripts/?.lua;mods/backport/tests/?.lua;" .. package.path
local mock = require("mock_lce")
local L = mock.new({vanilla = mock.vanilla_names("tools/data/vanilla_195.json"),
  config = {["debug.use_log"] = 1}, global = {["config.backport.enabled"] = true}})
lce = L.lce
dofile("mods/backport/scripts/main.lua")
L.phase = "running"
local cmd = assert(L.commands.bplight, "missing read-only light command")
assert(cmd.permission == "op" and cmd.args == "<at:pos>")
local state, key, level, queried, frame
lce.get_block = function(lv, x, y, z)
  assert(lv == frame and x == -4 and y == 64 and z == 10)
  return state
end
lce.block_state = function() return key and {key = key, id = state & 0xfff} end
lce.set_block = function() error("light query changed a block") end
lce.world = {light_at = function(x, y, z)
  queried = queried + 1
  return {block = math.max(0, level - math.abs(x + 4) - math.abs(z - 10)), sky = 0}
end}
local function sample(id, name, want, variant, actual)
  state, key, level, queried = id | (variant << 12), id > 349 and name or nil, actual or want, 0
  local line = cmd.fn({values = {at = {x = -3.25, y = 64, z = 10.5}}})
  assert(line:find(name, 1, true) and line:find("data=" .. variant, 1, true), line)
  assert(line:find("expected=" .. want .. " ", 1, true), line)
  assert(queried == 5 and line:find("center=" .. level .. "/0 N=" .. math.max(0, level - 1) .. "/0", 1, true), line)
end
for _, row in ipairs({{50, "torch", 14}, {75, "unlit_redstone_torch", 0}, {76, "redstone_torch", 7},
                      {123, "redstone_lamp", 0}, {124, "lit_redstone_lamp", 15}, {169, "sea_lantern", 15}}) do
  sample(row[1], "minecraft:" .. row[2], row[3], 0)
end
for variant = 0, 1 do
  sample(349, "minecraft:lantern", 15, variant)
  sample(731, "backport:soul_lantern", 10, variant)
  sample(0, "minecraft:air", 0, 0, 9) -- an old light level after removal must be visible
  sample(0, "minecraft:air", 0, 0, 0) -- then recheck after the light settles
end
for _, stage in ipairs({"", "exposed_", "weathered_", "oxidized_"}) do
  for _, wax in ipairs({"", "waxed_"}) do
    local key = "backport:" .. wax .. stage .. "copper_lantern"
    local block = assert(L.blocks[key], key .. " must be in the registered content descriptors")
    assert(block.light_emission == 15 and block.waterloggable == true and block.placement == 3 and #block.variants == 2,
           key .. " must emit in both waterlogged standing/hanging variants")
    for variant = 0, 1 do sample(lce.resolve_block(key), key, 15, variant) end
  end
end
for stage, name in ipairs({"", "exposed_", "weathered_", "oxidized_"}) do
  for _, wax in ipairs({"", "waxed_"}) do
    local base = "backport:" .. wax .. name .. "copper_bulb"
    local k = base
    for _, edge in ipairs({"when_powered", "when_unpowered", "when_powered", "when_unpowered"}) do
      k = assert(L.blocks[k][edge])
      local lit = k:find("_lit", 1, true) ~= nil
      local n = lit and ({15, 12, 8, 4})[stage] or 0
      local block = assert(L.blocks[k], k .. " registered descriptor")
      assert((block.light_emission or 0) == n, k .. " catalog light emission " .. n)
      assert(block.comparator and (block.comparator_output or 0) == (lit and 15 or 0),
             k .. " comparator output follows LIT")
      sample(lce.resolve_block(k), k, n, 0)
    end
    assert(k == base)
  end
end
assert(cmd.fn({values = {at = {x = 0, y = 256, z = 0}}}):find("range"))
-- Full-bus events. The SDK reports the old ID and aux after a break, while
-- get_block already sees air. Model retained block light and a settled read.
local registered = {["backport:soul_lantern"] = 731, ["backport:copper_lantern"] = 1674,
                    ["backport:soul_torch"] = 1005, ["backport:copper_torch"] = 1185}
local resolve = lce.resolve_block
lce.resolve_block = function(k) return registered[k] or resolve(k) end
frame = 1
local function event(ev, source, data, removed, reading)
  local id = assert(registered[source])
  key, state = source, id | (data << 12)
  if removed then key, state = nil, 0 end
  level, queried = reading, 0
  local n = #L.logs
  L.subs[ev]({x = -4, y = 64, z = 10, block_id = id, aux = data, level = frame})
  assert(BACKPORT.bus.errors == 0, L.logs[#L.logs])
  assert(queried == 5 and #L.logs > n, ev .. " missing " .. source)
  local line = L.logs[#L.logs]
  assert(line:find("center=" .. reading .. "/0", 1, true), line)
  if removed then
    assert(line:find("minecraft:air id=0 data=0", 1, true) and line:find("expected=0 ", 1, true), line)
    assert(line:find("removed=" .. source .. ":" .. id, 1, true), line)
    if ev == "BlockBroken" then assert(line:find("variant=" .. data, 1, true), line)
    else assert(not line:find("variant=", 1, true)) end
  else
    assert(line:find("id=" .. id .. " data=" .. data, 1, true) and line:find("expected=" .. reading .. " ", 1, true), line)
  end
end
for name in pairs(registered) do
  local block = assert(L.blocks[name])
  local torch = name:match("torch$")
  local emission = name:find("soul") and 10 or torch and 14 or 15
  assert(block.light_emission == emission and (torch and block.shape == "torch" or not torch and #block.variants == 2))
  for d = torch and 1 or 0, torch and 5 or 1 do
    event(torch and "BlockPlace" or "BlockUse", name, d, false, emission)
    event("BlockBroken", name, d, true, emission - 1)
    event("BlockNeighbor", name, d, true, 0)
  end
end
registered["minecraft:lantern"] = 349
for data = 0, 1 do
  event("BlockUse", "minecraft:lantern", data, false, 15)
  event("BlockBroken", "minecraft:lantern", data, true, 14)
  event("BlockNeighbor", "minecraft:lantern", data, true, 0)
end
queried = 0
L.subs.BlockBroken({level = frame, x = -4, y = 64, z = 10, block_id = 1117, aux = 0})
assert(queried == 0, "the stock lantern item is not a placed source")
-- A neighbour update against a still-standing torch is not a removal.
key, state = "backport:soul_torch", registered["backport:soul_torch"] | (5 << 12)
L.subs.BlockNeighbor({level = frame, x = -4, y = 64, z = 10, block_id = registered[key]})
assert(queried == 0 and BACKPORT.bus.errors == 0)
print("Stock, mod, redstone, wall torch and removal diagnostics passed")
