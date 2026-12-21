-- The copper golem's transport job (Java 26.3 TransportItemsBetweenContainers as CopperGolemAi sets it up), written against an `env` so it runs on the real game
-- (copper_golem.lua) and on a fake world (tests):
--   * sources: copper chests (BlockTags.COPPER_CHESTS), destinations: chests and trapped chests, searched within 32 blocks horizontally and 8 vertically, speed 1.0;
--   * a golem with an empty hand walks to the nearest copper chest that holds something, takes the first non-empty stack, at most 16 items (pickupItemFromContainer),
--     60 ticks after reaching it (TARGET_INTERACTION_TIME), then the hand is full;
--   * a golem with a full hand walks to the nearest chest (or trapped chest) that is empty or holds an item of the hand's kind (matchesLeavingItemsRequirement /
--     hasItemMatchingHandItem), 60 ticks after reaching it adds the hand to the container (the game's own merge into stacks); what does not fit stays in the hand;
--   * picking up or fully depositing a stack clears both search memories. Otherwise targets are remembered for up to 6000 ticks (at most 10: VISITED_POSITIONS_MEMORY_TIME / MAX_VISITED_POSITIONS) and skipped, one that could not be reached
--     50 positions long (MAX_UNREACHABLE_POSITIONS); when nothing is left the golem rests IDLE_COOLDOWN = 140 ticks before it looks again;
--   * it starts looking when it has rested; with a job it does not wander (the walking order is repeated until it arrives);
--   * a chest another golem is using (taking or putting) is queued for: within 3 blocks of it the golem stops and waits until it is free (shouldQueueForTarget).
-- Model states (lib/model_state.lua, clips in mod.json): 0 idle / walking, 1 walking with an item, 2 putting an item down (item_drop), 3 trying to put one down with
-- none (item_nodrop), 4 taking an item (noitem_get), 5 finding nothing to take (noitem_noget): CopperGolemState GETTING_ITEM / GETTING_NO_ITEM / DROPPING_ITEM /
-- DROPPING_NO_ITEM. The scan of the 65 x 17 x 65 search box is spread over ticks (COLUMNS_PER_TICK columns each).
local B = {}
B.HORIZONTAL, B.VERTICAL = 32, 8
B.INTERACT_TICKS, B.IDLE_COOLDOWN, B.VISITED_TICKS, B.MAX_VISITED, B.MAX_UNREACHABLE, B.MAX_STACK = 60, 140, 6000, 10, 50, 16
B.COLUMNS_PER_TICK = 120
B.STATE = {IDLE = 0, CARRY = 1, DROP_ITEM = 2, DROP_NO_ITEM = 3, GET_ITEM = 4, GET_NO_ITEM = 5}
B.REACH = 2.0   -- CLOSE_ENOUGH_TO_CONTINUE_INTERACTING_WITH_TARGET
B.QUEUE_DISTANCE = 3.0   -- CLOSE_ENOUGH_TO_START_QUEUING_DISTANCE
B.STALE_TICKS = 400   -- a target held by a golem that stopped reporting (unloaded, dead) is free again
B.in_use = {}   -- target key -> {job, at}: the golems that are interacting with a chest (isAnotherMobInteractingWithTarget)

-- Pure rules ------------------------------------------------------------------------------------------------------------------------
-- slots: array 0..n-1 of {item, aux, count}
function B.is_empty(slots) for _, s in pairs(slots) do if s.count > 0 then return false end end return true end
local function stack_is_transferable(s)
  -- The native container API drops item NBT. The live adapter marks every
  -- occupied slot as verified only after checking its block-entity tag.
  -- Untagged host fixtures predate that marker and remain useful for testing.
  return s and s.count > 0 and s.tagged ~= true and s.tag_verified ~= false
end
function B.pick_stack(slots)   -- pickupItemFromContainer: the first non-empty slot, up to 16
  local first
  for i, s in pairs(slots) do if stack_is_transferable(s) and (first == nil or i < first) then first = i end end
  if first == nil then return nil end
  local s = slots[first]
  return first, math.min(s.count, B.MAX_STACK)
end
function B.can_leave(slots, hand)   -- matchesLeavingItemsRequirement: empty, or the same item somewhere in it
  -- A destination with any occupied, tagged, or unverified entry is unsafe:
  -- container.add cannot preserve or confirm component equality on this SDK.
  for _, s in pairs(slots) do
    if s.tagged or s.tag_verified == false then return false end
  end
  if B.is_empty(slots) then return true end
  for _, s in pairs(slots) do if s.count > 0 and s.item == hand.item and s.aux == hand.aux then return true end end
  return false
end
function B.nearest(cands, x, y, z, skip)
  local best, bd
  for _, c in ipairs(cands) do
    if not skip(c) then
      local d = (c.x + 0.5 - x) ^ 2 + (c.y + 0.5 - y) ^ 2 + (c.z + 0.5 - z) ^ 2
      if bd == nil or d < bd then best, bd = c, d end
    end
  end
  return best
end
function B.key(c)
  local scope = c.dimension ~= nil and (tostring(c.dimension) .. ":") or ""
  return scope .. c.x .. "," .. c.y .. "," .. c.z
end

-- The job ------------------------------------------------------------------------------------------------------------------------------
-- env: now(), get_block(x, y, z) -> id | nil, is_source(id), is_dest(id), slots(x, y, z) -> slots, size | nil, set_slot(x, y, z, i, item, aux, count) -> bool,
--      add(x, y, z, item, aux, count) -> left (the game's own merge into stacks, any container), move_to(x, y, z, speed) -> started, nav_done() -> bool, set_state(n), position() -> x, y, z, play(name), free_side(x, y, z) -> x, y, z of a standing cell
function B.new() return {phase = "rest", cool = 0, hand = nil, visited = {}, unreachable = {}, state = 0} end
function B.busy(key, job, now)   -- is another golem interacting with this target?
  local u = B.in_use[key]
  if u and u.job ~= job and now - u.at <= B.STALE_TICKS then return true end
  return false
end
function B.release(job)
  for key, lock in pairs(B.in_use) do if lock.job == job then B.in_use[key] = nil end end
end
local function prune(j, now)
  local keep, n = {}, 0
  for _, v in ipairs(j.visited) do if now - v.at < B.VISITED_TICKS then keep[#keep + 1] = v end end
  while #keep > B.MAX_VISITED do table.remove(keep, 1) end
  j.visited = keep
  keep = {}
  for _, v in ipairs(j.unreachable) do
    local at = type(v) == "table" and v.at or now
    if now - at < B.VISITED_TICKS then keep[#keep + 1] = v end
  end
  while #keep > B.MAX_UNREACHABLE do table.remove(keep, 1) end
  j.unreachable = keep
end
local function skip_for(j)
  local seen = {}
  for _, v in ipairs(j.visited) do seen[v.key] = true end
  for _, v in ipairs(j.unreachable) do seen[type(v) == "table" and v.key or v] = true end
  return function(c) return seen[B.key(c)] end
end
local function set_state(env, j, s) if j.state ~= s then j.state = s; env.set_state(s) end end
local function enter_cooldown(j)
  j.phase, j.target, j.scan, j.cool = "rest", nil, nil, B.IDLE_COOLDOWN
  j.visited, j.unreachable = {}, {}
end
local function remember_target(j, target, now)
  local key = B.key(target)
  for _, v in ipairs(j.visited) do if v.key == key then return true end end
  j.visited[#j.visited + 1] = {key = key, at = now}
  if #j.visited > B.MAX_VISITED then enter_cooldown(j); return false end
  return true
end

function B.tick(j, env)
  local now = env.now()
  local x, y, z = env.position()
  local dimension = env.dimension and env.dimension() or nil
  if dimension ~= nil then
    if j.dimension ~= nil and j.dimension ~= dimension then
      -- The entity may travel between levels while its transient navigation
      -- target still contains only coordinates. Drop that target and its lock;
      -- keep the hand, which belongs to the entity and persists across levels.
      B.release(j)
      j.phase, j.target, j.scan, j.ticks, j.walked = "rest", nil, nil, nil, nil
      j.cool, j.visited, j.unreachable = 0, {}, {}
    end
    j.dimension = dimension
  end
  if j.phase == "rest" then
    set_state(env, j, j.hand and B.STATE.CARRY or B.STATE.IDLE)
    if j.cool > 0 then j.cool = j.cool - 1; return end
    prune(j, now)
    j.phase, j.scan = "scan", {cands = {}, cx = -B.HORIZONTAL, cz = -B.HORIZONTAL, bx = math.floor(x), by = math.floor(y), bz = math.floor(z), want_source = j.hand == nil}
  elseif j.phase == "scan" then
    local s = j.scan
    local is_wanted = s.want_source and env.is_source or env.is_dest
    for _ = 1, B.COLUMNS_PER_TICK do
      if s.cx > B.HORIZONTAL then break end
      for dy = -B.VERTICAL, B.VERTICAL do
        local px, py, pz = s.bx + s.cx, s.by + dy, s.bz + s.cz
        local id = env.get_block(px, py, pz)
        if id and is_wanted(id) then s.cands[#s.cands + 1] = {x = px, y = py, z = pz, dimension = dimension} end
      end
      s.cz = s.cz + 1
      if s.cz > B.HORIZONTAL then s.cz = -B.HORIZONTAL; s.cx = s.cx + 1 end
    end
    if s.cx <= B.HORIZONTAL then return end
    -- the scan is done: the nearest candidate whose container wants / has what the hand needs
    local skip = skip_for(j)
    local ok = function(c)
      if skip(c) then return true end
      local slots = env.slots(c.x, c.y, c.z)
      if not slots then return true end
      if s.want_source then return B.is_empty(slots) end
      return not B.can_leave(slots, j.hand)
    end
    local target = B.nearest(s.cands, x, y, z, ok)
    j.scan = nil
    if not target then enter_cooldown(j); return end
    if not remember_target(j, target, now) then return end
    j.target, j.kind, j.phase, j.walked = target, s.want_source and "get" or "put", "walk", 0
  elseif j.phase == "walk" then
    local t = j.target
    local d = math.sqrt((t.x + 0.5 - x) ^ 2 + (t.z + 0.5 - z) ^ 2)
    if d <= B.QUEUE_DISTANCE and B.busy(B.key(t), j, now) then   -- queue: stand and wait for the other golem
      j.phase = "queue"; env.move_to(x, y, z, 1.0)   -- an order to stand where it is stops the walk
      return
    end
    if d <= B.REACH and math.abs(t.y + 0.5 - y) <= 2.0 then
      B.in_use[B.key(t)] = {job = j, at = now}
      j.phase, j.ticks = "interact", 0
      set_state(env, j, j.kind == "get" and B.STATE.GET_ITEM or (j.hand and B.STATE.DROP_ITEM or B.STATE.DROP_NO_ITEM))
      return
    end
    j.walked = j.walked + 1
    if j.walked % 20 == 1 or env.nav_done() then
      local sx, sy, sz = env.free_side(t.x, t.y, t.z, x, z)
      env.move_to(sx + 0.5, sy, sz + 0.5, 1.0)
    end
    if j.walked > 1200 then   -- never got there: markVisitedBlockPosAsUnreachable
      local key = B.key(t)
      for i = #j.visited, 1, -1 do if j.visited[i].key == key then table.remove(j.visited, i) end end
      j.unreachable[#j.unreachable + 1] = {key = key, at = now}
      if #j.unreachable > B.MAX_UNREACHABLE then enter_cooldown(j)
      else j.phase, j.target, j.cool = "rest", nil, 0 end
    end
  elseif j.phase == "queue" then
    if not B.busy(B.key(j.target), j, now) then j.phase = "walk" end
  elseif j.phase == "interact" then
    j.ticks = j.ticks + 1
    B.in_use[B.key(j.target)] = {job = j, at = now}
    if j.ticks < B.INTERACT_TICKS then return end
    local t = j.target
    local slots, size = env.slots(t.x, t.y, t.z)
    -- A target may have been replaced while the golem was walking or during
    -- its 60-tick interaction. Do not treat an arbitrary new container at the
    -- same position as the selected copper chest / chest destination.
    if slots and env.get_block then
      local id = env.get_block(t.x, t.y, t.z)
      local still_target = id and (j.kind == "get" and env.is_source(id) or j.kind == "put" and env.is_dest(id))
      if not still_target then slots = nil end
    end
    B.in_use[B.key(t)] = nil
    local result_state
    if j.kind == "get" then
      local idx, take = nil, nil
      if slots then idx, take = B.pick_stack(slots) end
      if idx then
        local s = slots[idx]
        -- Java only receives the removed stack. A container can reject the write
        -- (for example, it changed between the scan and interaction), so do not
        -- create a hand stack unless the source actually accepted the removal.
        if env.set_slot(t.x, t.y, t.z, idx, s.item, s.aux, s.count - take) then
          j.hand = {item = s.item, aux = s.aux, count = take}
          -- TransportItemsBetweenContainers clears both memories when switching
          -- from a successful pickup to the search for a destination.
          j.visited, j.unreachable = {}, {}
        else
          result_state = B.STATE.GET_NO_ITEM
        end
        -- Java plays no sound when the golem takes an item (26.3 sounds.json has item_drop and item_no_drop only)
      else
        result_state = B.STATE.GET_NO_ITEM
      end
    else
      if slots and j.hand and B.can_leave(slots, j.hand) then
        local held_count = j.hand.count
        local left = env.add(t.x, t.y, t.z, j.hand.item, j.hand.aux, j.hand.count)
        if left == nil then left = j.hand.count end
        j.hand = left > 0 and {item = j.hand.item, aux = j.hand.aux, count = left} or nil
        if left < held_count then
          env.play("item_drop")
          if left == 0 then j.visited, j.unreachable = {}, {} end
        else
          result_state = B.STATE.DROP_NO_ITEM; env.play("item_no_drop")
        end
      else
        result_state = B.STATE.DROP_NO_ITEM; env.play("item_no_drop")
      end
    end
    j.phase, j.target, j.cool = "rest", nil, 0
    set_state(env, j, result_state or (j.hand and B.STATE.CARRY or B.STATE.IDLE))
  end
end
return B
