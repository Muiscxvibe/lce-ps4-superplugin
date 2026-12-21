-- Java 1.21.9 shelves (ShelfBlock + ShelfBlockEntity) for every wood (13): a wall shelf with three slots on its open front. Strength 2 / 3, an axe,
-- shelf sound, flammable 30 / 20 (not the nether woods). Recipe (Java): two rows of three stripped logs (a gap row between) -> 6 shelves.
--   Click a slot of the front: an empty hand takes the stack out, a held stack goes in, a filled slot swaps the whole stacks (Java swapSingleItem;
--   creative keeps what it puts in). A POWERED shelf (hasNeighborSignal, neighborChanged) instead swaps the hotbar with the shelf: a powered shelf
--   next to powered shelves of the same facing forms a chain of up to three (SideChainPart UNCONNECTED / RIGHT / CENTER / LEFT, the back panel shows
--   it), and a click swaps hotbar slots 0..8 with the nine slots of the chain, left to right (swapHotbar). Comparator = bit i set when slot i holds
--   something (0..7). Breaking drops the contents. Models, pictures and shapes are Java's (lib/shelf_models.lua).
-- Blocks: Java keeps facing (4), powered (2), side chain (4) = 32 states (waterlogging is not done: 1.95 blocks do not hold water): five visible
-- states x four facings = 20 here: block `<w>_shelf` data = facing * 4 + code (code 0 unpowered, 1 powered alone, 2 right, 3 centre), block
-- `<w>_shelf_b` the same (an identical twin: a change of contents swaps the twin so the comparator sees a neighbour update), block `<w>_shelf_left`
-- data = twin * 4 + facing (code 4 = LEFT).  Only `<w>_shelf` has an item; the others drop it.
-- The slots are in lib/block_data.lua (field s0..s2 = "item:aux:count"). The items are SHOWN by small invisible marker armour stands (lib/shelf_display.lua).
-- Stacks keep their NBT tag (names, enchantments, potions): the tag is read and written through lce:nbt (`{player, slot}` targets), kept as SNBT in
-- block_data (field t0..t2, up to 1200 bytes; a bigger tag is refused, never cut), shown on the stand and put back on the dropped item entity.
-- Shelves whose block vanished without a player (piston, explosion, command) are found by a scan every 2 s around players and drop their contents there.
-- align_items_to_bottom is honoured when block_data field `ab` = 1 (Java only sets it from data too).
-- Not done: waterlogging (a 1.95 cell holds one block id: no water in the same cell without engine work), the comparator's side check (the 1.95 comparator
-- event has no direction), hoppers and dispensers reaching the slots, Java's shelf sounds (the game's wood / pop / click stand in), a shelf moved by a
-- piston (its items drop where it stood), other dimensions than the one the tick frame is in.
local R = require("lib.shelf_rules")
local MD = require("lib.shelf_models")
local Disp = require("lib.shelf_display")
local D = require("lib.blockdef")
local BD = require("lib.block_data")
local Levels = require("lib.levels")
local art = require("lib.art")

local function logs(w, kind)   -- the recipe cell for the stripped logs of a wood (1.95 has stripped_log_<wood> items)
  if kind == "vanilla" then return "minecraft:stripped_log_" .. w[1] end
  return "backport:stripped_" .. w[1] .. "_" .. kind
end
-- id, name, log kind (custom woods: the key suffix), vanilla log item + aux, plank rgb (own art), burns
local WOODS = {
  {"oak", "Oak", "vanilla", "minecraft:log", 0, 0xb8945f, true}, {"spruce", "Spruce", "vanilla", "minecraft:log", 1, 0x7a5a36, true},
  {"birch", "Birch", "vanilla", "minecraft:log", 2, 0xd7c185, true}, {"jungle", "Jungle", "vanilla", "minecraft:log", 3, 0xb88764, true},
  {"acacia", "Acacia", "vanilla", "minecraft:log2", 0, 0xba6337, true}, {"dark_oak", "Dark Oak", "vanilla", "minecraft:log2", 1, 0x4a3018, true},
  {"crimson", "Crimson", "stem", nil, nil, 0x6a344b, false}, {"warped", "Warped", "stem", nil, nil, 0x2b6963, false},
  {"cherry", "Cherry", "log", nil, nil, 0xe0b8b4, true}, {"mangrove", "Mangrove", "log", nil, nil, 0x75352e, true},
  {"bamboo", "Bamboo", "block", nil, nil, 0xc9b362, true}, {"pale_oak", "Pale Oak", "log", nil, nil, 0xe3dcd2, true},
  {"poplar", "Poplar", "log", nil, nil, 0xcdb27a, true},
}
local NEEDS = {"nether_wood", "cherry_wood", "mangrove_wood", "bamboo_wood", "pale_oak_wood", "poplar_wood"}

local function mix(rgb, k)
  local r, g, b = (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255
  return art.c((math.floor(math.min(255, r * k)) << 16) | (math.floor(math.min(255, g * k)) << 8) | math.floor(math.min(255, b * k)))
end
local function sheet(rgb)   -- own 16 x 16 stand-in for Java's <wood>_shelf.png (planks with a darker rim; Java's picture replaces it)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      local s = "m"
      if x == 0 or y == 0 or x == 15 or y == 15 then s = "d" elseif y % 4 == 3 then s = "g" elseif (x * 3 + y * 5) % 11 == 0 then s = "l" end
      row[#row + 1] = s
    end
    rows[#rows + 1] = table.concat(row)
  end
  return art.paint(rows, {m = mix(rgb, 1.0), d = mix(rgb, 0.62), g = mix(rgb, 0.85), l = mix(rgb, 1.12)})
end

local def = {
  id = "shelves", update = "copper_age", java = "1.21.9", title = "Shelves", default = true,
  needs = NEEDS, textures = {}, blocks = {}, models = {}, recipes = {},
}
local KEYS = {}   -- block key -> {wood index, kind "a" | "b" | "left"}
local function key_of(w, kind) return "backport:" .. w[1] .. "_shelf" .. (kind == "b" and "_b" or (kind == "left" and "_left" or "")) end
-- {facing, code, twin} <-> block key + data
function def.encode(wi, facing, code, twin)
  local w = WOODS[wi]
  if code == 4 then return key_of(w, "left"), twin * 4 + facing end
  return key_of(w, twin == 1 and "b" or "a"), facing * 4 + code
end
function def.decode(key, data)
  local k = KEYS[key]
  if not k then return nil end
  if k[2] == "left" then return {wood = k[1], facing = data & 3, code = 4, twin = (data >> 2) & 1} end
  return {wood = k[1], facing = (data >> 2) & 3, code = data & 3, twin = k[2] == "b" and 1 or 0}
end

local NAME = {}
for wi, w in ipairs(WOODS) do
  local tex = "backport:" .. w[1] .. "_shelf"
  NAME[wi] = w[2] .. " Shelf"
  def.textures[#def.textures + 1] = D.tex(tex, sheet(w[6]))
  for _, kind in ipairs({"a", "b", "left"}) do
    local key = key_of(w, kind)
    local b = D.block(key, NAME[wi], {hardness = 2000, resistance = 3000, tool = "axe", material = 1, sound = 1, texture = tex,
      flammability = w[7] and 20 or nil, ignite_odds = w[7] and 30 or nil,   -- Java setFlammable(shelf, 30, 20): ignite 30, burn 20
      tab = "minecraft:decorations"})
    b.variants, b.variant_boxes = {}, {}
    b.comparator_callback = true   -- API 1.18: BlockAnalog answers the comparator
    local n = kind == "left" and 8 or 16
    for v = 0, n - 1 do
      local facing, code, twin
      if kind == "left" then facing, code = v & 3, 4 else facing, code = v >> 2, v & 3 end
      b.variants[v + 1] = v == 0 and {} or {name = NAME[wi]}
      local boxes = {}
      for i, bx in ipairs(R.boxes(facing)) do boxes[i] = bx end
      b.variant_boxes[v + 1] = boxes
      def.models[#def.models + 1] = {block = key, layer = "solid", variant = v, json = MD.json(tex, code), y = facing * 90,
                                     item = (kind == "a" and v == 0) and "cube" or nil}
    end
    if kind ~= "a" then b.no_item, b.drop = true, key_of(w, "a") else b.drop_base = true end   -- one creative entry per wood (the 16 states share the item)
    def.blocks[#def.blocks + 1] = b
    KEYS[key] = {wi, kind == "left" and "left" or kind}
  end
  local cell = logs(w, w[3])
  def.recipes[#def.recipes + 1] = {key = "backport:" .. w[1] .. "_shelf", result = key_of(w, "a"), count = 6, width = 3, height = 3,
    cells = {cell, cell, cell, false, false, false, cell, cell, cell}}
end
def.KEYS, def.WOODS, def.NAME = KEYS, WOODS, NAME

-- "item:aux:count" <-> {item, aux, count}
local MAX_TAG = 1200   -- bytes of SNBT a slot keeps (the world store holds 8 KiB per chunk column): a bigger tag is refused, never cut
local function parse(v)
  if type(v) ~= "string" then return nil end
  local a, b, c = v:match("^(%d+):(%-?%d+):(%d+)$")
  if a then return {item = tonumber(a), aux = tonumber(b), count = tonumber(c)} end
end
local function fmt(s) return s.item .. ":" .. s.aux .. ":" .. s.count end
def.parse, def.fmt = parse, fmt

function def.behaviour(ctx)
  local ids
  local function id_set()
    if not ids then
      ids = {}
      for key in pairs(KEYS) do local n = lce.resolve_block(key); if n and n > 0 then ids[n] = key end end
    end
    return ids
  end
  local env, env_checked
  local function display_env()
    if not env_checked then env_checked = true; env = Disp.default_env() end
    return env
  end
  local function dim(level) return Levels.touch(level) or 0 end
  local function creative(p) local s = lce.player.state(p); return s and (s.gamemode == 1 or s.gamemode == "creative") end

  local function state_at(level, x, y, z)
    local st = lce.block_state(level, x, y, z)
    local s = st and def.decode(st.key, st.data or st.variant or 0)
    if s then s.key = st.key end
    return s
  end
  local function put(level, x, y, z, wi, facing, code, twin)
    local key, data = def.encode(wi, facing, code, twin)
    lce.set_block(level, x, y, z, key, data)
  end
  local function accessor(level)
    return {
      get = function(x, y, z)
        local s = state_at(level, x, y, z)
        if not s then return nil end
        local powered, part = R.decode(s.code)
        return {facing = s.facing, powered = powered, part = part}
      end,
      set_part = function(x, y, z, part)
        local s = state_at(level, x, y, z)
        if s and s.code ~= 0 then put(level, x, y, z, s.wood, s.facing, R.code(true, part), s.twin) end
      end,
    }
  end
  local function slot_of(d, x, y, z, i)
    local st = parse(BD.get(d, x, y, z, "s" .. i))
    if st then st.tag = BD.get(d, x, y, z, "t" .. i) end   -- the stack's NBT tag as SNBT (lce:nbt), nil when it has none
    return st
  end
  local function aligned(d, x, y, z) return BD.get(d, x, y, z, "ab") == 1 end   -- ShelfBlockEntity align_items_to_bottom (set only by data, as in Java)
  local function filled(d, x, y, z) local f = {}; for i = 0, 2 do f[i + 1] = slot_of(d, x, y, z, i) ~= nil end return f end
  local function set_slot(d, x, y, z, i, stack)
    BD.set(d, x, y, z, "s" .. i, stack and fmt(stack) or nil)
    BD.set(d, x, y, z, "t" .. i, stack and stack.tag or nil)
    local any = false
    for k = 0, 2 do if BD.get(d, x, y, z, "s" .. k) ~= nil then any = true end end
    BD.set(d, x, y, z, "n", any and 1 or nil)   -- "has contents": what reconcile() walks
  end
  local function show(level, d, x, y, z, facing)
    local e = display_env()
    if not e then return end
    local ab = aligned(d, x, y, z)
    for i = 0, 2 do Disp.sync_slot(e, level, x, y, z, facing, i, slot_of(d, x, y, z, i), ab) end
  end
  -- Containers.dropContents for one stack: the item entity keeps the tag (the plain drop has none: the entity that came out gets it merged)
  local function drop_stack(level, x, y, z, st)
    lce.container.drop(x, y, z, st.item, st.aux, st.count)
    if not st.tag or not (lce.nbt and lce.world and lce.world.nearby) then return end
    for _, n in ipairs(lce.world.nearby(x + 0.5, y + 0.5, z + 0.5, 1.5, 16) or {}) do
      local id, status = lce.nbt.value(n.entity, "Item/id")
      if status == 0 and id == st.item then
        local has = lce.nbt.value(n.entity, "Item/tag")
        if has == nil then pcall(lce.nbt.merge, n.entity, "{Item:{tag:" .. st.tag .. "}}") end
      end
    end
  end
  local function touch_comparator(level, x, y, z)   -- the contents changed: swap to the identical twin, a block change the comparator hears
    local s = state_at(level, x, y, z)
    if s then put(level, x, y, z, s.wood, s.facing, s.code, 1 - s.twin) end
  end
  local function sound(level, x, y, z, name) if lce.play_sound then pcall(lce.play_sound, level, x, y, z, name) end end
  local SOUND = {place = "step.wood", take = "random.pop", swap = "random.pop", multi = "random.pop", on = "random.click", off = "random.click"}

  ctx.on("BlockPlace", function(e)   -- the item places facing north with no power: turn it to face the player, read the power (getStateForPlacement)
    if not ctx.live() or not e.player then return end
    local s = state_at(e.level, e.x, e.y, e.z)
    if not s or s.code ~= 0 or s.facing ~= 0 then return end
    local ps = lce.player.state(e.player)
    local yaw = ((ps and ps.yaw or 0) % 360 + 360) % 360
    local facing = (yaw >= 315 or yaw < 45) and 0 or (yaw < 135 and 1 or (yaw < 225 and 2 or 3))   -- the front looks back at the player
    local _, powered = lce.world.redstone(e.x, e.y, e.z)
    powered = powered and true or false
    put(e.level, e.x, e.y, e.z, s.wood, facing, powered and 1 or 0, 0)
    if powered then
      R.power_up(accessor(e.level), e.x, e.y, e.z, {facing = facing, powered = true, part = 0}, {powered = false, part = 0})
    end
  end)

  ctx.on("BlockNeighbor", function(e)   -- ShelfBlock.neighborChanged
    if not ctx.live() or not id_set()[e.block] then return end
    local s = state_at(e.level, e.x, e.y, e.z)
    if not s then return end
    local _, p = lce.world.redstone(e.x, e.y, e.z)
    local powered = p and true or false
    if powered == (s.code ~= 0) then return end
    local _, old_part = R.decode(s.code)
    put(e.level, e.x, e.y, e.z, s.wood, s.facing, powered and 1 or 0, s.twin)
    local acc = accessor(e.level)
    if powered then R.power_up(acc, e.x, e.y, e.z, {facing = s.facing, powered = true, part = 0}, {powered = false, part = old_part})
    else R.power_down(acc, e.x, e.y, e.z, s.facing) end
    sound(e.level, e.x, e.y, e.z, powered and SOUND.on or SOUND.off)
  end)

  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player or not e.hit_x then return end
    local s = state_at(e.level, e.x, e.y, e.z)
    if not s then return end
    if e.face ~= ({[0] = 2, 5, 3, 4})[s.facing] then return end   -- only the front: north 2, east 5, south 3, west 4
    local d = dim(e.level)
    local ps = lce.player.state(e.player)
    if not ps then return end
    local function read(slot)   -- {item, aux, count, tag} | nil | false (a tag that cannot be read or is too big for the store: not movable)
      local g = lce.player.get_slot(e.player, slot)
      if not g or g.item_id == 0 or g.count == 0 then return nil end
      local tag
      if g.has_tag and g.has_tag ~= 0 then
        local t, status = lce.nbt.get({player = e.player, slot = slot}, "")
        if not t or status ~= 0 or #t > MAX_TAG then return false end
        if t ~= "{}" then tag = t end
      end
      return {item = g.item_id, aux = g.aux or 0, count = g.count, tag = tag}
    end
    local function write(slot, st)
      if st then
        lce.player.set_slot(e.player, slot, st.item, st.count, st.aux)
        if st.tag then lce.nbt.merge({player = e.player, slot = slot}, st.tag) end   -- the fresh stack takes the tag back
      else lce.player.clear_slot(e.player, slot) end
    end
    if s.code == 0 then   -- not powered: one slot
      local slot = R.hit_slot(s.facing, e.hit_x % 1, e.hit_y % 1, e.hit_z % 1)
      local held = read(ps.selected_slot)
      if held == false then return true end   -- a tagged stack would lose its tag: the click is swallowed, nothing moves
      local nh, ns, snd = R.swap_single(held, slot_of(d, e.x, e.y, e.z, slot), creative(e.player))
      if not snd then return end   -- both empty: PASS
      set_slot(d, e.x, e.y, e.z, slot, ns)
      write(ps.selected_slot, nh)
      sound(e.level, e.x, e.y, e.z, SOUND[snd])
      show(e.level, d, e.x, e.y, e.z, s.facing)
      touch_comparator(e.level, e.x, e.y, e.z)
      return true
    end
    -- powered: swap the hotbar with the chain (swapHotbar)
    local chain = R.connected(accessor(e.level), e.x, e.y, e.z)
    if #chain == 0 then return true end
    local changed = false
    for i, p in ipairs(chain) do
      local px, py, pz = p[1], p[2], p[3]
      local ps2 = state_at(e.level, px, py, pz)
      if ps2 then
        local any = false
        for j = 0, 2 do
          local idx = R.hotbar_slot(#chain, i - 1, j)
          if idx and idx <= 40 then
            local mine = read(idx)
            if mine ~= false then   -- a tagged hotbar stack stays where it is
              local old = slot_of(d, px, py, pz, j)
              if mine or old then
                set_slot(d, px, py, pz, j, mine)
                write(idx, old)
                changed, any = true, true
              end
            end
          end
        end
        if any then show(e.level, d, px, py, pz, ps2.facing); touch_comparator(e.level, px, py, pz) end
      end
    end
    if changed then sound(e.level, e.x, e.y, e.z, SOUND.multi) end
    return true
  end)

  ctx.on("BlockAnalog", function(e)   -- ShelfBlock.getAnalogOutputSignal (without Java's side check)
    if not ctx.live() or not KEYS[e.key] then return end
    e.signal = R.comparator(filled(dim(e.level), e.x, e.y, e.z))
  end)

  ctx.on("BlockBroken", function(e)   -- the contents fall out (Containers.dropContents), the neighbours let go of the chain
    if not ctx.live() then return end
    local key = id_set()[e.block_id or e.block]
    if not key then return end
    local d = dim(e.level)
    for i = 0, 2 do
      local st = slot_of(d, e.x, e.y, e.z, i)
      if st then drop_stack(e.level, e.x, e.y, e.z, st) end
    end
    BD.remove(d, e.x, e.y, e.z)
    Disp.clear(display_env(), e.x, e.y, e.z)
    local s = def.decode(key, e.aux or 0)
    if s and s.code ~= 0 then R.power_down(accessor(e.level), e.x, e.y, e.z, s.facing) end
  end)

  -- Every 2 s around each player of the dimension the tick frame is in (the host's: a tick callback has no level of its own, so a player
  -- in another dimension is looked after when the frame is in his):
  --  * a shelf whose block is gone (a piston, an explosion, a command: BlockBroken only sees players) drops its contents where it stood
  --    (within 24 blocks, which is always loaded) and forgets them;
  --  * every 10 s the shown stands follow the slots (a stand lost with an unloaded chunk comes back, an orphan goes).
  local tick = 0
  ctx.on("ServerTick", function(ev)
    tick = (ev.tick or tick + 1)
    if not ctx.live() or tick % 40 ~= 0 or not lce.player or not lce.player.list then return end
    local e = display_env()
    local okw, ws = pcall(lce.world.state)
    local fd = BD.dimnum(okw and ws and ws.dimension or 0)
    local full = tick % 200 == 0
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and BD.dimnum(ps.dimension or 0) == fd then
        local d = fd
        local near = {}
        BD.each(d, "n", function(x, y, z)
          if math.abs(x - ps.x) <= 24 and math.abs(z - ps.z) <= 24 then near[#near + 1] = {x, y, z} end
        end)
        for _, q in ipairs(near) do
          local x, y, z = q[1], q[2], q[3]
          local s = state_at(nil, x, y, z)
          if not s then
            for i = 0, 2 do
              local st = slot_of(d, x, y, z, i)
              if st then drop_stack(nil, x, y, z, st) end
            end
            BD.remove(d, x, y, z)
            Disp.clear(e, x, y, z)
          elseif full and e then
            for i = 0, 2 do
              local want, have = slot_of(d, x, y, z, i), #Disp.stands(e, x, y, z, i)
              if (want and have ~= 1) or (not want and have > 0) then Disp.sync_slot(e, nil, x, y, z, s.facing, i, want, aligned(d, x, y, z)) end
            end
          end
        end
        if full and e then
          for _, n in ipairs(e.nearby(ps.x, ps.y, ps.z, 48, 64) or {}) do   -- stands whose shelf is gone
            if n.key == Disp.STAND then
              local t = e.tags(n.entity)
              local x, y, z, i = (t or ""):match(Disp.TAG .. ":(%-?%d+):(%-?%d+):(%-?%d+):(%d)")
              if x then
                x, y, z, i = tonumber(x), tonumber(y), tonumber(z), tonumber(i)
                if not (state_at(nil, x, y, z) and slot_of(d, x, y, z, i)) then pcall(e.despawn, n.entity) end
              end
            end
          end
        end
      end
    end
  end)
end

return def
