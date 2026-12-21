-- Stonecutter menu: two independent players, exact recipe output/input counts, and failed inventory edits roll back.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local Stone = require("lib.stonecutter_screen")
local INPUT, PREV, NEXT, FIRST = 0, 1, 2, 3
local p1, p2 = {slots = {}, cursor = {item_id = 0, count = 0, aux = 0}}, {slots = {}, cursor = {item_id = 0, count = 0, aux = 0}}
local sessions, next_id, fail_clear, fail_set, fail_take, fail_cursor, fail_close_slot = {}, 0, false, false, false, false, nil
local active_close_id, active_close_reason
local screens_minor = 1
local last_log
local rows = {
  {key = "backport:cut_stone_slab", input_id = 1, input_aux = -1, result_id = 20, result_aux = 3, count = 2},
  {key = "backport:cut_stone_stairs", input_id = 1, input_aux = -1, result_id = 21, result_aux = 0, count = 1},
}
for i = 3, 26 do rows[i] = {key = "backport:cut_stone_extra_" .. i, input_id = 1, input_aux = -1, result_id = 30 + i, result_aux = 0, count = 1} end
local take_calls = 0
local api = {
  extension_version = function(name, major, minor)
    if name == "lce:screens" and major == 1 and minor <= screens_minor then return 1, screens_minor end
  end,
  resolve_block = function(key) return key == "minecraft:stonecutter" and 360 or -1 end,
  resolve_item = function(key) return key == "minecraft:arrow" and 262 or -1 end,
  stonecutting_recipes = function(item, aux)
    if item ~= 1 or aux ~= 0 then return {}, 0 end
    local snapshot = {}
    for i, row in ipairs(rows) do
      local copy = {}
      for k, v in pairs(row) do copy[k] = v end
      snapshot[i] = copy
    end
    return snapshot, 0
  end,
  send_chat = function(p, s) p.last_chat = s end,
  log = function(s) last_log = s end,
  screen = {
    AREA_SCREEN = 0, AREA_INVENTORY = 1, AREA_OUTSIDE = 2,
    CLICK_PICKUP = 0, CLICK_QUICK_MOVE = 1,
    open = function(d)
      assert(d.stock_clicks and d.return_items and #d.preview_slots == 26 and d.preview_slots[1] == PREV and d.preview_slots[26] == 26,
        "stonecutter controls and result cards must be protected preview slots")
      next_id = next_id + 1
      sessions[next_id] = {id = next_id, player = d.player, cells = {}, on_click = d.on_click, on_close = d.on_close, options = d, open = true}
      return next_id, 0
    end,
    set = function(id, slot, item, aux, count)
      local s = sessions[id]
      if not s or (not s.open and (active_close_id ~= id or active_close_reason == 2)) then return -10 end
      if fail_close_slot == slot and active_close_id == id then fail_close_slot = nil; return -5 end
      s.cells[slot] = {item = item, aux = aux, count = count}
      return 0
    end,
    get = function(id, slot)
      local s = sessions[id]
      if not s or (not s.open and (active_close_id ~= id or active_close_reason == 2)) then return nil, -10 end
      return s.cells[slot] or {item = 0, aux = 0, count = 0}, 0
    end,
  },
  player = {
    get_slot = function(p, slot) return p.slots[slot] or {item_id = 0, count = 0, aux = 0}, 0 end,
    clear_slot = function(p, slot)
      if fail_clear then fail_clear = false; return -5 end
      p.slots[slot] = {item_id = 0, count = 0, aux = 0}; return 0
    end,
    set_slot = function(p, slot, item, count, aux)
      if fail_set then fail_set = false; return -5 end
      p.slots[slot] = {item_id = item, count = count, aux = aux or 0}; return 0
    end,
    get_cursor = function(p) return p.cursor, 0 end,
    set_cursor = function(p, item, count, aux)
      if fail_cursor then fail_cursor = false; return false, -5 end
      if item == nil then p.cursor = {item_id = 0, count = 0, aux = 0}
      else p.cursor = {item_id = item, count = count, aux = aux or 0} end
      return true, 0
    end,
  },
  stonecutting_take = function(id, slot, key)
    take_calls = take_calls + 1
    local s = sessions[id]
    if not s then return false, -10 end
    if fail_take then fail_take = false; return false, -5 end
    local row
    for _, candidate in ipairs(rows) do if candidate.key == key then row = candidate; break end end
    local input = s.cells[slot]
    if not row or not input or input.item ~= 1 or input.aux ~= 0 or input.count <= 0 or s.player.cursor.item_id ~= 0 then return false, -1 end
    if row.count > 64 then return false, -1 end
    input.count = input.count - 1
    if input.count == 0 then input.item, input.aux = 0, 0 end
    s.player.cursor = {item_id = row.result_id, count = row.count, aux = row.result_aux}
    return true, 0
  end,
}

local handler
Stone.install({on = function(name, fn) assert(name == "BlockUse"); handler = fn end}, api)
assert(handler({block = 999, player = p1}) == nil, "unrelated blocks should be ignored")
screens_minor = 0
assert(handler({block = 360, player = p1}) == true and next(sessions) == nil,
  "pre-1.1 hosts must swallow Stonecutter use instead of opening an unprotected result window")
screens_minor = 1

p1.slots[0] = {item_id = 1, count = 3, aux = 0, max_stack = 64}
p2.slots[0] = {item_id = 1, count = 1, aux = 0, max_stack = 64}
assert(handler({block = 360, player = p1}) == true)
assert(handler({block = 360, player = p2}) == true)
local s1, s2 = sessions[1], sessions[2]
assert(s1 and s2 and s1.player == p1 and s2.player == p2 and s1.options.return_items == true)

local function click(s, area, index, button, carried_count)
  return s.on_click({screen = s.id, player = s.player, area = area, index = index,
    button = button or 0, click_type = 0, carried_count = carried_count or 0})
end
click(s1, 1, 0); click(s1, 0, INPUT)
assert(p1.slots[0].item_id == 0 and s1.cells[INPUT].item == 1 and s1.cells[INPUT].count == 3)
assert(s1.cells[FIRST].item == 20 and s1.cells[FIRST].aux == 3 and s1.cells[FIRST].count == 2)
fail_take = true
assert(click(s1, 0, FIRST) == true)
assert(s1.cells[INPUT].count == 3 and p1.cursor.item_id == 0, "failed take cannot debit the input")
click(s1, 0, FIRST)
assert(s1.cells[INPUT].count == 2 and p1.cursor.item_id == 20 and p1.cursor.count == 2 and p1.cursor.aux == 3,
  "taking a slab consumes exactly one input and delivers the full recipe count")
assert(click(s1, 1, 0, 0, 2) == false, "stock inventory movement can place cursor results")
click(s1, 0, FIRST)
assert(s1.cells[INPUT].count == 2, "occupied cursor must not consume another input")
p1.cursor = {item_id = 0, count = 0, aux = 0} -- the stock click just above moved the result into inventory

-- A failed source-slot clear rolls the screen write back and restores the exact source stack.
local p3 = {slots = {[1] = {item_id = 1, count = 2, aux = 0, max_stack = 64}}, cursor = {item_id = 0, count = 0, aux = 0}}
handler({block = 360, player = p3})
local s3 = sessions[3]
click(s3, 1, 1); fail_clear = true; click(s3, 0, INPUT)
assert(p3.slots[1].item_id == 1 and p3.slots[1].count == 2 and s3.cells[INPUT].item == 0,
  "failed source update restores inventory and clears the attempted screen transfer")
p3.slots[3] = {item_id = 1, count = 3, aux = 0, max_stack = 64}
click(s3, 1, 3); fail_set = true; click(s3, 0, INPUT, 1)
assert(p3.slots[3].item_id == 1 and p3.slots[3].count == 3 and s3.cells[INPUT].item == 0,
  "failed partial-stack update restores the original count")
p3.slots[3] = {item_id = 1, count = 3, aux = 0, max_stack = 64}
click(s3, 1, 3); click(s3, 0, INPUT, 1)
assert(p3.slots[3].count == 2 and s3.cells[INPUT].count == 1)
fail_cursor = true; click(s3, 0, INPUT)
assert(p3.cursor.item_id == 0 and s3.cells[INPUT].item == 1 and s3.cells[INPUT].count == 1,
  "failed cursor return restores the exact screen input")
click(s3, 0, INPUT); p3.cursor = {item_id = 0, count = 0, aux = 0}

-- Tagged input cannot enter the screen because lce.screen stacks cannot carry its NBT.
p3.slots[2] = {item_id = 1, count = 1, aux = 0, has_tag = true}
click(s3, 1, 2); click(s3, 0, INPUT)
assert(p3.slots[2].item_id == 1 and p3.slots[2].count == 1 and s3.cells[INPUT].item == 0)

-- Each open owns its input. Taking from player 2 cannot consume or produce for player 1.
click(s2, 1, 0); click(s2, 0, INPUT)
assert(s2.cells[INPUT].count == 1 and p2.slots[0].item_id == 0)
click(s2, 0, FIRST + 1)
assert(s2.cells[INPUT].item == 0 and p2.cursor.item_id == 21 and p2.cursor.count == 1)
assert(s1.cells[INPUT].count == 2 and p1.cursor.item_id == 0)

-- The 25th catalog result stays reachable on the next page and still uses its own exact recipe key.
local p4 = {slots = {[0] = {item_id = 1, count = 1, aux = 0, max_stack = 64}}, cursor = {item_id = 0, count = 0, aux = 0}}
handler({block = 360, player = p4})
local s4 = sessions[4]
click(s4, 1, 0); click(s4, 0, INPUT)
assert(s4.cells[NEXT].item == 262 and s4.cells[FIRST].item == rows[1].result_id)
click(s4, 0, NEXT)
assert(s4.cells[PREV].item == 262 and s4.cells[FIRST].item == rows[25].result_id)
click(s4, 0, FIRST)
assert(s4.cells[INPUT].item == 0 and p4.cursor.item_id == rows[25].result_id and p4.cursor.count == rows[25].count)

-- A stale preview cannot claim an output if the same recipe's result changes while the menu is open.
local p5 = {slots = {[0] = {item_id = 1, count = 2, aux = 0, max_stack = 64}}, cursor = {item_id = 0, count = 0, aux = 0}}
handler({block = 360, player = p5})
local s5 = sessions[5]
click(s5, 1, 0); click(s5, 0, INPUT)
local calls_before = take_calls
rows[1].result_id, rows[1].count = 77, 4
assert(click(s5, 0, FIRST) == true)
assert(take_calls == calls_before and p5.cursor.item_id == 0 and s5.cells[INPUT].count == 2,
  "changed recipe is refreshed without consuming input or claiming stale output: " .. tostring(take_calls) .. "/" .. tostring(calls_before) .. ", cursor " .. tostring(p5.cursor.item_id) .. ", input " .. tostring(s5.cells[INPUT].count))
assert(s5.cells[FIRST].item == 77 and s5.cells[FIRST].count == 4)

-- A full inventory leaves the output on the cursor; a rejected placement cannot consume another input.
assert(click(s5, 0, FIRST) == true)
assert(take_calls == calls_before + 1 and p5.cursor.item_id == 77 and p5.cursor.count == 4 and s5.cells[INPUT].count == 1)
assert(click(s5, 1, 7, 0, 4) == false, "stock inventory placement owns cursor-held outputs")
assert(p5.cursor.item_id == 77 and p5.cursor.count == 4, "full inventory leaves the exact output on cursor")
local after_first_take = take_calls
assert(click(s5, 0, FIRST) == true and take_calls == after_first_take,
  "an occupied cursor swallows the result click without another debit")

-- An unrelated player cannot use this window even if a forged click reaches its callback.
local input_before_foreign_click = s5.cells[INPUT].count
assert(s5.on_click({screen = s5.id, player = p2, area = 0, index = FIRST, button = 0, click_type = 0}) == true)
assert(take_calls == after_first_take and s5.cells[INPUT].count == input_before_foreign_click and p2.cursor.item_id == 21,
  "a different player's click cannot consume input or receive this screen's output")

-- Input changes invalidate the old preview before the authoritative helper is called.
assert(api.screen.set(s5.id, INPUT, 2, 0, 1) == 0)
assert(click(s5, 0, FIRST) == true and take_calls == after_first_take)
assert(p5.cursor.item_id == 77 and s5.cells[INPUT].item == 2 and s5.cells[FIRST].item == 0,
  "input change refreshes choices without consuming or duplicating an output")
rows[1].result_id, rows[1].count = 20, 2

-- Match the SDK close ordering: stock returns/drops the cursor, then on_close runs, then RETURN_ITEMS refunds screen slots.
local function sdk_close(s, p, lost)
  if not lost and p.cursor.item_id ~= 0 then
    local destination = p.full and p.drops or p.slots_out
    destination[#destination + 1] = {item_id = p.cursor.item_id, count = p.cursor.count, aux = p.cursor.aux}
    p.cursor = {item_id = 0, count = 0, aux = 0}
  end
  s.open = false
  active_close_id, active_close_reason = s.id, lost and 2 or 0
  s.on_close({screen = s.id, player = lost and nil or p, reason = active_close_reason})
  active_close_id, active_close_reason = nil, nil
  if not lost then
    local destination = p.full and p.drops or p.slots_out
    for slot = 0, 26 do
      local st = s.cells[slot]
      local protected = false
      for _, preview_slot in ipairs(s.options.preview_slots) do if preview_slot == slot then protected = true end end
      if st and st.item ~= 0 and st.count > 0 and not protected then destination[#destination + 1] = {item_id = st.item, count = st.count, aux = st.aux} end
    end
  else
    s.cells = {} -- LOST teardown has no player/container to receive RETURN_ITEMS.
  end
end

-- Full inventory: the output stays on the cursor until close, where the stock menu drops it once.
-- RETURN_ITEMS then returns the real input, never any of the result cards or page controls.
p5.full, p5.drops, p5.slots_out = true, {}, {}
sdk_close(s5, p5, false)
local dropped_result, dropped_input = 0, 0
for _, st in ipairs(p5.drops) do
  if st.item_id == 77 then dropped_result = dropped_result + st.count end
  if st.item_id == 2 then dropped_input = dropped_input + st.count end
end
assert(dropped_result == 4 and dropped_input == 1, "full inventory drops exact cursor output and input once, without preview duplication")
for slot = 1, 26 do assert(s5.cells[slot].item == 0, "preview/control slot would be refunded: " .. slot) end

-- Normal close returns the player's remaining input; a lost player receives no screen refund.
p1.drops, p1.slots_out = {}, {}
fail_close_slot = FIRST -- cleanup failure must still not return a display-only result
sdk_close(s1, p1, false)
assert(s1.cells[FIRST].item == rows[1].result_id, "failed close cleanup leaves the visible result until teardown")
for slot = 1, 26 do
  for _, returned in ipairs(p1.slots_out) do assert(returned.item_id ~= (s1.cells[slot] and s1.cells[slot].item), "preview/control stack was returned") end
end
assert(s1.cells[INPUT].item == 1 and s1.cells[INPUT].count == 2)
assert(#p1.slots_out == 1 and p1.slots_out[1].item_id == 1 and p1.slots_out[1].count == 2,
  "connected close returns the real input stack without preview/control stacks")
local p6 = {slots = {[0] = {item_id = 1, count = 2, aux = 0, max_stack = 64}}, cursor = {item_id = 0, count = 0, aux = 0}, drops = {}, slots_out = {}}
handler({block = 360, player = p6})
local s6 = sessions[6]
click(s6, 1, 0); click(s6, 0, INPUT)
local old_drop_count = #p1.drops
sdk_close(s6, nil, true)
assert(next(s6.cells) == nil and p6.cursor.item_id == 0)
assert(#p1.drops == old_drop_count and #p6.drops == 0 and #p6.slots_out == 0,
  "lost close clears previews and never routes screen contents into another player's inventory")

-- Two result clicks in quick succession consume once while the server cursor is
-- occupied. A full inventory leaves that exact output on the cursor for close.
local p7 = {slots = {[0] = {item_id = 1, count = 2, aux = 0, max_stack = 64}},
  cursor = {item_id = 0, count = 0, aux = 0}, full = true, drops = {}, slots_out = {}}
handler({block = 360, player = p7})
local s7 = sessions[7]
click(s7, 1, 0); click(s7, 0, INPUT)
local rapid_before = take_calls
click(s7, 0, FIRST); click(s7, 0, FIRST)
assert(take_calls == rapid_before + 1 and s7.cells[INPUT].count == 1 and p7.cursor.item_id == 20 and p7.cursor.count == 2,
  "a rapid double take spends one input and cannot duplicate the first output")
assert(click(s7, 1, 7, 0, 2) == false and p7.cursor.item_id == 20 and p7.cursor.count == 2,
  "a full inventory leaves the exact output on the cursor")
local occupied_take_calls = take_calls
assert(click(s7, 0, FIRST) == true and take_calls == occupied_take_calls and s7.cells[INPUT].count == 1,
  "a second result click with an occupied cursor cannot spend another input")
sdk_close(s7, p7, false)
local dropped_output, dropped_input = 0, 0
for _, st in ipairs(p7.drops) do
  if st.item_id == 20 then dropped_output = dropped_output + st.count end
  if st.item_id == 1 then dropped_input = dropped_input + st.count end
end
assert(dropped_output == 2 and dropped_input == 1,
  "full-inventory close drops the output once and returns the unspent input without preview cards")
print("ok")
