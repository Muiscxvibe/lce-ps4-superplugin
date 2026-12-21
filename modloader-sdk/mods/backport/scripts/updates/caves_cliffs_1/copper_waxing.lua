-- Java 1.17 waxing for the block-shaped copper: honeycomb on block of copper, cut copper, chiseled copper and cut copper
-- stairs / slabs makes the waxed twin (same stage, same facing / half; it never ages), an axe takes the wax off first
-- (the block keeps its stage). Waxed blocks are `backport:waxed_copper` (the palette's 12 variants, same data values) and
-- the waxed stairs / slabs below. Recipes as Java: any copper block + honeycomb (shapeless), waxed cut copper from 4 waxed
-- blocks, waxed stairs 6 / slabs 3 of waxed cut copper, waxed chiseled from two waxed cut slabs. A lightning strike on waxed
-- copper still starts the scraping walks but never scrapes waxed blocks (lib/weathering.lua).
-- Not done: the wax-on / wax-off particles and sounds; the stonecutter (no stonecutting recipe kind in the SDK).
local D = require("lib.blockdef")
local shared = require("shared.blocks")
local W = require("lib.weathering")
local K = require("lib.copper")
local C, WC, H = "backport:copper", "backport:waxed_copper", "backport:honeycomb"
local STONE = {hardness = 3000, resistance = 6000, material = 2, sound = 4, tier = 2}

local def = {id = "copper_waxing", update = "caves_cliffs_1", java = "1.17", title = "Waxed copper blocks", default = true,
             needs = {"copper_oxidation", "cut_copper_steps", "honeycomb"}, uses = {"copper_palette", "waxed_copper_palette"},
             blocks = {}, recipes = {}}
local SLABS = {}
local TO_WAXED, TO_PLAIN, STAGE = {}, {}, {}   -- key -> key of the other state (palette blocks share a key and map by data)
local steps = require("updates.caves_cliffs_1.cut_copper_steps")

local function shapeless(key, from, result, aux)
  def.recipes[#def.recipes + 1] = {key = key, result = result, result_aux = aux, count = 1, shapeless = true, cells = {from, H}}
end
for stage = 0, 3 do
  local plain = steps.KEYS[stage]
  local tex = "backport:cut_copper_" .. stage
  local base = "backport:waxed_cut_copper_stairs_base_" .. stage
  local stairs = K.key("cut_copper_stairs", stage, true)
  local slab = K.key("cut_copper_slab", stage, true)
  def.blocks[#def.blocks + 1] = D.stair_base(base, tex, STONE)
  def.blocks[#def.blocks + 1] = D.stairs(stairs, K.name("Cut Copper Stairs", stage, true), base, tex, STONE)
  def.blocks[#def.blocks + 1] = D.slab(slab, K.name("Cut Copper Slab", stage, true), tex, STONE)
  SLABS[#SLABS + 1] = slab
  TO_WAXED[plain.stairs], TO_PLAIN[stairs], TO_WAXED[plain.slab], TO_PLAIN[slab] = stairs, plain.stairs, slab, plain.slab
  STAGE[stairs], STAGE[slab] = stage, stage
  for family = 0, 2 do
    local d = shared.copper_data(family, stage)
    shapeless("backport:waxed_copper_" .. family .. "_" .. stage, {item = C, aux = d}, WC, d)
  end
  shapeless("backport:waxed_cut_copper_stairs_from_honeycomb_" .. stage, plain.stairs, stairs)
  shapeless("backport:waxed_cut_copper_slab_from_honeycomb_" .. stage, plain.slab, slab)
  -- the crafting recipes from waxed material
  local wblock, wcut = {item = WC, aux = shared.copper_data(0, stage)}, {item = WC, aux = shared.copper_data(1, stage)}
  def.recipes[#def.recipes + 1] = {key = "backport:waxed_cut_copper_" .. stage, result = WC, result_aux = shared.copper_data(1, stage),
                                   count = 4, width = 2, height = 2, cells = {wblock, wblock, wblock, wblock}}
  def.recipes[#def.recipes + 1] = D.stairs_recipe(stairs .. "_from_waxed_cut", wcut, stairs)
  def.recipes[#def.recipes + 1] = D.slab_recipe(slab .. "_from_waxed_cut", wcut, slab)
  def.recipes[#def.recipes + 1] = {key = "backport:waxed_chiseled_copper_from_slabs_" .. stage, result = WC,
                                   result_aux = shared.copper_data(2, stage), count = 1, width = 1, height = 2, cells = {slab, slab}}
end
def.SLABS, def.TO_WAXED, def.TO_PLAIN = SLABS, TO_WAXED, TO_PLAIN

-- Pure: the state a honeycomb / an axe turns (key, data) into, or nil. `variant_key` = the block's shared-palette key.
function def.waxed(key, data)
  if key == C then return WC, data end
  if TO_WAXED[key] then return TO_WAXED[key], data end
end
function def.unwaxed(key, data)
  if key == WC then return C, data end
  if TO_PLAIN[key] then return TO_PLAIN[key], data end
end

function def.behaviour(ctx)
  require("lib.slabs").behaviour(ctx, SLABS)
  local ids
  local function item_ids()
    if not ids then
      ids = {axe = {}, honeycomb = lce.resolve_item(H)}
      for _, k in ipairs(K.AXES) do local n = lce.resolve_item(k); if n and n > 0 then ids.axe[n] = true end end
    end
    return ids
  end
  local is_slab = {}
  for _, k in ipairs(SLABS) do is_slab[k] = true end
  for _, k in ipairs(steps.SLABS) do is_slab[k] = true end
  -- (key, data) of the clicked cell as the helpers below want it: a palette cell by its shared key (a block alias reports its member key), slabs by variant
  local function cell_of(st)
    local pk, pd = shared.palette_cell(st)
    if pk then return pk, pd end
    return st.key, is_slab[st.key] and st.variant or st.data
  end
  local function change(e, key, data)
    local status = lce.set_block(e.level, e.x, e.y, e.z, key, data)
    return status == nil or status == 0 or status == true
  end
  -- lightning: waxed blocks start the walks but are never scraped
  W.provider({
    live = ctx.live,
    match = function(st) return shared.palette_cell(st) == WC or STAGE[st.key] ~= nil end,
    weathering = function() return false end, waxed = function() return true end,
    previous = function() return nil end, first = function() return nil end,
  })
  ctx.on("LightningStrike", W.on_strike(lce))
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id == 0 then return end
    local i = item_ids()
    if held.item_id == i.honeycomb then
      local key, data = def.waxed(cell_of(st))
      if not key then return end
      if not change(e, key, data) then return end
      if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.consume_held_item(e.player, 1) end
      return true
    elseif i.axe[held.item_id] then
      local key, data = def.unwaxed(cell_of(st))
      if not key then return end
      if not change(e, key, data) then return end
      if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.damage_held_item(e.player, 1) end
      return true
    end
  end)
end

return def
