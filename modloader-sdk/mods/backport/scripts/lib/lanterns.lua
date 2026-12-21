-- Java's chain and lantern block models as JSON for lce.register_block_model (block/template_chain, template_lantern,
-- template_hanging_lantern), for any texture key, and their picture sheets. Used by the copper lanterns / chains.
local art = require("lib.art")
local A = art.c
local M = {}

function M.chain_json(tex)
  return [[{"textures": {"all": "]] .. tex .. [["}, "elements": [
  {"from": [6.5, 0, 8], "to": [9.5, 16, 8], "shade": false, "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45},
   "faces": {"north": {"uv": [3, 0, 0, 16], "texture": "#all"}, "south": {"uv": [0, 0, 3, 16], "texture": "#all"}}},
  {"from": [8, 0, 6.5], "to": [8, 16, 9.5], "shade": false, "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45},
   "faces": {"west": {"uv": [6, 0, 3, 16], "texture": "#all"}, "east": {"uv": [3, 0, 6, 16], "texture": "#all"}}}]}]]
end
-- blockstate turns of the chain per model variant (axis y, x, z = data 0, 4, 8)
M.CHAIN_ROT = {{}, {x = 90, y = 90}, {x = 90}}
M.CHAIN_BOXES = {{{6.5, 0, 6.5, 9.5, 16, 9.5}}, {{0, 6.5, 6.5, 16, 9.5, 9.5}}, {{6.5, 6.5, 0, 9.5, 9.5, 16}}}   -- Java ChainBlock: 6.5 .. 9.5
M.LANTERN_BOXES = {{{5, 0, 5, 11, 7, 11}, {6, 7, 6, 10, 9, 10}}, {{5, 1, 5, 11, 8, 11}, {6, 8, 6, 10, 10, 10}}}

function M.lantern_json(tex, hanging)
  local y0 = hanging and 1 or 0
  local cap_to = hanging and 10 or 9
  local v = hanging and 5 or 3
  return [[{"textures": {"lantern": "]] .. tex .. [["}, "elements": [
  {"from": [5, ]] .. y0 .. [[, 5], "to": [11, ]] .. (y0 + 7) .. [[, 11], "faces": {
    "down": {"uv": [0, 9, 6, 15], "texture": "#lantern"]] .. (hanging and "" or [[, "cullface": "down"]]) .. [[}, "up": {"uv": [0, 9, 6, 15], "texture": "#lantern"},
    "north": {"uv": [0, 2, 6, 9], "texture": "#lantern"}, "south": {"uv": [0, 2, 6, 9], "texture": "#lantern"},
    "west": {"uv": [0, 2, 6, 9], "texture": "#lantern"}, "east": {"uv": [0, 2, 6, 9], "texture": "#lantern"}}},
  {"from": [6, ]] .. (y0 + 7) .. [[, 6], "to": [10, ]] .. cap_to .. [[, 10], "faces": {
    ]] .. (hanging and [["down": {"uv": [1, 10, 5, 14], "texture": "#lantern"}, ]] or "") .. [["up": {"uv": [1, 10, 5, 14], "texture": "#lantern"},
    "north": {"uv": [1, 0, 5, 2], "texture": "#lantern"}, "south": {"uv": [1, 0, 5, 2], "texture": "#lantern"},
    "west": {"uv": [1, 0, 5, 2], "texture": "#lantern"}, "east": {"uv": [1, 0, 5, 2], "texture": "#lantern"}}},
  {"from": [6.5, ]] .. (hanging and 11 or 9) .. [[, 8], "to": [9.5, ]] .. (hanging and 15 or 11) .. [[, 8], "shade": false,
   "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45},
   "faces": {"north": {"uv": [14, 1, 11, ]] .. v .. [[], "texture": "#lantern"}, "south": {"uv": [11, 1, 14, ]] .. v .. [[], "texture": "#lantern"}}},
  {"from": [8, ]] .. (hanging and 10 or 9) .. [[, 6.5], "to": [8, ]] .. (hanging and 16 or 11) .. [[, 9.5], "shade": false,
   "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45},
   "faces": {"west": {"uv": [14, ]] .. (hanging and 6 or 10) .. [[, 11, 12], "texture": "#lantern"}, "east": {"uv": [11, ]] .. (hanging and 6 or 10) .. [[, 14, 12], "texture": "#lantern"}}}]}]]
end

local function grid(f)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do row[#row + 1] = f(x, y) end
    rows[#rows + 1] = table.concat(row)
  end
  return rows
end
function M.chain_art(m, l, h)
  return art.paint(grid(function(x, y)
    if x > 2 or y % 4 == 3 then return "." end
    return (x == 1) and "h" or ((y % 4 == 0) and "l" or "m")
  end), {h = A(h), l = A(l), m = A(m)})
end
function M.lantern_art(body, glow)
  return art.paint(grid(function(x, y)
    if x >= 11 and x <= 14 and ((y >= 1 and y <= 5) or (y >= 6 and y <= 12)) then return "i" end
    if x > 6 then return "." end
    if y >= 2 and y < 9 then return (x == 0 or x == 5 or y == 2 or y == 8) and "i" or "g" end
    if y < 2 then return x >= 1 and x <= 4 and "i" or "." end
    if y >= 9 and y <= 15 then return (x == 0 or x == 5 or y == 9 or y == 14) and "i" or "b" end
    return "."
  end), {i = A(body), g = A(glow), b = A(body)})
end

-- LanternBlock.getStateForPlacement / canSurvive. Java tries the two vertical directions in the order of the player's look (looking up:
-- hanging first, else standing first) and takes the first whose support holds (the centre of the face below or above,
-- including either end of a vertical chain); with neither, nothing is placed. The engine's half placement picks a state
-- from the click, so BlockPlace corrects it. A block that loses its support breaks and drops itself (BlockNeighbor).
local NOT_STURDY = {}
for _, id in ipairs({0, 6, 8, 9, 10, 11, 27, 28, 30, 31, 32, 37, 38, 39, 40, 50, 51, 55, 59, 63, 64, 65, 66, 68, 69, 70, 71, 72, 75, 76,
                     77, 78, 83, 90, 93, 94, 104, 105, 106, 115, 131, 132, 140, 141, 142, 143, 147, 148, 149, 150, 157, 171, 175, 349}) do
  NOT_STURDY[id] = true
end
-- Stock single slabs and closed trapdoors encode the upper half in bit 3, stairs in bit 2.
-- Only the flush side reaches the centre of the face. Double slabs remain full cubes.
local HALF_BIT = {}
for _, id in ipairs({44, 126, 182, 205, 312}) do HALF_BIT[id] = 8 end
for _, id in ipairs({53, 67, 108, 109, 114, 128, 134, 135, 136, 156, 163, 164, 180, 203, 291, 292, 293,
                     323, 324, 325, 326, 327, 328, 329, 330, 331, 332, 333, 334, 335, 336}) do HALF_BIT[id] = 4 end
local function stock_supports(state, hanging)
  if not state or state < 0 then return nil end   -- unavailable, distinct from air
  local id, data = state & 0xfff, state >> 12
  local bit = HALF_BIT[id]
  if id == 107 or (id >= 183 and id <= 187) then return false end -- fence gates have no stable centre
  if id == 96 or id == 167 or (id >= 274 and id <= 278) then
    if data & 4 ~= 0 then return false end -- open trapdoor
    bit = 8
  end
  if bit then return (data & bit == 0) == hanging end
  return not NOT_STURDY[id]
end
-- A mod block's face sturdiness from the engine (lce.block_info(key).solid_faces[variant + 1], API 1.34): bit 0 down, 1 up, 2 north, 3 south, 4 west,
-- 5 east are set when the block's collision completely covers that face (a full cube, a slab's flat side, a box face). nil when the engine cannot say.
local function mod_face_sturdy(st, bit)
  local info = lce.block_info and lce.block_info(st.key)
  local mask = info and info.solid_faces and info.solid_faces[((st.data or 0) & 15) + 1]
  if mask == nil then return nil end
  return (mask >> bit) & 1 == 1
end
M.mod_face_sturdy = mod_face_sturdy
-- holds(level, x, y, z, hanging, is_chain_key): the block above (hanging) or below supports the lantern
local function supports(level, x, y, z, hanging, chain_key)
  local sy = hanging and y + 1 or y - 1
  if sy < 0 or sy > 255 then return false end
  local st = lce.block_state(level, x, sy, z)
  if st then
    if chain_key and chain_key(st.key) then return ((st.data or 0) & 12) == 0 end   -- a vertical chain (axis y)
    if st.key:find("lantern", 1, true) then return false end
    local sturdy = mod_face_sturdy(st, hanging and 0 or 1)   -- the face towards the lantern: the underside of the block above / the top of the one below
    if sturdy == nil then return true end   -- no engine answer (old engine): the earlier rule, a mod block holds
    return sturdy
  end
  return stock_supports(lce.get_block(level, x, sy, z), hanging)
end
M.supports = supports

-- Existing debug.use_log only. Sample the event's world while its frame is valid.
-- Placement can precede relighting, so a later BlockUse samples the settled lantern again.
function M.light_probe(rows)
  local stock = {
    [0] = {"air", 0}, [50] = {"torch", 14}, [75] = {"unlit_redstone_torch", 0}, [76] = {"redstone_torch", 7},
    [89] = {"glowstone", 15}, [123] = {"redstone_lamp", 0}, [124] = {"lit_redstone_lamp", 15},
    [169] = {"sea_lantern", 15}, [349] = {"lantern", 15},
  }
  local levels, sources = {}, nil
  local function fixture(key)
    return key and (key:match("lantern$") or key:match("torch$"))
  end
  -- Resolve after registration, on the first removal callback. At this point
  -- the cell can already be air and only the event knows the original ID.
  local function original(id)
    local vanilla = stock[id]
    if vanilla and vanilla[2] > 0 then return "minecraft:" .. vanilla[1] end
    if not sources then
      sources = {}
      for key, light in pairs(levels) do
        if light > 0 and fixture(key) then
          local n = lce.resolve_block(key)
          if n and n > 0 then sources[n] = key end
        end
      end
    end
    return sources[id]
  end
  for _, row in ipairs(rows) do
    if row.kind == "block" then levels[row.entry.key] = row.entry.light_emission or 0 end
  end
  return function(ev, e, st)
    local manual = ev == "sample"
    if not manual and not e.level then return end
    if not lce.world or not lce.world.light_at then return "Light readings unavailable" end
    local after = ev == "BlockBroken" or ev == "BlockNeighbor"
    local removed = after and original(e.block_id)
    if after and not removed then return end
    local x, y, z = e.x, e.y, e.z
    if y < 0 or y > 255 or math.abs(x) > 30000000 or math.abs(z) > 30000000 then return "Position outside light query range" end
    local state = lce.get_block(e.level, x, y, z)
    if not state or state < 0 then return "Block unavailable" end
    local id, data = state & 0xfff, state >> 12
    if after and id == e.block_id then return end -- neighbouring change, light still in place
    if (manual or after) and not stock[id] then st = lce.block_state(e.level, x, y, z) end
    local key = stock[id] and "minecraft:" .. stock[id][1] or st and st.key
    if not manual and not removed and not fixture(key) then return end
    local expected = stock[id] and stock[id][2] or levels[key]
    local function sample(a, b)
      if math.abs(a) > 30000000 or math.abs(b) > 30000000 then return "-" end
      local light, status = lce.world.light_at(a, y, b)
      if not light then return "err" .. tostring(status) end
      return ("%d/%d"):format(light.block, light.sky)
    end
    local line = ("%s id=%d data=%d at=%d,%d,%d expected=%s block/sky center=%s N=%s E=%s S=%s W=%s"):format(
      key or "unknown", id, data, x, y, z, expected or "?", sample(x, z), sample(x, z - 1), sample(x + 1, z), sample(x, z + 1), sample(x - 1, z))
    if removed then
      line = line .. (" removed=%s:%d"):format(removed, e.block_id)
      -- A neighbour notification carries no old variant. BlockBroken does.
      if ev == "BlockBroken" and e.aux then line = line .. " variant=" .. e.aux end
    end
    lce.log("BACKPORT lantern " .. ev .. " " .. line)
    return line
  end
end

-- lantern_key(key) -> true for this feature's lantern blocks; chain_key(key) -> true for chains that may hold one
function M.install_rule(ctx, lantern_key, chain_key)
  -- Java 26.3 marks chains, but not lanterns, requiresCorrectToolForDrops.
  -- Keep metal and the native pickaxe path. Snapshot an empty hand before wear
  -- can break a tool, then pay only for the matching successful removal.
  local pending
  ctx.on("BlockBreak", function(e)
    pending = nil
    if not ctx.live() or not e.level or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.id ~= e.block_id or not lantern_key(st.key) then return end
    local ps = lce.player.state(e.player)
    if not ps or (ps.gamemode ~= "survival" and ps.gamemode ~= 0) or not ps.selected_slot then return end
    local held = lce.player.get_slot(e.player, ps.selected_slot)
    if held and held.item_id == 0 then
      pending = {key = st.key, id = st.id, x = e.x, y = e.y, z = e.z, player = e.player, level = e.level}
    end
  end)
  ctx.on("BlockBroken", function(e)
    local p = pending
    pending = nil
    if p and ctx.live() and p.id == e.block_id and p.x == e.x and p.y == e.y and p.z == e.z
        and p.level == e.level and p.player == e.player then
      lce.drop_item(e.level, e.x, e.y, e.z, p.key, 1)
    end
  end)
  ctx.on("WorldUnload", function() pending = nil end)
  ctx.on("BlockPlace", function(e)
    if not ctx.live() or not e.level then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or not lantern_key(st.key) then return end
    local ps = e.player and lce.player.state(e.player)
    local up_first = ps and type(ps.pitch) == "number" and ps.pitch < 0   -- Minecraft pitch: negative looks up
    local order = up_first and {true, false} or {false, true}
    local unknown = false
    for _, hanging in ipairs(order) do
      local held = supports(e.level, e.x, e.y, e.z, hanging, chain_key)
      if held == nil then unknown = true end
      if held then
        local want = hanging and 1 or 0
        if (st.data or 0) & 15 ~= want then lce.set_block(e.level, e.x, e.y, e.z, st.key, want) end
        return
      end
    end
    if unknown or lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0) ~= 0 then return end
    if ps and ps.gamemode ~= 1 and ps.gamemode ~= "creative" then lce.give_item(e.player, st.key, 1) end
  end)
  ctx.on("BlockNeighbor", function(e)
    if not ctx.live() or not e.level then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or not lantern_key(st.key) then return end
    if supports(e.level, e.x, e.y, e.z, ((st.data or 0) & 15) == 1, chain_key) ~= false then return end
    if lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0) ~= 0 then return end
    lce.drop_item(e.level, e.x, e.y, e.z, st.key, 1)
  end)
end

return M
