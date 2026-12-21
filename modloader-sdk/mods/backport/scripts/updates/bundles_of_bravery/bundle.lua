-- Java 1.21.2 bundles (BundleItem / BundleContents, read from the 26.3 jar): the plain bundle (string over leather) and the 16 dyed ones (a bundle plus a dye, any
-- bundle to any other colour, the contents carried over: Java's transmute recipe). A bundle holds mixed stacks up to a weight of 1: an item weighs 1 / its max stack
-- (64 -> 1/64, 16 -> 1/16, tools and anything unstackable 1), a bundle inside a bundle 1/16 plus what it holds; one inserted count never exceeds the room left
-- (floor((1 - weight) / item weight)); a stack that matches (same item, damage and NBT) merges into the existing one and moves to the front; the item that comes out
-- is the first one, all of its stack. Clicks (Java's overrideStackedOnOther / overrideOtherStackedOnMe, PICKUP only):
--   a bundle on the cursor: left click on an item slot moves that stack in (as much as fits); right click on an empty slot puts the first stack out into it;
--   a bundle in a slot: left click with items on the cursor moves them in; right click with an empty cursor takes the first stack onto the cursor.
-- Contents are the item's own NBT (`Bundle:"<text>"`, length-prefixed entries: id, damage, count, max stack, inner weight, the stack's tag as SNBT), so they save, move
-- through chests and survive being carried; the tooltip is `display:{Lore:["Fullness: n/64"]}` kept in step with the contents.
-- Needs lce.player.get_cursor / set_cursor (API 1.32, lce:player_inventory 1.6) and an InventoryClick for the window. Slots outside the player's own inventory (a chest's)
-- are not reachable (their stacks cannot be rewritten), there the stock click runs. Right click in the world drops everything at once (Java drops one stack per 10 ticks
-- while the use key is held and the selected one first) and plays no sound. Not done: the selection of one stack by hovering, the contents grid in the tooltip (item
-- names are not readable here, so the tooltip is the weight only), the fullness bar on the item, bundle sounds.
local A = require("lib.art")
local c = A.c
local PLAIN = "backport:bundle"
local COLORS = {"black", "red", "green", "brown", "blue", "purple", "cyan", "light_gray", "gray", "pink", "lime", "yellow", "light_blue", "magenta", "orange", "white"}
local RGB = {0x1d1d21, 0xb02e26, 0x5e7c16, 0x835432, 0x3c44aa, 0x8932b8, 0x169c9c, 0x9d9d97, 0x474f52, 0xf38baa, 0x80c71f, 0xfed83d, 0x3ab3da, 0xc74ebd, 0xf9801d, 0xf9fffe}
local BROWN = 0x9a6a3c   -- Java's plain bundle is leather brown
local KEYS = {PLAIN}
for _, name in ipairs(COLORS) do KEYS[#KEYS + 1] = "backport:" .. name .. "_bundle" end

local function shade(rgb, f)   -- f < 1 darker, > 1 lighter (toward white)
  local r, g, b = (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255
  if f <= 1 then r, g, b = r * f, g * f, b * f else local t = f - 1; r, g, b = r + (255 - r) * t, g + (255 - g) * t, b + (255 - b) * t end
  return (math.floor(math.min(255, r)) << 16) | (math.floor(math.min(255, g)) << 8) | math.floor(math.min(255, b))
end
local ROWS = {
  "................", "................", "......oSSo......", ".....oSooSo.....", ".....oSSSSo.....", "....ohllllmo....",
  "...ohllllllmo...", "..ohlllmmmmmdo..", "..ohllmmmmmmdo..", "..ohlmmmmmmmdo..", "..ohmmmmmmmddo..", "..ohmmmmmmmddo..",
  "..odmmmmmmmddo..", "...oddmmmmddo...", "....oooooooo....", "................",
}
local function art_for(rgb)
  return A.paint(ROWS, {o = c(shade(rgb, 0.35)), d = c(shade(rgb, 0.7)), m = c(rgb), l = c(shade(rgb, 1.25)), h = c(shade(rgb, 1.5)), S = c(0xd8c7a0)})
end
local textures, items, recipes = {}, {}, {}
for i, key in ipairs(KEYS) do
  local rgb = i == 1 and BROWN or RGB[i - 1]
  textures[#textures + 1] = {key = key, atlas = "items", art = art_for(rgb)}
  items[#items + 1] = {key = key, name = i == 1 and "Bundle" or (COLORS[i - 1]:gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end) .. " Bundle"),
                       texture = key, max_stack = 1, creative_tab = "minecraft:tools", craft_hook = true}
end
recipes[1] = {key = PLAIN, result = PLAIN, count = 1, width = 1, height = 2, cells = {"minecraft:string", "minecraft:leather"}}
-- 1.8 dye numbering: aux 0 ink sac ... 15 bone meal = the order of COLORS
for ci, name in ipairs(COLORS) do
  local target = "backport:" .. name .. "_bundle"
  for si, src in ipairs(KEYS) do
    if src ~= target then
      recipes[#recipes + 1] = {key = "backport:bundle_dye_" .. name .. "_from_" .. si, result = target, count = 1, shapeless = true, cells = {src, {item = "minecraft:dye", aux = ci - 1}}}
    end
  end
end

local def = {
  id = "bundle", update = "bundles_of_bravery", java = "1.21.2", title = "Bundles", default = true,
  textures = textures, items = items, recipes = recipes,
}

---------------------------------------------------------------- weight arithmetic (exact fractions, as commons-lang3 Fraction)
local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end
local function frac(n, d) local g = gcd(math.abs(n), d); if g == 0 then g = 1 end return {n // g, d // g} end
local function fadd(a, b) return frac(a[1] * b[2] + b[1] * a[2], a[2] * b[2]) end
local function fsub(a, b) return frac(a[1] * b[2] - b[1] * a[2], a[2] * b[2]) end
local function fmul(a, k) return frac(a[1] * k, a[2]) end
local ZERO, ONE, BUNDLE_IN_BUNDLE = {0, 1}, {1, 1}, {1, 16}
def.ZERO, def.ONE = ZERO, ONE

-- weight of one item of an entry / stack: 1/max stack, a bundle 1/16 + its contents
local function item_weight(e)
  if e.inner then return fadd(BUNDLE_IN_BUNDLE, e.inner) end
  local m = e.max
  if not m or m < 1 then m = 1 end
  return frac(1, m)
end
def.item_weight = item_weight
function def.total(entries)
  local w = ZERO
  for _, e in ipairs(entries) do w = fadd(w, fmul(item_weight(e), e.count)) end
  return w
end
-- floor((1 - weight) / item weight)
local function max_to_add(entries, iw)
  local room = fsub(ONE, def.total(entries))
  if room[1] <= 0 then return 0 end
  return (room[1] * iw[2]) // (room[2] * iw[1])
end
local function same(a, b) return a.id == b.id and a.aux == b.aux and (a.tag or "") == (b.tag or "") end
-- BundleContents.Mutable.tryInsert: returns the count inserted (the entries list is changed in place). `stack` = {id, aux, count, max, tag, inner}
function def.try_insert(entries, stack)
  if stack.count <= 0 then return 0 end
  local n = math.min(stack.count, max_to_add(entries, item_weight(stack)))
  if n <= 0 then return 0 end
  local merged = n
  for i, e in ipairs(entries) do
    if same(e, stack) then merged = merged + e.count; table.remove(entries, i); break end
  end
  table.insert(entries, 1, {id = stack.id, aux = stack.aux, count = merged, max = stack.max, tag = stack.tag, inner = stack.inner})
  return n
end
-- removeOne: the first stack, whole
function def.remove_one(entries)
  if #entries == 0 then return nil end
  return table.remove(entries, 1)
end
function def.can_hold(id) for _, k in ipairs(def.ids or {}) do if k == id then return true end end return true end
-- 0..64 fullness units for the tooltip (Java's bar uses the same fraction)
function def.fullness(entries)
  local w = def.total(entries)
  return (w[1] * 64) // w[2]
end

---------------------------------------------------------------- encoding in the item's NBT: Bundle:"<id>,<aux>,<count>,<max>,<iwn>/<iwd>,<taglen>:<tag>;..."
function def.encode(entries)
  local out = {}
  for _, e in ipairs(entries) do
    local tag = e.tag or ""
    local iw = e.inner and (e.inner[1] .. "/" .. e.inner[2]) or "-"
    out[#out + 1] = string.format("%d,%d,%d,%d,%s,%d:%s;", e.id, e.aux, e.count, e.max or 1, iw, #tag, tag)
  end
  return table.concat(out)
end
function def.decode(text)
  local entries, i = {}, 1
  if type(text) ~= "string" then return entries end
  while i <= #text do
    local id, aux, count, max, iw, len, p = text:match("^(%d+),(%-?%d+),(%d+),(%d+),([%d/%-]+),(%d+):()", i)
    if not id then break end
    len = tonumber(len)
    local tag = len > 0 and text:sub(p, p + len - 1) or nil
    local inner
    local n, d = iw:match("^(%d+)/(%d+)$")
    if n then inner = {tonumber(n), tonumber(d)} end
    entries[#entries + 1] = {id = tonumber(id), aux = tonumber(aux), count = tonumber(count), max = tonumber(max), tag = tag, inner = inner}
    i = p + len + 1   -- skip ';'
  end
  return entries
end
local function snbt_string(s) return '"' .. s:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"' end
def.snbt_string = snbt_string
function def.lore(entries)
  local n = 0
  for _, e in ipairs(entries) do n = n + e.count end
  return "{display:{Lore:[" .. snbt_string("Fullness: " .. def.fullness(entries) .. "/64") .. "," .. snbt_string(n .. (n == 1 and " item" or " items")) .. "]}}"
end

---------------------------------------------------------------- behaviour
function def.behaviour(ctx)
  local ids, idset = {}, {}
  local function resolve()
    if #ids > 0 then return true end
    for _, k in ipairs(KEYS) do
      local id = lce.resolve_item(k)
      if not id or id <= 0 then ids = {}; idset = {}; return false end
      ids[#ids + 1] = id; idset[id] = true
    end
    return true
  end
  local function nbt_str(target, path)
    local ok, v = pcall(lce.nbt.value, target, path)
    return ok and type(v) == "string" and v or nil
  end
  -- the contents of the bundle at target (an lce.nbt item target)
  local function contents(target) return def.decode(nbt_str(target, "Bundle")) end
  -- an entry for a stack at target (info = get_slot / get_cursor): its tag text and, for a bundle, its inner weight
  local function entry_of(target, info)
    local e = {id = info.item_id, aux = info.aux or 0, count = info.count, max = info.max_stack}
    if (info.max_damage or 0) > 0 then e.max = 1 end   -- tools weigh a full stack: stackable only to 1
    if info.has_tag then
      local ok, tag = pcall(lce.nbt.get, target, "")
      if ok and type(tag) == "string" and tag ~= "{}" then e.tag = tag end
    end
    if idset[e.id] then e.inner = def.total(contents(target)) end
    return e
  end
  local function write(target, entries)
    local text = def.encode(entries)
    local snbt = "{Bundle:" .. snbt_string(text) .. "}"
    if lce.nbt.merge(target, snbt) ~= 0 then return false end
    local lore = def.lore(entries)
    lce.nbt.merge(target, lore)
    return true
  end
  -- rebuild the stack an entry describes into the cursor / a slot, with its tag
  local function put_cursor(p, e, count)
    local ok = lce.player.set_cursor(p, e.id, count or e.count, e.aux)
    if ok and e.tag then pcall(lce.nbt.merge, {player = p, slot = lce.player.SLOT.CURSOR}, e.tag) end
    return ok
  end
  local function put_slot(p, slot, e, count)
    local st = lce.player.set_slot(p, slot, e.id, count or e.count, e.aux)
    if st == 0 and e.tag then pcall(lce.nbt.merge, {player = p, slot = slot}, e.tag) end
    return st == 0
  end
  -- the player's inventory slot the click addressed, or nil: has_container = 0, a slot of the player's own inventory (the crafting grid and armour of the inventory
  -- screen are other containers), verified against the real stack
  local function inv_slot(p, e)
    if e.has_container ~= 0 and e.has_container ~= false and e.has_container ~= nil then return nil end
    local s = e.container_slot
    if type(s) ~= "number" or s < 0 or s > 35 then return nil end
    if e.menu == "inventory" and e.slot < 9 then return nil end
    if e.menu == "crafting" and e.slot < 10 then return nil end
    local st = lce.player.get_slot(p, s)
    if not st then return nil end
    if (st.item_id or 0) ~= (e.item or 0) or (st.count or 0) ~= (e.count or 0) then return nil end
    return s
  end
  ctx.on("InventoryClick", function(e)
    if not ctx.live() or e.click_type ~= 0 or (e.button ~= 0 and e.button ~= 1) or not resolve() then return end
    if not lce.player.set_cursor then return end
    local p = e.player
    local primary = e.button == 0
    local carried_bundle = idset[e.carried or 0] and (e.carried_count or 0) > 0
    local slot_bundle = idset[e.item or 0] and (e.count or 0) > 0
    local CUR = {player = p, slot = lce.player.SLOT.CURSOR}
    local islot = inv_slot(p, e)
    -- Java: carried.overrideStackedOnOther(slot) first
    if carried_bundle and islot then
      local entries = contents(CUR)
      local target = {player = p, slot = islot}
      if primary and (e.item or 0) ~= 0 then   -- tryTransfer: the slot's stack moves in as far as it fits
        local info = lce.player.get_slot(p, islot)
        if info then
          local ent = entry_of(target, info)
          local n = def.try_insert(entries, {id = ent.id, aux = ent.aux, count = math.min(ent.count, info.count), max = ent.max, tag = ent.tag, inner = ent.inner})
          if n > 0 then
            if n >= info.count then lce.player.clear_slot(p, islot) else put_slot(p, islot, ent, info.count - n) end
          end
          write(CUR, entries)
        end
        return true
      elseif not primary and (e.item or 0) == 0 then   -- removeOne into the empty slot
        local out = def.remove_one(entries)
        if out then
          if not put_slot(p, islot, out, out.count) then table.insert(entries, 1, out) end   -- refused: it stays in the bundle
          write(CUR, entries)
        end
        return true
      end
    end
    -- Java: slotItem.overrideOtherStackedOnMe(carried, ...)
    if slot_bundle and islot then
      local target = {player = p, slot = islot}
      local entries = contents(target)
      if primary and (e.carried or 0) ~= 0 then   -- items on the cursor go in
        local info = lce.player.get_cursor(p)
        if info and info.item_id ~= 0 then
          local ent = entry_of(CUR, info)
          local n = def.try_insert(entries, ent)
          if n > 0 then
            if n >= info.count then lce.player.set_cursor(p, nil) else put_cursor(p, ent, info.count - n) end
            write(target, entries)
          end
        end
        return true
      elseif not primary and (e.carried or 0) == 0 then   -- the first stack comes out onto the cursor
        local out = def.remove_one(entries)
        if out then
          if put_cursor(p, out) then write(target, entries) end
        end
        return true
      end
    end
  end)
  -- right click in the world: everything drops (Java: one stack per 10 ticks while held)
  ctx.on("ItemUse", function(e)
    if not ctx.live() or not resolve() or not idset[e.item_id or 0] then return end
    local ps = lce.player.state(e.player)
    if not ps then return end
    local target = {player = e.player, slot = ps.selected_slot}
    local entries = contents(target)
    if #entries == 0 then return end
    for _, ent in ipairs(entries) do
      local left = ent.count
      while left > 0 do
        local n = math.min(left, math.max(1, ent.max or 1))
        lce.player.give(e.player, "#" .. ent.id, n, ent.aux)
        left = left - n
      end
    end
    write(target, {})
  end)
  -- a dyed bundle keeps what the source held (Java's transmute recipe copies the components)
  ctx.on("CraftAssemble", function(e)
    if not resolve() or type(e.recipe) ~= "string" or not e.recipe:find("^backport:bundle_dye_") then return end
    for i, cell in ipairs(e.grid or {}) do
      if idset[cell.item or 0] then
        local ok, tag = pcall(lce.nbt.get, {slot = lce.player.SLOT.CRAFT_GRID + (i - 1)}, "")
        if ok and type(tag) == "string" and tag ~= "{}" then pcall(lce.nbt.merge, {slot = lce.player.SLOT.CRAFT_RESULT}, tag) end
        return
      end
    end
  end)
end
return def
