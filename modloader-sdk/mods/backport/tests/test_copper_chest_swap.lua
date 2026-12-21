-- Copper chest transitions preserve each ChestBlockEntity's own tagged Items NBT.
local MOD = arg[1] or "mods/backport"
package.path = MOD .. "/scripts/?.lua;" .. package.path

local cells, block_items, block_names, fault, set_calls, set_attempts, container_calls, merge_calls = {}, {}, {}, {}, 0, 0, 0, 0
local active_level = 1
local function pkey(level, x, y, z) return tostring(level) .. ":" .. x .. "," .. y .. "," .. z end
local function merge_items(snbt)
  return type(snbt) == "string" and snbt:match("^%{Items:(.*)%}$") or nil
end
local function merge_name(snbt)
  return type(snbt) == "string" and snbt:match("^%{CustomName:(.*)%}$") or nil
end
lce = {
  block_state = function(level, x, y, z) return cells[pkey(level, x, y, z)] end,
  set_block = function(level, x, y, z, key, data)
    set_attempts = set_attempts + 1
    if fault.set_block then return -2 end
    if fault.refuse_rollback and set_attempts > 1 and key == fault.refuse_rollback then return -2 end
    local at = pkey(level, x, y, z)
    assert(block_items[at] == "[]", "replacing a stocked chest would drop the saved stacks")
    set_calls = set_calls + 1
    cells[at] = {key = key, data = data}
    block_names[at] = nil -- a replaced block entity starts without its custom name
    if fault.set_block_after_mutation then return -2 end
    return 0
  end,
  container = {
    size = function() container_calls = container_calls + 1; return 54 end,
    get = function() container_calls = container_calls + 1; error("tag-preserving swaps must not use tagless container_get") end,
    set = function() container_calls = container_calls + 1; error("tag-preserving swaps must not use tagless container_set") end,
  },
  nbt = {
    get = function(target, path)
      if fault.get then return nil, -2 end
      local at = pkey(active_level, target.x, target.y, target.z)
      if path == "Items" then
        local value = block_items[at]
        if value == nil then return nil, -2 end
        return value, 0
      end
      assert(path == "CustomName")
      local value = block_names[at]
      if value == nil then return nil, -10 end
      return value, 0
    end,
    merge = function(target, snbt)
      merge_calls = merge_calls + 1
      local items = merge_items(snbt)
      local name = merge_name(snbt)
      assert(items or name, "merge receives Items or CustomName compound")
      local at = pkey(active_level, target.x, target.y, target.z)
      if items and fault.clear and items == "[]" then
        if fault.clear_mutates then block_items[at] = "[]" end
        return -2
      end
      if items and fault.ignore_restore_once and items ~= "[]" then fault.ignore_restore_once = false; return 0 end
      if items then block_items[at] = items else block_names[at] = name end
      if items and fault.change_target and items == "[]" then cells[at] = {key = fault.change_target, data = cells[at].data} end
      if items and fault.fail_restore_once and items ~= "[]" and not fault.failed_restore then
        fault.failed_restore = true
        return -2
      end
      if items and fault.fail_restore_mutating and items ~= "[]" then return -2 end
      return 0
    end,
    remove = function(target, path)
      assert(path == "CustomName")
      block_names[pkey(active_level, target.x, target.y, target.z)] = nil
      return 0
    end,
  },
}

local C = require("lib.copper")
local Chest = require("updates.copper_age.copper_chest")
local function fixture(key, pair_new_neighbor, level, name)
  local e = {level = level or 1, x = 70, y = 64, z = 80}
  active_level = e.level
  local target_key = pkey(e.level, e.x, e.y, e.z)
  local neighbor_key = pkey(e.level, e.x + 1, e.y, e.z)
  local neighbor_items = "[{Slot:0b,id:264s,Count:4b,Damage:0s,tag:{display:{Name:'Neighbor'}}}]"
  local target_items = "[{Slot:0b,id:276s,Count:1b,Damage:12s,tag:{ench:[{id:16s,lvl:3s}],display:{Name:'Named blade'}}},{Slot:26b,id:322s,Count:3b,Damage:1s,tag:{custom:{owner:'Ada',rank:7}}}]"
  cells, block_items, block_names, fault, set_calls, set_attempts, container_calls, merge_calls = {}, {}, {}, {}, 0, 0, 0, 0
  cells[target_key] = {key = key, data = 2}
  block_items[target_key] = target_items
  block_names[target_key] = name
  if pair_new_neighbor then
    cells[neighbor_key] = {key = pair_new_neighbor, data = 2}
    block_items[neighbor_key] = neighbor_items
    block_names[neighbor_key] = '"Partner chest"'
  end
  return e, {key = key, data = 2}, target_items, neighbor_items, target_key, neighbor_key
end
local function assert_target(at, items, msg)
  assert(block_items[at] == items, msg .. " changed item SNBT, tags, slot ids, or counts")
end

-- Wax, scrape, and oxidation swaps over every stage and wax state. Each target
-- immediately pairs with a same-state neighbor after its block key changes.
for stage = 0, 3 do
  for _, waxed in ipairs({false, true}) do
    local old = C.key("copper_chest", stage, waxed)
    local transitions = {}
    if waxed then
      transitions[#transitions + 1] = {stage, false}
    else
      transitions[#transitions + 1] = {stage, true}
      if stage < 3 then transitions[#transitions + 1] = {stage + 1, false} end
      if stage > 0 then transitions[#transitions + 1] = {stage - 1, false} end
    end
    for _, t in ipairs(transitions) do
      local new_key = C.key("copper_chest", t[1], t[2])
      local e, st, target_items, neighbor_items, target_at, neighbor_at = fixture(old, new_key, nil, '"Named storage"')
      assert(Chest.swap(e, st, new_key) == true, "NBT-preserving transition should succeed")
      assert(cells[target_at].key == new_key and cells[target_at].data == st.data, "new chest state keeps facing metadata")
      assert(cells[neighbor_at].key == new_key, "the replacement immediately pairs with the same-state neighbor")
      assert_target(target_at, target_items, "re-paired target half")
      assert(block_items[neighbor_at] == neighbor_items, "re-pairing never rewrites the neighbor block entity")
      assert(block_names[target_at] == '"Named storage"', "waxing or oxidation preserves the target chest name")
      assert(block_names[neighbor_at] == '"Partner chest"', "re-pairing never rewrites the neighbor name")
      assert(container_calls == 0, "swap uses block-entity NBT, not lossy 54-slot container calls")
    end
  end
end

-- Block NBT targets are coordinate-only and resolve through the active level.
-- Two dimensions may contain chests at identical coordinates; a named double
-- chest transition in either dimension must not touch the other BE.
local dim1, dimst, dimitems, _, dim1at, dim1neighbor = fixture(
  C.key("copper_chest", 1, false), C.key("copper_chest", 1, false), 1, '"Named storage"')
local dim2at, dim2neighbor = pkey(2, dim1.x, dim1.y, dim1.z), pkey(2, dim1.x + 1, dim1.y, dim1.z)
local dim2items = "[{Slot:3b,id:266s,Count:8b,Damage:0s,tag:{display:{Name:'Other dimension'}}}]"
cells[dim2at], block_items[dim2at], block_names[dim2at] = {key = dimst.key, data = dimst.data}, dim2items, '"Other dimension chest"'
cells[dim2neighbor], block_items[dim2neighbor], block_names[dim2neighbor] =
  {key = dimst.key, data = dimst.data}, "[{Slot:0b,id:265s,Count:2b,Damage:0s}]", '"Other partner"'
local other_name, other_partner_name = block_names[dim2at], block_names[dim2neighbor]
local aged = C.key("copper_chest", 2, false)
assert(Chest.swap(dim1, dimst, aged), "dimension 1 named paired chest ages")
assert(block_items[dim2at] == dim2items and block_names[dim2at] == other_name,
       "same-coordinate dimension 2 chest contents and name remain untouched")
assert(block_names[dim1at] == '"Named storage"' and block_names[dim1neighbor] == '"Partner chest"',
       "dimension 1 waxing/aging retains both names")
local dim2 = {level = 2, x = dim1.x, y = dim1.y, z = dim1.z}
active_level = 2
assert(Chest.swap(dim2, dimst, aged), "dimension 2 named paired chest ages")
assert(block_items[dim1at] == dimitems and block_names[dim1at] == '"Named storage"',
       "same-coordinate dimension 1 chest contents and name remain untouched")
assert(block_names[dim2at] == other_name and block_names[dim2neighbor] == other_partner_name,
       "dimension 2 aging retains both names")

-- Simulate fresh script state after a world reload. The dimension 1 neighbor
-- is temporarily unloaded during waxing, while dimension 2 has a solid block
-- beside an oxidizing named chest at exactly the same coordinates.
local persisted1, persisted2 = C.key("copper_chest", 1, false), C.key("copper_chest", 1, false)
local reload_items1 = "[{Slot:4b,id:276s,Count:1b,Damage:3s,tag:{custom:{persistent:'level one'}}}]"
local reload_items2 = "[{Slot:5b,id:322s,Count:2b,Damage:1s,tag:{custom:{persistent:'level two'}}}]"
cells[dim1at], block_items[dim1at], block_names[dim1at] = {key = persisted1, data = 2}, reload_items1, '"First world half"'
cells[dim1neighbor], block_items[dim1neighbor], block_names[dim1neighbor] =
  {key = persisted1, data = 2}, "[{Slot:0b,id:264s,Count:3b,Damage:0s}]", '"First partner"'
cells[dim2at], block_items[dim2at], block_names[dim2at] = {key = persisted2, data = 4}, reload_items2, '"Second world chest"'
cells[dim2neighbor], block_items[dim2neighbor], block_names[dim2neighbor] =
  {key = "minecraft:stone", data = 0}, nil, nil
local persisted1_partner_items, persisted1_partner_name = block_items[dim1neighbor], block_names[dim1neighbor]
local reload_chest = function()
  package.loaded["updates.copper_age.copper_chest"] = nil
  return require("updates.copper_age.copper_chest")
end
local reloaded_chest = reload_chest()
cells[dim1neighbor], block_items[dim1neighbor], block_names[dim1neighbor] = nil, nil, nil
active_level = 1
local dim1_event = {level = 1, x = dim1.x, y = dim1.y, z = dim1.z}
assert(reloaded_chest.swap(dim1_event, {key = persisted1, data = 2}, C.key("copper_chest", 1, true)),
       "reloaded named chest waxes while its paired half is unloaded")
assert(cells[dim1at].key == C.key("copper_chest", 1, true) and block_items[dim1at] == reload_items1 and
       block_names[dim1at] == '"First world half"', "waxing preserves reloaded inventory and name")
cells[dim1neighbor], block_items[dim1neighbor], block_names[dim1neighbor] =
  {key = persisted1, data = 2}, persisted1_partner_items, persisted1_partner_name
assert(block_items[dim1neighbor] == persisted1_partner_items and block_names[dim1neighbor] == persisted1_partner_name,
       "reloaded partner data is unchanged when it becomes available again")

reloaded_chest = reload_chest()
active_level = 2
local dim2_event = {level = 2, x = dim1.x, y = dim1.y, z = dim1.z}
assert(reloaded_chest.swap(dim2_event, {key = persisted2, data = 4}, C.key("copper_chest", 2, false)),
       "reloaded named chest oxidizes beside a blocking stone")
assert(cells[dim2at].key == C.key("copper_chest", 2, false) and block_items[dim2at] == reload_items2 and
       block_names[dim2at] == '"Second world chest"', "oxidation preserves second-world chest contents and name")
assert(cells[dim2neighbor].key == "minecraft:stone" and block_items[dim2neighbor] == nil,
       "oxidation leaves the blocking neighbor untouched")
assert(cells[dim1at].key == C.key("copper_chest", 1, true) and block_items[dim1at] == reload_items1 and
       block_names[dim1at] == '"First world half"', "same-coordinate first-world chest remains isolated")

-- Missing CustomName and an explicitly empty SNBT string are different BE
-- states. Preserve either exactly, and retain UTF-8/escaped quote bytes as-is.
for _, name in ipairs({false, '""', '"Café 雪 \\"vault\\""'}) do
  local original_name = name
  if name == false then original_name = nil end
  local named_e, named_st, named_items, _, named_at = fixture(
    C.key("copper_chest", 1, false), nil, 1, original_name)
  assert(Chest.swap(named_e, named_st, aged), "name edge case swaps successfully")
  assert(block_names[named_at] == original_name, "absent, empty, and non-ASCII names retain exact SNBT")
  assert(block_items[named_at] == named_items, "name handling does not lose or alter chest inventory")
end

local e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest")
fault.get = true
assert(Chest.swap(e, st, "backport:oxidized_copper_chest") == false and set_calls == 0,
       "unreadable Items NBT aborts before mutation")
assert_target(at, saved, "failed NBT read")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest")
fault.clear = true -- reports failure without mutating the entity
assert(Chest.swap(e, st, "backport:oxidized_copper_chest") == false, "non-mutating clear error aborts")
assert_target(at, saved, "non-mutating clear failure")
assert(merge_calls == 1, "rollback does not rewrite an inventory that remained untouched")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest")
fault.clear, fault.clear_mutates = true, true
assert(Chest.swap(e, st, "backport:oxidized_copper_chest") == false, "clear merge error aborts")
assert_target(at, saved, "mutating clear failure rollback")
assert(block_items[neighbor_at] == neighbor, "clear rollback touches only the selected block entity")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest")
fault.set_block = true
assert(Chest.swap(e, st, "backport:oxidized_copper_chest") == false, "failed block replacement aborts")
assert(cells[at].key == st.key, "failed block replacement leaves the original block")
assert_target(at, saved, "failed block write rollback")
assert(block_items[neighbor_at] == neighbor, "failed block write leaves neighbor NBT untouched")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest")
fault.change_target = "backport:oxidized_copper_chest"
assert(Chest.swap(e, st, "backport:weathered_copper_chest") == false, "state change after clear aborts the transition")
assert_target(at, saved, "state change rollback")
assert(block_items[neighbor_at] == neighbor, "state change rollback never touches the paired neighbor")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest")
fault.fail_restore_once = true
assert(Chest.swap(e, st, "backport:oxidized_copper_chest") == false, "failed NBT restore rolls the block state back")
assert(cells[at].key == st.key, "restore failure reverts the target block")
assert_target(at, saved, "restore failure rollback")
assert(block_items[neighbor_at] == neighbor, "restore failure never edits neighbor NBT")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest", 1, '"Named rollback chest"')
fault.fail_restore_once = true
assert(not Chest.swap(e, st, "backport:oxidized_copper_chest"), "named chest restore failure rolls state back")
assert(cells[at].key == st.key and block_items[at] == saved, "named rollback restores state and exact inventory")
assert(block_names[at] == '"Named rollback chest"' and block_names[neighbor_at] == '"Partner chest"',
       "named rollback preserves the local name and leaves partner name intact")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest")
fault.fail_restore_mutating = true
assert(Chest.swap(e, st, "backport:oxidized_copper_chest") == false, "NBT write that mutates then errors rolls the block state back")
assert(cells[at].key == st.key and cells[at].data == st.data, "partial NBT error leaves original block state verified")
assert_target(at, saved, "partially successful NBT restore")
assert(block_items[neighbor_at] == neighbor, "partial NBT restore never edits the paired half")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest")
fault.set_block_after_mutation, fault.refuse_rollback = true, st.key
assert(Chest.swap(e, st, "backport:oxidized_copper_chest") == false, "replacement error with refused rollback reports failure")
assert(cells[at].key == "backport:oxidized_copper_chest", "refused rollback leaves only the observed replacement state")
assert_target(at, saved, "refused rollback preserves inventory in verified copper chest")
assert(block_items[neighbor_at] == neighbor, "refused rollback never changes the paired half")

e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest", "backport:weathered_copper_chest")
fault.ignore_restore_once = true
assert(not Chest.swap(e, st, "backport:oxidized_copper_chest"), "successful status without a write still requires rollback")
assert(cells[at].key == st.key and block_items[at] == saved and block_items[neighbor_at] == neighbor)

-- A neighbor may unload after pair discovery; the target's block entity remains
-- independently addressable, so no neighboring inventory read or write occurs.
e, st, saved, neighbor, at, neighbor_at = fixture("backport:weathered_copper_chest")
cells[neighbor_at], block_items[neighbor_at] = nil, nil
assert(Chest.swap(e, st, "backport:oxidized_copper_chest") == true, "single chest swaps with former neighbor unloaded")
assert_target(at, saved, "unloaded neighbor swap")

print("copper chest NBT swap: ok")
