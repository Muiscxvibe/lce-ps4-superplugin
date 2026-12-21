-- Hanging signs (Java CeilingHangingSignBlock / WallHangingSignBlock + HangingSignItem), drawn as Java's block models, with the game's sign block entity
-- for the text. Per wood: the item "<w>_hanging_sign" and three blocks that have no item and drop it:
--   "<w>_hanging_sign_block"           ceiling, straight chains   (the game's StandingSignBlock class: data = the 16 rotations, as a standing sign)
--   "<w>_hanging_sign_attached_block"  ceiling, V chains          (Java attached = true: placed under a block that is not a full face, or while sneaking)
--   "<w>_wall_hanging_sign_block"      wall hanging               (the game's WallSignBlock class: data = facing 2 north 3 south 4 west 5 east)
-- The class gives the block entity (four text lines, saved with the chunk) and the text screen; the stock board is drawn from a fully transparent
-- sheet (board_texture) and the text is moved onto Java's board by the sign renderer wrapper (blocks195). The board is Java's model (chains + plank)
-- through the model path, picture = terrain texture "<w>_hanging_sign" (Java block/<wood>_hanging_sign.png).
-- Data -> model: the stock standing sign data d turns the text; the model of rotation r = (d + 8) & 15 (d = 8 faces the player who looks south).
-- Placement is the item's (use-on): Java HangingSignItem = StandingAndWallBlockItem: for the directions the player looks in, nearest first, skip down;
-- up = the ceiling sign, a side = the wall sign when it can hang; the first that can survive wins. Survival rules: Java canSurvive.
local HM = require("lib.hanging_models")
local D = require("lib.blockdef")
local M = {}

-- rotation r (0..15) -> {model index 0..3, blockstate y quarter turns 0..3}
local function rot_model(r) return r % 4, r // 4 end
-- stock data d -> Java rotation r (the model that shows it)
function M.rotation_of_data(d) return (d + 8) & 15 end
function M.data_of_rotation(r) return (r + 8) & 15 end
function M.segment(yaw) return math.floor(yaw * 16 / 360 + 0.5) & 15 end   -- RotationSegment.convertToSegment(yaw)
-- stock SignItem data of a standing sign for a player yaw: faces the player
function M.data_for_yaw(yaw) return math.floor((yaw + 180) * 16 / 360 + 0.5) & 15 end

-- Java shapes (1/16): the board 14 x 10 x 2, along x for rotations 0 (and 8), along z for rotation 4 (and 12), the diagonal ones use the
-- nearest axis; chains are inside the cell's top. Only the outline / pick box: hanging signs have no collision.
local function board_box(r)
  local q = r % 8
  if q == 0 or q == 1 or q == 7 then return {1, 0, 7, 15, 10, 9} end
  if q == 3 or q == 4 or q == 5 then return {7, 0, 1, 9, 10, 15} end
  return {2, 0, 2, 14, 10, 14}
end
local WALL_BOX = {   -- data 2 north, 3 south, 4 west, 5 east: the board across the facing axis plus the beam on the top
  [2] = {0, 0, 6, 16, 16, 10}, [3] = {0, 0, 6, 16, 16, 10}, [4] = {6, 0, 0, 10, 16, 16}, [5] = {6, 0, 0, 10, 16, 16},
}

-- spec = {id = "oak", name = "Oak", planks, logs = {item cells for the recipe}, tex = terrain key, icon = items key, rgb}
function M.add(def, spec)
  def.textures, def.items, def.blocks, def.models, def.recipes = def.textures or {}, def.items or {}, def.blocks or {}, def.models or {}, def.recipes or {}
  local w = spec.id
  local item = "backport:" .. w .. "_hanging_sign"
  local keys = {ceiling = item .. "_block", attached = "backport:" .. w .. "_hanging_sign_attached_block", wall = "backport:" .. w .. "_wall_hanging_sign_block"}
  def.items[#def.items + 1] = {key = item, name = spec.name .. " Hanging Sign", texture = spec.icon, creative_tab = "minecraft:decorations", use_on_prompt = true, max_stack = 16}
  local function base(key, class)
    local b = D.block(key, spec.name .. " Hanging Sign", {hardness = 1000, resistance = 1000, tool = "axe", material = 1, sound = 1,
      texture = spec.tex, tab = "minecraft:decorations"})
    b.shape, b.no_item, b.drop, b.board_texture = class, true, item, "backport:hanging_sign_hidden"
    b.no_collision = true
    b.variants, b.variant_boxes = {}, {}
    return b
  end
  for _, kind in ipairs({"ceiling", "attached"}) do
    local b = base(keys[kind], "sign")
    for d = 0, 15 do
      local r = M.rotation_of_data(d)
      b.variants[d + 1] = d == 0 and {} or {name = spec.name .. " Hanging Sign"}
      b.variant_boxes[d + 1] = {board_box(r)}
      local mi, turns = rot_model(r)
      local json = (kind == "ceiling" and HM["ceiling_" .. mi] or HM["attached_" .. mi]):format(spec.tex, spec.tex)
      def.models[#def.models + 1] = {block = keys[kind], layer = "cutout", variant = d, json = json, y = turns * 90}
    end
    def.blocks[#def.blocks + 1] = b
  end
  local wb = base(keys.wall, "wall_sign")
  for d = 0, 5 do
    wb.variants[d + 1] = d == 0 and {} or {name = spec.name .. " Hanging Sign"}
    wb.variant_boxes[d + 1] = {WALL_BOX[d] or WALL_BOX[3]}
    -- blockstate: facing south = y 0, west 90, north 180, east 270
    local y = ({[3] = 0, [4] = 90, [2] = 180, [5] = 270})[d] or 0
    def.models[#def.models + 1] = {block = keys.wall, layer = "cutout", variant = d, json = HM.wall:format(spec.tex, spec.tex), y = y}
  end
  def.blocks[#def.blocks + 1] = wb
  -- Java: 2 chains over 6 stripped logs -> 6 hanging signs
  local C = "backport:iron_chain"
  local L = spec.logs
  def.recipes[#def.recipes + 1] = {key = item, result = item, count = 6, width = 3, height = 3, cells = {C, false, C, L, L, L, L, L, L}}
  return keys
end

-- ---- placement rules (pure: `get(dx, dy, dz)` -> "air" | "solid" | "chain" | "hanging" (a hanging sign block) | "other", relative to the cell) ----
-- Block.canSupportCenter(above, DOWN): a full block, a chain
function M.ceiling_survives(get) local a = get(0, 1, 0); return a == "solid" or a == "chain" end
-- WallHangingSignBlock.canSurvive: one of the two blocks beside the sign (across its facing) holds it: a sturdy block or another wall hanging sign
-- facing 2 north 3 south 4 west 5 east; the beams run across the facing axis
local BEAM = {[2] = {{1, 0, 0}, {-1, 0, 0}}, [3] = {{1, 0, 0}, {-1, 0, 0}}, [4] = {{0, 0, 1}, {0, 0, -1}}, [5] = {{0, 0, 1}, {0, 0, -1}}}
function M.wall_survives(get, facing)
  for _, s in ipairs(BEAM[facing]) do
    local c = get(s[1], s[2], s[3])
    if c == "solid" or c == "hanging_wall" then return true end
  end
  return false
end
-- StandingAndWallBlockItem order: the six directions by how well the player looks that way; down is skipped; the first that works wins
local DIRS = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}   -- 0 down 1 up 2 north 3 south 4 west 5 east
function M.look_order(yaw, pitch)
  local ry, rp = math.rad(yaw or 0), math.rad(pitch or 0)
  local l = {-math.sin(ry) * math.cos(rp), -math.sin(rp), math.cos(ry) * math.cos(rp)}   -- yaw 0 looks south (+z); pitch > 0 looks down
  local order = {}
  for i = 1, 6 do order[#order + 1] = {i - 1, DIRS[i][1] * l[1] + DIRS[i][2] * l[2] + DIRS[i][3] * l[3]} end
  table.sort(order, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  local out = {}
  for _, o in ipairs(order) do out[#out + 1] = o[1] end
  return out
end
-- the facing of a wall hanging sign for a click on `face` (WallHangingSignBlock.getStateForPlacement): the first looking direction that is
-- horizontal and not on the clicked face's axis, turned around
local OPP = {[2] = 3, [3] = 2, [4] = 5, [5] = 4}
local function axis_of(d) if d == 2 or d == 3 then return "z" elseif d == 4 or d == 5 then return "x" end return "y" end
function M.wall_facings(order, face)
  local out = {}
  for _, d in ipairs(order) do
    if d >= 2 and axis_of(d) ~= axis_of(face) then out[#out + 1] = OPP[d] end
  end
  return out
end
-- the placement: returns "ceiling" | "wall", facing  (nil when nothing can hang there). `survive_wall(facing)` / `survive_ceiling()` are the checks.
function M.choose(order, face, survive_ceiling, survive_wall)
  for _, d in ipairs(order) do
    if d == 1 then
      if survive_ceiling() then return "ceiling" end
    elseif d >= 2 and axis_of(d) ~= axis_of(face) then
      if survive_wall(OPP[d]) then return "wall", OPP[d] end
    end
  end
  return nil
end

return M
