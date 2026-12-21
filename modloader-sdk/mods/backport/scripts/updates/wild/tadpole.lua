-- Java 1.19: tadpole. Java's model (26.3 TadpoleModel.createBodyLayer: body and a flat tail) with its tail wave (Tadpole: sin(0.3 ageInTicks) * 0.25) and, in
-- private builds, Java's tadpole.png; own drawn art otherwise. The cod class underneath swims about; 6 health; no loot.
-- Growing up (Tadpole.ageUp, ticksToBeFrog 24000): it turns into a frog at that age, in the place and with the skin of the biome (the frog's own spawn
-- picks temperate, warm or cold by biome). A slimeball in the hand speeds it up by a tenth of what is left (Tadpole.getSpeedUpSecondsWhenFeeding) and is
-- used up outside creative. The age is saved with the entity (the scoreboard tag backport:tpage=<ticks>, now bp_tpage via lib/tadpole_age.lua, written every 600 ticks and read back on the first tick after a load; at most 600 ticks
-- are lost); frogspawn and the tadpole bucket are wild/frogspawn.lua. Not exact: it does not flee players, tadpole sounds.
local TA = require("lib.tadpole_age")
local KEY, FROG = "backport:tadpole", "backport:frog"
local BE_FROG = 24000
local def = {
  id = "tadpole", update = "wild", java = "1.19", title = "Tadpole", default = true,
  entities = {
    {key = KEY, name = "Tadpole", no_name_tag = true, base_mob = "minecraft:cod", model = "tadpole",
     category = 2, spawn_egg = true, max_health_milli = 6000,
     sound_hurt = "backport:tadpole_hurt#entity.cod.hurt", sound_death = "backport:tadpole_death#entity.cod.death",
     drops = {{item = "minecraft:stick", min = 0, max = 0}}},   -- Java loot table is empty: a 0..0 entry replaces the base mob's stock loot (the oracle compares it)
  },
}
def.BE_FROG = BE_FROG
function def.behaviour(ctx)
  local function is_tadpole(e)
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 3, 16) or {}) do
        if n.entity == e.entity then return n.key == KEY end
      end
    end
    return false
  end
  local SAVE_EVERY = 600
  local age = TA.age   -- shared with the bucket (lib/tadpole_age.lua)
  local function forget(e) if e.entity then age[e.entity] = nil end end
  ctx.on("EntityDeath", forget)
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", TA.reset)
  ctx.on("ServerTick", TA.tick)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_tadpole(e) then return end
    local a = TA.get(e) + 1
    age[e.entity] = a
    if a % SAVE_EVERY == 0 then TA.save(e.entity, a) end
    if a >= BE_FROG then   -- Tadpole.ageUp: becomes a frog in its place
      local x, y, z = math.floor(e.x), math.floor(e.y), math.floor(e.z)
      if lce.entity.despawn(e.entity) == 0 then
        age[e.entity] = nil
        lce.spawn_entity(e.level, FROG, x, y, z)
      end
    end
  end)
  ctx.on("EntityInteract", function(e)   -- a slimeball
    if not ctx.live() or not e.entity or not e.attacker then return end
    if e.attacker_item_id ~= lce.resolve_item("minecraft:slime_ball") or not is_tadpole(e) then return end
    local a = TA.get(e)
    -- Java awards whole seconds, truncating the remaining lifetime before the 10% bonus.
    TA.save(e.entity, a + (math.max(0, BE_FROG - a) // 200) * 20)
    local ps = lce.player.state(e.attacker)
    if not (ps and (ps.gamemode == "creative" or ps.gamemode == 1)) then lce.consume_held_item(e.attacker, 1) end
    return true
  end)
end
return def
