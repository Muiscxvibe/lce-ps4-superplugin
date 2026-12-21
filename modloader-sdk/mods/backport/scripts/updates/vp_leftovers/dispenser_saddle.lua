-- Java dispenser behaviour for a saddle in front of a pig (opt-in, parity.dispenser.saddle; stock 1.95 dispenses the saddle
-- as an item): the first pig whose box meets the block in front, alive, not a baby and not saddled, is saddled and the
-- saddle is used up (Java EquipmentDispenseItemBehavior: no mob that can wear it means the stock shot). The mob checks and
-- the saddling are native (the backend refuses a baby, a saddled or a removed pig and then runs the stock shot), so this
-- only picks the candidate. Horses, donkeys, mules and llamas are not covered: their inventory equip path is not mapped.
-- Needs the "lce:dispense" extension.
local PIG = 0x2d680003   -- the pig's entity type mask in retail 1.95
local HALF_W, HEIGHT = 0.45, 0.9   -- pig box 0.9 x 0.9

local def = {
  id = "dispenser_saddle", update = "vp_leftovers", java = "1.14", title = "Dispensers: saddles",
  default = true,
}

-- e = the Dispense event, env = {ids = {saddle}, nearby(x,y,z,r,max)}
function def.shot(e, env)
  if not env.ids or not env.ids.saddle or e.item ~= env.ids.saddle then return false end
  local best, bestd
  for _, it in ipairs(env.nearby(e.tx + 0.5, e.ty + 0.5, e.tz + 0.5, 3, 64) or {}) do
    if it.type_mask == PIG and it.entity and math.abs(it.x - (e.tx + 0.5)) < 0.5 + HALF_W and
       math.abs(it.z - (e.tz + 0.5)) < 0.5 + HALF_W and it.y < e.ty + 1 and it.y + HEIGHT > e.ty then   -- the box meets the block
      local d = (it.x - e.tx - 0.5) ^ 2 + (it.y - e.ty) ^ 2 + (it.z - e.tz - 0.5) ^ 2
      if not bestd or d < bestd then best, bestd = it, d end
    end
  end
  if not best then return false end
  e.equip_entity, e.equip_kind = best.entity, 1   -- LCE_DISPENSE_EQUIP_PIG_SADDLE
  e.out_count = e.count - 1                          -- the saddle goes on the pig
  return true
end

function def.behaviour(ctx)
  local env
  ctx.on("Dispense", function(e)
    if not ctx.live() then return end
    env = env or {ids = {saddle = lce.resolve_item("minecraft:saddle")}, nearby = lce.world and lce.world.nearby}
    if not env.nearby then return false end
    return def.shot(e, env)
  end)
end

return def
