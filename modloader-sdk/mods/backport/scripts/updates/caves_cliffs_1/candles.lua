-- Java 1.17 candles: the plain candle and the 16 coloured ones, 1 to 4 to a block, lit or not. Every (colour, count, lit) is its own
-- state of one block id (see the block id note below): 25 block ids. Only the 1-candle, unlit state of a colour is its item;
-- every state drops that item x its count.
-- Java: strength 0.1, no tool, candle sound; light 3 x candles when lit; drawn from Java's candle models (template_candle ..
-- template_four_candles: wick planes included). A candle needs a solid block below it (breaks, dropping its candles, when that goes).
--   * click a candle with the same colour candle in hand: one more (up to 4), lit state kept (Java CandleBlock.canBeReplaced);
--   * flint and steel or a fire charge on an unlit candle lights it; an empty hand puts a lit one out (CandleBlock.use);
--   * recipes: string over honeycomb -> candle; candle + dye -> coloured candle (the dye's colour).
-- Water (the fluid layer) puts a lit candle out on the next neighbour update and blocks lighting. Not yet: candle cakes, arrows / snowballs putting them out, lit candles' smoke particles and sounds (fire.ignite is used for
-- lighting).
local art = require("lib.art")
local D = require("lib.blockdef")
local MODELS = require("lib.candle_models")
local A = art.c

-- colour id, display name, dye data value in 1.95 (ink sack), placeholder colour
local COLOURS = {
  {"", "", nil, 0xe8dfc4}, {"white_", "White ", 15, 0xe9ecec}, {"orange_", "Orange ", 14, 0xf07613}, {"magenta_", "Magenta ", 13, 0xbd44b3},
  {"light_blue_", "Light Blue ", 12, 0x3aafd9}, {"yellow_", "Yellow ", 11, 0xf8c527}, {"lime_", "Lime ", 10, 0x70b919},
  {"pink_", "Pink ", 9, 0xed8dac}, {"gray_", "Gray ", 8, 0x3e4447}, {"light_gray_", "Light Gray ", 7, 0x8e8e86},
  {"cyan_", "Cyan ", 6, 0x158991}, {"purple_", "Purple ", 5, 0x792aac}, {"blue_", "Blue ", 4, 0x35399d},
  {"brown_", "Brown ", 3, 0x724728}, {"green_", "Green ", 2, 0x546d1b}, {"red_", "Red ", 1, 0xa12722}, {"black_", "Black ", 0, 0x141519},
}
-- CandleBlock shapes (1/16): ONE .. FOUR
local SHAPE = {{7, 0, 7, 9, 6, 9}, {5, 0, 6, 11, 6, 9}, {5, 0, 6, 10, 6, 11}, {5, 0, 5, 11, 6, 10}}

-- Block ids: 1.95 reads block ids above 1024 as item aliases, so states share ids as data values (Java keeps them as block states):
--   unlit: one block per colour, data 0..3 = 1..4 candles (the 1-candle state is the item, the key stays "backport:<colour>candle");
--   lit: light is per block in 1.95, so one block per count (light 3 x count), data = colour (16 + 1 colours: two blocks per count).
-- 17 + 8 = 25 block ids for the 136 Java states.
local function unlit_key(colour) return "backport:" .. colour .. "candle" end
local function lit_key(count, group) return "backport:lit_candles_" .. count .. (group == 1 and "_b" or "") end
local COLOUR_INDEX = {}
for i, c in ipairs(COLOURS) do COLOUR_INDEX[c[1]] = i end
-- -> block key, data value for a (colour, count, lit) state
local function key_of(colour, count, lit)
  if not lit then return unlit_key(colour), count - 1 end
  local i = COLOUR_INDEX[colour] - 1
  return lit_key(count, i >> 4), i & 15
end
local function tex_of(colour, lit) return "backport:" .. colour .. "candle" .. (lit and "_lit" or "") end

local function candle_art(rgb, lit)   -- the uv sheet: the body at u 0..2 v 8..14, top v 6..8, bottom v 14..16, wick v 5..6
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      local s = "."
      if x < 2 then
        if y == 5 then s = lit and "f" or "k" elseif y >= 6 then s = (x == 0) and "m" or "d" end
      end
      row[#row + 1] = s
    end
    rows[#rows + 1] = table.concat(row)
  end
  local function mix(k) return A((math.floor(((rgb >> 16) & 255) * k) << 16) | (math.floor(((rgb >> 8) & 255) * k) << 8) | math.floor((rgb & 255) * k)) end
  return art.paint(rows, {m = mix(1.0), d = mix(0.8), f = A(0xffd24a), k = A(0x3a2a1c)})
end

local def = {
  id = "candles", update = "caves_cliffs_1", java = "1.17", title = "Candles", default = true,
  needs = {"amethyst"}, textures = {}, blocks = {}, models = {}, recipes = {},
}
local KIND = {}   -- block key -> {[data] = {colour, count, lit, item}}
local function kind_add(key, data, k) KIND[key] = KIND[key] or {}; KIND[key][data] = k end
local unlit_blocks = {}
for _, c in ipairs(COLOURS) do
  local colour, name, dye, rgb = c[1], c[2], c[3], c[4]
  def.textures[#def.textures + 1] = D.tex(tex_of(colour, false), candle_art(rgb, false))
  def.textures[#def.textures + 1] = D.tex(tex_of(colour, true), candle_art(rgb, true))
  local item_key = unlit_key(colour)
  local b = D.block(item_key, name .. "Candle", {hardness = 100, resistance = 100, tool = false, material = 7, sound = 6,
    texture = tex_of(colour, false), tab = "minecraft:decorations"})
  b.variants, b.variant_boxes = {}, {}
  for count = 1, 4 do
    b.variants[count] = count == 1 and {} or {name = name .. "Candle"}
    b.variant_boxes[count] = {SHAPE[count]}
    local json = '{"textures":{"all":"' .. tex_of(colour, false) .. '"},' .. MODELS[count]:sub(2)
    def.models[#def.models + 1] = {block = item_key, layer = "cutout", variant = count - 1, json = json}
    kind_add(item_key, count - 1, {colour = colour, count = count, lit = false, item = item_key})
  end
  b.waterloggable = true                       -- API 1.34: the game keeps source water in its fluid layer (CandleBlock WATERLOGGED)
  b.drop_base, b.no_drop = true, true          -- one creative entry; the drop is the candle item x count (BlockBroken below)
  def.blocks[#def.blocks + 1] = b
  unlit_blocks[#unlit_blocks + 1] = b
  if colour == "" then
    def.recipes[#def.recipes + 1] = {key = "backport:candle", result = "backport:candle", count = 1, width = 1, height = 2,
      cells = {"minecraft:string", "backport:honeycomb"}}
  else
    def.recipes[#def.recipes + 1] = {key = "backport:" .. colour .. "candle", result = item_key, count = 1, shapeless = true,
      cells = {"backport:candle", {item = "minecraft:dye", aux = dye}}}
    -- Java candle.json: only the plain candle takes a dye; a coloured candle cannot be dyed again (the jar's dyed_candle recipes, checked by tools/oracle)
  end
end
for count = 1, 4 do
  for group = 0, 1 do
    local first, last = group * 16 + 1, math.min(#COLOURS, group * 16 + 16)
    local key = lit_key(count, group)
    local c0 = COLOURS[first]
    local b = D.block(key, c0[2] .. "Candle", {hardness = 100, resistance = 100, tool = false, material = 7, sound = 6,
      light = 3 * count, texture = tex_of(c0[1], true), tab = "minecraft:decorations"})
    b.variants, b.variant_boxes = {}, {}
    b.waterloggable = true
    for ci = first, last do
      local v = ci - first
      local colour = COLOURS[ci][1]
      b.variants[v + 1] = v == 0 and {} or {name = COLOURS[ci][2] .. "Candle", texture = tex_of(colour, true)}
      b.variant_boxes[v + 1] = {SHAPE[count]}
      local json = '{"textures":{"all":"' .. tex_of(colour, true) .. '"},' .. MODELS[count]:sub(2)
      def.models[#def.models + 1] = {block = key, layer = "cutout", variant = v, json = json}
      kind_add(key, v, {colour = colour, count = count, lit = true, item = unlit_key(colour)})
    end
    if last == first then b.variants, b.variant_boxes = nil, nil; b.boxes = {SHAPE[count]}; def.models[#def.models].variant = nil end
    b.no_item, b.no_drop, b.drop = true, true, unlit_key(c0[1])   -- (the drop rule needs an item; the real drop is BlockBroken)
    def.blocks[#def.blocks + 1] = b
  end
end
local function kind_of(st) local t = st and KIND[st.key]; return t and t[(st.data or st.variant or 0) & 15] end
def.kind_of = kind_of
def.KIND, def.key_of = KIND, key_of

-- The block a click turns a candle into: one more candle of the same colour (nil at 4), lighting, putting out.
function def.more(kind) if kind.count < 4 then return key_of(kind.colour, kind.count + 1, kind.lit) end end   -- -> key, data
function def.lit(kind) if not kind.lit then return key_of(kind.colour, kind.count, true) end end
function def.out(kind) if kind.lit then return key_of(kind.colour, kind.count, false) end end

local NOT_STURDY = {}
for _, id in ipairs({0, 6, 8, 9, 10, 11, 27, 28, 30, 31, 32, 37, 38, 39, 40, 50, 51, 55, 59, 63, 64, 65, 66, 68, 69, 70, 71, 72, 75, 76,
                     77, 78, 83, 90, 93, 94, 96, 104, 105, 106, 115, 131, 132, 140, 141, 142, 143, 147, 148, 149, 150, 157, 171, 175}) do
  NOT_STURDY[id] = true
end
function def.sturdy(id) return id == nil or id < 0 or not NOT_STURDY[id & 0xfff] end

-- Water in the cell (the game's fluid layer, world_access 1.12): a candle in it is never lit, and a lit one goes out (CandleBlock WATERLOGGED).
local function waterlogged(x, y, z)
  local w = lce.world
  if not (w and w.get_fluid) then return false end
  local st = w.get_fluid(x, y, z)
  return st ~= nil and (st & 0xfff == 8 or st & 0xfff == 9)
end
def.waterlogged = waterlogged

function def.behaviour(ctx)
  local ids
  local function item_ids()
    if not ids then
      ids = {steel = lce.resolve_item("minecraft:flint_and_steel"), charge = lce.resolve_item("minecraft:fire_charge"), candle = {}, projectile = {}}
      for _, c in ipairs(COLOURS) do local n = lce.resolve_item(key_of(c[1], 1, false)); if n and n > 0 then ids.candle[n] = c[1] end end
      local snowball = lce.resolve_item("minecraft:snowball")
      if snowball and snowball > 0 then ids.projectile[snowball] = true end
    end
    return ids
  end
  local function creative(p) local s = lce.player.state(p); return s and s.gamemode == 1 end
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = kind_of(st)
    if not kind then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    local i = item_ids()
    local id = held and held.item_id or 0
    if id ~= 0 and i.candle[id] == kind.colour then   -- another candle of this colour
      local nxt, nd = def.more(kind)
      if not nxt then return end
      lce.set_block(e.level, e.x, e.y, e.z, nxt, nd)
      if not creative(e.player) then lce.consume_held_item(e.player, 1) end
      return true
    elseif id ~= 0 and (id == i.steel or id == i.charge) then   -- flint and steel / fire charge
      local nxt, nd = def.lit(kind)
      if not nxt or waterlogged(e.x, e.y, e.z) then return end
      lce.set_block(e.level, e.x, e.y, e.z, nxt, nd)
      if lce.play_sound then lce.play_sound(e.level, e.x, e.y, e.z, "fire.ignite") end
      if id == i.steel then lce.damage_held_item(e.player, 1) elseif not creative(e.player) then lce.consume_held_item(e.player, 1) end
      return true
    elseif id == 0 then   -- an empty hand puts a lit candle out
      local nxt, nd = def.out(kind)
      if not nxt then return end
      lce.set_block(e.level, e.x, e.y, e.z, nxt, nd)
      return true
    end
  end)
  ctx.on("ProjectileHit", function(e)   -- CandleBlock.onProjectileHit: arrows and snowballs extinguish a lit candle on block impact
    if not ctx.live() or e.entity or not e.level then return end
    local i = item_ids()
    if not i.projectile[e.item_id] then return end
    local kind = kind_of(lce.block_state(e.level, e.x, e.y, e.z))
    if not kind or not kind.lit then return end
    local key, data = def.out(kind)
    if key then lce.set_block(e.level, e.x, e.y, e.z, key, data); return true end
  end)
  local by_id
  ctx.on("BlockBroken", function(e)   -- Java's candle loot: the candle item x the candles in the block (not in creative)
    if not ctx.live() then return end
    if not by_id then
      by_id = {}
      for key in pairs(KIND) do local id = lce.resolve_block(key); if id and id > 0 then by_id[id] = key end end
    end
    local key = by_id[e.block_id]
    if not key then return end
    local kind = KIND[key][(e.aux or 0) & 15]
    if not kind then return end
    if e.player then local s = lce.player.state(e.player); if s and (s.gamemode == 1 or s.gamemode == "creative") then return end end
    lce.drop_item(e.level, e.x, e.y, e.z, kind.item, kind.count)
  end)
  ctx.on("BlockNeighbor", function(e)   -- needs a solid block below (CandleBlock.canSurvive: sturdy face up)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = kind_of(st)
    if not kind or e.y < 1 then return end
    local below = lce.block_state(e.level, e.x, e.y - 1, e.z)
    local ok
    if below then
      local sturdy = require("lib.lanterns").mod_face_sturdy(below, 1)   -- Java canSupportCenter(below, UP): the engine's face coverage of the block below
      if sturdy == nil then ok = not kind_of(below) else ok = sturdy and not kind_of(below) end
    else ok = def.sturdy(lce.get_block(e.level, e.x, e.y - 1, e.z)) end
    if ok then
      if kind.lit and waterlogged(e.x, e.y, e.z) then   -- water arrived: the flame goes out
        local nxt, nd = def.out(kind)
        lce.set_block(e.level, e.x, e.y, e.z, nxt, nd)
      end
      return
    end
    lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
    lce.drop_item(e.level, e.x, e.y, e.z, kind.item, kind.count)
  end)
end

return def
