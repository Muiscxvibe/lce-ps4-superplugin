-- Java dispenser behaviour for a water bottle in front of dirt or coarse dirt (opt-in, parity.dispenser.mud; stock
-- 1.95 dispenses the potion as an item): the block becomes mud (Java BlockTags.CONVERTABLE_TO_MUD: dirt, coarse dirt,
-- rooted dirt; podzol and grass are not in it) and the bottle becomes a glass bottle (consumeWithRemainder: it takes the
-- slot when the stack is gone, else goes to the first empty slot, else is dispensed). Water bottle = the potion item
-- with aux 0. Needs the mud block and the "lce:dispense" extension.
local def = {
  id = "dispenser_mud", update = "wild", java = "1.19", title = "Dispensers: mud",
  default = true, needs = {"mud"},   -- on with the main switch
}
local MUD = "backport:mud"

-- e = the Dispense event, env = {ids = {potion, bottle}, state(level,x,y,z), set_block(level,x,y,z,key,data)}
function def.shot(e, env)
  local ids = env.ids
  if not ids or not ids.potion or not ids.bottle or e.item ~= ids.potion or e.aux ~= 0 then return false end
  local st = env.state(e.level, e.tx, e.ty, e.tz)
  if not st or st.key ~= "minecraft:dirt" or (st.data ~= 0 and st.data ~= 1) then return false end   -- dirt, coarse dirt
  env.set_block(e.level, e.tx, e.ty, e.tz, MUD, 0)
  e.out_count = e.count - 1
  if e.out_count == 0 then e.out_item, e.out_aux, e.out_count = ids.bottle, 0, 1
  else e.rem_item, e.rem_aux, e.rem_count = ids.bottle, 0, 1 end
  return true
end

function def.behaviour(ctx)
  local env
  ctx.on("Dispense", function(e)
    if not ctx.live() then return end
    env = env or {ids = {potion = lce.resolve_item("minecraft:potion"), bottle = lce.resolve_item("minecraft:glass_bottle")},
                  state = lce.block_state, set_block = lce.set_block}
    return def.shot(e, env)
  end)
end

return def
