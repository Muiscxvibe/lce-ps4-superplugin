-- Java dispenser behaviour for a glass bottle in front of water (opt-in, parity.dispenser.water_bottle; stock 1.95
-- dispenses the bottle as an item): any water block (source or flowing, Java FluidTags.WATER) gives a water bottle
-- and the block stays. One bottle is used up (consumeWithRemainder): the water bottle takes the slot when the stack is
-- gone, else goes into the dispenser's first empty slot, else is dispensed. A hive in front is the hive feature's.
-- Water bottle = the potion item with aux 0 in 1.95. Needs the "lce:dispense" extension.
local def = {
  id = "dispenser_water_bottle", update = "caves_cliffs_1", java = "1.17", title = "Dispensers: water",
  default = true,   -- on with the main switch (the user: the main switch enables everything)
}

-- e = the Dispense event, env = {ids = {bottle, potion}, state(level,x,y,z)}
function def.shot(e, env)
  local ids = env.ids
  if not ids or not ids.bottle or not ids.potion or e.item ~= ids.bottle then return false end
  local st = env.state(e.level, e.tx, e.ty, e.tz)
  if not st or not st.key or not st.key:match("^minecraft:[a-z_]*water$") then return false end
  e.out_count = e.count - 1
  if e.out_count == 0 then e.out_item, e.out_aux, e.out_count = ids.potion, 0, 1
  else e.rem_item, e.rem_aux, e.rem_count = ids.potion, 0, 1 end
  return true
end

function def.behaviour(ctx)
  local env
  ctx.on("Dispense", function(e)
    if not ctx.live() then return end
    env = env or {ids = {bottle = lce.resolve_item("minecraft:glass_bottle"), potion = lce.resolve_item("minecraft:potion")},
                  state = lce.block_state}
    return def.shot(e, env)
  end)
end

return def
