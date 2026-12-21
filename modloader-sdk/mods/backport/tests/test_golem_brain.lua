-- Copper golem container edge cases: refused source removal must not duplicate
-- a stack; partial destination insertion must keep the uninserted remainder.
local MOD = arg[1] or "mods/backport"
package.path = MOD .. "/scripts/?.lua;" .. package.path
local B = require("lib.golem_brain")
local Tags = require("lib.golem_tags")

-- Identical coordinates in different levels are distinct golem targets.
do
  local overworld = {x = 1, y = 64, z = 2, dimension = "overworld"}
  local nether = {x = 1, y = 64, z = 2, dimension = "nether"}
  assert(B.key(overworld) ~= B.key(nether), "target keys include the active level")
  local first, second = B.new(), B.new()
  B.in_use = {[B.key(overworld)] = {job = first, at = 1}}
  assert(B.busy(B.key(overworld), second, 2), "same-level golem sees an active target lock")
  assert(not B.busy(B.key(nether), second, 2), "same coordinates in another level do not share a target lock")

  first.dimension, first.phase, first.target, first.kind, first.ticks = "overworld", "interact", overworld, "put", 59
  first.hand = {item = 7, aux = 0, count = 1}
  local added = 0
  local env = {
    now = function() return 3 end,
    dimension = function() return "nether" end,
    position = function() return 1.5, 64, 2.5 end,
    set_state = function() end,
    slots = function() error("old-level target must not be inspected after a level change") end,
    add = function() added = added + 1; return 0 end,
  }
  B.tick(first, env)
  assert(first.target == nil and first.phase == "scan" and added == 0,
         "level change discards old navigation target while preserving carried items")
  assert(first.hand and first.hand.count == 1, "dimension reset preserves the golem's carried stack")
  assert(B.in_use[B.key(overworld)] == nil, "dimension reset releases the old-level interaction lock")
end

-- A chest lookup that is unavailable (unloaded/missing block entity) is not a
-- candidate and never reaches a source removal or destination write.
do
  B.in_use = {}
  local j = B.new()
  j.phase, j.scan = "scan", {cands = {{x = 8, y = 70, z = -4}}, cx = B.HORIZONTAL + 1,
    cz = 0, bx = 0, by = 64, bz = 0, want_source = false}
  j.hand = {item = 12, aux = 0, count = 3}
  local writes = 0
  local env = {
    now = function() return 1 end,
    dimension = function() return "overworld" end,
    position = function() return 0.5, 64, 0.5 end,
    slots = function() return nil end,
    add = function() writes = writes + 1; return 0 end,
    set_slot = function() writes = writes + 1; return true end,
    set_state = function() end,
  }
  B.tick(j, env)
  assert(j.target == nil and j.phase == "rest" and writes == 0,
         "unavailable chest inventory is skipped without item writes")
  assert(j.hand and j.hand.count == 3, "unavailable chest lookup leaves the carried stack untouched")
end

-- Chest Items lists are sparse and ordered by insertion, not by physical slot.
-- The classifier maps by Slot, recognizes arbitrary nonempty name/enchantment
-- compounds, treats a true absent tag as ordinary, and fails closed otherwise.
do
  local list = {
    {slot = 7, tag = '{display:{Name:"{\"text\":\"Named\"}"}}'},
    {slot = 0, tag = '{ench:[{id:16s,lvl:5s}]}'},
    {slot = 12, tag = nil},
  }
  local api = {nbt = {
    value = function(_, path)
      if path == "Items[#]" then return #list, 0 end
      local i, field = path:match("^Items%[(%d+)%]/(%a+)$")
      if not i then return nil, -10 end
      local entry = list[tonumber(i) + 1]
      if field == "Slot" then return entry and entry.slot, entry and 0 or -10 end
    end,
    get = function(_, path)
      local i = tonumber(path:match("^Items%[(%d+)%]/tag$"))
      local entry = i and list[i + 1]
      if not entry or entry.tag == nil then return nil, -10 end
      return entry.tag, 0
    end,
  }}
  local slots = {
    [0] = {item = 1, count = 1}, [7] = {item = 2, count = 1}, [12] = {item = 3, count = 1},
    [3] = {item = 0, count = 0},
  }
  Tags.annotate(api, {x = 0, y = 64, z = 0}, slots, 27)
  assert(slots[7].tagged and slots[7].tag_verified, "named stack tag is detected at its Slot index")
  assert(slots[0].tagged and slots[0].tag_verified, "enchanted stack tag is detected despite reordered Items")
  assert(slots[12].tagged == false and slots[12].tag_verified, "confirmed absent tag is ordinary")
  assert(slots[3].tag_verified == nil, "empty slots need no NBT entry")
  assert(B.pick_stack(slots) == 12, "only the ordinary physical slot remains pickable")

  local missing = {[2] = {item = 4, count = 1}}
  Tags.annotate(api, {x = 0, y = 64, z = 0}, missing, 27)
  assert(missing[2].tag_verified == false and B.pick_stack(missing) == nil,
         "an occupied container slot missing from Items is not assumed plain")

  local half = {[0] = {item = 4, count = 1}}
  Tags.annotate(api, {x = 0, y = 64, z = 0}, half, 54)
  assert(half[0].tag_verified == false, "double chest combined slots fail closed because one BE NBT list is only half")
end

-- A 54-slot chest can be checked without knowing Minecraft's facing-dependent
-- left/right slot permutation: validate both local Items lists and compare
-- their item totals with the native combined view. The partner must be unique.
do
  local dirs = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
  local function fixture(dx, dz, other_tag, chest_id)
    chest_id = chest_id or 900
    local main = {{Slot = 7, id = 4, Damage = 0, Count = 2}, {Slot = 1, id = 5, Damage = 0, Count = 3}}
    local pair = {{Slot = 20, id = 4, Damage = 0, Count = 1, tag = other_tag}}
    local lists = { ["0,64,0"] = main, [dx .. ",64," .. dz] = pair }
    local api = {nbt = {}}
    function api.nbt.value(target, path)
      local list = lists[target.x .. "," .. target.y .. "," .. target.z]
      if path == "Items[#]" then return list and #list or nil, list and 0 or -10 end
      local index, field = path:match("^Items%[(%d+)%]/(%a+)$")
      local row = list and list[tonumber(index) + 1]
      return row and row[field], row and row[field] ~= nil and 0 or -10
    end
    function api.nbt.get(target, path)
      local list = lists[target.x .. "," .. target.y .. "," .. target.z]
      local index = tonumber(path:match("^Items%[(%d+)%]/tag$"))
      local row = list and list[index + 1]
      return row and row.tag, row and row.tag ~= nil and 0 or -10
    end
    local slots = {[7] = {item = 4, aux = 0, count = 2}, [1] = {item = 5, aux = 0, count = 3},
      [47] = {item = 4, aux = 0, count = 1}}
    local ids = { ["0,64,0"] = chest_id, [dx .. ",64," .. dz] = chest_id }
    local sizes = { ["0,64,0"] = 54, [dx .. ",64," .. dz] = 54 }
    local function key(x, y, z) return x .. "," .. y .. "," .. z end
    local annotated = Tags.annotate_pair(api, nil, 0, 64, 0, chest_id, slots, 54,
      function(x, y, z) return ids[key(x, y, z)] end,
      function(x, y, z) return sizes[key(x, y, z)] end)
    return annotated, api, ids, sizes
  end
  for _, d in ipairs(dirs) do
    local slots = fixture(d[1], d[2])
    assert(slots[7].tag_verified and slots[1].tag_verified and slots[47].tag_verified,
           "paired inventories verify clean stacks for each horizontal facing/orientation")
    assert(B.pick_stack(slots) == 1, "reordered sparse half lists do not affect combined slot order")
  end
  local waxed = fixture(0, -1, nil, 901)
  assert(waxed[47].tag_verified and not waxed[47].tagged,
         "a waxed double copper chest with its known north partner verifies ordinary contents")
  local tagged = fixture(1, 0, '{ench:[{id:16s,lvl:2s}]}')
  assert(tagged[7].tag_verified == false and tagged[47].tagged,
         "a tag on the partner half refuses the joined inventory")
  assert(B.pick_stack(tagged) == nil, "tagged partner inventory cannot be sorted through a combined slot view")

  local missing, api, ids, sizes = fixture(1, 0)
  ids["1,64,0"], sizes["1,64,0"] = nil, nil
  Tags.annotate_pair(api, nil, 0, 64, 0, 900, missing, 54,
    function(x, y, z) return ids[x .. "," .. y .. "," .. z] end,
    function(x, y, z) return sizes[x .. "," .. y .. "," .. z] end)
  assert(missing[1].tag_verified == false, "a missing second half fails closed")

  local mismatch, api2, ids2, sizes2 = fixture(1, 0)
  mismatch[47].count = 2
  Tags.annotate_pair(api2, nil, 0, 64, 0, 900, mismatch, 54,
    function(x, y, z) return ids2[x .. "," .. y .. "," .. z] end,
    function(x, y, z) return sizes2[x .. "," .. y .. "," .. z] end)
  assert(mismatch[47].tag_verified == false, "an inconsistent joined view fails closed")

  local ambiguous, api3, ids3, sizes3 = fixture(1, 0)
  ids3["-1,64,0"], sizes3["-1,64,0"] = 900, 54
  Tags.annotate_pair(api3, nil, 0, 64, 0, 900, ambiguous, 54,
    function(x, y, z) return ids3[x .. "," .. y .. "," .. z] end,
    function(x, y, z) return sizes3[x .. "," .. y .. "," .. z] end)
  assert(ambiguous[1].tag_verified == false, "multiple possible paired halves are refused")
end

-- A tagged chest stack cannot pass through the native container API (which
-- exposes only item/aux/count). A verified ordinary stack beside it remains
-- transferable; an all-tagged source is safely ignored.
do
  local slots = {
    [0] = {item = 7, aux = 0, count = 3, tagged = true, tag_verified = true},
    [1] = {item = 8, aux = 0, count = 5, tagged = false, tag_verified = true},
  }
  local index, count = B.pick_stack(slots)
  assert(index == 1 and count == 5, "mixed source skips the named/enchanted stack and selects a verified ordinary one")
  slots[1] = {item = 8, aux = 0, count = 5, tag_verified = false}
  assert(B.pick_stack(slots) == nil, "unverified stack metadata is not transferred")
  slots[1] = {item = 8, aux = 0, count = 5, tag_verified = true}
  assert(B.can_leave({[0] = {item = 0, aux = 0, count = 0}}, {item = 8, aux = 0}),
         "an empty verified destination accepts an ordinary stack")
  assert(not B.can_leave({[0] = {item = 8, aux = 0, count = 2, tagged = true, tag_verified = true}}, {item = 8, aux = 0}),
         "tagged destination contents are never passed to untagged container.add")
  assert(not B.can_leave({[0] = {item = 0, aux = 0, count = 0, tag_verified = false}}, {item = 8, aux = 0}),
         "unverified destination contents fail closed")
end

local function run_case(kind, count, set_ok, add_left)
  B.in_use = {}
  local source = {[0] = {item = 7, aux = 2, count = count}}
  local dest = {[0] = {item = 7, aux = 2, count = 60}}
  local blocks = { ["0,64,0"] = 900, ["4,64,0"] = 54 }
  local containers = { ["0,64,0"] = source, ["4,64,0"] = dest }
  local now, x, y, z = 0, 1.5, 64, 0.5
  local states = {}
  local env = {
    now = function() return now end,
    position = function() return x, y, z end,
    get_block = function(px, py, pz) return blocks[px .. "," .. py .. "," .. pz] or 0 end,
    is_source = function(id) return id == 900 end,
    is_dest = function(id) return id == 54 end,
    slots = function(px, py, pz) return containers[px .. "," .. py .. "," .. pz], 27 end,
    set_slot = function(px, py, pz, i, item, aux, amount)
      if not set_ok then return false end
      containers[px .. "," .. py .. "," .. pz][i] = {item = item, aux = aux, count = amount}
      return true
    end,
    add = function(_, _, _, item, aux, amount)
      local moved = amount - add_left
      dest[1] = {item = item, aux = aux, count = moved}
      return add_left
    end,
    move_to = function(px, py, pz) x, y, z = px, py, pz; return true end,
    nav_done = function() return true end,
    free_side = function(tx, ty, tz) return tx + 1, ty, tz end,
    set_state = function(n) states[#states + 1] = n end,
    play = function() end,
  }
  local j = B.new()
  -- Run long enough for the scan, approach, and the 60 tick interaction.
  for _ = 1, 250 do
    now = now + 1
    B.tick(j, env)
    if kind == "get" and (j.hand or j.phase == "rest" and #j.visited > 0) then break end
    if kind == "put" and j.phase == "rest" and #j.visited > 0 then break end
  end
  return j, source, dest, states
end

local refused, source, _, failed_states = run_case("get", 40, false, 0)
assert(refused.hand == nil, "refused removal must not create a carried stack")
assert(source[0].count == 40, "refused removal must leave the source unchanged")
assert(refused.phase == "rest", "refused removal completes the interaction")
local saw_empty = false
for _, state in ipairs(failed_states) do
  if state == B.STATE.GET_NO_ITEM then saw_empty = true end
end
assert(saw_empty, "refused removal uses Java's no-item interaction state")
assert(failed_states[#failed_states] == B.STATE.GET_NO_ITEM, "pickup refusal remains visible for its result tick")

local j, src = run_case("get", 40, true, 0)
assert(#j.visited == 0 and #j.unreachable == 0, "a successful pickup resets both target memories")
assert(#refused.visited == 1, "a refused pickup retains the target to avoid immediate retry")
assert(j.hand and j.hand.count == 16, "successful pickup is capped at 16")
assert(src[0].count == 24, "successful pickup removes exactly the carried amount")
assert(j.cool == 0, "a completed interaction does not add a non-Java cooldown")

-- A reload throws away the transient job but the carried stack is restored
-- from the entity's saved main hand / cg_hand data. Resume from that state and
-- let the normal scan select a destination again.
local put = B.new()
put.hand = {item = j.hand.item, aux = j.hand.aux, count = j.hand.count}
local dest = {[0] = {item = 7, aux = 2, count = 60}}
local now, px, py, pz = 0, 4.5, 64, 0.5
local env = {
  now = function() return now end,
  position = function() return px, py, pz end,
  get_block = function(x, y, z) return x == 4 and y == 64 and z == 0 and 54 or 0 end,
  is_source = function() return false end,
  is_dest = function(id) return id == 54 end,
  slots = function(x, y, z) if x == 4 and y == 64 and z == 0 then return dest, 27 end end,
  add = function(x, y, z, item, aux, count)
    dest[0].count = 64
    return count - 4
  end,
  move_to = function(x, y, z) px, py, pz = x, y, z end,
  nav_done = function() return true end,
  free_side = function(x, y, z) return x + 1, y, z end,
  set_state = function() end,
  play = function() end,
}
for _ = 1, 250 do
  now = now + 1
  B.tick(put, env)
  if put.phase == "rest" and #put.visited > 0 then break end
end
assert(dest[0].count == 64, "destination accepts only the available four slots")
assert(#put.visited == 1, "a partial deposit retains the destination until another target matches")
assert(put.hand and put.hand.count == 12, "the uninserted remainder stays with the golem")

-- If the chosen destination vanishes or its add operation refuses, no items
-- are lost: both cases leave the restored carried stack untouched.
for _, mode in ipairs({"missing", "refused"}) do
  local held = {item = 7, aux = 2, count = 12}
  local job = B.new()
  job.hand, job.phase, job.target, job.kind, job.ticks = held, "interact", {x = 4, y = 64, z = 0}, "put", B.INTERACT_TICKS - 1
  local before, sounds, states = dest[0].count, {}, {}
  local lock_key = "4,64,0"
  B.in_use[lock_key] = {job = job, at = 499}
  local e = {
    now = function() return 500 end,
    position = function() return 4.5, 64, 0.5 end,
    slots = function() if mode == "missing" then return nil end; return dest, 27 end,
    add = function() return nil end,
    set_state = function(n) states[#states + 1] = n end,
    play = function(name) sounds[#sounds + 1] = name end,
  }
  B.tick(job, e)
  assert(job.hand and job.hand.count == held.count, mode .. " destination must preserve the carried stack")
  assert(dest[0].count == before, mode .. " destination must not change inventory")
  assert(sounds[1] == "item_no_drop", mode .. " destination reports a failed deposit")
  assert(states[#states] == B.STATE.DROP_NO_ITEM, mode .. " destination shows the failed-deposit state")
  assert(B.in_use[lock_key] == nil, mode .. " unavailable destination releases its interaction lock")
end

-- A block at the chosen position can be replaced while the golem walks or
-- waits through its interaction delay. It must not take from an ordinary
-- chest after a copper chest was removed, even if the inventory API still
-- returns that replacement's slots.
do
  B.in_use = {}
  local ordinary = {[0] = {item = 7, aux = 2, count = 5}}
  local block_id, removed = 901, 0
  local stale = B.new()
  stale.phase, stale.kind, stale.target, stale.ticks = "interact", "get", {x = 1, y = 64, z = 2}, B.INTERACT_TICKS - 1
  local e = {
    now = function() return 900 end,
    position = function() return 1.5, 64, 2.5 end,
    get_block = function() return block_id end,
    is_source = function(id) return id == 900 end,
    is_dest = function(id) return id == 54 end,
    slots = function() return ordinary, 27 end,
    set_slot = function(_, _, _, _, _, _, _) removed = removed + 1; return true end,
    set_state = function() end,
    play = function() end,
  }
  block_id = 54 -- the position now contains a regular chest, not copper chest
  B.tick(stale, e)
  assert(removed == 0 and stale.hand == nil and ordinary[0].count == 5,
         "stale source target must not remove items from the replacement chest")
  assert(stale.state == B.STATE.GET_NO_ITEM, "replaced source reports no item")

  local held = {item = 7, aux = 2, count = 4}
  local deposit = B.new()
  local additions = 0
  deposit.phase, deposit.kind, deposit.target, deposit.ticks, deposit.hand = "interact", "put", {x = 1, y = 64, z = 2}, B.INTERACT_TICKS - 1, held
  e.get_block = function() return 900 end -- a copper chest is not a valid destination
  e.add = function() additions = additions + 1; return 0 end
  B.tick(deposit, e)
  assert(additions == 0 and deposit.hand.count == 4 and ordinary[0].count == 5,
         "stale destination target must not write items into a copper chest")
  assert(deposit.state == B.STATE.DROP_NO_ITEM, "replaced destination reports no drop")
end

-- A player can change a chest while the golem waits. Re-read the inventory at
-- commit time: an incompatible item inserted by the player must not be
-- overwritten, and the golem retains its carried stack.
do
  B.in_use = {}
  local player_stack = {item = 8, aux = 0, count = 1}
  local slots = {[0] = player_stack}
  local j = B.new()
  j.phase, j.kind, j.target, j.ticks, j.hand = "interact", "put", {x = 2, y = 64, z = 2}, B.INTERACT_TICKS - 1,
    {item = 7, aux = 2, count = 3}
  local additions = 0
  local e = {
    now = function() return 1000 end,
    position = function() return 2.5, 64, 2.5 end,
    get_block = function() return 54 end,
    is_source = function() return false end,
    is_dest = function() return true end,
    slots = function() return slots, 27 end,
    add = function() additions = additions + 1; return 0 end,
    set_state = function() end,
    play = function() end,
  }
  B.tick(j, e)
  assert(additions == 0 and slots[0] == player_stack and player_stack.count == 1,
         "player's incompatible chest item remains untouched")
  assert(j.hand and j.hand.item == 7 and j.hand.count == 3,
         "golem keeps its stack when a player changes destination contents")
end

-- Two golems can arrive for the last compatible slot. The in-use lock queues
-- the second; after the first fills the destination, the second rechecks the
-- current contents and keeps its entire stack rather than overwriting it.
do
  B.in_use = {}
  local j1, j2 = B.new(), B.new()
  local target = {x = 4, y = 64, z = 0}
  local slots = {[0] = {item = 7, aux = 2, count = 62}}
  j1.phase, j1.kind, j1.target, j1.hand = "walk", "put", target, {item = 7, aux = 2, count = 4}
  j2.phase, j2.kind, j2.target, j2.hand = "walk", "put", target, {item = 7, aux = 2, count = 2}
  local now, writes = 0, 0
  local env = {
    now = function() return now end,
    position = function() return 4.5, 64, 0.5 end,
    get_block = function() return 54 end,
    is_source = function() return false end,
    is_dest = function() return true end,
    slots = function() return slots, 27 end,
    add = function(_, _, _, item, aux, count)
      local room = 64 - slots[0].count
      local moved = math.min(room, count)
      if moved > 0 then writes = writes + 1 end
      slots[0].count = slots[0].count + moved
      return count - moved
    end,
    move_to = function() return true end,
    nav_done = function() return true end,
    free_side = function(x, y, z) return x + 1, y, z end,
    set_state = function() end,
    play = function() end,
  }
  B.tick(j1, env)
  B.tick(j2, env)
  assert(j1.phase == "interact" and j2.phase == "queue", "second golem queues at a destination in use")
  for _ = 1, B.INTERACT_TICKS do now = now + 1; B.tick(j1, env) end
  assert(slots[0].count == 64 and j1.hand and j1.hand.count == 2,
         "first golem partially fills the final destination slots and keeps its remainder")
  B.tick(j2, env); B.tick(j2, env)
  assert(j2.phase == "interact", "queued golem rechecks the freed target")
  for _ = 1, B.INTERACT_TICKS do now = now + 1; B.tick(j2, env) end
  assert(writes == 1 and slots[0].count == 64, "second golem does not overwrite or duplicate into the full slot")
  assert(j2.hand and j2.hand.count == 2, "second golem retains its unaccepted stack")
  assert(slots[0].count + j1.hand.count + j2.hand.count == 68,
         "both golems and the nearly full destination conserve the total item count")
end

-- World unloads happen between synchronous server callbacks. A pickup or
-- deposit therefore either has not committed yet, or returns with the updated
-- hand that the caller persists to native equipment and cg_hand before the next
-- callback can unload the chunk.
do
  B.in_use = {}
  local source = {[0] = {item = 9, aux = 1, count = 20}}
  local src_job = B.new()
  src_job.phase, src_job.kind, src_job.target, src_job.ticks = "interact", "get", {x = 1, y = 64, z = 1}, B.INTERACT_TICKS - 1
  local env = {
    now = function() return 2000 end,
    position = function() return 1.5, 64, 1.5 end,
    get_block = function() return 900 end,
    is_source = function(id) return id == 900 end,
    is_dest = function() return false end,
    slots = function() return source, 27 end,
    set_slot = function(_, _, _, i, item, aux, count) source[i] = {item = item, aux = aux, count = count}; return true end,
    set_state = function() end,
    play = function() end,
  }
  src_job.ticks = B.INTERACT_TICKS - 2
  B.tick(src_job, env)
  assert(src_job.ticks == B.INTERACT_TICKS - 1 and source[0].count == 20 and src_job.hand == nil,
         "unload boundary before pickup commit leaves the source unchanged")
  B.tick(src_job, env)
  assert(source[0].count == 4 and src_job.hand.count == 16, "pickup commits source and hand in one callback")
  -- Reload creates a fresh transient brain; the persisted/native hand is the
  -- authority, so the removed source items do not get collected a second time.
  local reloaded = B.new()
  reloaded.hand = {item = src_job.hand.item, aux = src_job.hand.aux, count = src_job.hand.count}
  assert(source[0].count + reloaded.hand.count == 20, "reload after pickup preserves source plus carried items")

  local destination = {[0] = {item = 9, aux = 1, count = 62}}
  local waiting_put = B.new()
  waiting_put.phase, waiting_put.kind, waiting_put.target, waiting_put.ticks = "interact", "put", {x = 3, y = 64, z = 1}, B.INTERACT_TICKS - 2
  waiting_put.hand = {item = 9, aux = 1, count = 16}
  env.get_block = function() return 54 end
  env.is_source = function() return false end
  env.is_dest = function(id) return id == 54 end
  env.slots = function() return destination, 27 end
  env.add = function() error("deposit must not run before the 60th interaction tick") end
  B.tick(waiting_put, env)
  assert(destination[0].count == 62 and waiting_put.hand.count == 16,
         "unload boundary before deposit commit leaves both inventories unchanged")

  local put = B.new()
  put.phase, put.kind, put.target, put.ticks, put.hand = "interact", "put", {x = 3, y = 64, z = 1}, B.INTERACT_TICKS - 1, reloaded.hand
  env.add = function(_, _, _, item, aux, count)
    local room = 64 - destination[0].count
    local moved = math.min(room, count)
    destination[0].count = destination[0].count + moved
    return count - moved
  end
  B.tick(put, env)
  assert(destination[0].count == 64 and put.hand.count == 14, "partial deposit commits the remainder in one callback")
  assert(put.cool == 0, "partial deposit immediately resumes Java's target search")
  local after_unload = B.new()
  after_unload.hand = {item = put.hand.item, aux = put.hand.aux, count = put.hand.count}
  assert(destination[0].count + after_unload.hand.count == 78,
         "reload after partial deposit preserves destination plus carried remainder")
end

-- Java's 140-tick cooldown is entered when there is no matching target. That
-- transition clears visited and unreachable target memories.
do
  B.in_use = {}
  local idle = B.new()
  idle.phase, idle.scan = "scan", {cands = {}, cx = B.HORIZONTAL + 1, cz = 0, bx = 0, by = 64, bz = 0, want_source = false}
  idle.visited = {{key = "1,64,1", at = 1}}
  idle.unreachable = {"2,64,2"}
  local env = {
    now = function() return 100 end,
    position = function() return 0.5, 64, 0.5 end,
    get_block = function() return 0 end,
    is_source = function() return false end,
    is_dest = function() return true end,
    slots = function() return nil end,
    set_state = function() end,
  }
  B.tick(idle, env)
  assert(idle.phase == "rest" and idle.cool == B.IDLE_COOLDOWN,
         "no matching target starts Java's 140-tick idle cooldown")
  assert(#idle.visited == 0 and #idle.unreachable == 0,
         "no-target cooldown clears both Java target memory sets")
end

-- Selecting an eleventh remembered target enters cooldown before travelling.
do
  B.in_use = {}
  local limited = B.new()
  limited.hand = {item = 7, aux = 0, count = 1}
  for i = 1, B.MAX_VISITED do limited.visited[i] = {key = i .. ",64,0", at = 10} end
  limited.phase, limited.scan = "scan", {cands = {{x = 20, y = 64, z = 0}}, cx = B.HORIZONTAL + 1,
    cz = 0, bx = 0, by = 64, bz = 0, want_source = false}
  local env = {
    now = function() return 20 end,
    position = function() return 0.5, 64, 0.5 end,
    get_block = function() return 54 end,
    is_source = function() return false end,
    is_dest = function() return true end,
    slots = function() return {[0] = {item = 7, aux = 0, count = 1}}, 27 end,
    set_state = function() end,
  }
  B.tick(limited, env)
  assert(limited.phase == "rest" and limited.cool == B.IDLE_COOLDOWN and limited.target == nil,
         "the eleventh target starts cooldown without interaction")
  assert(#limited.visited == 0, "the visited list clears at Java's ten-target limit")
end

-- A golem unloading during an open interaction releases only its transient
-- target reservation; the entity's carried hand remains separately saved.
do
  B.in_use = {}
  local unloaded = B.new()
  local key = "5,64,5"
  B.in_use[key] = {job = unloaded, at = 10}
  assert(B.busy(key, B.new(), 11), "another golem sees the target reservation before unload")
  B.release(unloaded)
  assert(not B.busy(key, B.new(), 11), "despawn releases the stale target reservation immediately")
end

-- More than fifty unreachable targets uses the same Java cooldown/reset path.
do
  B.in_use = {}
  local blocked = B.new()
  for i = 1, B.MAX_UNREACHABLE do blocked.unreachable[i] = {key = "x" .. i, at = 10} end
  blocked.phase, blocked.kind, blocked.target, blocked.walked = "walk", "get", {x = 0, y = 64, z = 0}, 1200
  local env = {
    now = function() return 200 end,
    position = function() return 10.5, 64, 10.5 end,
    nav_done = function() return false end,
    free_side = function() return 0, 64, 0 end,
    move_to = function() return false end,
    set_state = function() end,
  }
  B.tick(blocked, env)
  assert(blocked.phase == "rest" and blocked.cool == B.IDLE_COOLDOWN,
         "the fifty-first unreachable target enters cooldown")
  assert(#blocked.unreachable == 0 and #blocked.visited == 0,
         "unreachable-target cooldown clears both Java memory sets")
end

-- Java expires unreachable positions after the same 6000 ticks as visited
-- positions, allowing the golem to retry a chest whose path may have changed.
do
  B.in_use = {}
  local retry = B.new()
  retry.visited = {{key = "1,64,0", at = 1}}
  retry.unreachable = {{key = "2,64,0", at = 1}}
  local env = {
    now = function() return B.VISITED_TICKS + 2 end,
    position = function() return 0.5, 64, 0.5 end,
    set_state = function() end,
  }
  B.tick(retry, env)
  assert(#retry.visited == 0 and #retry.unreachable == 0,
         "both target memory sets expire after Java's 6000-tick lifetime")
end

print("copper golem brain inventory edge cases passed")
