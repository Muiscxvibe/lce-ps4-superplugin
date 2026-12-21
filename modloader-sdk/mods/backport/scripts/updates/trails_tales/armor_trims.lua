-- Java 1.20: smithing templates and armour trims. 1.95 has a smithing table block without a screen, and no way to draw a trim on stock armour; both come from the engine side:
--  * the worn-armour layer (models195 lm195_trim_layer_render, HumanoidArmorLayer::render) draws the pattern picture over any piece whose stack carries the int tag "LceTrim"
--    (pattern * 16 + material + 1), tinted by the material's colour (Java's trim_material colours; the pictures are grey patterns, own stand-ins in public builds);
--  * the smithing: with a trim template in the hand, right click a smithing table. The armour piece is the item in the hotbar slot right of the template, the trim material the slot
--    after that (a Java smithing table has three slots; a hotbar row is the same three things in a row). One template and one material are used; the piece keeps everything else it has.
--    Applying the same trim again does nothing, a different one replaces it (Java: SmithingTrimRecipe).
--  * duplication is Java's recipe: 7 diamonds, the template and its stone (cobblestone, sandstone, ...) give two templates.
-- The templates are creative-menu items and copyable; Java finds them in structure chests and by archaeology, which 1.95 does not generate. Trims show on players only (the layer of mobs that
-- wear armour is a different one), and a console that plays on someone else's server sees them only if the stack's tag reaches it.
local items = require("art.items")
local A = require("lib.art")
local c = A.c
local PATTERNS = {   -- name, duplication stone, emblem colour
  {"sentry", "minecraft:cobblestone", 0x9aa0a8}, {"dune", "minecraft:sandstone", 0xe3d29a}, {"coast", "minecraft:cobblestone", 0x4f9fcf}, {"wild", "minecraft:mossy_cobblestone", 0x4f8a3c},
  {"ward", "backport:cobbled_deepslate", 0x3b5a8a}, {"eye", "minecraft:end_stone", 0x6f3fa8}, {"vex", "minecraft:cobblestone", 0xdfe8f2}, {"tide", "minecraft:prismarine", 0x2f9d8f},
  {"snout", "backport:blackstone", 0x3a3a44}, {"rib", "minecraft:netherrack", 0xc03a30}, {"spire", "minecraft:purpur_block", 0xa57fc0}, {"wayfinder", "minecraft:hardened_clay", 0xc97b4a},
  {"shaper", "minecraft:hardened_clay", 0xd9a441}, {"silence", "backport:cobbled_deepslate", 0x1f2a44}, {"raiser", "minecraft:hardened_clay", 0xb04a3a}, {"host", "minecraft:hardened_clay", 0x9a5a7a},
  {"flow", "backport:breeze_rod", 0x9fd6e8}, {"bolt", "backport:copper", 0xd88a5a},
}
local MATERIALS = {   -- tag order = the engine's colour table: quartz, iron, netherite, redstone, copper, gold, emerald, diamond, lapis, amethyst, resin
  {"quartz", "minecraft:quartz", 0}, {"iron", "minecraft:iron_ingot", 0}, {"netherite", "backport:netherite_ingot", 0}, {"redstone", "minecraft:redstone", 0},
  {"copper", "backport:copper_ingot", 0}, {"gold", "minecraft:gold_ingot", 0}, {"emerald", "minecraft:emerald", 0}, {"diamond", "minecraft:diamond", 0},
  {"lapis", "minecraft:dye", 4}, {"amethyst", "backport:amethyst_shard", 0}, {"resin", "backport:resin_brick", 0},
}
local SETS = {"leather", "chainmail", "iron", "golden", "diamond"}
local PIECES = {"helmet", "chestplate", "leggings", "boots"}
local def = {id = "armor_trims", update = "trails_tales", java = "1.20", title = "Armor trims", default = true, needs = {"copper", "amethyst"},
             textures = {}, items = {}, recipes = {}}
def.PATTERNS, def.MATERIALS = PATTERNS, MATERIALS
function def.template_key(p) return "backport:" .. p[1] .. "_armor_trim_smithing_template" end
for _, p in ipairs(PATTERNS) do
  local k = def.template_key(p)
  local pal = {o = c(0x3a2a22), l = c(0x8a7c68), h = c(0xb8a98c), m = c(0x6d6556), d = c(0x5a4e40), e = c(p[3])}
  def.textures[#def.textures + 1] = {key = k, atlas = "items", art = A.paint(items.smithing_template.rows, pal)}
  def.items[#def.items + 1] = {key = k, name = p[1]:sub(1, 1):upper() .. p[1]:sub(2) .. " Armor Trim", texture = k, creative_tab = "minecraft:materials"}
  local D, S, T = {item = "minecraft:diamond", aux = 0}, p[2], k
  def.recipes[#def.recipes + 1] = {key = k .. "_dup", result = k, count = 2, width = 3, height = 3, cells = {D, T, D, D, S, D, D, D, D}}
end
-- pure: the tag value of a pattern and material (1-based indices)
function def.encode(pattern, material) return (pattern - 1) * 16 + (material - 1) + 1 end
function def.decode(tag)
  if type(tag) ~= "number" or tag < 1 then return nil end
  local v = tag - 1
  local p, m = v // 16 + 1, v % 16 + 1
  if p > #PATTERNS or m > #MATERIALS then return nil end
  return p, m
end
function def.trim_snbt(tag)
  local p, m = def.decode(tag)
  return ("{LceTrim:%d,display:{Lore:[\"%s Armor Trim\",\"%s Material\"]}}"):format(tag, def.title_case(PATTERNS[p][1]), def.title_case(MATERIALS[m][1]))
end
function def.title_case(s) return (s:gsub("^%l", string.upper)) end
-- pure: what to do given the three hotbar items: pattern index of the template, whether the base is trimmable, the material index; nil + reason otherwise
function def.plan(template_pattern, base_ok, material, current_tag)
  if not template_pattern then return nil, "template" end
  if not base_ok then return nil, "armor" end
  if not material then return nil, "material" end
  local tag = def.encode(template_pattern, material)
  if tag == current_tag then return nil, "same" end
  return tag
end

function def.behaviour(ctx)
  local ids
  local function init()
    if ids then return end
    ids = {template = {}, armor = {}, material = {}, table_id = lce.resolve_block and lce.resolve_block("minecraft:smithing_table")}
    for i, p in ipairs(PATTERNS) do local id = lce.resolve_item(def.template_key(p)); if id and id > 0 then ids.template[id] = i end end
    for _, s in ipairs(SETS) do for _, pc in ipairs(PIECES) do
      local id = lce.resolve_item("minecraft:" .. s .. "_" .. pc); if id and id > 0 then ids.armor[id] = true end
    end end
    for _, s in ipairs({"netherite", "copper"}) do for _, pc in ipairs(PIECES) do
      local id = lce.resolve_item("backport:" .. s .. "_" .. pc); if id and id > 0 then ids.armor[id] = true end
    end end
    for i, m in ipairs(MATERIALS) do
      local id = lce.resolve_item(m[2])
      if id and id > 0 then ids.material[#ids.material + 1] = {id = id, aux = m[3], index = i} end
    end
  end
  local function material_of(stack)
    for _, m in ipairs(ids.material) do
      if stack.item_id == m.id and (m.aux == 0 or (stack.aux or 0) == m.aux) then return m.index end
    end
  end
  local function say(p, text) if lce.send_chat then lce.send_chat(p, text) end end
  -- Java's smithing table window: template, armor piece and material go into three slots, the result shows in the fourth and is taken like any crafting result.
  -- lce:screens windows have 1 to 9 (dispenser) or 10 to 27 slots; the 3x3 window's cells 4..8 are locked. The three input slots use the stock item movement.
  local function open_screen(e, pattern_hint)
    local screen_major, screen_minor
    if lce.extension_version then screen_major, screen_minor = lce.extension_version("lce:screens", 1, 1) end
    -- Screen 1.1 permits the owning close callback to clear display-only results
    -- before RETURN_ITEMS runs. Earlier versions can refund the preview as a free item.
    if screen_major ~= 1 or not screen_minor or screen_minor < 1 then return false end
    if not (lce.screen and lce.screen.open and lce.nbt and lce.player and lce.player.get_cursor and lce.player.set_cursor) then return false end
    local sid, preview_sig
    local function rc_ok(rc) return rc == nil or rc == 0 or rc == true end
    local function screen_slot(n)
      local st, rc = lce.screen.get(sid, n)
      if not st or not rc_ok(rc) then return nil end
      return st
    end
    local function same_stack(a, b)
      local ai, ac = a and a.item or 0, a and a.count or 0
      local bi, bc = b and b.item or 0, b and b.count or 0
      return ai == bi and ac == bc and (ac == 0 or (a.aux or 0) == (b.aux or 0))
    end
    local function set_screen_slot(n, st)
      local count = st and st.count or 0
      local rc = lce.screen.set(sid, n, count > 0 and st.item or 0, count > 0 and (st.aux or 0) or 0, count)
      return rc_ok(rc) and same_stack(screen_slot(n), count > 0 and st or nil)
    end
    local function read_slot_tag(n)
      local ok, tag, rc = pcall(lce.nbt.get, {screen = sid, slot = n})
      if not ok or not rc_ok(rc) or (tag ~= nil and type(tag) ~= "string") then return nil, false end
      if tag == nil or tag == "" or tag == "{}" then return "", true end
      return tag, true
    end
    local function write_input_slot(n, st, tag)
      if not set_screen_slot(n, st) then return false end
      if st and st.count > 0 and tag ~= "" then
        local ok, rc = pcall(lce.nbt.merge, {screen = sid, slot = n}, tag)
        if not ok or not rc_ok(rc) then return false end
        local written, readable = read_slot_tag(n)
        if not readable or written == "" then return false end
      end
      return true
    end
    local function result_of()
      local t, b, m = screen_slot(0), screen_slot(1), screen_slot(2)
      if not (t and t.item and t.item > 0 and t.count and t.count > 0 and b and b.item and b.item > 0 and b.count and b.count > 0 and
          m and m.item and m.item > 0 and m.count and m.count > 0) then return nil end
      local pattern = ids.template[t.item]
      local mat = material_of({item_id = m.item, aux = m.aux})
      if not pattern or not ids.armor[b.item] or not mat then return nil end
      local ok, cur, cur_status = pcall(lce.nbt.value, {screen = sid, slot = 1}, "tag/LceTrim")
      if not ok or not rc_ok(cur_status) then return nil end
      local tag = def.plan(pattern, true, mat, type(cur) == "number" and cur or nil)
      if not tag then return nil end
      local template_tag, template_ok = read_slot_tag(0)
      local own, own_ok = read_slot_tag(1)
      local material_tag, material_ok = read_slot_tag(2)
      if not (template_ok and own_ok and material_ok) then return nil end
      local signature = table.concat({t.item, t.aux or 0, t.count, b.item, b.aux or 0, b.count,
        m.item, m.aux or 0, m.count, tag, template_tag, own, material_tag}, "\0")
      return {tag = tag, pattern = pattern, mat = mat, template = t, base = b, material = m,
        input_tags = {template_tag, own, material_tag}, base_tag = own, signature = signature}
    end
    local function refresh()
      -- Stock movement schedules a refresh for the next tick. Closing the screen
      -- first invalidates its handle; a queued callback must not touch that window.
      if not sid then return end
      preview_sig = nil
      local r = result_of()
      if not r then lce.screen.set(sid, 3, 0, 0, 0); return end
      local rc = lce.screen.set(sid, 3, r.base.item, r.base.aux or 0, 1)   -- wear carries over in aux
      if not rc_ok(rc) then lce.screen.set(sid, 3, 0, 0, 0); return end
      if r.base_tag ~= "" then
        local ok, merge_rc = pcall(lce.nbt.merge, {screen = sid, slot = 3}, r.base_tag)
        if not ok or not rc_ok(merge_rc) then lce.screen.set(sid, 3, 0, 0, 0); return end
      end
      local ok, merge_rc = pcall(lce.nbt.merge, {screen = sid, slot = 3}, def.trim_snbt(r.tag))
      if not ok or not rc_ok(merge_rc) then lce.screen.set(sid, 3, 0, 0, 0); return end
      preview_sig = r.signature
    end
    sid = lce.screen.open{player = e.player, title = "Upgrade Gear", slots = 4, stock_clicks = true, return_items = true, preview_slots = {3},
      on_click = function(c)
        if c.area == 0 and c.index == 3 then   -- taking the result: the mod does the craft (Java SmithingTrimRecipe: the base gets the trim, one template and one material are used)
          local r = result_of()
          if not r then return true end
          if not preview_sig or r.signature ~= preview_sig then refresh(); return true end
          local carried, cursor_rc = lce.player.get_cursor(c.player)
          if not carried or not rc_ok(cursor_rc) or carried.item_id ~= 0 or (carried.count or 0) > 0 or carried.has_tag then return true end
          local before = {r.template, r.base, r.material}
          local function restore_inputs()
            local restored = true
            for i, input_slot in ipairs({0, 1, 2}) do
              if not write_input_slot(input_slot, before[i], r.input_tags[i]) then restored = false end
            end
            return restored
          end
          for i, input_slot in ipairs({0, 1, 2}) do
            local old = before[i]
            local next_stack = old.count > 1 and {item = old.item, aux = old.aux or 0, count = old.count - 1} or nil
            if not write_input_slot(input_slot, next_stack, r.input_tags[i]) then
              if not restore_inputs() and lce.log then lce.log("backport: smithing input rollback failed") end
              refresh(); return true
            end
          end
          local cursor_slot = lce.player.SLOT and lce.player.SLOT.CURSOR or 0x7020
          local cursor_ok, cursor_status = lce.player.set_cursor(c.player, r.base.item, 1, r.base.aux or 0)
          local function cursor_is_output()
            local now, rc = lce.player.get_cursor(c.player)
            return now and rc_ok(rc) and now.item_id == r.base.item and now.count == 1 and (now.aux or 0) == (r.base.aux or 0)
          end
          local function clear_cursor()
            lce.player.set_cursor(c.player, nil, 0, 0)
            local now, rc = lce.player.get_cursor(c.player)
            return now and rc_ok(rc) and now.item_id == 0 and (now.count or 0) == 0
          end
          local delivered = cursor_is_output()
          if not delivered then
            if clear_cursor() then
              if not restore_inputs() and lce.log then lce.log("backport: smithing input rollback failed") end
            elseif lce.log then lce.log("backport: smithing output write uncertain; inputs remain consumed") end
            refresh(); return true
          end
          local tag_ok = cursor_ok == true and rc_ok(cursor_status)
          if tag_ok and r.base_tag ~= "" then
            local ok, rc = pcall(lce.nbt.merge, {slot = cursor_slot}, r.base_tag)
            tag_ok = ok and rc_ok(rc)
          end
          if tag_ok then
            local ok, rc = pcall(lce.nbt.merge, {slot = cursor_slot}, def.trim_snbt(r.tag))
            tag_ok = ok and rc_ok(rc)
          end
          if not tag_ok then
            if clear_cursor() then
              if not restore_inputs() and lce.log then lce.log("backport: smithing input rollback failed") end
            elseif lce.log then lce.log("backport: smithing metadata rollback uncertain; output remains on cursor") end
            refresh(); return true
          end
          refresh()
          return true
        end
        if c.area == 0 and c.index > 3 then return true end
        lce.schedule(1, refresh)
        return false
      end,
      on_close = function(c)
        -- The preview is a display-only copy, but RETURN_ITEMS refunds every occupied slot after on_close.
        -- Screen 1.1 allows this only for a live player/mod close; LOST closes
        -- cannot access slots and have no player to receive RETURN_ITEMS.
        local close_id = c and c.screen or sid
        if c and c.reason ~= 2 then
          local rc = lce.screen.set(close_id, 3, 0, 0, 0)
          if not rc_ok(rc) and lce.log then lce.log("backport: smithing preview cleanup failed on close") end
        end
        sid = nil
      end}
    if type(sid) ~= "number" then return false end
    refresh()
    return true
  end
  def.open_screen = open_screen
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() or not e.player or not e.item_id then return end
    init()
    local pattern = ids.template[e.item_id]
    if not pattern then return end
    local v = lce.get_block(e.level, e.x, e.y, e.z)
    if not v or ids.table_id == nil or (v & 0xfff) ~= ids.table_id then return end
    if open_screen(e) then return true end
    local ps = lce.player.state(e.player)
    if not ps then return end
    local at = ps.selected_slot
    local base = at < 8 and lce.player.get_slot(e.player, at + 1)
    local mat = at < 7 and lce.player.get_slot(e.player, at + 2)
    if not base or not base.item_id or base.item_id == 0 or not mat or not mat.item_id or mat.item_id == 0 then
      say(e.player, "Smithing: hold the template, with the armor piece in the next slot and the trim material in the one after.")
      return true
    end
    local tpl = PATTERNS[pattern][1]
    local current = lce.nbt and lce.nbt.value({player = e.player, slot = at + 1}, "tag/LceTrim")
    local tag, why = def.plan(pattern, ids.armor[base.item_id] == true, material_of(mat), type(current) == "number" and current or nil)
    if not tag then
      say(e.player, why == "armor" and "Smithing: the next slot must hold an armor piece." or why == "material" and "Smithing: the slot after the armor must hold a trim material (quartz, an ingot, redstone, emerald, diamond, lapis, amethyst or resin)." or "Smithing: nothing changes.")
      return true
    end
    local _, m = def.decode(tag)
    local ok = lce.nbt.merge({player = e.player, slot = at + 1}, ("{LceTrim:%d,display:{Lore:[\"%s Armor Trim\",\"%s Material\"]}}"):format(tag, def.title_case(tpl), def.title_case(MATERIALS[m][1])))
    if ok == false or (type(ok) == "number" and ok ~= 0) then say(e.player, "Smithing: the trim could not be applied."); return true end
    if ps.gamemode ~= 1 and ps.gamemode ~= "creative" then
      lce.consume_held_item(e.player, 1)
      if (mat.count or 1) <= 1 then lce.player.clear_slot(e.player, at + 2) else lce.player.set_slot(e.player, at + 2, mat.item_id, mat.count - 1, mat.aux or 0) end
    end
    say(e.player, "Smithing: " .. def.title_case(tpl) .. " trim with " .. MATERIALS[m][1] .. " applied.")
    return true
  end)
end
return def
