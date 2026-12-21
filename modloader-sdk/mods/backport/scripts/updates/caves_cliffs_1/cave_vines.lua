-- Java 1.17 cave vines and glow berries. Glow berries (food: 2 hunger, 0.4 saturation) are an item with Java's own picture; used
-- on the underside of a block they hang a cave vine there. A vine is a tip plus body blocks, each with or without berries (a
-- berried block gives light 14): a tip below the 25th block grows on a random tick (10 percent; the new tip has berries 1 time in 9),
-- a right click on a berried vine picks 1 berry and clears the berries, breaking a berried vine drops 1 berry, an unberried one
-- nothing. Not here: bone meal adding berries, Java's generation of cave vines in lush caves.
local D = require("lib.blockdef")
local W = require("art.wood")
local plants = require("lib.plants")
local BERRIES = "backport:glow_berries"
local TIP, TIP_LIT = "backport:cave_vines", "backport:cave_vines_lit"
local BODY, BODY_LIT = "backport:cave_vines_plant", "backport:cave_vines_plant_lit"
local MAX = 25
local def = {id = "cave_vines", update = "caves_cliffs_1", java = "1.17", title = "Cave vines, glow berries", default = true, needs = {"moss"},
             textures = {{key = BERRIES, atlas = "items", art = W.berries(0xe8a830)}}, blocks = {},
             items = {{key = BERRIES, name = "Glow Berries", texture = BERRIES, kind = 1, food_hunger = 2, food_saturation_milli = 100,   -- modifier: 2 hunger x 0.1 x 2 = Java's 0.4 saturation
   
                       use_ticks = 32, creative_tab = "minecraft:food"}}}
local PLANTS, SAPLINGS = {}, {}
local function vine(key, lit, tip)
  def.textures[#def.textures + 1] = D.tex(key, W.hanging(lit and 0x6a9a3a or 0x4a7a2a, tip and 2 or 4, tip and 11 or 16))
  local b = D.plant(key, "Cave Vines", key, {random_tick = tip, no_item = true, drop = BERRIES, light = lit and 14 or nil})
  if not lit then b.no_drop = true end
  def.blocks[#def.blocks + 1] = b
end
vine(TIP, false, true); vine(TIP_LIT, true, true); vine(BODY, false, false); vine(BODY_LIT, true, false)
local OF = {[TIP] = BODY, [TIP_LIT] = BODY_LIT}
local function grow(level, x, y, z, tip)
  local len = 1
  while len < MAX do
    local st = lce.block_state(level, x, y + len, z)
    if not st or (st.key ~= BODY and st.key ~= BODY_LIT) then break end
    len = len + 1
  end
  if len >= MAX or lce.get_block(level, x, y - 1, z) ~= 0 then return false end
  lce.set_block(level, x, y, z, OF[tip], 0)
  lce.set_block(level, x, y - 1, z, math.random(9) == 1 and TIP_LIT or TIP, 0)
  return true
end
for _, k in ipairs({TIP, TIP_LIT}) do
  PLANTS[k] = {item = BERRIES, hang = true}
  SAPLINGS[k] = {item = BERRIES, hang = true, chance = 10, tree = function(level, x, y, z) return grow(level, x, y, z, k) end}
end
for _, k in ipairs({BODY, BODY_LIT}) do PLANTS[k] = {item = BERRIES, hang = true, upper = true} end
def.PLANTS, def.SAPLINGS = PLANTS, SAPLINGS
function def.behaviour(ctx)
  local dye
  plants.behaviour(ctx, {plants = PLANTS, saplings = SAPLINGS})
  plants.plant_item(ctx, {item = BERRIES, place = TIP, hang = true})
  ctx.on("BlockUse", function(e)   -- pick the berries
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if st and (st.key == TIP or st.key == BODY) then   -- bone meal grows berries on a bare vine
      dye = dye or lce.resolve_item("minecraft:dye")
      local ps = lce.player.state(e.player)
      local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
      if not held or held.item_id ~= dye or held.aux ~= 15 then return end
      if not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
      lce.set_block(e.level, e.x, e.y, e.z, st.key == TIP and TIP_LIT or BODY_LIT, 0)
      return true
    end
    if not st or (st.key ~= TIP_LIT and st.key ~= BODY_LIT) then return end
    lce.drop_item(e.level, e.x, e.y, e.z, BERRIES, 1)
    lce.set_block(e.level, e.x, e.y, e.z, st.key == TIP_LIT and TIP or BODY, 0)
    return true
  end)
end
return def
