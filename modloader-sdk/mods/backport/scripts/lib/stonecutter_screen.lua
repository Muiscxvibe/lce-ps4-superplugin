-- Player-owned stonecutter menu. Recipe rows are catalog data; each open window owns its input stack,
-- and the SDK take helper validates/consumes one input while delivering the exact output to the cursor.
local M = {}
local INPUT, PREV, NEXT, FIRST_RESULT, LAST_RESULT = 0, 1, 2, 3, 26
local PAGE_SIZE = LAST_RESULT - FIRST_RESULT + 1
local STONECUTTER_BLOCKS = {"minecraft:stonecutter", "minecraft:stonecutter2"}
local PREVIEW_SLOTS = {}
for slot = PREV, LAST_RESULT do PREVIEW_SLOTS[#PREVIEW_SLOTS + 1] = slot end

local function rc_ok(ok, status)
  return ok == true and (status == nil or status == 0)
end

function M.install(ctx, api)
  local function block_matches(block)
    if type(block) == "string" then
      return block == STONECUTTER_BLOCKS[1] or block == STONECUTTER_BLOCKS[2]
    end
    if type(block) ~= "number" or not api.resolve_block then return false end
    for _, key in ipairs(STONECUTTER_BLOCKS) do
      local id = api.resolve_block(key)
      if id and id > 0 and id == block then return true end
    end
    return false
  end

  local function open(e)
    if not (api.screen and api.screen.open and api.screen.set and api.screen.get and api.player and
        api.player.get_slot and api.player.set_slot and api.player.clear_slot and api.player.get_cursor and
        api.player.set_cursor and api.stonecutting_recipes and api.stonecutting_take) then return nil end
    local screen_major, screen_minor
    if api.extension_version then screen_major, screen_minor = api.extension_version("lce:screens", 1, 1) end
    if screen_major ~= 1 or not screen_minor or screen_minor < 1 then
      if api.log then api.log("backport: stonecutter requires lce:screens 1.1 protected previews") end
      return true
    end
    local player = e.player
    if not player then return nil end

    local win, chosen, recipes, page
    page, recipes = 0, {}
    local arrow = 0
    if api.resolve_item then
      for _, key in ipairs({"minecraft:arrow", "minecraft:paper"}) do
        local id = api.resolve_item(key)
        if id and id > 0 then arrow = id; break end
      end
    end

    local function screen_get(slot)
      local st, status = api.screen.get(win, slot)
      if status ~= nil and status ~= 0 then return nil end
      return st
    end
    local function screen_set(slot, item, aux, count)
      return api.screen.set(win, slot, item or 0, aux or 0, count or 0) == 0
    end
    local function input()
      local st = screen_get(INPUT)
      if not st or not st.item or st.item == 0 or not st.count or st.count <= 0 then return nil end
      return st
    end
    local function load_recipes()
      recipes = {}
      local st = input()
      if not st then page = 0; return end
      local rows, status = api.stonecutting_recipes(st.item, st.aux or 0)
      if type(rows) ~= "table" or (status ~= nil and status ~= 0) then
        if api.log then api.log("backport: stonecutting catalog query refused (status " .. tostring(status) .. ")") end
        page = 0
        return
      end
      for _, r in ipairs(rows) do
        if r and r.key and r.result_id and r.result_id > 0 and r.count and r.count > 0 and r.count <= 64 then
          recipes[#recipes + 1] = r
        end
      end
      local pages = math.max(1, math.ceil(#recipes / PAGE_SIZE))
      page = math.min(page, pages - 1)
    end
    local function refresh()
      if not win then return end
      local st = input()
      if not st then
        recipes, page = {}, 0
      else
        load_recipes()
      end
      local nav_icon = arrow > 0 and arrow or (recipes[1] and recipes[1].result_id or 0)
      screen_set(PREV, #recipes > 0 and page > 0 and nav_icon or 0, 0, #recipes > 0 and page > 0 and 1 or 0)
      local pages = math.max(1, math.ceil(#recipes / PAGE_SIZE))
      screen_set(NEXT, #recipes > 0 and page + 1 < pages and nav_icon or 0, 0, #recipes > 0 and page + 1 < pages and 1 or 0)
      for slot = FIRST_RESULT, LAST_RESULT do
        local r = recipes[page * PAGE_SIZE + slot - FIRST_RESULT + 1]
        if r then screen_set(slot, r.result_id, r.result_aux or 0, math.min(r.count, 64))
        else screen_set(slot, 0, 0, 0) end
      end
    end

    local function restore_inventory(p, slot, before)
      local rc
      if before and before.item_id and before.item_id ~= 0 and before.count and before.count > 0 then
        rc = api.player.set_slot(p, slot, before.item_id, before.count, before.aux or 0)
      else
        rc = api.player.clear_slot(p, slot)
      end
      local back, status = api.player.get_slot(p, slot)
      local matched = back and status == 0 and ((before.item_id == 0 and back.item_id == 0) or
        (back.item_id == before.item_id and back.count == before.count and (back.aux or 0) == (before.aux or 0)))
      return rc == 0 and matched
    end

    local function transfer_input(p, slot, button)
      if input() then return false end
      local before, status = api.player.get_slot(p, slot)
      if not before or status ~= 0 or before.item_id == 0 or before.count <= 0 then chosen = nil; return false end
      if chosen and (before.item_id ~= chosen.item or (before.aux or 0) ~= chosen.aux) then chosen = nil; return false end
      if before.has_tag then
        if api.send_chat then api.send_chat(p, "Tagged items cannot go into this stonecutter.") end
        chosen = nil
        return false
      end
      local take = button == 1 and 1 or math.min(before.count, before.max_stack and before.max_stack > 0 and before.max_stack or 64)
      if not screen_set(INPUT, before.item_id, before.aux or 0, take) then return false end
      local write_status
      if before.count == take then write_status = api.player.clear_slot(p, slot)
      else write_status = api.player.set_slot(p, slot, before.item_id, before.count - take, before.aux or 0) end
      local after, read_status = api.player.get_slot(p, slot)
      local expected_count = before.count - take
      local moved = after and read_status == 0 and (expected_count == 0 and after.item_id == 0 or
        (after.item_id == before.item_id and after.count == expected_count and (after.aux or 0) == (before.aux or 0)))
      if not (write_status == 0 and moved) then
        local restored = restore_inventory(p, slot, before)
        if restored then
          local cleared = screen_set(INPUT, 0, 0, 0)
          if not cleared then
            -- The screen still holds the item. Reapply the inventory debit if its rollback succeeded.
            if before.count == take then api.player.clear_slot(p, slot)
            else api.player.set_slot(p, slot, before.item_id, before.count - take, before.aux or 0) end
            local retry, retry_status = api.player.get_slot(p, slot)
            local retry_ok = retry and retry_status == 0 and (expected_count == 0 and retry.item_id == 0 or
              (retry.item_id == before.item_id and retry.count == expected_count and (retry.aux or 0) == (before.aux or 0)))
            if not retry_ok and api.log then api.log("backport: stonecutter input transfer rollback uncertain for slot " .. tostring(slot)) end
          end
        elseif api.log then
          api.log("backport: stonecutter input transfer rollback uncertain for slot " .. tostring(slot))
        end
        return false
      end
      chosen = nil
      refresh()
      return true
    end

    local function return_input_to_cursor(p)
      local st = input()
      if not st then return false end
      local held, status = api.player.get_cursor(p)
      if not held or status ~= 0 or held.item_id ~= 0 or (held.count or 0) > 0 then return false end
      if not screen_set(INPUT, 0, 0, 0) then return false end
      local ok, set_status = api.player.set_cursor(p, st.item, st.count, st.aux or 0)
      local held_after, read_status = api.player.get_cursor(p)
      local moved = held_after and read_status == 0 and held_after.item_id == st.item and held_after.count == st.count and
        (held_after.aux or 0) == (st.aux or 0)
      if not (rc_ok(ok, set_status) and moved) then
        if moved then refresh(); return true end -- the setter reported late failure after the cursor took ownership
        if not screen_set(INPUT, st.item, st.aux or 0, st.count) and api.log then api.log("backport: stonecutter input cursor rollback failed") end
        return false
      end
      refresh()
      return true
    end

    local id, status = api.screen.open{
      player = player, title = "Stonecutter", slots = 27, stock_clicks = true, return_items = true,
      preview_slots = PREVIEW_SLOTS,
      on_click = function(c)
        if c.player ~= player then return true end
        if c.click_type ~= api.screen.CLICK_PICKUP and c.click_type ~= api.screen.CLICK_QUICK_MOVE then return true end
        if c.area == api.screen.AREA_INVENTORY then
          if (c.carried_count or 0) > 0 then return false end -- stock movement returns a cursor-held recipe output to inventory
          local st, rc = api.player.get_slot(c.player, c.index)
          if st and rc == 0 and st.item_id ~= 0 and st.count > 0 then chosen = {slot = c.index, item = st.item_id, aux = st.aux or 0} end
          return true
        end
        if c.area ~= api.screen.AREA_SCREEN then return true end
        if c.index == INPUT then
          if chosen then transfer_input(c.player, chosen.slot, c.button)
          else return_input_to_cursor(c.player) end
          return true
        end
        if c.index == PREV then page = math.max(0, page - 1); refresh(); return true end
        if c.index == NEXT then
          local pages = math.max(1, math.ceil(#recipes / PAGE_SIZE))
          page = math.min(pages - 1, page + 1); refresh(); return true
        end
        if c.index >= FIRST_RESULT and c.index <= LAST_RESULT then
          if c.click_type ~= api.screen.CLICK_PICKUP then return true end
          local row_index = page * PAGE_SIZE + c.index - FIRST_RESULT + 1
          local r = recipes[row_index]
          if r then
            -- The catalogue may have changed while the window was open. Do not take a changed
            -- recipe from an old preview: refresh it and require another click to confirm.
            local shown = r
            load_recipes()
            local current = recipes[row_index]
            local same = current and current.key == shown.key and current.result_id == shown.result_id and
              (current.result_aux or 0) == (shown.result_aux or 0) and current.count == shown.count and
              current.input_id == shown.input_id and current.input_aux == shown.input_aux
            if not same then refresh(); return true end
            local held, rc = api.player.get_cursor(c.player)
            if not held or rc ~= 0 or held.item_id ~= 0 or (held.count or 0) > 0 then
              if api.send_chat then api.send_chat(c.player, "Move the item on your cursor before using the stonecutter.") end
              return true
            end
            local ok, take_status = api.stonecutting_take(c.screen, INPUT, current.key)
            if not rc_ok(ok, take_status) then
              if api.log then api.log("backport: stonecutter take refused (status " .. tostring(take_status) .. ")") end
              refresh()
              return true
            end
            refresh()
          end
          return true
        end
        return true
      end,
      on_close = function(c)
        -- RETURN_ITEMS refunds the input after this callback; clear result icons and controls so they are never refunded as real items.
        if not c or c.reason ~= 2 then
          for slot = PREV, LAST_RESULT do api.screen.set(c and c.screen or win, slot, 0, 0, 0) end
        end
        chosen = nil
      end,
    }
    if not id then
      if api.log then api.log("backport: Stonecutter window refused (status " .. tostring(status) .. ")") end
      return true -- the attempted menu must not fall through into the stock empty/non-custom menu
    end
    win = id
    refresh()
    return true
  end

  ctx.on("BlockUse", function(e)
    if e.player and block_matches(e.block) then return open(e) end
  end)
end

return M
