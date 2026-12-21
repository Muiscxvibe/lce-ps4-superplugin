-- Java dispenser behaviours that use a bee nest or beehive (opt-in, parity.dispenser.hive; stock 1.95 has none):
--   shears (ShearsDispenseItemBehavior.tryShearBeehive): a hive at honey level 5 in front of the dispenser drops 3
--     honeycomb, goes back to level 0 and the shears lose 1 durability (0 left: they break).
--   glass bottle (the GLASS_BOTTLE behaviour): a full hive gives a honey bottle and goes back to level 0; one bottle
--     is used up (Java consumeWithRemainder: the honey bottle takes the slot when the stack is gone, else goes into the
--     dispenser's first empty slot, else is dispensed).
-- A dispenser has no player, so nobody is angered (Java passes a null player); the bees inside come out as for any
-- harvest. Anything else (a hive below level 5, another block) leaves the stock behaviour alone.
-- Needs the "lce:dispense" extension (LCE_EV_DISPENSE); without it the setting does nothing.
local HIVE = require("updates.buzzy_bees.beehive")
local H, HB = "backport:honeycomb", "backport:honey_bottle"
local SHEARS_DURABILITY = 238   -- Items.SHEARS max damage, the same in 1.95

local def = {
  id = "dispenser_hive", update = "buzzy_bees", java = "1.15", title = "Dispensers: hives",
  default = true,   -- on with the main switch (the user: the main switch enables everything)
  needs = {"beehive"},
}

-- Pure rule: e = the Dispense event, env = {ids = {shears, bottle, honey_bottle}, state(level,x,y,z), set_block(...), drop_item(...)}.
-- Returns true when it handled the shot (e.out_* / e.rem_* are filled in).
function def.shot(e, env)
  local ids = env.ids
  if not ids or not ids.shears or not ids.bottle then return false end
  if e.item ~= ids.shears and e.item ~= ids.bottle then return false end
  local st = env.state(e.level, e.tx, e.ty, e.tz)
  if not st then return false end
  local family, level = HIVE.level_of(st.key)
  if not family or level < 5 then return false end
  if e.item == ids.shears then
    env.drop_item(e.level, e.tx, e.ty + 1, e.tz, H, 3)        -- dropHoneycomb: 3 honeycomb
    local damaged = e.aux + 1
    if damaged >= SHEARS_DURABILITY then e.out_count = 0 else e.out_aux = damaged end   -- hurtAndBreak(1)
  else
    if not ids.honey_bottle then return false end
    e.out_count = e.count - 1                                  -- consumeWithRemainder
    if e.out_count == 0 then
      e.out_item, e.out_aux, e.out_count = ids.honey_bottle, 0, 1   -- the honey bottle takes the empty slot
    else
      e.rem_item, e.rem_aux, e.rem_count = ids.honey_bottle, 0, 1
    end
  end
  env.set_block(e.level, e.tx, e.ty, e.tz, family, st.data)    -- resetHoneyLevel: level 0, same facing
  return true
end

function def.behaviour(ctx)
  local env
  local function get_env()
    if not env then
      env = {
        ids = {shears = lce.resolve_item("minecraft:shears"), bottle = lce.resolve_item("minecraft:glass_bottle"),
               honey_bottle = lce.resolve_item(HB)},
        state = lce.block_state, set_block = lce.set_block, drop_item = lce.drop_item,
      }
    end
    return env
  end
  ctx.on("Dispense", function(e)
    if not ctx.live() then return end
    return def.shot(e, get_env())
  end)
end

return def
