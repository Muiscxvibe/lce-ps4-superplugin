-- Smithing trim previews, input rollback, and screen close refunds.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local feature = require("updates.trails_tales.armor_trims")
local coast, sentry, leggings, gold = 101, 102, 103, 104
local sessions, next_screen, active_screen = {}, 0, nil
local active_player, fail_cursor, fail_nbt, fail_slot = nil, false, false, nil
local fail_close_clear, logs = false, {}
local defer_schedules, scheduled = false, {}
local active_close_id, active_close_reason = nil, nil
local callbacks = {}
local p1 = {state = {gamemode = 0}, cursor = {item_id = 0, count = 0, aux = 0}, inventory = {}, drops = {}}
local p2 = {state = {gamemode = 0}, cursor = {item_id = 0, count = 0, aux = 0}, inventory = {}, drops = {}}
local p3 = {state = {gamemode = 0}, cursor = {item_id = 0, count = 0, aux = 0}, inventory = {}, drops = {}}
lce = {
  extension_version = function(name, major, minor)
    if name == "lce:screens" and major == 1 and minor == 1 then return 1, 1 end
  end,
  resolve_block = function(key) return key == "minecraft:smithing_table" and 358 or -1 end,
  resolve_item = function(key)
    if key == "backport:coast_armor_trim_smithing_template" then return coast end
    if key == "backport:sentry_armor_trim_smithing_template" then return sentry end
    if key == "minecraft:iron_leggings" then return leggings end
    if key == "minecraft:gold_ingot" then return gold end
    return -1
  end,
  get_block = function() return 358 end,
  schedule = function(_, fn)
    if defer_schedules then scheduled[#scheduled + 1] = fn else fn() end
    return 0
  end,
  player = {
    SLOT = {CURSOR = 0x7020},
    state = function(p) return p and p.state end,
    get_cursor = function(p) return p.cursor, 0 end,
    set_cursor = function(p, item, count, aux)
      if fail_cursor then fail_cursor = false; return false, -5 end
      if not item then p.cursor = {item_id = 0, count = 0, aux = 0}; p.cursor_tag = ""
      else p.cursor = {item_id = item, count = count, aux = aux or 0} end
      return true, 0
    end,
  },
  nbt = {
    value = function(target)
      local snbt = target.screen and sessions[target.screen].tags[target.slot] or target.slot == 0x7020 and active_player.cursor_tag or ""
      local trim = snbt and snbt:match("LceTrim:(%d+)")
      return trim and tonumber(trim) or nil, 0
    end,
    get = function(target)
      if target.screen then return sessions[target.screen].tags[target.slot] or "", 0 end
      return target.slot == 0x7020 and (active_player.cursor_tag or "") or "", 0
    end,
    merge = function(target, snbt)
      if fail_nbt then fail_nbt = false; return -5 end
      if target.screen then
        local s = sessions[target.screen]
        s.tags[target.slot] = (s.tags[target.slot] or "") .. snbt
      elseif target.slot == 0x7020 then
        active_player.cursor_tag = (active_player.cursor_tag or "") .. snbt
      end
      return 0
    end,
  },
  screen = {
    open = function(desc)
      assert(desc.stock_clicks == true and desc.preview_slots and desc.preview_slots[1] == 3,
        "smithing result must be a protected preview slot while inputs keep stock movement")
      next_screen = next_screen + 1
      sessions[next_screen] = {id = next_screen, desc = desc, player = desc.player, slots = {}, tags = {}, closed = false}
      return next_screen, 0
    end,
    set = function(id, slot, item, aux, count)
      if fail_slot == slot then fail_slot = nil; return -5 end
      local s = assert(sessions[id], "screen.set must not use a closed/invalid screen")
      if s.closed and (active_close_id ~= id or active_close_reason == 2) then return -4 end
      if fail_close_clear and s.closed and active_close_id == id and slot == 3 then fail_close_clear = false; return -5 end
      s.tags[slot] = nil
      s.slots[slot] = count > 0 and {item = item, aux = aux, count = count} or nil
      return 0
    end,
    get = function(id, slot)
      local s = assert(sessions[id], "screen.get must not use a closed/invalid screen")
      if s.closed and (active_close_id ~= id or active_close_reason == 2) then return nil, -4 end
      return s.slots[slot] or {item = 0, aux = 0, count = 0}, 0
    end,
  },
  log = function(s) logs[#logs + 1] = s end,
}
local ctx = {live = function() return true end, on = function(name, fn) callbacks[name] = fn end}
feature.behaviour(ctx)

-- Verify the actual generated Backport duplication recipes, not a test recipe.
assert(#feature.recipes == #feature.PATTERNS)
for i, pattern in ipairs(feature.PATTERNS) do
  local recipe = feature.recipes[i]
  assert(recipe.key == feature.template_key(pattern) .. "_dup" and recipe.result == feature.template_key(pattern) and recipe.count == 2)
  assert(recipe.width == 3 and recipe.height == 3 and #recipe.cells == 9)
  assert(recipe.cells[2] == feature.template_key(pattern) and recipe.cells[5] == pattern[2])
  for cell = 1, 9 do
    if cell ~= 2 and cell ~= 5 then assert(recipe.cells[cell].item == "minecraft:diamond", "template duplication uses seven diamonds") end
  end
end

local function open(p, item, level)
  active_player = p
  callbacks.ItemUseOn({item_id = item or coast, player = p, level = level or "world", x = 1, y = 64, z = 1})
  return sessions[next_screen]
end
local function click(s, p, index)
  active_screen, active_player = s.desc and s.id or nil, p
  return s.desc.on_click({screen = s.id, player = p, area = 0, index = index})
end
local function fill_inputs(s, template, base_tag)
  local id = s.id
  lce.screen.set(id, 0, template or coast, 0, 2)
  lce.screen.set(id, 1, leggings, 9, 1)
  lce.screen.set(id, 2, gold, 0, 3)
  s.tags[0] = '{template_mark:"keep"}'
  s.tags[1] = base_tag or '{display:{Name:"Worn name"},ench:[{id:16s,lvl:3s}],RepairCost:7,CustomData:{token:"preserved"}}'
  s.tags[2] = '{material_mark:"keep"}'
  active_screen, active_player = id, s.player
  s.desc.on_click({screen = id, player = s.player, area = 0, index = 2}) -- input change refresh
end

local s1 = open(p1)
fill_inputs(s1, coast)
assert(s1.slots[3] and s1.slots[3].item == leggings and s1.tags[3]:find("Worn name", 1, true) and s1.tags[3]:find("LceTrim:", 1, true))

-- A second player gets independent screen/input/preview state.
local s2 = open(p2, sentry)
fill_inputs(s2, sentry, '{display:{Name:"Player two"}}')
local p1_preview, p1_inputs = s1.tags[3], s1.slots[0].count
assert(click(s2, p2, 3) == true)
assert(p2.cursor.item_id == leggings and p2.cursor.aux == 9 and s2.slots[0].count == 1 and s2.slots[2].count == 2)
assert(s1.tags[3] == p1_preview and s1.slots[0].count == p1_inputs and p1.cursor.item_id == 0,
  "a second player's take cannot mutate the first player's window")

-- Stale previews are rejected and refreshed before any consumption or delivery.
s1.slots[0] = {item = sentry, aux = 0, count = 2}
local old_material = s1.slots[2].count
assert(click(s1, p1, 3) == true)
assert(p1.cursor.item_id == 0 and s1.slots[0].count == 2 and s1.slots[2].count == old_material)
assert(s1.tags[3]:find("Sentry Armor Trim", 1, true))

-- Failures during debit, cursor creation or metadata merge restore all inputs and do not issue an output.
fail_slot = 2
click(s1, p1, 3)
assert(p1.cursor.item_id == 0 and s1.slots[0].count == 2 and s1.slots[1].count == 1 and s1.slots[2].count == 3)
fail_cursor = true
click(s1, p1, 3)
assert(p1.cursor.item_id == 0 and s1.slots[0].count == 2 and s1.slots[1].count == 1 and s1.slots[2].count == 3)
fail_nbt = true
click(s1, p1, 3)
assert(p1.cursor.item_id == 0 and s1.slots[0].count == 2 and s1.slots[1].count == 1 and s1.slots[2].count == 3)

-- Successful crafting consumes exactly one of each input; output keeps wear and the base tag.
assert(click(s1, p1, 3) == true)
assert(p1.cursor.item_id == leggings and p1.cursor.count == 1 and p1.cursor.aux == 9)
assert(p1.cursor_tag:find("Worn name", 1, true) and p1.cursor_tag:find("id:16s,lvl:3s", 1, true) and
  p1.cursor_tag:find("RepairCost:7", 1, true) and p1.cursor_tag:find('token:"preserved"', 1, true) and
  p1.cursor_tag:find("Sentry Armor Trim", 1, true), tostring(p1.cursor_tag))
assert(s1.slots[0].count == 1 and s1.slots[1] == nil and s1.slots[2].count == 2)
assert(s1.tags[0]:find("template_mark", 1, true) and s1.tags[2]:find("material_mark", 1, true),
  "partially consumed template and material stacks retain their metadata")
local held_tag, held_count = p1.cursor_tag, s1.slots[0].count
assert(click(s1, p1, 3) == true)
assert(p1.cursor_tag == held_tag and s1.slots[0].count == held_count and s1.slots[2].count == 2,
  "repeated clicks cannot duplicate a trim while the cursor is occupied")

-- SDK RETURN_ITEMS runs after on_close. With a full inventory, remaining inputs are dropped, and the preview is excluded.
local function close_with_sdk_refund(s, p, lost)
  active_screen, active_player = s.id, p
  s.closed = true
  active_close_id, active_close_reason = s.id, lost and 2 or 0
  local close_player = p
  if lost then close_player = nil end
  s.desc.on_close({screen = s.id, player = close_player, reason = active_close_reason})
  active_close_id, active_close_reason = nil, nil
  if not lost then
    if p.cursor.item_id ~= 0 then
      local held = {item = p.cursor.item_id, count = p.cursor.count}
      if p.inventory_full then p.drops[#p.drops + 1] = held else p.inventory[#p.inventory + 1] = held end
      p.cursor = {item_id = 0, count = 0, aux = 0}
      p.cursor_tag = ""
    end
    for slot = 0, 3 do
      local st = s.slots[slot]
      local protected = false
      for _, preview_slot in ipairs(s.desc.preview_slots or {}) do if preview_slot == slot then protected = true end end
      if st and not protected then
        local returned = {item = st.item, count = st.count, tag = s.tags[slot]}
        if p.inventory_full then p.drops[#p.drops + 1] = returned
        else p.inventory[#p.inventory + 1] = returned end
        s.slots[slot] = nil
      end
    end
  else
    -- LOST closes have no live player/container for RETURN_ITEMS to use; the host tears the window down.
    s.slots, s.tags = {}, {}
  end
end

-- If a debit fails part way through a take, closing immediately returns the
-- original stacked inputs and their metadata, while the protected preview is excluded.
local p4 = {state = {gamemode = 0}, cursor = {item_id = 0, count = 0, aux = 0}, inventory = {}, drops = {}}
local s6 = open(p4, sentry)
fill_inputs(s6, sentry, '{display:{Name:"Interrupted base"},ench:[{id:16s,lvl:2s}],RepairCost:4}')
fail_slot = 2
assert(click(s6, p4, 3) == true)
assert(s6.slots[0].count == 2 and s6.slots[1].count == 1 and s6.slots[2].count == 3)
assert(s6.tags[0]:find("template_mark", 1, true) and s6.tags[1]:find("Interrupted base", 1, true) and s6.tags[2]:find("material_mark", 1, true))
close_with_sdk_refund(s6, p4, false)
local returned = {[sentry] = 0, [leggings] = 0, [gold] = 0}
local kept_input_tags = {template = false, base = false, material = false}
for _, st in ipairs(p4.inventory) do
  returned[st.item] = (returned[st.item] or 0) + st.count
  if st.tag and st.tag:find("template_mark", 1, true) then kept_input_tags.template = true end
  if st.tag and st.tag:find("Interrupted base", 1, true) then kept_input_tags.base = true end
  if st.tag and st.tag:find("material_mark", 1, true) then kept_input_tags.material = true end
end
assert(returned[sentry] == 2 and returned[leggings] == 1 and returned[gold] == 3,
  "closing after a failed debit returns the original inputs without granting the preview")
assert(kept_input_tags.template and kept_input_tags.base and kept_input_tags.material,
  "closing after rollback retains template, base and material metadata")

-- A disconnect after a rolled-back take reports LOST with no callback player;
-- teardown then discards the display preview without a second result path.
local p6 = {state = {gamemode = 0}, cursor = {item_id = 0, count = 0, aux = 0}, inventory = {}, drops = {}}
local s8 = open(p6, sentry)
fill_inputs(s8, sentry)
fail_slot = 2
assert(click(s8, p6, 3) == true and s8.slots[0].count == 2 and s8.slots[1].count == 1 and s8.slots[2].count == 3)
close_with_sdk_refund(s8, p6, true)
assert(s8.slots[3] == nil and p6.cursor.item_id == 0 and #p6.inventory == 0 and #p6.drops == 0,
  "LOST close after an interrupted take cannot issue or refund the preview")

-- Java's trim recipe rejects a template/material combination already on the base.
local p5 = {state = {gamemode = 0}, cursor = {item_id = 0, count = 0, aux = 0}, inventory = {}, drops = {}}
local s7 = open(p5, coast)
fill_inputs(s7, coast, ('{LceTrim:%d,display:{Name:"Already trimmed"}}'):format(feature.encode(3, 6)))
assert(s7.slots[3] == nil, "an identical existing trim has no result")
local same_template_count, same_material_count = s7.slots[0].count, s7.slots[2].count
assert(click(s7, p5, 3) == true)
assert(p5.cursor.item_id == 0 and s7.slots[0].count == same_template_count and s7.slots[2].count == same_material_count,
  "taking an identical trim cannot consume inputs or duplicate output")

-- Keep P1's preview live while P2 closes and reopens the same smithing table.
lce.screen.set(s1.id, 1, leggings, 9, 1)
s1.tags[1] = '{display:{Name:"P1 waiting"}}'
active_screen, active_player = s1.id, p1
s1.desc.on_click({screen = s1.id, player = p1, area = 0, index = 1})
local p1_live_preview = s1.tags[3]
lce.screen.set(s2.id, 1, leggings, 9, 1)
s2.tags[1] = '{display:{Name:"P2 waiting"}}'
active_screen, active_player = s2.id, p2
s2.desc.on_click({screen = s2.id, player = p2, area = 0, index = 1})
assert(s2.slots[3] and s2.slots[3].item == leggings, "P2 has a display-only result before close")
fail_close_clear = true
close_with_sdk_refund(s2, p2, false)
local p2_output_returns = 0
for _, returned in ipairs(p2.inventory) do if returned.item == leggings then p2_output_returns = p2_output_returns + returned.count end end
assert(p2.cursor.item_id == 0 and p2_output_returns == 2 and #logs > 0,
  "the SDK's protected preview slot prevents a third leggings item if close cleanup fails")
local s2_reopened = open(p2, sentry)
fill_inputs(s2_reopened, sentry, '{display:{Name:"Player two reopened"}}')
assert(s1.tags[3] == p1_live_preview and s1.slots[3] and s1.slots[3].item == leggings,
  "closing/reopening P2 cannot replace or clear P1's active preview")

p1.inventory_full = true
close_with_sdk_refund(s1, p1, false)
local refunded_leggings, refunded_templates, refunded_gold = 0, 0, 0
for _, st in ipairs(p1.drops) do
  if st.item == leggings then refunded_leggings = refunded_leggings + st.count end
  if st.item == sentry then refunded_templates = refunded_templates + st.count end
  if st.item == gold then refunded_gold = refunded_gold + st.count end
end
assert(refunded_leggings == 2 and refunded_templates == 1 and refunded_gold == 2,
  "full inventory refunds/drops real inputs only; the preview item is never granted")
local returned_template_tag, returned_material_tag = false, false
for _, st in ipairs(p1.drops) do
  if st.tag and st.tag:find("template_mark", 1, true) then returned_template_tag = true end
  if st.tag and st.tag:find("material_mark", 1, true) then returned_material_tag = true end
end
assert(returned_template_tag and returned_material_tag, "close refund preserves remaining input metadata")

-- LOST closes have no player to receive RETURN_ITEMS; the callback still removes the preview before teardown.
local s3 = open(p3, coast)
fill_inputs(s3, coast)
assert(s3.slots[3] and s3.slots[3].item == leggings)
close_with_sdk_refund(s3, nil, true)
assert(s3.slots[3] == nil and p3.cursor.item_id == 0 and p2.cursor.item_id == 0,
  "disconnect clears the preview and cannot affect another player's inventory or cursor")

-- Losing the material invalidates the preview before a result click can consume anything.
local s4 = open(p3, coast, "world_after_dimension_change")
fill_inputs(s4, coast)
assert(s4.slots[3] and s4.slots[3].item == leggings)
lce.screen.set(s4.id, 2, 0, 0, 0)
s4.tags[2] = nil
active_screen, active_player = s4.id, p3
s4.desc.on_click({screen = s4.id, player = p3, area = 0, index = 2})
assert(s4.slots[3] == nil, "missing material clears the preview")
local template_count, armor_count = s4.slots[0].count, s4.slots[1].count
assert(click(s4, p3, 3) == true)
assert(p3.cursor.item_id == 0 and s4.slots[0].count == template_count and s4.slots[1].count == armor_count,
  "a stale result click after losing material cannot grant output or consume inputs")

-- A queued refresh can outlive a dimension/world close. Once close invalidates the
-- screen handle, that callback must be inert before the next world opens a new screen.
defer_schedules = true
s4.desc.on_click({screen = s4.id, player = p3, area = 0, index = 0})
assert(#scheduled == 1)
s4.closed = true
active_close_id, active_close_reason = s4.id, 2
s4.desc.on_close({screen = s4.id, player = nil, reason = 2})
active_close_id, active_close_reason = nil, nil
sessions[s4.id] = nil
for _, fn in ipairs(scheduled) do fn() end
scheduled = {}
defer_schedules = false
local s5 = open(p3, sentry, "world_after_dimension_change")
fill_inputs(s5, sentry)
assert(s5.slots[3] and s5.tags[3]:find("Sentry Armor Trim", 1, true),
  "reopening after a world change creates an independent live preview")
local take_template, take_material = s5.slots[0].count, s5.slots[2].count
assert(click(s5, p3, 3) == true)
assert(p3.cursor.item_id == leggings and s5.slots[0].count == take_template - 1 and s5.slots[2].count == take_material - 1)
lce.screen.set(s5.id, 1, leggings, 9, 1)
s5.tags[1] = '{display:{Name:"P3 second base"}}'
active_screen, active_player = s5.id, p3
s5.desc.on_click({screen = s5.id, player = p3, area = 0, index = 1})
local held_output, remaining_template, remaining_material = p3.cursor_tag, s5.slots[0].count, s5.slots[2].count
assert(click(s5, p3, 3) == true)
assert(p3.cursor.item_id == leggings and p3.cursor_tag == held_output and s5.slots[0].count == remaining_template and
  s5.slots[2].count == remaining_material and s5.slots[1].count == 1,
  "a rapid second take with the first trim still on the cursor consumes nothing")
-- Model stock movement placing the first output into the inventory, then take the second recipe once.
p3.inventory[#p3.inventory + 1] = {item = p3.cursor.item_id, count = p3.cursor.count, tag = p3.cursor_tag}
p3.cursor, p3.cursor_tag = {item_id = 0, count = 0, aux = 0}, ""
assert(click(s5, p3, 3) == true and s5.slots[0] == nil and s5.slots[2].count == remaining_material - 1)
assert(p3.cursor.item_id == leggings and #p3.inventory == 1,
  "after inventory receives the first output, the second click consumes exactly one more recipe")
print("armor trim smithing screen: ok")
