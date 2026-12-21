-- Java 1.17: cut copper stairs and slabs in the four oxidation stages (3 / 6, stone pickaxe; 6 cut copper -> 4 stairs,
-- 3 -> 6 slabs of the same stage) that age and scrape like cut copper (lib/weathering.lua; an axe scrapes one stage),
-- and Java's chiseled copper recipe (two cut copper slabs of one stage). Each stair stands on a hidden item-less base
-- block (D.stair_base) because the palette block's default state is not cut copper. Stairs and slabs keep their
-- facing / half through ageing (the native data is carried over).
-- Waxed versions: copper_waxing.lua. Walls are not a Java copper item.
local D = require("lib.blockdef")
local shared = require("shared.blocks")
local W = require("lib.weathering")
local C = "backport:copper"
local PREFIX = {"", "exposed_", "weathered_", "oxidized_"}
local NAME = {"", "Exposed ", "Weathered ", "Oxidized "}
local COPPER = {hardness = 3000, resistance = 6000, material = 2, sound = 4, tier = 2, random_tick = true}

local def = {id = "cut_copper_steps", update = "caves_cliffs_1", java = "1.17", title = "Cut copper stairs, slabs", default = true,
             needs = {"copper_oxidation"}, uses = {"copper_palette"}, blocks = {}, recipes = {}}
local SLABS, STAGE, KIND, KEYS = {}, {}, {}, {}   -- STAGE[key] = 0..3, KIND[key] = "stairs" | "slab"
for stage = 0, 3 do
  local tex = "backport:cut_copper_" .. stage
  local base = "backport:cut_copper_stairs_base_" .. stage
  local stairs = "backport:" .. PREFIX[stage + 1] .. "cut_copper_stairs"
  local slab = "backport:" .. PREFIX[stage + 1] .. "cut_copper_slab"
  def.blocks[#def.blocks + 1] = D.stair_base(base, tex, COPPER)
  def.blocks[#def.blocks + 1] = D.stairs(stairs, NAME[stage + 1] .. "Cut Copper Stairs", base, tex, COPPER)
  def.blocks[#def.blocks + 1] = D.slab(slab, NAME[stage + 1] .. "Cut Copper Slab", tex, COPPER)
  STAGE[stairs], KIND[stairs], STAGE[slab], KIND[slab] = stage, "stairs", stage, "slab"
  KEYS[stage] = {stairs = stairs, slab = slab}
  SLABS[#SLABS + 1] = slab
  local cut = {item = C, aux = shared.copper_data(1, stage)}
  def.recipes[#def.recipes + 1] = {key = stairs, result = stairs, count = 4, width = 3, height = 3, cells = {cut, false, false, cut, cut, false, cut, cut, cut}}
  def.recipes[#def.recipes + 1] = {key = slab, result = slab, count = 6, width = 3, height = 1, cells = {cut, cut, cut}}
  def.recipes[#def.recipes + 1] = {key = "backport:chiseled_copper_from_slabs_" .. stage, result = C, result_aux = shared.copper_data(2, stage),
                                   count = 1, width = 1, height = 2, cells = {slab, slab}}
end
def.SLABS, def.STAGE, def.KEYS = SLABS, STAGE, KEYS

-- The key and data one stage up / down (nil at the end); the data is the variant of a slab, the native data of stairs.
function def.shift(key, data, delta)
  local stage, kind = STAGE[key], KIND[key]
  if not stage or stage + delta < 0 or stage + delta > 3 then return nil end
  return KEYS[stage + delta][kind], data
end

function def.behaviour(ctx)
  require("lib.slabs").behaviour(ctx, SLABS)
  local axe_ids
  local AXES = require("updates.caves_cliffs_1.copper_oxidation").AXES
  local function is_axe(id)
    if not axe_ids then
      axe_ids = {}
      for _, k in ipairs(AXES) do local n = lce.resolve_item(k); if n and n > 0 then axe_ids[n] = true end end
    end
    return axe_ids[id] == true
  end
  local function data_of(st) return KIND[st.key] == "slab" and st.variant or st.data end
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or not STAGE[st.key] then return end
    if W.changes(e.level, e.x, e.y, e.z, STAGE[st.key]) then
      local key, data = def.shift(st.key, data_of(st), 1)
      if key then lce.set_block(e.level, e.x, e.y, e.z, key, data) end
    end
  end)
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or not STAGE[st.key] then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or not is_axe(held.item_id) then return end
    local key, data = def.shift(st.key, data_of(st), -1)
    if not key then return end
    local status = lce.set_block(e.level, e.x, e.y, e.z, key, data)
    if status ~= nil and status ~= 0 and status ~= true then return end
    if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.damage_held_item(e.player, 1) end
    return true
  end)
end

return def
