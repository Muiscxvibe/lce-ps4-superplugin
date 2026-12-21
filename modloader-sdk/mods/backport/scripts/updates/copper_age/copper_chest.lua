-- Java 1.21.9 copper chest: eight blocks (four oxidation stages, plain and waxed; Java names, hardness 3, blast resistance 6) that are
-- the game's own ChestBlock (`storage_slots = 27`: ChestBlockEntity, the 3-row chest screen, hoppers, comparators and the crafter /
-- copper golem transport reach it like any chest; two of the same block side by side open as a 54-slot double chest).
-- Not Java: the block is drawn as a copper cube with a latch on every side (a mod storage block has no chest model, no lid animation) and
-- uses the wood material and wood sounds (the 27-slot kind requires it), so it breaks with an axe like a chest.
-- Ageing follows lib/copper.lua (random ticks, honeycomb, axe); the contents move to the new block with the swap, so oxidising never
-- empties or drops a chest. Recipe (Java): 8 copper ingots around a chest; a chest and honeycomb -> the waxed one, at every stage.
local C = require("lib.copper")
local D = require("lib.blockdef")
local A = require("lib.art")
local BASE = "copper_chest"
local def = {
  id = "copper_chest", update = "copper_age", java = "1.21.9", title = "Copper chest", default = true,
  needs = {"copper", "honeycomb"}, textures = {}, blocks = {}, recipes = {},
}
local KIND = C.kinds({BASE})
-- top: a frame round a plate; side: the same frame with the latch
local function top_art(stage)
  return A.paint(C.grid(function(x, y)
    if x == 0 or y == 0 or x == 15 or y == 15 then return "d" end
    if x == 1 or y == 1 or x == 14 or y == 14 then return "h" end
    if (x + y) % 7 == 0 then return "l" end
    return "m"
  end), C.shade(stage))
end
local function side_art(stage)
  return A.paint(C.grid(function(x, y)
    if x == 0 or y == 0 or x == 15 or y == 15 then return "d" end
    if y == 5 and x > 0 and x < 15 then return "d" end          -- the lid seam
    if x >= 7 and x <= 8 and y >= 4 and y <= 8 then return "h" end   -- the latch
    if x == 1 or x == 14 then return "l" end
    return ((x + y) % 5 == 0) and "l" or "m"
  end), C.shade(stage))
end
for stage = 0, 3 do
  def.textures[#def.textures + 1] = D.tex("backport:" .. C.STAGES[stage + 1] .. "copper_chest_top", top_art(stage))
  def.textures[#def.textures + 1] = D.tex("backport:" .. C.STAGES[stage + 1] .. "copper_chest_side", side_art(stage))
  for _, waxed in ipairs({false, true}) do
    local prefix = "backport:" .. C.STAGES[stage + 1] .. "copper_chest_"
    local b = D.block(C.key(BASE, stage, waxed), C.name("Copper Chest", stage, waxed), {hardness = 3000, resistance = 6000, material = 1, sound = 1,
      tool = "axe",   -- Java: pickaxe + needs_stone_tool, but a 27-slot storage block must be wood (MODDING.md storage_slots): open, checked by tools/oracle
      texture = {up = prefix .. "top", down = prefix .. "top", north = prefix .. "side", south = prefix .. "side",
                              east = prefix .. "side", west = prefix .. "side"}, tab = "minecraft:decorations"})
    b.storage_slots = 27
    if not waxed and stage < 3 then b.random_tick = true end
    def.blocks[#def.blocks + 1] = b
  end
  def.recipes[#def.recipes + 1] = {key = C.key(BASE, stage, true), result = C.key(BASE, stage, true), count = 1, shapeless = true,
    cells = {C.key(BASE, stage, false), "backport:honeycomb"}}
end
local I = "backport:copper_ingot"
def.recipes[#def.recipes + 1] = {key = "backport:copper_chest", result = "backport:copper_chest", count = 1, width = 3, height = 3,
  cells = {I, I, I, I, "minecraft:chest", I, I, I, I}}
def.KIND = KIND
def.SLOTS = 27

local function write_ok(status) return status == nil or status == 0 or status == true end
-- Read and write the ChestBlockEntity's own Items list. container_get/set only
-- exposes id, aux and count (it strips per-stack tags), and for double chests
-- addresses a combined 54-slot view. Block NBT stays local to this chest half
-- and carries every ItemStack tag through a split or a new pairing.
local function block_nbt_target(e) return {x = e.x, y = e.y, z = e.z} end
local function read_items(e)
  if not lce.nbt or not lce.nbt.get then return nil end
  local items, status = lce.nbt.get(block_nbt_target(e), "Items")
  if not write_ok(status) or type(items) ~= "string" or not items:match("^%s*%[") or not items:match("%]%s*$") then return nil end
  return items
end
local function write_items(e, items)
  return lce.nbt and lce.nbt.merge and write_ok(lce.nbt.merge(block_nbt_target(e), "{Items:" .. items .. "}"))
end
local function read_name(e)
  if not lce.nbt or not lce.nbt.get then return nil, false end
  local name, status = lce.nbt.get(block_nbt_target(e), "CustomName")
  if status == -10 then return nil, true end -- LCE_E_NOTFOUND: unnamed chest
  if not write_ok(status) or type(name) ~= "string" then return nil, false end
  return name, true -- SNBT string, including its quoting/escaping
end
local function write_name(e, name)
  local current, ok = read_name(e)
  if not ok then return false end
  if current == name then return true end
  if name == nil then
    if not lce.nbt.remove or not write_ok(lce.nbt.remove(block_nbt_target(e), "CustomName")) then return false end
  else
    if not lce.nbt.merge or not write_ok(lce.nbt.merge(block_nbt_target(e), "{CustomName:" .. name .. "}")) then
      -- The load hook can apply the new name and still report an error.
      return read_name(e) == name
    end
  end
  return read_name(e) == name
end
local function is_empty_items(items) return type(items) == "string" and items:match("^%s*%[%s*%]%s*$") ~= nil end
local function restore_original(e, st, saved)
  local current = lce.block_state(e.level, e.x, e.y, e.z)
  if not current or not KIND[current.key] then return false end
  local contents = read_items(e)
  if not contents then return false end
  local name, name_ok = read_name(e)
  if not name_ok then return false end
  if current.key ~= st.key or current.data ~= st.data then
    -- A merge can install the full inventory and still report failure. Never
    -- replace that block while stocked: the old chest would spill a second copy.
    if not is_empty_items(contents) then
      if contents ~= saved.items then return false end
      write_items(e, "[]")
      if not is_empty_items(read_items(e)) then return false end
    end
    lce.set_block(e.level, e.x, e.y, e.z, st.key, st.data)
    current = lce.block_state(e.level, e.x, e.y, e.z)
    if not current or not KIND[current.key] then return false end
    contents = read_items(e)
  end
  -- Restore into the surviving half even when the state rollback was refused.
  if contents ~= saved.items then
    if not is_empty_items(contents) then return false end
    write_items(e, saved.items)
    if read_items(e) ~= saved.items then return false end
  end
  -- set_block creates a fresh block entity, so read its current name again
  -- after any rollback instead of comparing against the pre-swap value.
  name, name_ok = read_name(e)
  if not name_ok then return false end
  if name ~= saved.name and not write_name(e, saved.name) then return false end
  return read_items(e) == saved.items and read_name(e) == saved.name
end
function def.swap(e, st, key)
  if not lce.set_block or not lce.block_state or not lce.nbt or not lce.nbt.get or not lce.nbt.merge then return false end
  local current = lce.block_state(e.level, e.x, e.y, e.z)
  if not current or current.key ~= st.key or current.data ~= st.data then return false end
  local saved = read_items(e)
  if not saved then return false end
  local name, name_ok = read_name(e)
  if not name_ok then return false end
  saved = {items = saved, name = name}
  if not write_items(e, "[]") then
    restore_original(e, st, saved) -- the merge may have changed the block entity before reporting an error
    return false
  end
  local cleared = read_items(e)
  if not is_empty_items(cleared) then restore_original(e, st, saved); return false end
  current = lce.block_state(e.level, e.x, e.y, e.z)
  if not current or current.key ~= st.key or current.data ~= st.data then
    restore_original(e, st, saved)
    return false
  end

  local status = lce.set_block(e.level, e.x, e.y, e.z, key, st.data)
  local replaced = lce.block_state(e.level, e.x, e.y, e.z)
  if not write_ok(status) or not replaced or replaced.key ~= key or replaced.data ~= st.data then
    restore_original(e, st, saved)
    return false
  end
  if not write_items(e, saved.items) or read_items(e) ~= saved.items or not write_name(e, saved.name) then
    -- A state write succeeded but the inventory load failed. Recreate the old
    -- block entity, then retry its exact NBT. Never fall back to tagless slots.
    restore_original(e, st, saved)
    return false
  end
  return true
end

-- WeatheringCopperChestBlock.randomTick: `!state.getValue(TYPE).equals(RIGHT)` and `getEntitiesWithContainerOpen().isEmpty()`.
-- The half of a double chest is Java's chest TYPE, which follows from the geometry (ChestBlock.getChestType): the chest whose partner is on its
-- clockwise side (facing.getClockWise()) is the LEFT half, the one whose partner is on its counter-clockwise side is the RIGHT half; only the
-- same block with the same facing pairs. 1.95 chest data: 2 north (-z), 3 south (+z), 4 west (-x), 5 east (+x); facing = data.
local STEP = {[2] = {0, -1}, [3] = {0, 1}, [4] = {-1, 0}, [5] = {1, 0}}
local CW, CCW = {[2] = 5, [5] = 3, [3] = 4, [4] = 2}, {[2] = 4, [4] = 3, [3] = 5, [5] = 2}
local function partner_at(e, st, dir)
  local step = dir and STEP[dir]
  if not step then return nil end
  local o = lce.block_state(e.level, e.x + step[1], e.y, e.z + step[2])
  if o and o.key == st.key and o.data == st.data then return e.x + step[1], e.z + step[2] end
  return nil
end
function def.is_right_half(e, st)
  if partner_at(e, st, CW[st.data]) then return false end
  return partner_at(e, st, CCW[st.data]) ~= nil
end

-- Who has which chest open. The loader reports ContainerOpen / ContainerClose without a position, so a player's click on a copper chest is
-- remembered (for two server ticks) and the next "chest" menu that player opens is that chest. A double chest is open as both halves
-- (CompoundContainer.startOpen counts on both block entities).
local open_by_player, pending, now = {}, {}, 0
local function cell(level, x, y, z) return tostring(level) .. "|" .. x .. "|" .. y .. "|" .. z end
function def.is_open(e, st)
  local mine = {[cell(e.level, e.x, e.y, e.z)] = true}
  for _, dir in ipairs({CW[st.data], CCW[st.data]}) do
    local px, pz = partner_at(e, st, dir)
    if px then mine[cell(e.level, px, e.y, pz)] = true end
  end
  for _, o in pairs(open_by_player) do
    for _, c in ipairs(o) do if mine[c] then return true end end
  end
  return false
end
function def.can_tick(e, st) return not def.is_right_half(e, st) and not def.is_open(e, st) end

function def.behaviour(ctx)
  C.behaviour(ctx, KIND, nil, def.swap, def.can_tick)
  ctx.on("ServerTick", function() now = now + 1 end)
  ctx.on("BlockUse", function(e)
    if not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if st and KIND[st.key] then
      local cells = {cell(e.level, e.x, e.y, e.z)}
      for _, dir in ipairs({CW[st.data], CCW[st.data]}) do
        local px, pz = partner_at(e, st, dir)
        if px then cells[#cells + 1] = cell(e.level, px, e.y, pz) end
      end
      pending[e.player] = {cells = cells, tick = now}
    else
      pending[e.player] = nil
    end
  end)
  ctx.on("ContainerOpen", function(e)
    local p = e.player and pending[e.player]
    pending[e.player or 0] = nil
    if p and now - p.tick <= 2 and (e.menu == nil or e.menu == "chest") then open_by_player[e.player] = p.cells end
  end)
  ctx.on("ContainerClose", function(e) if e.player then open_by_player[e.player] = nil end end)
  ctx.on("PlayerLeave", function(e) if e.player then open_by_player[e.player], pending[e.player] = nil, nil end end)
  ctx.on("WorldUnload", function() open_by_player, pending = {}, {} end)
end

return def
