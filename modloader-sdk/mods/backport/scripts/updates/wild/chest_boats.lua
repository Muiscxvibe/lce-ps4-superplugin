-- Java 1.19: boats with chests (chest boats), and boats of every stock wood (1.95 only crafts the oak one). Eleven items: a boat for spruce, birch, jungle, acacia and dark oak (5 planks in a U, Java's
-- boat recipe) and a chest boat for all six woods (a boat and a chest, shapeless; Java's chest_boat recipe). The boat itself is the stock entity: the item is a BoatItem of that wood (API 1.10).
-- A chest boat is a stock boat the mod knows: the first boat to appear next to a player who used a chest boat item is marked (entity tag "backport:cb<wood>"), gets a chest on its back (a small
-- mod entity, backport:boat_chest, riding it as its second passenger: Java's chest boat has one seat, so the chest takes the other) and a 27 slot store. Right click as usual to ride; right click while
-- sneaking opens the chest (Java: AbstractChestBoat.interact, isSecondaryUseActive). The window is the stock chest window of lce:screens; its stacks are kept as entity tags
-- ("backport:cbi<slot>=<item>,<aux>,<count>"), so they survive saving. When the boat is broken (it is gone from a loaded chunk) the contents spill and a chest drops with the stock boat item.
-- Needs engine support: EntityInteract on a stock boat (events195 OBS_BOAT, the boat's Entity::interact slot on a private vtable copy).
-- Item tags (names, enchantments) are kept: the window's stacks are read and merged through lce:nbt (LCE_NBT_SCREEN, API 1.41), saved with the boat, and a broken boat's chest block gets them back.
-- Not exact: the chest is a visible stand-in model, a boat of another wood than oak drops an oak boat when broken (the stock boat drop), and the
-- bamboo raft, cherry, mangrove and pale oak boats are not here (the stock boat entity has the six oak-family looks only).
local items = require("art.items")
local A = require("lib.art")
local c = A.c
local WOODS = {
  {id = "oak", name = "Oak", type = 0, rgb = {0x3a2a18, 0x7a5b32, 0xa07c47, 0xb8955c, 0xd0b078}},
  {id = "spruce", name = "Spruce", type = 1, rgb = {0x241a10, 0x4a3820, 0x6b4e2b, 0x82603a, 0x9a7646}},
  {id = "birch", name = "Birch", type = 2, rgb = {0x5a5030, 0x9a8c58, 0xc9b97a, 0xd8cb90, 0xe8dca8}},
  {id = "jungle", name = "Jungle", type = 3, rgb = {0x3a2414, 0x7a5236, 0xa0714f, 0xb88664, 0xcc9c7a}},
  {id = "acacia", name = "Acacia", type = 4, rgb = {0x40200e, 0x8a4624, 0xad5d32, 0xc47444, 0xd88c58}},
  {id = "dark_oak", name = "Dark Oak", type = 5, rgb = {0x1e1408, 0x3a2814, 0x4a3520, 0x5e4630, 0x745a40}},
}
local CHEST_KEY = "backport:boat_chest"
local def = {id = "chest_boats", update = "wild", java = "1.19", title = "Boats with chests", default = true, textures = {}, items = {}, recipes = {},
             entities = {{key = CHEST_KEY, name = "Boat Chest", no_name_tag = true, base_mob = "minecraft:rabbit", model = "boat_chest", category = 0, spawn_egg = false,
                          max_health_milli = 1000000, width_milli = 600, height_milli = 600}}}
def.WOODS = WOODS
def.SLOTS = 27
function def.boat_key(w) return w.id == "oak" and "minecraft:boat" or "backport:" .. w.id .. "_boat" end
function def.chest_key(w) return "backport:" .. w.id .. "_chest_boat" end
local function pal(w, chest)
  local r = w.rgb
  local p = {o = c(r[1]), d = c(r[2]), m = c(r[3]), l = c(r[4]), h = c(r[5])}
  if chest then p.k, p.c, p.e, p.g = c(0x4a3010), c(0xb8863b), c(0x8a5f24), c(0xe0d070) end
  return p
end
for _, w in ipairs(WOODS) do
  local ck = def.chest_key(w)
  def.textures[#def.textures + 1] = {key = ck, atlas = "items", art = A.paint(items.chest_boat.rows, pal(w, true))}
  def.items[#def.items + 1] = {key = ck, name = w.name .. " Boat with Chest", texture = ck, max_stack = 1, boat = w.type, creative_tab = "minecraft:tools"}
  def.recipes[#def.recipes + 1] = {key = ck, result = ck, count = 1, shapeless = true, cells = {def.boat_key(w), "minecraft:chest"}}
  if w.id ~= "oak" then
    local bk = def.boat_key(w)
    local P = {item = "minecraft:planks", aux = w.type}
    def.textures[#def.textures + 1] = {key = bk, atlas = "items", art = A.paint(items.boat.rows, pal(w, false))}
    def.items[#def.items + 1] = {key = bk, name = w.name .. " Boat", texture = bk, max_stack = 1, boat = w.type, creative_tab = "minecraft:tools"}
    def.recipes[#def.recipes + 1] = {key = bk, result = bk, count = 1, width = 3, height = 2, cells = {P, false, P, P, P, P}}
  end
end

-- pure: the saved slots of a chest boat <-> text
-- A stack is saved as "item,aux,count" and, when it carries a tag, ";" and the tag's SNBT with % escapes for the characters an entity tag cannot hold (a double quote, a backslash, %).
local function esc(t) return (t:gsub('[%%"\\]', function(c) return ("%%%02x"):format(c:byte()) end)) end
local function unesc(t) return (t:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
function def.pack_slot(item, aux, count, snbt)
  local base = ("%d,%d,%d"):format(item, aux or 0, count)
  if type(snbt) == "string" and snbt ~= "" and snbt ~= "{}" then base = base .. ";" .. esc(snbt) end
  return base
end
function def.unpack_slot(text)
  local head, rest = tostring(text or ""):match("^([^;]*);?(.*)$")
  local a, b, n = head:match("^(%d+),(%-?%d+),(%d+)$")
  if not a then return nil end
  return tonumber(a), tonumber(b), tonumber(n), rest ~= "" and unesc(rest) or nil
end
-- the Items list of a chest block entity for the saved contents, tags included (the container calls carry no tags): {Items:[{Slot:0b,id:310s,Count:7b,Damage:0s,tag:{...}}]}
function def.items_snbt(contents)
  local slots = {}
  for k in pairs(contents) do slots[#slots + 1] = tonumber(k) end
  table.sort(slots)
  local out = {}
  for _, slot in ipairs(slots) do
    local item, aux, count, tag = def.unpack_slot(contents[tostring(slot)])
    if item then out[#out + 1] = ("{Slot:%db,id:%ds,Count:%db,Damage:%ds%s}"):format(slot, item, count, aux, tag and (",tag:" .. tag) or "") end
  end
  return "{Items:[" .. table.concat(out, ",") .. "]}"
end
-- pure: which woods' chest boat item an id belongs to
function def.wood_of(item_id, ids) for i, id in pairs(ids) do if id == item_id then return WOODS[i] end end end

-- A broken chest boat leaves a chest (Java: the chest item and the contents spill): a chest BLOCK on the nearest free cell (the boat's own, then up to 3 above, then the 8 around it), filled with
-- the saved stacks, which keeps every stack with its data value (drop_item has none) and loses nothing. cells(x, y, z) -> true when that cell is air. Returns the cell or nil.
function def.spill_cell(is_air, x, y, z)
  x, y, z = math.floor(x), math.floor(y), math.floor(z)
  for dy = 0, 3 do if is_air(x, y + dy, z) then return x, y + dy, z end end
  for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}}) do
    for dy = 0, 2 do if is_air(x + d[1], y + dy, z + d[2]) then return x + d[1], y + dy, z + d[2] end end
  end
  return nil
end
function def.spill(level, x, y, z, contents)
  local cx, cy, cz = def.spill_cell(function(a, b, c2) local v = lce.get_block(level, a, b, c2); return v ~= nil and (v & 0xfff) == 0 end, x, y, z)
  if not cx then lce.drop_item(level, math.floor(x), math.floor(y), math.floor(z), "minecraft:chest", 1); return nil end
  lce.set_block(level, cx, cy, cz, "minecraft:chest", 2)
  if next(contents) ~= nil and lce.nbt and lce.nbt.merge then
    local rc = lce.nbt.merge({x = cx, y = cy, z = cz}, def.items_snbt(contents))   -- one merge: the stacks with their tags
    if rc == 0 or rc == true then return cx, cy, cz end
  end
  for slot, text in pairs(contents) do   -- without lce:nbt for blocks: the stacks without their tags
    local item, aux, count = def.unpack_slot(text)
    if item and lce.container then lce.container.set(cx, cy, cz, tonumber(slot), item, aux, count) end
  end
  return cx, cy, cz
end

function def.behaviour(ctx)
  local ED = require("lib.entity_data")
  local ids                -- chest boat item id -> wood index
  local boats = {}         -- boat handle -> {x, y, z, level}
  local pending = {}       -- player handle -> {tick, known}
  local tick = 0
  local function item_ids()
    if not ids then
      ids = {}
      for i, w in ipairs(WOODS) do ids[i] = lce.resolve_item(def.chest_key(w)) end
    end
    return ids
  end
  local function is_boat(n) return n.key == "minecraft:boat" end
  local function near_boats(x, y, z, r)
    local out = {}
    for _, n in ipairs(lce.world.nearby(x, y, z, r, 64) or {}) do if is_boat(n) then out[#out + 1] = n end end
    return out
  end
  local function has_carrier(boat)
    for _, n in ipairs(lce.world.nearby(boat.x, boat.y, boat.z, 3, 16) or {}) do if n.key == CHEST_KEY then return true end end
    return false
  end
  local function ensure_carrier(level, boat)
    if has_carrier(boat) then return end
    local st, carrier = lce.spawn_entity(level, CHEST_KEY, boat.x, boat.y + 0.3, boat.z)
    if st == 0 and carrier and lce.entity and lce.entity.mount then lce.entity.mount(carrier, boat.entity) end
  end
  local function adopt(level, boat, wood, delay)
    if wood then ED.put(boat.entity, "cb", wood.id) end
    boats[boat.entity] = {x = boat.x, y = boat.y, z = boat.z, level = level}
    if delay then   -- a loaded boat: its saved chest may still be on its way into the level
      lce.schedule(delay, function() ensure_carrier(level, boat) end)
    else ensure_carrier(level, boat) end
  end
  ctx.on("ItemUse", function(e)
    if not ctx.live() or not e.player or not lce.world or not lce.world.nearby then return end
    local table_ = item_ids()
    for i, id in ipairs(table_) do
      if id and id == e.item_id then
        local ps = lce.player.state(e.player)
        if not ps then return end
        local known = {}
        for _, b in ipairs(near_boats(ps.x, ps.y, ps.z, 16)) do known[b.entity] = true end
        pending[e.player] = {tick = tick, known = known, wood = WOODS[i], level = e.level}
        return
      end
    end
  end)
  -- a boat the game just placed for a chest boat item
  local function scan_pending()
    for p, pend in pairs(pending) do
      local ps = lce.player.state(p)
      if not ps or tick - pend.tick > 60 then pending[p] = nil
      else
        for _, b in ipairs(near_boats(ps.x, ps.y, ps.z, 12)) do
          if not pend.known[b.entity] then adopt(pend.level, b, pend.wood); pending[p] = nil; break end
        end
      end
    end
  end
  -- a loaded boat that carries the tag: its chest may be missing (a reload) and the boat is tracked again
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or e.type ~= "boat" then return end
    local wood = ED.find(e.entity, "cb")
    if wood then adopt(e.level, {entity = e.entity, x = e.x, y = e.y, z = e.z}, nil, 40) end
  end)
  local function save(sid, boat)
    local map = {}
    for slot = 0, def.SLOTS - 1 do
      local s = lce.screen.get(sid, slot)
      if s and s.item and s.item > 0 and (s.count or 0) > 0 then
        local tag = lce.nbt and lce.nbt.get({screen = sid, slot = slot})   -- the stack's own tag (name, enchantments, ...)
        map[tostring(slot)] = def.pack_slot(s.item, s.aux, s.count, type(tag) == "string" and tag or nil)
      end
    end
    ED.set_map(boat, "cbi", map)
  end
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.attacker or not ED.find(e.entity, "cb") then return end
    local ps = lce.player.state(e.attacker)
    if not ps or not ps.sneaking then return end   -- not sneaking: the player rides it
    local screen_major, screen_minor
    if lce.extension_version then screen_major, screen_minor = lce.extension_version("lce:screens", 1, 1) end
    if screen_major ~= 1 or not screen_minor or screen_minor < 1 then
      if lce.log then lce.log("backport: chest boat requires lce:screens 1.1 close-time slot access") end
      return true
    end
    local boat = e.entity
    local sid
    sid = lce.screen.open{player = e.attacker, title = "Chest Boat", slots = def.SLOTS, stock_clicks = true,
      on_click = function() lce.schedule(1, function() if sid then pcall(save, sid, boat) end end); return false end,
      on_close = function(c)
        -- LOST closes cannot read slots. Keep the last saved boat contents instead
        -- of replacing them with an empty list; 1.1 permits reads on owner/mod close.
        if sid and (not c or c.reason ~= 2) then pcall(save, c and c.screen or sid, boat) end
        sid = nil
      end}
    if type(sid) ~= "number" then sid = nil; return true end
    for slot, text in pairs(ED.get_map(boat, "cbi") or {}) do
      local item, aux, count, tag = def.unpack_slot(text)
      if item then
        lce.screen.set(sid, tonumber(slot), item, aux, count)
        if tag then pcall(lce.nbt.merge, {screen = sid, slot = tonumber(slot)}, tag) end
      end
    end
    return true
  end)
  -- a boat that is gone from a loaded chunk was broken: its contents spill and a chest drops
  local function check_boats()
    for boat, rec in pairs(boats) do
      local found = false
      for _, n in ipairs(lce.world.nearby(rec.x, rec.y, rec.z, 8, 32) or {}) do if n.entity == boat then found = true; rec.x, rec.y, rec.z = n.x, n.y, n.z end end
      if not found then
        local v = lce.get_block and lce.get_block(rec.level, math.floor(rec.x), math.floor(rec.y), math.floor(rec.z))
        if v ~= nil then   -- the cell is loaded: the boat was destroyed, not unloaded
          boats[boat] = nil
          def.spill(rec.level, rec.x, rec.y, rec.z, rec.contents or {})
          for _, n in ipairs(lce.world.nearby(rec.x, rec.y, rec.z, 4, 16) or {}) do if n.key == CHEST_KEY then lce.entity.despawn(n.entity) end end
        else boats[boat] = nil end
      else
        rec.contents = ED.get_map(boat, "cbi")   -- kept in memory too: a boat that was just broken has no tags to read any more
      end
    end
  end
  ctx.on("ServerTick", function()
    if not ctx.live() or not (lce.world and lce.world.nearby) then return end
    tick = tick + 1
    if next(pending) ~= nil and tick % 2 == 0 then scan_pending() end
    if tick % 20 == 0 then check_boats() end
  end)
end
return def
