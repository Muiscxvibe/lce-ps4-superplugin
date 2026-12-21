-- lantern placement rule (lib/lanterns.lua install_rule): look order, support, breaking; run from modloader-sdk
package.path = "mods/backport/scripts/?.lua;" .. package.path
local world, handlers, gave, dropped = {}, {}, {}, {}
local function k(x, y, z) return x .. "," .. y .. "," .. z end
lce = {
  block_state = function(_, x, y, z) return world[k(x, y, z)] end,
  get_block = function(_, x, y, z) local b = world[k(x, y, z)]; return b and 1 or 0 end,
  set_block = function(_, x, y, z, key, d) world[k(x, y, z)] = key ~= "minecraft:air" and {key = key, data = d} or nil; return 0 end,
  give_item = function(_, key) gave[#gave + 1] = key end, drop_item = function(_, _, _, _, key) dropped[#dropped + 1] = key end,
  player = {state = function(p) return p end},
}
local ctx = {live = function() return true end, on = function(n, f) handlers[n] = f end}
require("lib.lanterns").install_rule(ctx, function(key) return key == "L" end, function(key) return key == "C" end)
local function place(pitch, gm, face) handlers.BlockPlace({level = 0, face = face, x = 0, y = 5, z = 0, player = {pitch = pitch, gamemode = gm or 0}}) end
local function fresh() world = {}; gave = {}; dropped = {}; world["0,5,0"] = {key = "L", data = 0} end
fresh(); world["0,4,0"] = {key = "S"}; place(-30); assert(world["0,5,0"].data == 0, "looking up but only floor support: standing")
fresh(); world["0,4,0"] = {key = "S"}; world["0,6,0"] = {key = "S"}; place(-30); assert(world["0,5,0"].data == 1, "both: looking up hangs")
fresh(); world["0,4,0"] = {key = "S"}; world["0,6,0"] = {key = "S"}; place(30); assert(world["0,5,0"].data == 0, "both: looking down stands")
fresh(); world["0,6,0"] = {key = "C", data = 0}; place(30); assert(world["0,5,0"].data == 1, "chain above holds")
fresh(); world["0,6,0"] = {key = "C", data = 4}; place(30); assert(world["0,5,0"] == nil and gave[1] == "L", "sideways chain does not; item returned")
fresh(); place(0, 1); assert(world["0,5,0"] == nil and #gave == 0, "creative: nothing returned")
fresh(); world["0,4,0"] = {key = "S"}; handlers.BlockNeighbor({level = 0, x = 0, y = 5, z = 0}); assert(world["0,5,0"], "supported stays")
world["0,4,0"] = nil; handlers.BlockNeighbor({level = 0, x = 0, y = 5, z = 0}); assert(world["0,5,0"] == nil and dropped[1] == "L", "unsupported breaks")
-- API 1.32: a mod block holds only by its engine face coverage (solid_faces: bit 0 down, bit 1 up); a slab (down face only) does not hold a lantern standing on it
lce.block_info = function(key) if key == "SLAB" then return {solid_faces = {1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1}} elseif key == "CUBE" then return {solid_faces = {63}} end end
fresh(); world["0,4,0"] = {key = "SLAB", data = 0}; place(30); assert(world["0,5,0"] == nil and gave[1] == "L", "bottom slab top is not sturdy: refused")
fresh(); world["0,4,0"] = {key = "CUBE", data = 0}; place(30); assert(world["0,5,0"].data == 0, "full mod cube holds")
fresh(); world["0,6,0"] = {key = "SLAB", data = 0}; place(-30); assert(world["0,5,0"] ~= nil and world["0,5,0"].data == 1, "slab underside (down bit) holds a hanging lantern")
-- Both models share the light of the registered block, even when placement switches the variant.
local blocks, models = {}, {}
local sdk = {
  register_block = function(b) blocks[b.key] = b; return true, 0 end,
  block_model_json = function(json) return json end,
  register_block_model = function(m)
    models[m.block] = models[m.block] or {}
    models[m.block][m.variant] = m
    return true, 0
  end,
}
local soul = require("updates.nether.chain_soul_lantern")
local copper = require("updates.copper_age.copper_lantern_chain")
local defs = {}
for _, def in ipairs({soul, copper}) do
  defs[#defs + 1] = {id = def.id, blocks = def.blocks, models = def.models}
end
local report = require("lib.registry").apply(sdk, defs, {})
assert(#report.refused == 0)
local function check(def, key, light)
  local block = assert(blocks[key], key)
  local texture = key:gsub("backport:waxed_", "backport:")
  assert(block.light_emission == light and block.placement == 3 and #block.variants == 2, key)
  assert(block.texture == texture and block.waterloggable and not block.no_fluid, key)
  def.behaviour(ctx)
  for variant = 0, 1 do
    assert(models[key][variant].layer == "cutout" and
           models[key][variant].model:find('"lantern": "' .. texture .. '"', 1, true), key .. " model texture")
    for _, water in ipairs({0, 9}) do
      -- The fluid layer is independent of the model variant. No state swap
      -- into an unlit block, or explicit draining, even for a side click.
      lce.world = {get_fluid = function() return water end, set_fluid = function() error("unexpected drain") end}
      fresh()
      world["0,5,0"].key = key
      world["0,5,0"].data = 1 - variant
      world[variant == 0 and "0,4,0" or "0,6,0"] = {key = "S"}
      place(variant == 0 and 30 or -30, 0, 5)
      local result = world["0,5,0"]
      assert(result.key == key and result.data == variant and blocks[result.key].light_emission == light, key)
      assert(lce.world.get_fluid(0, 5, 0) == water, key .. " retains the fluid layer through orientation correction")

      -- Simulate the native unload/reload boundary: the block state (including
      -- standing/hanging data) and separate fluid layer are saved by the host,
      -- then the feature is registered again with the same static light value.
      local saved = {key = result.key, data = result.data, fluid = water}
      fresh()
      world["0,5,0"] = {key = saved.key, data = saved.data}
      lce.world = {get_fluid = function() return saved.fluid end, set_fluid = function() error("reload must not rewrite fluid") end}
      local loaded = world["0,5,0"]
      assert(loaded.key == key and loaded.data == variant and lce.world.get_fluid(0, 5, 0) == water, key .. " state and water survive reload")
      assert(blocks[loaded.key].light_emission == light and models[loaded.key][variant].model:find('"lantern": "' .. texture .. '"', 1, true),
             key .. " reload keeps emitted light and model texture")
    end
    lce.world = nil
  end
end
local function recipe(def, key, metal, torch)
  for _, r in ipairs(def.recipes) do
    if r.result == key and r.width == 3 and r.height == 3 then
      assert(r.count == 1 and #r.cells == 9)
      for i, cell in ipairs(r.cells) do assert(cell == (i == 5 and torch or metal), key) end
      return
    end
  end
  error("missing recipe for " .. key)
end
recipe(soul, "backport:soul_lantern", "minecraft:iron_nugget", "backport:soul_torch")
recipe(copper, "backport:copper_lantern", "backport:copper_nugget", "backport:copper_torch")
check(soul, "backport:soul_lantern", 10)
for _, wax in ipairs({"", "waxed_"}) do
  for _, stage in ipairs({"", "exposed_", "weathered_", "oxidized_"}) do
    check(copper, "backport:" .. wax .. stage .. "copper_lantern", 15)
  end
end
-- Simulate loading the Backport descriptors again after a world reload. The
-- host owns the saved block variant/fluid; registration restores the same
-- static light and model for every plain/waxed and copper oxidation key.
blocks, models = {}, {}
local reloaded_report = require("lib.registry").apply(sdk, defs, {})
assert(#reloaded_report.refused == 0)
check(soul, "backport:soul_lantern", 10)
for _, wax in ipairs({"", "waxed_"}) do
  for _, stage in ipairs({"", "exposed_", "weathered_", "oxidized_"}) do
    check(copper, "backport:" .. wax .. stage .. "copper_lantern", 15)
  end
end
-- A stock block has no mod key. Its packed metadata determines which face reaches the lantern.
local stock = {}
lce.block_state = function(_, x, y, z) assert(y >= 0 and y <= 255); return world[k(x, y, z)] end
lce.get_block = function(_, x, y, z) return stock[k(x, y, z)] or 0 end
soul.behaviour(ctx)
local function support(id, data, standing, hanging)
  for variant = 0, 1 do
    fresh()
    world["0,5,0"].key = "backport:soul_lantern"
    stock = {[variant == 0 and "0,4,0" or "0,6,0"] = id | (data << 12)}
    place(30)
    local result = world["0,5,0"]
    local want = ({standing, hanging})[variant + 1]
    assert((result ~= nil) == want, ("support %d:%d variant %d"):format(id, data, variant))
    if want then assert(result.data == variant) else assert(gave[1] == "backport:soul_lantern") end
  end
end
support(349, 0, false, false) -- stock lantern
support(169, 0, true, true) -- sea lantern
support(107, 0, false, false) -- fence gate
support(187, 4, false, false)
for _, id in ipairs({44, 126, 182, 205, 312}) do
  support(id, 2, false, true)
  support(id, 10, true, false)
end
for _, id in ipairs({53, 323}) do
  support(id, 3, false, true)
  support(id, 7, true, false)
end
for _, id in ipairs({96, 167, 278}) do
  support(id, 1, false, true)
  support(id, 9, true, false)
  support(id, 5, false, false)
  support(id, 13, false, false)
end
stock = {}
fresh()
world["0,5,0"].key = "backport:soul_lantern"
world["0,4,0"] = {key = "backport:iron_chain", data = 0}
place(30)
assert(world["0,5,0"].data == 0)
world["0,4,0"].data = 8
handlers.BlockNeighbor({level = 0, x = 0, y = 5, z = 0})
assert(world["0,5,0"] == nil and dropped[1] == "backport:soul_lantern")
assert(not require("lib.lanterns").supports(0, 0, 255, 0, true))
-- A failed world read is not air, and a failed removal must never mint a spare lantern.
local write = lce.set_block
for _, def in ipairs({soul, copper}) do
  def.behaviour(ctx)
  fresh()
  local key = def == soul and "backport:soul_lantern" or "backport:waxed_weathered_copper_lantern"
  world["0,5,0"].key = key
  local neighbor = {level = 0, x = 0, y = 5, z = 0}
  stock["0,4,0"] = -1
  place(30)
  handlers.BlockNeighbor(neighbor)
  assert(world["0,5,0"] and #gave == 0 and #dropped == 0, "unreadable support: leave intact")
  stock["0,4,0"] = nil
  lce.set_block = function() return -4 end
  place(30)
  handlers.BlockNeighbor(neighbor)
  assert(#gave == 0 and #dropped == 0, "failed removal: no refund or drop")
  lce.set_block = write
  handlers.BlockNeighbor(neighbor)
  handlers.BlockNeighbor(neighbor)
  assert(not world["0,5,0"] and dropped[1] == key and #dropped == 1, "one drop on successful removal")
end
fresh()
world["0,5,0"].key = "other:copper_lantern"
place(30)
assert(world["0,5,0"] and #gave == 0, "leave unrelated mods' lanterns alone")
for key, block in pairs(blocks) do
  assert(block.harvest_tool == "pickaxe" and block.harvest_tier == 1, key .. " accepts a wooden pickaxe")
end

-- Java 26.3 LanternBlock drops itself by hand. The successful removal event may
-- see an empty slot after a pickaxe broke, so the hand must be read before removal.
lce.player.get_slot = function(player, slot) return player.slots[slot] end
for _, def in ipairs({soul, copper}) do
  def.behaviour(ctx)
  local player = {gamemode = "survival", selected_slot = 3, slots = {}}
  local e = {level = 0, x = 0, y = 5, z = 0, player = player, block_id = def == soul and 731 or 1688}
  local key = def == soul and "backport:soul_lantern" or "backport:waxed_oxidized_copper_lantern"
  local function start(item, block)
    fresh()
    world["0,5,0"] = {id = e.block_id, key = block or key, data = 1}
    player.slots[3] = {item_id = item}
    handlers.BlockBreak(e)
    assert(#dropped == 0, "no drop before successful removal")
  end
  start(0)
  world["0,5,0"] = nil
  handlers.BlockBroken(e)
  handlers.BlockBroken(e)
  assert(#dropped == 1 and dropped[1] == key, "one base item after hand break")
  start(0)
  handlers.BlockBroken({level = e.level, x = e.x, y = e.y, z = e.z, block_id = e.block_id, player = {}})
  assert(#dropped == 0, "a different player cannot complete the hand break")
  start(0)
  handlers.WorldUnload()
  handlers.BlockBroken(e)
  assert(#dropped == 0, "no pending drop after leaving the world")
  start(0) -- an interrupted hand break followed by a picked break
  start(270)
  player.slots[3].item_id = 0
  handlers.BlockBroken(e)
  assert(#dropped == 0, "pickaxe drop belongs to the game")
  start(0, "backport:iron_chain")
  handlers.BlockBroken(e)
  assert(#dropped == 0, "chains still require a pickaxe")
  player.gamemode = "creative"
  start(0)
  handlers.BlockBroken(e)
  assert(#dropped == 0, "creative hand break gives nothing")
end

-- Probe distinguishes sky light from block light and an unavailable read from darkness.
local probe = require("lib.lanterns").light_probe(report.rows)
local logs = {}
local event = {level = 0, x = 1, y = 64, z = 2}
lce.log = function(line) logs[#logs + 1] = line end
lce.set_block = function() error("probe must be read-only") end
lce.world = {light_at = function(x, y, z)
  assert(y == 64)
  if x == 0 then return nil, -4 end
  return {block = 10 - math.abs(x - 1) - math.abs(z - 2), sky = 15}, 0
end}
stock = {["1,64,2"] = 731 | (1 << 12)}
probe("BlockUse", event, {key = "backport:soul_lantern"})
assert(logs[1]:find("id=731 data=1 at=1,64,2 expected=10 block/sky center=10/15 N=9/15 E=9/15 S=9/15 W=err-4", 1, true))
stock["1,64,2"] = 349
probe("BlockPlace", event)
assert(logs[2]:find("minecraft:lantern id=349 data=0 at=1,64,2 expected=15", 1, true))
stock["1,64,2"] = 1688 | (1 << 12)
probe("BlockUse", event, {key = "backport:waxed_oxidized_copper_lantern"})
assert(logs[3]:find("id=1688 data=1 at=1,64,2 expected=15", 1, true))
stock["1,64,2"] = 1
probe("BlockUse", event)
assert(#logs == 3)
print("ok")
