-- Java 26.3 decorated pot (DecoratedPotBlock / DecoratedPotBlockEntity): a 14 x 16 x 14 pot with a neck and rim, every side showing a pottery pattern (a brick: the plain
-- side; one of the 23 sherds: its pattern), holding a stack of one item, facing the way its placer looked. Strength 0.
-- Patterns: the 24 patterns of a pot whose four sides are equal are the 24 data values of two block ids. A pot with mixed sides is one more block ("mixed") whose side
-- pictures come from a per-position table (block_data + the block models' face map). Crafting (Java's DecoratedPotRecipe: back = top, left, right, front = bottom of a
-- diamond of bricks / sherds in any mix) is the engine matcher LCE_RECIPE_FLAG_MIX; the crafted item carries the tag "faces" = "front,back,left,right"; placing it turns
-- the sides by the placer's facing (front toward the player), exactly as Java's renderer does.
-- Breaking (Java playerWillDestroy + the block's loot table): the stock drop gives the pot item with its pattern for every break (explosion, piston, water, player). A sword / axe /
-- pickaxe / shovel / hoe / mace without Silk Touch cracks the pot: BlockBroken cancels the stock drop (lce.container.suppress_drops) and drops its four bricks / sherds (the
-- dynamic "sherds" drop) instead; creative drops nothing. An impact projectile (arrow, snowball, egg, trident, fireball, wither skull, firework rocket, wind charge) cracks it the same way.
-- Contents (Java useItemOn / useWithoutItem): right-click with an item puts ONE in when the pot is empty or holds the same item with room (up to the item's own stack
-- size, and with the same tag: the stack's NBT is kept and handed back with lce.container.drop_nbt); any other click plays the insert-fail sound. The stack drops when the pot is broken. Comparator: 1 + floor(14 * count / item stack size).
-- The pot's pictures are Java's: entity/decorated_pot/*_pottery_pattern.png for the sides, and decorated_pot_base.png regions (top plane, neck, rim) packed 1:1 into three tiles
-- (tools/import_java_art.py).
-- Insert also spawns Java's 7 dust plume particles (lce:particle preset dust_plume). Not done: the wobble animation (needs a per-position block animation), waterlogging,
-- the rotation of the neck / rim pictures with the pot's facing, silencing the stock break sound when the shatter sound plays.
local art = require("lib.art")
local D = require("lib.blockdef")
local BD = require("lib.block_data")
local Levels = require("lib.levels")
local A = art.c

local SHERDS = {"angler", "archer", "arms_up", "blade", "brewer", "burn", "danger", "explorer", "flow", "friend", "guster", "heart", "heartbreak", "howl",
                "miner", "mourner", "plenty", "prize", "scrape", "sheaf", "shelter", "skull", "snort"}
local PATTERNS = {"plain"}   -- pattern index 0..23: plain brick, then the sherds in the order above
for _, n in ipairs(SHERDS) do PATTERNS[#PATTERNS + 1] = n end
local KEY_A, KEY_B, KEY_M = "backport:decorated_pot", "backport:decorated_pot_b", "backport:decorated_pot_mixed"
local function block_of(i) if i < 16 then return KEY_A, i end return KEY_B, i - 16 end
local function ingredient(i) return i == 0 and "minecraft:brick" or ("backport:" .. PATTERNS[i + 1] .. "_pottery_sherd") end
local MAX_TAG = 1024   -- a stored stack keeps at most this much tag text (block_data columns are small)
local function side_tex(i) return "backport:pot_side_" .. PATTERNS[i + 1] end
local CLAY, NECK, RIM = "backport:pot_clay", "backport:pot_neck", "backport:pot_rim"   -- tiles packed from decorated_pot_base.png (the importer)

local function paint_side(i)   -- own art: a clay face with a darker border; the pattern's mark differs per pattern
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      local edge = x == 0 or x == 15 or y == 0 or y == 15
      local mark = i > 0 and x >= 4 and x <= 11 and y >= 4 and y <= 11 and (x * 7 + y * 3 + i * 5) % 6 == 0
      row[#row + 1] = edge and "d" or (mark and "k" or "m")
    end
    rows[#rows + 1] = table.concat(row)
  end
  return art.paint(rows, {m = A(0xa8634a), d = A(0x7c4631), k = A(0x4d2a1d)})
end
local function paint_clay()
  local rows = {}
  for y = 0, 15 do rows[#rows + 1] = string.rep("m", 16) end
  return art.paint(rows, {m = A(0x9b5a42)})
end

-- Java's model (DecoratedPotRenderer.createBaseLayer / createSidesLayer): body 14 x 16 x 14 (x, z 1..15), the pattern on the four sides; the rim 6 x 1 x 6 at y 16..17 grown by 0.2
-- and the neck 8 x 3 x 8 at y 17..20 shrunk by 0.1 (CubeDeformation), both from the pot's clay.
local function json(i)
  local p, c, n, r = side_tex(i), CLAY, NECK, RIM
  -- uvs are pixel regions of the packed tiles: clay = the 14 x 14 plane at (1,1); neck = top 8x8 at (0,0), sides 8x3 (west 0,8; south 8,8; east 0,11; north 8,11);
  -- rim = sides 6x1 (west 0,6; south 6,6; east 0,7; north 6,7). A model-north box face of Java's turned parts is the pot's south face (and the reverse).
  return ([[{"textures": {"p": "%s", "c": "%s", "n": "%s", "r": "%s", "particle": "%s"}, "elements": [
    {"from": [1, 0, 1], "to": [15, 16, 15], "faces": {
      "north": {"uv": [1, 0, 15, 16], "texture": "#p"}, "south": {"uv": [1, 0, 15, 16], "texture": "#p"},
      "east": {"uv": [1, 0, 15, 16], "texture": "#p"}, "west": {"uv": [1, 0, 15, 16], "texture": "#p"},
      "up": {"uv": [1, 1, 15, 15], "texture": "#c"}, "down": {"uv": [1, 1, 15, 15], "texture": "#c", "cullface": "down"}}},
    {"from": [4.8, 15.8, 4.8], "to": [11.2, 17.2, 11.2], "faces": {
      "north": {"uv": [6, 7, 12, 8], "texture": "#r"}, "south": {"uv": [6, 6, 12, 7], "texture": "#r"},
      "east": {"uv": [0, 7, 6, 8], "texture": "#r"}, "west": {"uv": [0, 6, 6, 7], "texture": "#r"}}},
    {"from": [4.1, 17.1, 4.1], "to": [11.9, 19.9, 11.9], "faces": {
      "north": {"uv": [8, 11, 16, 14], "texture": "#n"}, "south": {"uv": [8, 8, 16, 11], "texture": "#n"},
      "east": {"uv": [0, 11, 8, 14], "texture": "#n"}, "west": {"uv": [0, 8, 8, 11], "texture": "#n"},
      "up": {"uv": [0, 0, 8, 8], "texture": "#n"}}}]}]]):format(p, c, n, r, c)
end

local def = {
  id = "decorated_pot", update = "trails_tales", java = "1.20", title = "Decorated pot", default = true,
  needs = {"pottery_sherds", "particle_sprites"}, textures = {{key = CLAY, atlas = "terrain", art = paint_clay()}, {key = NECK, atlas = "terrain", art = paint_clay()}, {key = RIM, atlas = "terrain", art = paint_clay()}}, blocks = {}, models = {}, recipes = {},
}
for i = 0, #PATTERNS - 1 do def.textures[#def.textures + 1] = {key = side_tex(i), atlas = "terrain", art = paint_side(i)} end
for _, key in ipairs({KEY_A, KEY_B}) do
  local first = key == KEY_A and 0 or 16
  local n = key == KEY_A and 16 or (#PATTERNS - 16)
  local b = D.block(key, "Decorated Pot", {hardness = 0, resistance = 0, tool = false, material = 0, sound = 0, texture = side_tex(first),
    tab = "minecraft:decorations"})
  b.variants, b.variant_boxes, b.face_map = {}, {}, true
  b.comparator, b.comparator_callback = true, true   -- BlockAnalog answers (below)
  b.storage_slots = 1   -- API 1.69: the pot's stack lives in a one-slot block entity (hoppers, droppers, comparators)
  -- the stock drop gives the pot item with its pattern for every break (explosion, piston, water, player); a cracking tool cancels it (lce.container.suppress_drops)
  for v = 0, n - 1 do
    -- The stock item renderer draws a flat block item from its variant texture.
    -- Keep the pattern on each aux value so Creative icons distinguish all 24 pots.
    b.variants[v + 1] = v == 0 and {} or {name = "Decorated Pot", texture = side_tex(first + v)}
    b.variant_boxes[v + 1] = {{1, 0, 1, 15, 16, 15}}
    def.models[#def.models + 1] = {block = key, layer = "solid", variant = v, json = json(first + v)}
  end
  def.blocks[#def.blocks + 1] = b
end
-- the mixed pot: the sides from different patterns (set per position, see the behaviour); no item and no drop of its own, 2 data values to re-mesh by toggling
do
  local b = D.block(KEY_M, "Decorated Pot", {hardness = 0, resistance = 0, tool = false, material = 0, sound = 0, texture = side_tex(0), tab = "minecraft:decorations"})
  b.comparator, b.comparator_callback = true, true
  b.storage_slots = 1
  b.variants, b.variant_boxes, b.face_map, b.random_tick = {{}, {name = "Decorated Pot"}}, {}, true, true
  b.no_item, b.no_drop, b.drop = true, true, KEY_A
  for v = 0, 1 do
    b.variant_boxes[v + 1] = {{1, 0, 1, 15, 16, 15}}
    def.models[#def.models + 1] = {block = KEY_M, layer = "solid", variant = v, json = json(0)}
  end
  def.blocks[#def.blocks + 1] = b
end
-- Java: four of an ingredient (brick or a sherd) in a diamond
for i = 0, #PATTERNS - 1 do
  local X = ingredient(i)
  local key, data = block_of(i)
  def.recipes[#def.recipes + 1] = {key = "backport:decorated_pot_" .. PATTERNS[i + 1], result = key, result_aux = data, count = 1, width = 3, height = 3,
    cells = {false, X, false, X, false, X, false, X, false}, mix_member = true}
end
-- Java: the same diamond with any mix of bricks and sherds (DecoratedPotRecipe): the engine matches the four stacks (LCE_RECIPE_FLAG_MIX, every ingredient of the
-- recipes above), CraftAssemble writes the item's "faces" tag (Java's order: top = back, left, right, bottom = front; here front = north, back = south, left = west, right = east)
do
  local key, data = block_of(0)
  def.recipes[#def.recipes + 1] = {key = "backport:decorated_pot_mixed", result = key, result_aux = data, count = 1, width = 3, height = 3,
    cells = {false, ingredient(0), false, ingredient(0), false, ingredient(0), false, ingredient(0), false}, mix = true}
end
def.PATTERNS, def.KEYS = PATTERNS, {[KEY_A] = 0, [KEY_B] = 16, [KEY_M] = false}
def.side_tex = side_tex
def.ingredient, def.pattern_of = ingredient, function(key, data) local base = def.KEYS[key]; return base and base + (data or 0) end

-- the four side patterns north / south / west / east as indexes, from "n,s,w,e"
function def.parse_faces(str)
  local out = {}
  for v in tostring(str or ""):gmatch("%d+") do out[#out + 1] = tonumber(v) end
  if #out == 4 then return out end
  return nil
end
function def.format_faces(f) return table.concat(f, ",") end
-- Java's four sides of a pot item: "front,back,left,right"; the placed pot turns them by its placer's facing (the way the placer looks: 0 south, 1 west, 2 north, 3 east).
-- Positions are the stored order north, south, west, east (1..4). Front looks at the placer; left / right are the placer's own.
local POS = {   -- [facing] = {front, back, left, right} -> position index
  [0] = {1, 2, 4, 3}, [1] = {4, 3, 2, 1}, [2] = {2, 1, 3, 4}, [3] = {3, 4, 1, 2},
}
function def.facing_of(yaw)   -- Direction.fromYRot: yaw 0 looks south
  local y = ((yaw or 0) % 360 + 360) % 360
  return math.floor(y / 90 + 0.5) % 4
end
function def.place_faces(item, facing)   -- item {front, back, left, right} -> positions {north, south, west, east}
  local out = {}
  for k = 1, 4 do out[POS[facing][k]] = item[k] end
  return out
end
function def.item_faces(pos, facing)   -- positions -> item order
  local out = {}
  for k = 1, 4 do out[k] = pos[POS[facing][k]] end
  return out
end
-- Java EntityTypeTags.IMPACT_PROJECTILES, by the game's Entity::getType codes (read from the 1.95 classes): arrows 0x8a02xxxx (Arrow, SpectralArrow, TippableArrow),
-- Snowball 0x8a200001, ThrownEgg 0x8a200002, ThrownTrident 0x8a200006, the fireballs 0x8a40xxxx (DragonFireball 1, WitherSkull 2, LargeFireball 3, SmallFireball 4),
-- FireworksRocketEntity 0x88000005. (Potions and experience bottles are not in Java's tag; mod projectiles are the wind charges, handled by ProjectileHit.)
function def.impact_class(cls)
  if type(cls) ~= "number" then return false end
  local family = cls >> 16
  return family == 0x8a02 or family == 0x8a40 or cls == 0x8a200001 or cls == 0x8a200002 or cls == 0x8a200006 or cls == 0x88000005
end
-- Java ItemTags.BREAKS_DECORATED_POTS: swords, axes, pickaxes, shovels, hoes, trident, mace
local TOOL_KEYS = {"backport:mace", "minecraft:trident"}
for _, m in ipairs({"wooden", "stone", "iron", "golden", "diamond"}) do
  for _, t in ipairs({"sword", "pickaxe", "axe", "shovel", "hoe"}) do TOOL_KEYS[#TOOL_KEYS + 1] = "minecraft:" .. m .. "_" .. t end
end
for _, m in ipairs({"copper", "netherite"}) do
  for _, t in ipairs({"sword", "pickaxe", "axe", "shovel", "hoe"}) do TOOL_KEYS[#TOOL_KEYS + 1] = "backport:" .. m .. "_" .. t end
end
def.TOOL_KEYS = TOOL_KEYS
-- sounds: Java's block.decorated_pot.insert (4 files, volume 0.9, pitch 0.7 + 0.5 * fill), insert_fail (5 files) and shatter (5 files). The insert key is the pitch-1.0 entry of each file
-- (lce.play_sound's pitch option, world_access 1.15, sets the real pitch); an engine without the option plays it at 1.0.
function def.insert_pitch(count, max) return 0.7 + 0.5 * math.min(1, count / math.max(1, max)) end
function def.insert_sound(count, max, rnd)
  return ("backport:pot_insert_%d_3"):format(rnd(4)), def.insert_pitch(count, max)
end

function def.behaviour(ctx)
  local Loot = require("lib.loot")
  local function creative(p) local s = lce.player.state(p); return s and (s.gamemode == 1 or s.gamemode == "creative") end
  local function dim(e) return Levels.touch(e.level) or 0 end
  local function rnd(n) return math.random(1, n) end
  local MP = require("lib.mod_particles")
  local modded = MP.register()   -- API 1.69: Java's dust_plume (7 puffs above the pot on every insert)
  local function puff(level, x, y, z)
    if not modded then return end
    for _ = 1, 7 do MP.spawn(level, "backport:dust_plume", x + 0.5, y + 1.2, z + 0.5, 0, 0, 0, 0, 1) end
  end
  local function sound(level, x, y, z, key, pitch)
    if not lce.play_sound then return end
    if pitch then pcall(lce.play_sound, level, x, y, z, key, {pitch = pitch}) else pcall(lce.play_sound, level, x, y, z, key) end
  end
  local applied = {}   -- "dim:x,y,z" -> {x, y, z, f}: the map entry of this session is set (and what a joining console is sent)
  -- remote clients: the side pictures travel over a payload channel (x, y, z, four patterns; 255 = forget the position)
  local CH = "backport:pot_faces"
  if lce.register_channel then pcall(lce.register_channel, CH) end
  local function send_faces(player, x, y, z, f)
    if not lce.send_payload then return end
    local a, b, c, e = 255, 255, 255, 255
    if f then a, b, c, e = f[1], f[2], f[3], f[4] end
    pcall(lce.send_payload, player, CH, string.pack("<i4i4i4BBBB", x, y, z, a, b, c, e))
  end
  ctx.on("ClientPayload", function(e)
    if e.channel ~= CH or type(e.data) ~= "string" or #e.data < 16 then return end
    local x, y, z, a, b, c, d4 = string.unpack("<i4i4i4BBBB", e.data)
    if not lce.container.set_model_faces then return end
    if a == 255 then lce.container.set_model_faces(x, y, z)
    elseif a < #PATTERNS and b < #PATTERNS and c < #PATTERNS and d4 < #PATTERNS then
      lce.container.set_model_faces(x, y, z, side_tex(a), side_tex(b), side_tex(c), side_tex(d4))
    end
  end)
  ctx.on("PlayerJoin", function(e)   -- a console that joins later gets every mixed pot of this session
    if not e.player then return end
    for _, v in pairs(applied) do send_faces(e.player, v.x, v.y, v.z, v.f) end
  end)
  -- the four patterns (north, south, west, east) of the pot at a position, or nil: uniform pots by their data value, mixed ones from block_data
  local function faces_at(level, d, x, y, z)
    local st = lce.block_state(level, x, y, z)
    if not st then return nil end
    if st.key == KEY_M then return def.parse_faces(BD.get(d, x, y, z, "faces")) or {0, 0, 0, 0}, true, st end
    local p = def.pattern_of(st.key, st.data or st.variant or 0)
    if p then return {p, p, p, p}, false, st end
    return nil
  end
  local function push_map(d, x, y, z, f)
    local r = lce.container.set_model_faces and lce.container.set_model_faces(x, y, z, side_tex(f[1]), side_tex(f[2]), side_tex(f[3]), side_tex(f[4]))
    applied[d .. ":" .. x .. "," .. y .. "," .. z] = {x = x, y = y, z = z, f = f}
    send_faces(nil, x, y, z, f)   -- the remote clients' side pictures (before the re-mesh below makes them rebuild the chunk)
    return r
  end
  local function remesh(level, x, y, z)   -- the chunk is rebuilt when the block changes: flip the mixed pot's data value and back
    local st = lce.block_state(level, x, y, z)
    if st and st.key == KEY_M then
      local v = st.data or st.variant or 0
      lce.set_block(level, x, y, z, KEY_M, v == 0 and 1 or 0)
      lce.set_block(level, x, y, z, KEY_M, v)
    end
  end
  local ing_ids
  local function ingredient_index(item_id)   -- the pattern an item stands for (brick = 0, a sherd 1..23), or nil
    if not ing_ids then
      ing_ids = {}
      for i = 0, #PATTERNS - 1 do local n = lce.resolve_item(ingredient(i)); if n and n > 0 then ing_ids[n] = i end end
    end
    return ing_ids[item_id]
  end
  local SLOT = lce.player.SLOT or {}
  ctx.on("CraftAssemble", function(e)   -- four different ingredients: the pot item carries its sides (Java: back = top, left, right, front = bottom)
    if e.recipe ~= "backport:decorated_pot_mixed" or not SLOT.CRAFT_RESULT then return end
    local function at(i) local c = e.grid[i + 1]; return c and ingredient_index(c.item) end
    local back, left, right, front = at(1), at(3), at(5), at(7)
    if not (back and left and right and front) then return end
    if back == left and left == right and right == front then return end   -- a uniform pot is its own block (the recipes above)
    pcall(lce.nbt.merge, {slot = SLOT.CRAFT_RESULT}, '{faces:"' .. def.format_faces({front, back, left, right}) .. '"}')
  end)
  -- Old saves and hosts without a reported stack limit used 64.
  local function capacity(stack)
    local n = stack.max_stack
    return type(n) == "number" and n > 0 and math.min(n, 64) or 64
  end
  -- The stored stack: {item, aux, count, max_stack, tag}. API 1.69: a pot is a one-slot container block (storage_slots 1), so its stack lives in the game's block entity (the
  -- hopper, dropper, comparator and the break drops use it, and it is saved with the chunk); block_data keeps only what the block entity cannot: max_stack, the sides of a mixed
  -- pot and its facing. A pot without a block entity here (an engine without storage_slots 1, or a stack saved by an older build in block_data) uses block_data as before; the
  -- first access of an old stack moves it into the block entity.
  local C = lce.container
  local function be_mode(x, y, z) return C and C.size and (C.size(x, y, z)) == 1 end
  local function be_read(x, y, z)
    local s = C.get(x, y, z, 0)
    if not s or not s.item or s.item == 0 or (s.count or 0) <= 0 then return nil end
    local tag
    if lce.nbt and lce.nbt.get then
      local text, st = lce.nbt.get({x = x, y = y, z = z}, "Items[0]/tag")
      if st == 0 and type(text) == "string" and text ~= "" and text ~= "{}" then tag = text end
    end
    return {item = s.item, aux = s.aux or 0, count = s.count, tag = tag}
  end
  local function be_write(x, y, z, st)   -- st nil / count 0 empties the slot
    if not st or st.count <= 0 then return C.set(x, y, z, 0, 0, 0, 0) == 0 end
    if C.set(x, y, z, 0, st.item, st.aux or 0, st.count) ~= 0 then return false end
    if st.tag and lce.nbt and lce.nbt.merge then
      pcall(lce.nbt.merge, {x = x, y = y, z = z}, ("{Items:[{Slot:0b,id:%ds,Count:%db,Damage:%ds,tag:%s}]}"):format(st.item, st.count, st.aux or 0, st.tag))
    end
    return true
  end
  local function meta_of(d, x, y, z)   -- what block_data keeps next to a block-entity stack
    local m = BD.entry(d, x, y, z)
    return m and {max_stack = m.max_stack, faces = m.faces, dir = m.dir} or {}
  end
  local function stored(d, x, y, z)
    if be_mode(x, y, z) then
      local st = be_read(x, y, z)
      local legacy = BD.entry(d, x, y, z)
      if not st and legacy and type(legacy.item) == "number" and (legacy.count or 0) > 0 then   -- a stack of an older build: into the block entity
        local moved = {item = legacy.item, aux = legacy.aux or 0, count = legacy.count, tag = legacy.tag}
        if be_write(x, y, z, moved) then
          local keep = meta_of(d, x, y, z); keep.max_stack = legacy.max_stack
          BD.replace(d, x, y, z, next(keep) and keep or nil)
          st = be_read(x, y, z)
        end
      end
      if not st then return nil end
      st.max_stack = capacity(BD.entry(d, x, y, z) or {})
      st.be = true
      return st
    end
    local entry = BD.entry(d, x, y, z)
    if entry and type(entry.item) == "number" then
      return {item = entry.item, aux = entry.aux or 0, count = entry.count or 0, max_stack = capacity(entry), tag = entry.tag}
    end
  end
  local function put_stack(d, x, y, z, st, old_meta)   -- st {item, aux, count, max_stack, tag}; false when the write failed
    if be_mode(x, y, z) then
      local meta = old_meta or meta_of(d, x, y, z)
      meta.max_stack = st.max_stack
      if not be_write(x, y, z, st) then return false end
      return BD.replace(d, x, y, z, meta) ~= false
    end
    local m = old_meta or meta_of(d, x, y, z)
    return BD.replace(d, x, y, z, {item = st.item, aux = st.aux, count = st.count, max_stack = st.max_stack, faces = m.faces, dir = m.dir, tag = st.tag})
  end
  -- DecoratedPotBlock.useItemOn / useWithoutItem
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local d = dim(e)
    local faces, mixed, pot = faces_at(e.level, d, e.x, e.y, e.z)
    if not faces then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if held and held.item_id and held.item_id ~= 0 then
      local key, aux, limit = held.item_id, held.aux or 0, capacity(held)
      local old = stored(d, e.x, e.y, e.z)
      local count = old and old.count or 0
      -- Java isSameItemSameComponents: the tag must match too; the stack's whole tag (SNBT, read by lce:nbt) is kept and handed back on every drop
      local tag
      if held.has_tag then
        local text = lce.nbt and lce.nbt.get and lce.nbt.get({player = e.player, slot = ps.selected_slot}, "")
        if type(text) == "string" and #text <= MAX_TAG then tag = text else tag = false end
      end
      if tag ~= false and (count == 0 or (old.item == key and (old.aux or 0) == aux and (old.tag or nil) == tag and count < capacity(old))) then
        local entry = {item = key, aux = aux, count = count + 1, max_stack = count > 0 and capacity(old) or limit, tag = tag}
        local meta = meta_of(d, e.x, e.y, e.z)
        if not put_stack(d, e.x, e.y, e.z, entry, meta) then return true end
        if not creative(e.player) and lce.consume_held_item(e.player, 1) ~= 0 then
          if old then put_stack(d, e.x, e.y, e.z, old, meta_of(d, e.x, e.y, e.z)) else put_stack(d, e.x, e.y, e.z, {count = 0, max_stack = 64}, meta_of(d, e.x, e.y, e.z)) end
          return true
        end
        -- BlockUse supplies a numeric ID, not the block key or pattern: set the same state again (the game's updateNeighborsAt wakes the comparators)
        if lce.set_block then lce.set_block(e.level, e.x, e.y, e.z, pot.key, pot.data or pot.variant or 0) end
        local key, pitch = def.insert_sound(entry.count, entry.max_stack, rnd)
        sound(e.level, e.x, e.y, e.z, key, pitch)
        puff(e.level, e.x, e.y, e.z)
        return true
      end
    end
    sound(e.level, e.x, e.y, e.z, "backport:pot_insert_fail_" .. rnd(5))   -- Java: the click that puts nothing in plays insert_fail (and wobbles the pot: not done)
    return true
  end)
  ctx.on("BlockAnalog", function(e)   -- getRedstoneSignalFromContainer, one slot: 0 empty, else 1 + floor(14 * count / the item's stack size)
    if not ctx.live() or def.KEYS[e.key] == nil then return end
    local sd = stored(dim(e), e.x, e.y, e.z)
    if not sd or sd.count <= 0 then e.signal = 0; return end
    e.signal = math.min(15, 1 + math.floor(14 * math.min(sd.count, sd.max_stack) / sd.max_stack))
  end)
  local function drop_contents(level, d, x, y, z)
    local s = stored(d, x, y, z)
    if s and s.count > 0 and not s.be then   -- a block-entity stack is dropped by the game when the block goes (onRemove); block_data stacks are ours
      local left = s.count
      while left > 0 do
        local n = math.min(left, s.max_stack)
        if not (s.tag and lce.container.drop_nbt and lce.container.drop_nbt(x, y, z, s.item, s.aux, n, s.tag) == 0) then
          lce.container.drop(x, y, z, s.item, s.aux, n)   -- (no tag, or the engine refused it: the items still come back)
        end
        left = left - n
      end
    end
    BD.remove(d, x, y, z)
    applied[d .. ":" .. x .. "," .. y .. "," .. z] = nil
    if lce.container.set_model_faces then lce.container.set_model_faces(x, y, z) end
    send_faces(nil, x, y, z, nil)
  end
  local function drop_faces(x, y, z, faces)   -- the "sherds" dynamic drop of a cracked pot: one brick / sherd for each of its four sides
    local count = {}
    for _, f in ipairs(faces) do count[f] = (count[f] or 0) + 1 end
    for f, n in pairs(count) do lce.container.drop(x, y, z, lce.resolve_item(ingredient(f)), 0, n) end
  end
  local by_id, mixed_id, tool_ids
  local function setup()
    if by_id then return end
    by_id = {}
    for key in pairs(def.KEYS) do local id = lce.resolve_block(key); if id and id > 0 then by_id[id] = key end end
    mixed_id = lce.resolve_block(KEY_M)
    tool_ids = {}
    for _, k in ipairs(TOOL_KEYS) do local n = lce.resolve_item and lce.resolve_item(k); if n and n > 0 then tool_ids[n] = true end end
  end
  -- DecoratedPotBlock.playerWillDestroy: a tool of #breaks_decorated_pots without Silk Touch cracks the pot
  local function cracks(player)
    local ok, h = pcall(Loot.held, player)
    if not ok or not h then return false, creative(player) end
    return tool_ids[h.id] == true and h.silk == 0, h.creative
  end
  ctx.on("BlockBroken", function(e)
    if not ctx.live() then return end
    setup()
    local key = by_id[e.block_id]
    if not key then return end
    local d = dim(e)
    local faces, facing
    if e.block_id == mixed_id then
      faces = def.parse_faces(BD.get(d, e.x, e.y, e.z, "faces"))
      facing = BD.get(d, e.x, e.y, e.z, "dir", 2)
    else
      local p = def.pattern_of(key, e.aux)
      faces = p and {p, p, p, p}
    end
    if faces and e.player then
      local cracked, creative_mode = cracks(e.player)
      if cracked and not creative_mode then
        -- the stock drop (the pot item) is cancelled for this break and the four sherds / bricks drop instead; without the cancel API the pot drops as before
        local suppress = lce.container.suppress_drops
        if e.block_id ~= mixed_id and not (suppress and suppress(e.block_id) == 0) then
          cracked = false
        else
          drop_faces(e.x, e.y, e.z, faces)
        end
      end
      if cracked then sound(e.level, e.x, e.y, e.z, "backport:pot_shatter_" .. rnd(5)) end
      if not cracked and not creative_mode and e.block_id == mixed_id then   -- the pot item carries its sides: "front,back,left,right"
        local str = def.format_faces(def.item_faces(faces, facing))
        local pot = lce.resolve_item(KEY_A)
        if not (lce.container.drop_tagged and pot and pot > 0 and lce.container.drop_tagged(e.x, e.y, e.z, pot, 0, 1, "faces", str) == 0) then
          drop_faces(e.x, e.y, e.z, faces)   -- no tagged drops here: the four ingredients
        end
      end
    end
    drop_contents(e.level, d, e.x, e.y, e.z)
  end)
  ctx.on("BlockPlace", function(e)   -- a pot item carrying "faces" places a mixed pot (the main-hand stack is read: the place event runs before the stack is used up)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= KEY_A then return end
    local str = lce.item_tag_get and lce.item_tag_get(e.player, "faces")
    local f = type(str) == "string" and def.parse_faces(str)
    if not f then return end
    local ps = lce.player.state(e.player)
    local facing = def.facing_of(ps and ps.yaw)
    local pos = def.place_faces(f, facing)
    local d = dim(e)
    BD.set(d, e.x, e.y, e.z, "faces", def.format_faces(pos))
    BD.set(d, e.x, e.y, e.z, "dir", facing)
    lce.set_block(e.level, e.x, e.y, e.z, KEY_M, 0)
    push_map(d, e.x, e.y, e.z, pos)
  end)
  ctx.on("BlockTick", function(e)   -- a mixed pot of a world loaded earlier: put its side pictures back in the table
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= KEY_M then return end
    local d = dim(e)
    if applied[d .. ":" .. e.x .. "," .. e.y .. "," .. e.z] then return end
    local f = def.parse_faces(BD.get(d, e.x, e.y, e.z, "faces"))
    if f then push_map(d, e.x, e.y, e.z, f); remesh(e.level, e.x, e.y, e.z) end
  end)
  -- Java DecoratedPotBlock.onProjectileHit: an impact projectile cracks the pot and destroys it (the sherds drop)
  local function shatter(level, d, x, y, z, faces)
    lce.set_block(level, x, y, z, "minecraft:air", 0)
    sound(level, x, y, z, "backport:pot_shatter_" .. rnd(5))
    drop_faces(x, y, z, faces)
    drop_contents(level, d, x, y, z)
  end
  ctx.on("ProjectileHit", function(e)   -- a (mod) projectile
    if not ctx.live() or e.entity then return end
    local x, y, z = math.floor(e.x or 0), math.floor(e.y or 0), math.floor(e.z or 0)
    local d = dim(e)
    local faces
    for _, c in ipairs({{0, 0, 0}, {-1, 0, 0}, {1, 0, 0}, {0, 0, -1}, {0, 0, 1}, {0, -1, 0}}) do
      faces = faces_at(e.level, d, x + c[1], y + c[2], z + c[3])
      if faces then x, y, z = x + c[1], y + c[2], z + c[3]; break end
    end
    if faces then shatter(e.level, d, x, y, z, faces) end
  end)
  ctx.on("BlockEntityInside", function(e)   -- an impact projectile (arrow, snowball, egg, trident, fireball, wither skull, firework rocket) in the pot's cell
    if not ctx.live() or not e.entity or not lce.container.entity_class then return end
    local cls = lce.container.entity_class(e.entity)
    if not def.impact_class(cls) then return end
    local d = dim(e)
    local faces = faces_at(e.level, d, e.x, e.y, e.z)
    if faces then shatter(e.level, d, e.x, e.y, e.z, faces) end
  end)
end

return def
