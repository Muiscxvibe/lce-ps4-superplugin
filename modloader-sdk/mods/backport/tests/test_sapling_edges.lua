-- Cherry/pale oak sapling growth across chunk boundaries and sloped player builds.
package.path = "scripts/?.lua;" .. package.path

local blocks, states, datas, unloaded, writes, drops, given = {}, {}, {}, {}, {}, {}, {}
local ids, next_id = { ["minecraft:air"] = 0, ["minecraft:stone"] = 1, ["minecraft:dirt"] = 3 }, 200
local fail_at, write_then_fail, edits_at, edit_pos, edit_key, write_count
local old_random = math.random
math.random = function(n) if n then return 1 end return 0 end
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function put(x, y, z, key, data)
  local p = pos(x, y, z)
  data = data or 0
  states[p], datas[p], blocks[p] = key, data, resolve(key) | (data << 12)
end
local function reset()
  blocks, states, datas, unloaded, writes, drops, given = {}, {}, {}, {}, {}, {}, {}
  fail_at, write_then_fail, edits_at, edit_pos, edit_key, write_count = nil, false, nil, nil, nil, 0
end
_G.lce = {
  resolve_block = resolve,
  get_block = function(_, x, y, z)
    local p = pos(x, y, z)
    if unloaded[p] then return -1 end
    return blocks[p] or 0
  end,
  block_state = function(_, x, y, z)
    local key = states[pos(x, y, z)]
    return key and {key = key, data = datas[pos(x, y, z)] or 0} or nil
  end,
  set_block = function(_, x, y, z, key, data)
    write_count = write_count + 1
    writes[#writes + 1] = {pos(x, y, z), key, data or 0}
    if fail_at == write_count then
      fail_at = nil
      if write_then_fail then put(x, y, z, key, data) end
      return 1
    end
    put(x, y, z, key, data)
    if edits_at == write_count then put(edit_pos[1], edit_pos[2], edit_pos[3], edit_key) end
    return 0
  end,
  drop_item = function(_, x, y, z, key, n) drops[#drops + 1] = {pos(x, y, z), key, n} end,
  give_item = function(player, key, n) given[#given + 1] = {player, key, n} end,
  player = {state = function() return {gamemode = 0, selected_slot = 0} end},
}

local Trees = require("lib.trees")
local Data = require("lib.tree_data")
local function sample(name, index)
  return Trees.decode(Data[name].samples[index or 1], Data[name].palette)
end
local function ground(cells)
  for _, c in ipairs(cells) do if c[4][3] == "ground" then return c end end
end
local function occupied(cells, kind, predicate)
  for _, c in ipairs(cells) do if c[4][3] == kind and (not predicate or predicate(c)) then return c end end
end
local function state_snapshot(cells, x, y, z)
  local before = {}
  for _, c in ipairs(cells) do
    local p = pos(x + c[1], y + c[2], z + c[3])
    before[p] = {blocks[p] or 0, states[p]}
  end
  return before
end
local function check_snapshot(before, label)
  for p, v in pairs(before) do
    assert((blocks[p] or 0) == v[1] and (states[p] or "minecraft:air") == (v[2] or "minecraft:air"), label .. " restores " .. p)
  end
end
local function plant_cherry(x, y, z)
  put(x, y - 1, z, "minecraft:dirt")
  put(x, y, z, "backport:cherry_sapling_stage1")
end

local cherry = sample("cherry")
local leaf = assert(occupied(cherry, "leaf", function(c) return c[1] > 0 end), "Java cherry sample has east-side foliage")
local log = assert(occupied(cherry, "solid", function(c) return c[1] ~= 0 or c[2] ~= 0 or c[3] ~= 0 end), "Java cherry sample has non-root trunk")
local g = assert(ground(cherry), "Java cherry sample has a dirt provider")
local cherry_def = require("updates.trails_tales.cherry_sapling")
local cherry_tree = cherry_def.SAPLINGS["backport:cherry_sapling_stage1"].tree
local function grow_cherry(x, y, z) return cherry_tree("level", x, y, z) end
assert(leaf[1] > 0, "cherry sample has a leaf that crosses east from a boundary sapling")

-- A slope and a player build in a leaf slot: the sapling grows from its own Y, leaves over stone stay untouched,
-- and the sample's ground provider never turns the stone into dirt.
reset()
local cx, cy, cz = 15, 66, -16
plant_cherry(cx, cy, cz)
put(cx + leaf[1], cy + leaf[2], cz + leaf[3], "minecraft:stone")
local slope_soil = {cx + g[1], cy + g[2], cz + g[3]}
-- The base ground cell may be under the origin. Give it a player-edited stone floor only when it is not the sapling support.
if slope_soil[1] ~= cx or slope_soil[3] ~= cz or slope_soil[2] ~= cy - 1 then
  put(table.unpack(slope_soil), "minecraft:stone")
end
local stepped_terrain = pos(cx + 1, cy - 1, cz)
for _, c in ipairs(cherry) do assert(c[1] ~= 1 or c[2] ~= -1 or c[3] ~= 0, "stepped terrain cell is outside the Java sample") end
put(cx + 1, cy - 1, cz, "minecraft:stone")
local stone_leaf = pos(cx + leaf[1], cy + leaf[2], cz + leaf[3])
local stone_ground = pos(table.unpack(slope_soil))
assert(grow_cherry(cx, cy, cz),
  "cherry grows from a planted sapling on a slope near a chunk edge")
assert(blocks[stone_leaf] == 1 and states[stone_leaf] == "minecraft:stone", "tree leaves preserve a player stone build")
assert(blocks[stepped_terrain] == 1 and states[stepped_terrain] == "minecraft:stone", "cherry growth preserves a raised neighboring slope block")
if stone_ground ~= pos(cx, cy - 1, cz) then
  assert(blocks[stone_ground] == 1 and states[stone_ground] == "minecraft:stone", "dirt provider preserves a non-soil build")
end
local crossed = false
for _, c in ipairs(cherry) do
  local wx = cx + c[1]
  if math.floor(wx / 16) ~= math.floor(cx / 16) then crossed = true end
end
assert(crossed, "cherry sample crosses a chunk boundary from this origin")

-- The same boundary tree refuses an unreadable canopy before its first write; the player keeps the sapling.
reset()
plant_cherry(cx, cy, cz)
unloaded[pos(cx + leaf[1], cy + leaf[2], cz + leaf[3])] = true
local before = state_snapshot(cherry, cx, cy, cz)
assert(not grow_cherry(cx, cy, cz),
  "cherry growth waits for the boundary chunk")
assert(#writes == 0, "boundary preflight leaves no partial cherry")
check_snapshot(before, "unloaded cherry growth")

-- A trunk obstruction is a failed Java placement; it remains and the stage-1 sapling is not consumed.
reset()
plant_cherry(cx, cy, cz)
put(cx + log[1], cy + log[2], cz + log[3], "minecraft:stone")
before = state_snapshot(cherry, cx, cy, cz)
assert(not grow_cherry(cx, cy, cz), "solid trunk obstruction rejects cherry growth")
check_snapshot(before, "obstructed cherry growth")

-- A player's block replacing the sapling itself between its tick and tree preflight is not the sapling root.
reset()
put(cx, cy - 1, cz, "minecraft:dirt"); put(cx, cy, cz, "minecraft:stone")
before = state_snapshot(cherry, cx, cy, cz)
assert(not grow_cherry(cx, cy, cz), "a root replaced by a player block aborts cherry growth")
check_snapshot(before, "edited cherry root")

-- If the root changes after another tree cell was written, the in-flight tree aborts and rollback keeps that edit.
reset()
plant_cherry(cx, cy, cz)
before = state_snapshot(cherry, cx, cy, cz)
edits_at, edit_pos, edit_key = 1, {cx, cy, cz}, "minecraft:stone"
assert(not grow_cherry(cx, cy, cz), "an in-flight cherry growth notices a replaced root")
before[pos(cx, cy, cz)] = {resolve("minecraft:stone"), "minecraft:stone"}
check_snapshot(before, "in-flight cherry root edit")

-- A setter that writes the failing cell before refusing still rolls back the whole cherry tree and keeps the sapling.
reset()
plant_cherry(cx, cy, cz)
before = state_snapshot(cherry, cx, cy, cz)
fail_at, write_then_fail = 7, true
assert(not grow_cherry(cx, cy, cz), "failed edge write aborts cherry growth")
check_snapshot(before, "refused cherry growth")

-- Pale oak requires the same-height 2x2. Its north-west sapling anchors the sample even when growth is triggered at the south-east corner.
local pale = sample("pale_oak")
local pale_leaf = assert(occupied(pale, "leaf", function(c) return c[1] > 0 end), "Java pale sample has east-side foliage")
local pale_solid = assert(occupied(pale, "solid"), "Java pale sample has trunk")
assert(pale_leaf[1] > 0, "pale sample reaches across the east chunk edge")
local pale_def = require("updates.garden_awakens.pale_oak_sapling")
local pale_grow = pale_def.SAPLINGS["backport:pale_oak_sapling_stage1"].tree
local function plant_pale_2x2(x, y, z)
  for dx = 0, 1 do for dz = 0, 1 do
    put(x + dx, y - 1, z + dz, "minecraft:dirt")
    put(x + dx, y, z + dz, dx == 0 and dz == 0 and "backport:pale_oak_sapling_stage1" or "backport:pale_oak_sapling")
  end end
end
local px, py, pz = 15, 70, -16
reset()
plant_pale_2x2(px, py, pz)
local pale_slope = pos(px + 2, py - 1, pz)
for _, c in ipairs(pale) do assert(c[1] ~= 2 or c[2] ~= -1 or c[3] ~= 0, "pale slope cell is outside the Java sample") end
put(px + 2, py - 1, pz, "minecraft:stone")
local saplings = {}
for dx = 0, 1 do for dz = 0, 1 do saplings[#saplings + 1] = pos(px + dx, py, pz + dz) end end
assert(pale_grow("level", px + 1, py, pz + 1), "pale oak growth finds its north-west 2x2 at a chunk edge")
assert(blocks[pale_slope] == 1 and states[pale_slope] == "minecraft:stone", "pale oak preserves raised terrain beside its 2x2 base")
for _, p in ipairs(saplings) do assert(states[p] ~= "backport:pale_oak_sapling" and states[p] ~= "backport:pale_oak_sapling_stage1",
  "successful pale oak growth consumes each of its own saplings") end
local pale_crossed = false
for _, c in ipairs(pale) do if math.floor((px + c[1]) / 16) ~= math.floor(px / 16) then pale_crossed = true end end
assert(pale_crossed, "pale oak sample crosses into the neighboring chunk")

-- If any sample cell in that neighboring chunk is unreadable, all four saplings survive with no partial trunk.
reset()
plant_pale_2x2(px, py, pz)
local edge_leaf = pos(px + pale_leaf[1], py + pale_leaf[2], pz + pale_leaf[3])
unloaded[edge_leaf] = true
local pale_before = state_snapshot(pale, px, py, pz)
for _, p in ipairs(saplings) do pale_before[p] = {blocks[p], states[p]} end
assert(not pale_grow("level", px + 1, py, pz + 1), "pale oak waits for an unloaded neighboring chunk")
assert(#writes == 0, "unloaded pale oak placement has no partial writes")
check_snapshot(pale_before, "unloaded pale oak growth")

-- A partial write refusal at the edge restores all four saplings and removes every generated trunk cell.
reset()
plant_pale_2x2(px, py, pz)
pale_before = state_snapshot(pale, px, py, pz)
for _, p in ipairs(saplings) do pale_before[p] = {blocks[p], states[p]} end
fail_at, write_then_fail = 8, true
assert(not pale_grow("level", px + 1, py, pz + 1), "failed pale oak edge write aborts mega-tree placement")
check_snapshot(pale_before, "failed pale oak growth")
for p, key in pairs(states) do assert(key ~= "backport:pale_oak_log", "rollback removes partial pale trunk at " .. p) end

-- A concurrent player edit to one of the four saplings survives rollback after the sample has started placing.
reset()
plant_pale_2x2(px, py, pz)
pale_before = state_snapshot(pale, px, py, pz)
for _, p in ipairs(saplings) do pale_before[p] = {blocks[p], states[p]} end
edits_at, edit_pos, edit_key = 1, {px + 1, py, pz}, "minecraft:stone"
assert(not pale_grow("level", px + 1, py, pz + 1), "an in-flight pale oak growth notices a replaced sapling")
pale_before[pos(px + 1, py, pz)] = {resolve("minecraft:stone"), "minecraft:stone"}
check_snapshot(pale_before, "in-flight pale sapling edit")
for p, key in pairs(states) do assert(key ~= "backport:pale_oak_log", "rollback removes the in-flight pale trunk at " .. p) end

-- Wrong-soil planting is returned to a survival player; failed growth itself neither refunds nor drops saplings.
local plants = require("lib.plants")
local function setup_behaviour(def)
  local callbacks = {}
  def.behaviour({on = function(name, fn) callbacks[name] = fn end, live = function() return true end})
  return callbacks
end
local cherry_def = require("updates.trails_tales.cherry_sapling")
local cherry_events, pale_events = setup_behaviour(cherry_def), setup_behaviour(pale_def)
lce.player = {state = function() return {gamemode = 0} end}
for _, case in ipairs({
  {events = cherry_events, key = "backport:cherry_sapling_stage1", item = "backport:cherry_sapling"},
  {events = pale_events, key = "backport:pale_oak_sapling_stage1", item = "backport:pale_oak_sapling"},
}) do
  reset()
  put(2, 64, 2, "minecraft:stone"); put(2, 65, 2, case.key)
  case.events.BlockPlace({level = "level", x = 2, y = 65, z = 2, player = "survival"})
  assert(states[pos(2, 65, 2)] == "minecraft:air" and given[1][2] == case.item and #drops == 0,
    "invalid planting returns " .. case.item .. " to the survival player")

  reset()
  put(2, 64, 2, "minecraft:dirt"); put(2, 65, 2, case.key)
  if case.item == "backport:cherry_sapling" then
    local c = occupied(cherry, "leaf", function(v) return v[1] > 0 end)
    unloaded[pos(2 + c[1], 65 + c[2], 2 + c[3])] = true
  end
  -- Trigger the configured tree directly: the failed feature must leave its planted sapling alone.
  local entry = (case.key:find("pale_oak", 1, true) and pale_def or cherry_def).SAPLINGS[case.key]
  if case.item == "backport:pale_oak_sapling" then
    put(3, 65, 2, "backport:pale_oak_sapling"); put(2, 65, 3, "backport:pale_oak_sapling"); put(3, 65, 3, "backport:pale_oak_sapling")
    unloaded[pos(2 + pale_leaf[1], 65 + pale_leaf[2], 2 + pale_leaf[3])] = true
  end
  local tree = entry.tree
  local before_drops, before_given = #drops, #given
  assert(tree("level", 2, 65, 2) == false, "an interrupted " .. case.item .. " growth fails")
  assert(states[pos(2, 65, 2)] == case.key and #drops == before_drops and #given == before_given,
    "failed " .. case.item .. " growth preserves the sapling without refund or drop")
end
math.random = old_random
print("sapling edge placement: passed")
