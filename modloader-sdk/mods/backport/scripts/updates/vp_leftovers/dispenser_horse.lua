-- Java dispenser equipment for the horse family (opt-in, parity.dispenser.horse; stock 1.95 dispenses these items):
--   a saddle goes on a tame adult horse, donkey or mule that has none (HorseChest slot 0);
--   horse armour goes on an adult horse, a carpet on an adult llama, in the empty armour slot (slot 1).
-- Lua picks the nearest such animal in the block in front (alive, its box meets the block); the backend checks the rest (adult, tame,
-- the animal's own slot rule, an empty slot) and puts the item into the animal's own inventory, whose listener updates the animal;
-- when it refuses, the stock shot runs. One item is used up. Needs the "lce:dispense" extension.
local HORSES = {["minecraft:horse"] = {w = 1.4, h = 1.6}, ["minecraft:donkey"] = {w = 1.4, h = 1.6}, ["minecraft:mule"] = {w = 1.4, h = 1.6},
                ["minecraft:skeleton_horse"] = {w = 1.4, h = 1.6}, ["minecraft:zombie_horse"] = {w = 1.4, h = 1.6}}
local ARMOURED = {["minecraft:horse"] = HORSES["minecraft:horse"], ["minecraft:skeleton_horse"] = HORSES["minecraft:skeleton_horse"],
                  ["minecraft:zombie_horse"] = HORSES["minecraft:zombie_horse"]}   -- donkeys and mules take no armour (isArmor is false)
local LLAMAS = {["minecraft:llama"] = {w = 0.9, h = 1.87}, ["minecraft:trader_llama"] = {w = 0.9, h = 1.87}}
local SADDLE, BODY = 2, 3   -- LCE_DISPENSE_EQUIP_HORSE_SADDLE / LCE_DISPENSE_EQUIP_BODY_ARMOR

local def = {
  id = "dispenser_horse", update = "vp_leftovers", java = "1.14", title = "Dispensers: horses",
  default = true,
}

-- e = the Dispense event, env = {ids = {saddle, armor = {[id] = true}, carpet}, nearby(x,y,z,r,max)}
function def.shot(e, env)
  local ids = env.ids
  if not ids then return false end
  local kind, table_
  if e.item == ids.saddle then kind, table_ = SADDLE, HORSES
  elseif ids.armor[e.item] then kind, table_ = BODY, ARMOURED
  elseif e.item == ids.carpet then kind, table_ = BODY, LLAMAS
  else return false end
  local best, bestd
  for _, it in ipairs(env.nearby(e.tx + 0.5, e.ty + 0.5, e.tz + 0.5, 4, 64) or {}) do
    local box = table_[it.key]
    if box and it.entity and math.abs(it.x - (e.tx + 0.5)) < 0.5 + box.w / 2 and math.abs(it.z - (e.tz + 0.5)) < 0.5 + box.w / 2 and
       it.y < e.ty + 1 and it.y + box.h > e.ty then
      local d = (it.x - e.tx - 0.5) ^ 2 + (it.y - e.ty) ^ 2 + (it.z - e.tz - 0.5) ^ 2
      if not bestd or d < bestd then best, bestd = it, d end
    end
  end
  if not best then return false end
  e.equip_entity, e.equip_kind = best.entity, kind
  e.out_count = e.count - 1
  return true
end

function def.behaviour(ctx)
  local env
  ctx.on("Dispense", function(e)
    if not ctx.live() then return end
    if not env then
      local armor = {}
      for _, k in ipairs({"minecraft:iron_horse_armor", "minecraft:golden_horse_armor", "minecraft:diamond_horse_armor", "minecraft:leather_horse_armor"}) do
        local id = lce.resolve_item(k)
        if id and id > 0 then armor[id] = true end
      end
      env = {ids = {saddle = lce.resolve_item("minecraft:saddle"), armor = armor, carpet = lce.resolve_item("minecraft:carpet")},
             nearby = lce.world and lce.world.nearby}
    end
    if not env.nearby then return false end
    return def.shot(e, env)
  end)
end

return def
