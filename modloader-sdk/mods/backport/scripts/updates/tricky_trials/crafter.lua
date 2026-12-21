-- Java 1.21 crafter (CrafterBlock): a block with the 3x3 inventory of a dispenser (storage_slots = 9). A rising redstone edge
-- (hasNeighborSignal) sets TRIGGERED and, 4 ticks later, crafts: the game's own matcher (lce.recipe.match, stock and mod recipes)
-- looks at the nine slots, the result goes into the container in front of it (any loot-container block entity: dispenser, dropper, chest, barrel, hopper, shulker box; merged into stacks, then the first empty slot) or is
-- dropped there, a milk bucket / honey bottle ingredient leaves its empty bucket / bottle the same way, and one item is taken from
-- every filled slot. No matching recipe: only the fail sound (Java's levelEvent 1050; 1049 is the craft: block.crafter.craft / fail, private Java audio through lce.play_sound, silent without it).
-- The scheduled craft does not look at the signal again (CrafterBlock.tick): a pulse of any length crafts once.
-- Data value = the way it faces (D U N S W E, set by the placement); bit 3 = TRIGGERED, as the dispenser.
-- Disabled slots: the stock dispenser screen is a Flash scene with no per-slot toggle, so a disabled slot holds a Disabled Slot marker
-- (an item, shown with its X, as Java shows the X): a marked slot is ignored by the recipe, never used up, and blocks hoppers and other
-- inserters because it is occupied. Java toggles a slot by clicking it with an empty hand: the ContainerClick event (lce:container_click,
-- the dispenser menu's click on the server) does the same here: an empty slot clicked with an empty cursor takes the marker, a click on a
-- marker with an empty cursor removes it, and every click on a marker is swallowed (it is never picked up, quick-moved or swapped).
-- Level events 1049 / 1050 / 2010 play the crafter
-- sounds and the output puff. Crafters need no tracking: the TRIGGERED bit lives in the block data and survives a reload, and the scheduled craft
-- is saved per dimension on WorldUnload (ticks left) and restored when the dimension is seen again. The comparator reads the number of filled slots (a marker counts as one), as Java's filled + disabled.
-- The front, back and sides turn with the facing (blocks195 b195_facing_face_slot); the front shows crafter_front_on while TRIGGERED.
-- Not here: the crafting animation block state.
local D = require("lib.blockdef")
local Levels = require("lib.levels")
local art = require("art.blocks")
local K = "backport:crafter"
local DIRS = {[0] = {0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
local TRIGGERED, DELAY = 8, 4

local art_i = require("lib.art")
local MARK = "backport:crafter_slot_marker"
local MARK_ART = art_i.paint({
  "................", "..oooooooooooo..", ".orrdddddddddro.", ".odrrdddddddrdo.", ".oddrrdddddrddo.", ".odddrrdddrdddo.",
  ".oddddrrdrddddo.", ".odddddrrdddddo.", ".oddddrrdrddddo.", ".odddrrdddrdddo.", ".oddrrdddddrrdo.", ".odrrdddddddrro.",
  ".orrdddddddddro.", "..oooooooooooo..", "................", "................",
}, {o = art_i.c(0x262626), d = art_i.c(0x6b6b6b), r = art_i.c(0xd23a3a)})
local def = {
  id = "crafter", update = "tricky_trials", java = "1.21", title = "Crafter", default = true,
  textures = {D.tex("backport:crafter_top", art.chiseled(0x8a8780)), D.tex("backport:crafter_side", art.tiles(0x7d7a74)),
              D.tex("backport:crafter_bottom", art.chiseled(0x6a6863)), D.tex("backport:crafter_front", art.chiseled(0x9a8a6a)),
              D.tex("backport:crafter_front_on", art.chiseled(0xd6b15a))},   -- the "_on" picture is the front while TRIGGERED (blocks195)
  blocks = {}, recipes = {},
  items = {{key = MARK, name = "Disabled Slot", texture = MARK, creative_tab = "minecraft:redstone", max_stack = 1}},
}
def.textures[#def.textures + 1] = {key = MARK, atlas = "items", art = MARK_ART}
local b = D.block(K, "Crafter", {hardness = 1500, resistance = 3500, material = 0, sound = 1, tier = 2, tab = "minecraft:redstone",
  texture = {up = "backport:crafter_top", down = "backport:crafter_bottom", north = "backport:crafter_front", south = "backport:crafter_south",
             east = "backport:crafter_side", west = "backport:crafter_west"}})   -- Java north_up: its own picture on every side
b.storage_slots = 9
b.comparator_slots = true   -- Java CrafterBlock: the comparator reads the number of filled (and disabled = marked) slots
b.placement = 4   -- LCE_PLACE_FACING_6: the data value is the way it faces
def.blocks[1] = b
local I, R, T, DR = "minecraft:iron_ingot", "minecraft:redstone", "minecraft:crafting_table", "minecraft:dropper"
def.recipes[1] = {key = "backport:crafter", result = K, count = 1, width = 3, height = 3, cells = {I, I, I, I, T, I, R, DR, R}}
def.recipes[2] = {key = MARK, result = MARK, count = 4, shapeless = true, cells = {R, "minecraft:stick"}}

-- env: get(x,y,z,slot) -> {item,aux,count}; set(x,y,z,slot,item,aux,count); add(x,y,z,item,aux,count) -> how many did not fit (nil: no
-- container there); drop(x,y,z,item,aux,count); match(cells) -> {item,aux,count}|nil; remainder(item) -> item id or nil (the empty container
-- an ingredient leaves); marker = the Disabled Slot item id; event(type,x,y,z,data) plays a level event (optional).
-- Returns "crafted" or "nothing" (no recipe, or an unreadable container).
function def.craft(env, x, y, z, facing)
  local dir = DIRS[facing]
  if not dir then return "nothing" end
  local slots, cells = {}, {}
  for i = 0, 8 do
    local st = env.get(x, y, z, i)
    if not st then return "nothing" end
    slots[i] = st
    if st.count > 0 and st.item == env.marker then st = {item = 0, aux = 0, count = 0, disabled = true}; slots[i] = st end   -- a disabled slot is empty to the recipe
    cells[i + 1] = st.count > 0 and st or false
  end
  local result = env.match(cells)
  local event = env.event or function() end
  local sound = env.sound or function() end
  if not result or result.count < 1 then event(1050, x, y, z, 0); sound("backport:crafter_fail", x, y, z); return "nothing" end
  local fx, fy, fz = x + dir[1], y + dir[2], z + dir[3]
  local function deliver(item, aux, count)   -- CrafterBlock.dispenseItem: the container in front first (merging), the rest dropped there
    local left = env.add(fx, fy, fz, item, aux, count)
    if left == nil then left = count end   -- no container in front
    if left > 0 then env.drop(fx, fy, fz, item, aux, left) end
  end
  deliver(result.item, result.aux, result.count)
  event(1049, x, y, z, 0)
  sound("backport:crafter_craft", x, y, z)
  event(2010, x, y, z, facing)
  for i = 0, 8 do   -- Recipe.getRemainingItems
    local left = slots[i].count > 0 and env.remainder(slots[i].item)
    if left then deliver(left, 0, 1) end
  end
  for i = 0, 8 do   -- one item from every filled slot
    local st = slots[i]
    if st.count > 0 then env.set(x, y, z, i, st.item, st.aux, st.count - 1) end
  end
  return "crafted"
end

function def.behaviour(ctx)
  local pending, tick, ids = {}, 0, nil
  local function id() if not ids then ids = lce.resolve_block(K) end return ids end
  local env
  local function get_env()
    if env then return env end
    local rem = {}
    local function add(from, to) local f, t = lce.resolve_item(from), lce.resolve_item(to); if f and f > 0 and t and t > 0 then rem[f] = t end end
    add("minecraft:milk_bucket", "minecraft:bucket"); add("backport:honey_bottle", "minecraft:glass_bottle")
    env = {
      get = function(x, y, z, s) return lce.container.get(x, y, z, s) end,
      set = function(x, y, z, s, i, a, c) return lce.container.set(x, y, z, s, i, a, c) end,
      add = function(x, y, z, i, a, c) return (lce.container.add(x, y, z, i, a, c)) end,
      event = function(t, x, y, z, d) return lce.container.level_event(t, x, y, z, d) end,
      sound = function(name, x, y, z) if lce.play_sound then pcall(lce.play_sound, nil, x, y, z, name) end end,   -- Java levelEvent 1049 / 1050 (private Java audio, silent without it)
      marker = lce.resolve_item(MARK),
      drop = function(x, y, z, i, a, c) return lce.container.drop(x, y, z, i, a, c) end,
      match = function(cells) return (lce.recipe.match(cells)) end,
      remainder = function(item) return rem[item] end,
    }
    return env
  end
  local function me(e)   -- the block under an event: its state data, or nil when it is not a crafter
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if st and st.key == K then return st end
  end
  -- the scheduled craft survives a reload: saved per dimension with the ticks left, restored when the dimension is first seen again
  Levels.on_new(function(level, dim)
    local saved = lce.store.get("crafter:" .. dim)
    if type(saved) ~= "table" then return end
    lce.store.set("crafter:" .. dim, nil)
    for _, p in ipairs(saved) do
      local k = p.x .. "," .. p.y .. "," .. p.z
      if not pending[k] then pending[k] = {x = p.x, y = p.y, z = p.z, due = tick + (p.left or 0), level = level, dim = dim} end
    end
  end)
  ctx.on("WorldUnload", function()
    if not ctx.live() then return end
    local by = {}
    for _, p in pairs(pending) do
      if p.dim then by[p.dim] = by[p.dim] or {}; table.insert(by[p.dim], {x = p.x, y = p.y, z = p.z, left = math.max(0, p.due - tick)}) end
    end
    for _, dim in pairs(Levels.dims) do lce.store.set("crafter:" .. dim, by[dim]) end
    pending = {}
  end)
  ctx.on("BlockNeighbor", function(e)
    if not ctx.live() or e.block ~= id() then return end
    local dim = Levels.touch(e.level)
    local st = me(e)
    if not st then return end
    local _, powered = lce.world.redstone(e.x, e.y, e.z)
    local triggered = st.data & TRIGGERED ~= 0
    local k = e.x .. "," .. e.y .. "," .. e.z
    if powered and not triggered then
      lce.set_block(e.level, e.x, e.y, e.z, K, st.data | TRIGGERED)
      if not pending[k] then pending[k] = {x = e.x, y = e.y, z = e.z, due = tick + DELAY, level = e.level, dim = dim} end   -- scheduleTick keeps the first of a duplicate
    elseif not powered and triggered then
      lce.set_block(e.level, e.x, e.y, e.z, K, st.data & ~TRIGGERED)   -- the scheduled tick stays: a pulse shorter than 4 ticks still crafts (Java)
    end
  end)
  ctx.on("ContainerClick", function(e)
    if not ctx.live() or not e.has_container or e.container_slot < 0 or e.container_slot > 8 then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not (st and st.key == K) then return end
    local mark = get_env().marker
    if not mark or mark <= 0 then return end
    if e.item == mark then   -- a disabled slot
      if e.carried == 0 and e.click_type == 0 then lce.container.set(e.x, e.y, e.z, e.container_slot, 0, 0, 0) end
      return true
    end
    if e.item == 0 and e.carried == 0 and e.click_type == 0 then   -- an empty slot, empty hand: disable it
      lce.container.set(e.x, e.y, e.z, e.container_slot, mark, 0, 1)
      return true
    end
  end)
  ctx.on("ServerTick", function(e)
    tick = e.tick or tick + 1
    if not ctx.live() or next(pending) == nil then return end
    for k, p in pairs(pending) do
      if tick >= p.due then
        pending[k] = nil
        local st = lce.block_state(p.level, p.x, p.y, p.z)
        if st and st.key == K then def.craft(get_env(), p.x, p.y, p.z, st.data & 7) end
      end
    end
  end)
end

return def
