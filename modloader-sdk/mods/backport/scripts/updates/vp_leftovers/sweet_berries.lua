-- Java 1.14 sweet berries (food: 2 hunger, 0.4 saturation) and the sweet berry bush (hardness 0, burn odds 60 / 100): the berries
-- plant a bush on grass, dirt, podzol and the like (ItemUseOn on the top of the ground); a bush grows through 4 ages by random
-- ticks (light 9, 1 in 5); at age 2 or 3 a right click picks 1-2 / 2-3 berries and sets it back to age 1; breaking an age-2 bush
-- drops 1-2 and an age-3 bush 2-3 berries (with Fortune bonus), a younger one nothing. Moving horizontally through a grown bush costs 1 health
-- point per second. Apply the slowdown once per tick using the available motion vector.
local D = require("lib.blockdef")
local plants = require("lib.plants")
local A = require("lib.art")
local W = require("art.wood")
local BERRIES = "backport:sweet_berries"
local STAGE = {"backport:sweet_berry_bush_stage0", "backport:sweet_berry_bush_stage1", "backport:sweet_berry_bush_stage2", "backport:sweet_berry_bush_stage3"}
local def = {id = "sweet_berries", update = "vp_leftovers", java = "1.14", title = "Sweet berries", default = true,
             textures = {{key = BERRIES, atlas = "items", art = W.berries(0xc02a3a)}}, items = {}, blocks = {}}
def.items[1] = {key = BERRIES, name = "Sweet Berries", texture = BERRIES, kind = 1, food_hunger = 2, food_saturation_milli = 100,   -- the SDK field is the modifier: 2 hunger x 0.1 x 2 = Java's 0.4 saturation
    use_ticks = 32,
                creative_tab = "minecraft:food"}
local PLANTS, SAPLINGS = {}, {}
for i, key in ipairs(STAGE) do
  def.textures[#def.textures + 1] = D.tex(key, W.bush(0x3a7a30, i - 1))
  local loot = (i == 3 and {{item = BERRIES, min = 1, max = 2, bonus = "uniform", bonus_mult = 1}})
            or (i == 4 and {{item = BERRIES, min = 2, max = 3, bonus = "uniform", bonus_mult = 1}}) or nil
  local blk = D.plant(key, "Sweet Berry Bush", key, {flammability = 100, ignite_odds = 60, random_tick = i < 4, no_item = true, drop = BERRIES})
  blk.loot, blk.no_drop = loot, loot == nil or nil
  def.blocks[#def.blocks + 1] = blk
  PLANTS[key] = {item = BERRIES}
  if i < 4 then SAPLINGS[key] = {item = BERRIES, next = STAGE[i + 1], chance = 5} end
end
def.PLANTS, def.SAPLINGS, def.STAGE = PLANTS, SAPLINGS, STAGE

-- BlockEntityInside includes dropped items and other nonliving entities. Only a
-- matching living entity can be slowed or scratched, and foxes and bees are immune.
local function affected(e)
  if not lce.world or not lce.world.nearby then return false end
  for _,n in ipairs(lce.world.nearby(e.x+0.5, e.y+0.5, e.z+0.5, 3, 32) or {}) do
    if n.entity == e.entity then
      return (n.player or n.living) and n.key ~= "backport:fox" and n.key ~= "backport:bee"
    end
  end
  return false
end
function def.behaviour(ctx)
  local contacts = {}
  local function forget(e)
    if e.entity then contacts[e.entity] = nil end
  end
  ctx.on("EntityDeath", forget)
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function() contacts = {} end)
  plants.behaviour(ctx, {plants = PLANTS, saplings = SAPLINGS})
  local item
  ctx.on("ItemUseOn", function(e)   -- plant: the berries on the top of the ground
    if not ctx.live() or e.face ~= 1 then return end
    item = item or lce.resolve_item(BERRIES)
    if e.item_id ~= item then return end
    if not plants.on_soil(e.level, e.x, e.y + 1, e.z) then return end
    local above = lce.get_block(e.level, e.x, e.y + 1, e.z)
    if above ~= 0 then return end
    lce.set_block(e.level, e.x, e.y + 1, e.z, STAGE[1], 0)
    local ps = e.player and lce.player.state(e.player)
    if ps and not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
    return true
  end)
  ctx.on("BlockUse", function(e)   -- pick berries from a grown bush
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or (st.key ~= STAGE[3] and st.key ~= STAGE[4]) then return end
    local n = st.key == STAGE[4] and math.random(2, 3) or math.random(1, 2)
    lce.drop_item(e.level, e.x, e.y, e.z, BERRIES, n)
    lce.set_block(e.level, e.x, e.y, e.z, STAGE[2], 0)
    return true
  end)
  ctx.on("BlockEntityInside", function(e)
    if not ctx.live() or not e.entity then return end
    local st = D.contact_state(e)
    if not st or not PLANTS[st.key] then return end
    local state = lce.world and lce.world.state and lce.world.state()
    local tick = state and state.game_time
    if not tick then return end
    local contact = contacts[e.entity]
    if not contact or contact.tick ~= tick then
      if not affected(e) or not lce.entity or not lce.entity.get_motion then return end
      local x, y, z = lce.entity.get_motion(e.entity)
      if not (x and y and z) then return end
      -- Adjacent bushes share the first movement sample, even if the first bush
      -- is too young to hurt. Compare original horizontal components to 0.003f.
      contact = contact or {}
      contacts[e.entity] = contact
      contact.tick = tick
      contact.moving = math.max(math.abs(x), math.abs(z)) >= 0.003000000026077032
      if lce.set_motion then lce.set_motion(e.entity, x * 0.8, y * 0.75, z * 0.8) end
    end
    if st.key == STAGE[1] or not contact.moving then return end
    if contact.hurt and contact.hurt + 20 > tick then return end
    contact.hurt = tick
    lce.damage_entity(e.entity, 1)
  end)
end
return def
