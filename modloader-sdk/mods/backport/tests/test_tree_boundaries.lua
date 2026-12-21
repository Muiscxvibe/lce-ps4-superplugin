-- Tree placement is atomic with respect to chunk availability and leaves player blocks alone.
package.path = "scripts/?.lua;" .. package.path

local world, states, writes, unloaded = {}, {}, {}, {}
local keys, next_block_id, state_data = {}, 200, {}
local block_ids = { ["minecraft:air"] = 0, ["minecraft:stone"] = 1,
  ["minecraft:grass"] = 2, ["minecraft:dirt"] = 3, ["minecraft:mycelium"] = 110,
  ["backport:cherry_sapling_stage1"] = 6,
  ["backport:pale_oak_sapling"] = 6, ["backport:pale_oak_sapling_stage1"] = 6 }
local fail_at, writes_seen, attempted, edit_after, edit_pos, unload_after_first = nil, 0, {}, nil, nil, nil
_G.lce = {
  resolve_block = function(key)
    if block_ids[key] then return block_ids[key] end
    if not keys[key] then keys[key], next_block_id = next_block_id, next_block_id + 1 end
    return keys[key]
  end,
  get_block = function(_, x, y, z)
    local p = x .. "," .. y .. "," .. z
    if unloaded[p] then return -1 end -- lce.get_block returns -1 when the host cannot read this block
    return world[p] or ((block_ids[states[p]] or keys[states[p]] or 0) | ((state_data[p] or 0) << 12))
  end,
  block_state = function(_, x, y, z)
    local key = states[x .. "," .. y .. "," .. z]
    return key and {key = key, data = state_data[x .. "," .. y .. "," .. z] or 0} or nil
  end,
  set_block = function(_, x, y, z, key, data)
    local p = x .. "," .. y .. "," .. z
    writes_seen = writes_seen + 1
    attempted[p] = (attempted[p] or 0) + 1
    writes[#writes + 1] = p
    if fail_at == writes_seen then fail_at = nil; return 1 end
    states[p], state_data[p] = key, data or 0
    world[p] = (block_ids[key] or keys[key] or lce.resolve_block(key)) | ((data or 0) << 12)
    if edit_after == writes_seen then
      states[edit_pos], world[edit_pos], edit_after = "minecraft:stone", 1, nil
    end
    if unload_after_first then unloaded[unload_after_first], unload_after_first = true, nil end
    return 0
  end,
}

local Trees = require("lib.trees")
local data = require("lib.tree_data").cherry
local cells = Trees.decode(data.samples[1], data.palette)
local leaf
for _, c in ipairs(cells) do if c[4][3] == "leaf" then leaf = c; break end end
assert(leaf, "Java reference sample includes leaves")
local function pos(c) return c[1] .. "," .. (65 + c[2]) .. "," .. c[3] end

-- The local Java reference is TreeBake.java executing Java 26.3's configured CherryTreeGrower feature.
-- A Java placement sample cannot be committed partially when its target chunk is unavailable.
unloaded[pos(leaf)] = true
assert(not Trees.grow_named("level", 0, 65, 0, "cherry", function() return 1 end),
       "growth waits when a sampled leaf crosses into an unloaded chunk")
assert(#writes == 0, "an unavailable canopy cell leaves the entire tree unmodified")

-- Reload the target chunk, but put a player block at a leaf position: Java leaves are replaceable only
-- at allowed leaf sites; the tree may grow while the player block remains untouched.
unloaded = {}
world[pos(leaf)] = 1 -- stock stone
assert(Trees.grow_named("level", 0, 65, 0, "cherry", function() return 1 end), "tree grows in loaded chunks")
assert(world[pos(leaf)] == 1, "growth preserves a player-placed solid block in the canopy")

-- The Java sample's dirt conversion is allowed on soil, but must not overwrite a player's stone floor.
local ground
for _, c in ipairs(cells) do if c[4][3] == "ground" then ground = c; break end end
assert(ground, "Java reference sample has a ground conversion")
world, states, writes, unloaded, writes_seen, attempted = {}, {}, {}, {}, 0, {}
world[pos(ground)] = 1
assert(Trees.grow_named("level", 0, 65, 0, "cherry", function() return 1 end), "tree can grow beside a non-soil ground edit")
assert(world[pos(ground)] == 1, "ground conversion preserves a stone player build")

-- A host refusal during the write phase must undo the writes already applied, including the trunk.
world, states, writes, unloaded, writes_seen = {}, {}, {}, {}, 0
local base_ground = ground[1] .. "," .. (65 + ground[2]) .. "," .. ground[3]
world[base_ground] = 3
local origin = "0,65,0"
world[origin], states[origin] = 6, "backport:cherry_sapling_stage1"
local before = {}
for _, c in ipairs(cells) do
  local p = pos(c)
  before[p] = world[p] or block_ids[states[p]] or 0
end
fail_at = 3
assert(not Trees.grow_named("level", 0, 65, 0, "cherry", function() return 1 end), "a rejected block write fails growth")
for p, id in pairs(before) do assert((world[p] or 0) == id, "failed growth restores " .. p) end

-- The generic `T.grow` path accepts a wood/leaf spec too; its interrupted writes must be transactional like baked trees.
world, states, writes, unloaded, writes_seen, attempted = {}, {}, {}, {}, 0, {}
local generic = {log = "backport:test_log", leaves = "backport:test_leaves", base = 3, extra = 0}
world[origin], states[origin] = 6, "backport:cherry_sapling_stage1"
local generic_cells = Trees.plan(generic, function() return 0 end)
local generic_before = {}
for _, c in ipairs(generic_cells) do
  local p = c[1] .. "," .. (65 + c[2]) .. "," .. c[3]
  generic_before[p] = (world[p] or block_ids[states[p]] or 0)
end
fail_at = 3
assert(not Trees.grow("level", 0, 65, 0, generic, function() return 0 end), "generic growth stops after a refused write")
for p, id in pairs(generic_before) do assert((world[p] or 0) == id, "generic growth restores " .. p) end

-- If a target unloads after the first write, do not issue a write to that now-missing cell.
local first_solid
for _, c in ipairs(cells) do if c[4][3] == "solid" then first_solid = c; break end end
assert(first_solid, "Java reference sample includes trunk cells")
local unavailable = first_solid[1] .. "," .. (65 + first_solid[2]) .. "," .. first_solid[3]
world, states, writes, unloaded, writes_seen, attempted = {}, {}, {}, {}, 0, {}
world[base_ground], world[origin], states[origin] = 3, 6, "backport:cherry_sapling_stage1"
unload_after_first = unavailable
assert(not Trees.grow_named("level", 0, 65, 0, "cherry", function() return 1 end), "growth aborts when a target unloads during placement")
assert(not attempted[unavailable], "growth never writes to the newly unavailable cell")

-- A later edit to a cell already written by the tree must survive rollback after a subsequent refusal.
world, states, writes, unloaded, writes_seen, attempted = {}, {}, {}, {}, 0, {}
world[base_ground], world[origin], states[origin] = 3, 6, "backport:cherry_sapling_stage1"
edit_after, edit_pos, fail_at = 1, base_ground, 4
assert(not Trees.grow_named("level", 0, 65, 0, "cherry", function() return 1 end), "later refusal aborts growth")
assert(world[base_ground] == 1 and states[base_ground] == "minecraft:stone", "rollback preserves the later player edit")

-- The pale-oak sapling wrapper temporarily clears its 2x2, then must restore all four saplings
-- when either a real obstruction or an unavailable chunk makes Java feature placement fail.
local sapling = require("lib.sapling").def({
  id = "test_pale_oak", update = "garden_awakens", java = "1.21.4", title = "Pale oak",
  needs = {}, wood = "pale_oak", name = "Pale Oak", rgb = 0x665544, tree = "pale_oak", mega = true,
})
local grow = sapling.SAPLINGS["backport:pale_oak_sapling_stage1"].tree
local nw_x, nw_z, y = 3, 3, 65
local saplings = {
  {3, 3, "backport:pale_oak_sapling_stage1"}, {4, 3, "backport:pale_oak_sapling"},
  {3, 4, "backport:pale_oak_sapling"}, {4, 4, "backport:pale_oak_sapling"},
}
local pale_cells = Trees.decode(require("lib.tree_data").pale_oak.samples[1], require("lib.tree_data").pale_oak.palette)
local natural_palette = require("lib.tree_data").pale_oak_creaking.palette
local planted_has_heart, natural_has_heart = false, false
for _, e in ipairs(require("lib.tree_data").pale_oak.palette) do
  if e[1]:find("creaking_heart", 1, true) then planted_has_heart = true end
end
for _, e in ipairs(natural_palette) do
  if e[1]:find("creaking_heart_natural", 1, true) then natural_has_heart = true end
end
assert(not planted_has_heart and natural_has_heart,
       "Java reference keeps the natural-only heart out of planted pale-oak sapling growth")
local obstruction, boundary_leaf
for _, c in ipairs(pale_cells) do
  local p = (nw_x + c[1]) .. "," .. (y + c[2]) .. "," .. (nw_z + c[3])
  if c[4][3] == "solid" and not (y + c[2] == y and (p == "3,65,3" or p == "4,65,3" or p == "3,65,4" or p == "4,65,4")) then obstruction = p end
  if c[4][3] == "leaf" then boundary_leaf = p end
end
assert(obstruction and boundary_leaf, "Java reference pale oak sample has non-sapling trunk and canopy cells")
local function plant_four()
  for _, c in ipairs(saplings) do
    local p = c[1] .. "," .. y .. "," .. c[2]
    states[p], world[p] = c[3], 6
    local soil = c[1] .. "," .. (y - 1) .. "," .. c[2]
    states[soil], world[soil] = "minecraft:dirt", 3
  end
end
local function all_four_restored()
  for _, c in ipairs(saplings) do
    local p = c[1] .. "," .. y .. "," .. c[2]
    if states[p] ~= c[3] then return false end
  end
  return true
end
local old_random = math.random
math.random = function() return 1 end
world, states, writes, unloaded = {}, {}, {}, {}
plant_four()
world[obstruction], states[obstruction] = 1, "minecraft:stone"
assert(grow("level", 4, y, 4) == false, "solid obstruction rejects mega-tree growth")
assert(all_four_restored(), "obstructed mega-tree restores all four saplings")
world, states, writes, unloaded = {}, {}, {}, {}
plant_four()
unloaded[boundary_leaf] = true
assert(grow("level", 4, y, 4) == false, "unloaded canopy chunk rejects mega-tree growth")
assert(all_four_restored(), "unloaded-chunk failure restores all four saplings")
world, states, writes, unloaded, writes_seen = {}, {}, {}, {}, 0
plant_four()
fail_at = 2
assert(grow("level", 4, y, 4) == false, "a refused feature write rejects mega-tree growth")
assert(fail_at == nil, "the write refusal must be reached after soil checks")
assert(all_four_restored(), "failed mega-tree placement restores all four saplings")

-- A build placed after the 2x2 scan but during feature writes is preserved by transactional preflight.
world, states, writes, unloaded, writes_seen, attempted = {}, {}, {}, {}, 0, {}
plant_four()
local edited_sapling = "4,65,3"
edit_after, edit_pos = 1, edited_sapling
assert(grow("level", 4, y, 4) == false, "a sapling changed during feature writes aborts mega-tree growth")
assert(states[edited_sapling] == "minecraft:stone" and world[edited_sapling] == 1,
       "failed 2x2 growth preserves a player edit to a sapling cell")
for _, c in ipairs(saplings) do
  local p = c[1] .. "," .. y .. "," .. c[2]
  if p ~= edited_sapling then assert(states[p] == c[3], "failed growth preserves untouched sapling " .. p) end
end

-- A refusal after some mega-tree trunk writes rolls those writes back and then restores the saplings.
world, states, writes, unloaded, writes_seen, attempted = {}, {}, {}, {}, 0, {}
plant_four()
fail_at = 6 -- four sapling clears, then one successful tree write, then a refusal
assert(grow("level", 4, y, 4) == false, "a tree write refusal aborts mega-tree growth")
assert(fail_at == nil, "the sixth write must be reached before testing rollback")
assert(all_four_restored(), "partial mega-tree failure restores all four saplings")
for p, key in pairs(states) do assert(key ~= "backport:pale_oak_log", "partial mega-tree rollback removes its trunk at " .. p) end

-- Java consumes bone meal on a valid attempt even if the 45% growth roll misses or tree placement fails.
local sap_calls, consumed = 0, 0
local small = require("lib.sapling").def({
  id = "test_oak", update = "test", java = "1.21", title = "Oak", needs = {}, wood = "test_oak",
  name = "Oak", rgb = 0x665544, tree = function() sap_calls = sap_calls + 1; return false end,
})
local events = {}
small.behaviour({on = function(name, fn) events[name] = fn end, live = function() return true end})
lce.resolve_item = function() return 77 end
lce.player = {
  state = function() return {selected_slot = 0, gamemode = 0} end,
  get_slot = function() return {item_id = 77, aux = 15} end,
}
lce.consume_held_item = function() consumed = consumed + 1; return 0 end
local small_key, small_pos = "backport:test_oak_sapling_stage1", "10,65,10"
world, states, writes, unloaded = {}, {}, {}, {}
world[small_pos], states[small_pos] = 6, small_key
world["10,64,10"], states["10,64,10"] = 3, "minecraft:dirt"
local random_ticks = 0
lce.world = {light_at = function() return {combined = 8} end}
math.random = function(n) if n then random_ticks = random_ticks + 1; return 1 end return 0 end
events.BlockTick({level = "level", x = 10, y = 65, z = 10})
assert(random_ticks == 0 and sap_calls == 0, "low-light sapling ticks do not consume a growth roll")
lce.world.light_at = function() return {combined = 9} end
math.random = function(n) if n then random_ticks = random_ticks + 1; return 2 end return 0 end
events.BlockTick({level = "level", x = 10, y = 65, z = 10})
assert(random_ticks == 1 and sap_calls == 0, "bright sapling ticks make exactly one growth roll")
math.random = function(n) if n then return 1 end return 0 end -- successful 45% roll; feature itself refuses growth
assert(events.BlockUse({level = "level", player = "player", x = 10, y = 65, z = 10}) == true,
       "bone meal handles a valid sapling use")
assert(consumed == 1 and sap_calls == 1, "bone meal is consumed when growth placement is interrupted")
assert(states[small_pos] == small_key, "failed ordinary sapling growth leaves the sapling planted")
math.random = function(n) if n then return 1 end return 0.99 end -- valid use, missed growth roll
events.BlockUse({level = "level", player = "player", x = 10, y = 65, z = 10})
assert(consumed == 2 and sap_calls == 1, "bone meal is consumed on the growth-roll miss")
local seed_key = "backport:test_oak_sapling"
world[small_pos], states[small_pos] = 6, seed_key
math.random = function(n) if n then return 1 end return 0 end
events.BlockUse({level = "level", player = "player", x = 10, y = 65, z = 10})
assert(consumed == 3 and sap_calls == 1, "bone meal advances a stage-0 sapling without attempting tree placement")
assert(states[small_pos] == small_key, "stage-0 bone meal advances to stage 1")
math.random = old_random
print("tree and sapling growth: passed")
