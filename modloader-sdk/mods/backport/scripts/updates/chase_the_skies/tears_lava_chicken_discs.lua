-- Java 1.21.6 / 1.21.7 Tears and Lava Chicken.
-- See lib/record_discs.lua: the game's RecordItem, the song streamed from Java's own Ogg (private/sounds, from your game files).
local R = require("lib.record_discs")
local def = R.feature({id = "tears_lava_chicken_discs", update = "chase_the_skies", java = "1.21.6", title = "Tears, Chicken discs", default = true}, {"tears", "lava_chicken"})

-- 26.3 entities/zombie: player credit, a baby zombie, and its actual chicken
-- vehicle. Nearby can report either legacy save names or namespaced keys.
local function jockey(e)
  if not (e.level and e.x and lce.entity and lce.entity.vehicle and lce.world and lce.world.nearby) then return end
  local vehicle = lce.entity.vehicle(e.entity)
  if not vehicle then return end
  local id, chicken
  for _,n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 3, 32) or {}) do
    if n.entity == e.entity and (n.key == "Zombie" or n.key == "minecraft:zombie") then id = n.entity_id end
    if n.entity == vehicle and (n.key == "Chicken" or n.key == "minecraft:chicken") then chicken = true end
  end
  if id and chicken and lce.nbt and lce.nbt.value and lce.nbt.value(e.entity, "IsBaby") == 1 then return id end
end

function def.behaviour(ctx)
  -- The damage callback identifies the attacker, but the death callback doesn't.
  -- Keep the player's 100-tick credit on a confirmed jockey, keyed by entity and
  -- checked against its runtime ID to avoid paying another mob on handle reuse.
  local credit = {}
  local function forget(e) if e.entity then credit[e.entity] = nil end end
  ctx.on("WorldUnload", function() credit = {} end)
  ctx.on("EntityDespawn", forget)
  ctx.on("EntityDamage", function(e)
    if not ctx.live() or not e.entity or not e.attacker or (e.amount or 0) <= 0 then return end
    local id = jockey(e)
    if not id then return end
    for _,p in ipairs(lce.player.list() or {}) do
      if p == e.attacker then
        local world = lce.world.state()
        if world and world.game_time then credit[e.entity] = {id=id, level=e.level, tick=world.game_time} end
        return
      end
    end
  end)
  ctx.on("EntityDeath", function(e)
    local hit = credit[e.entity]
    if not hit then return end
    forget(e)
    if not ctx.live() or hit.level ~= e.level then return end
    local world = lce.world.state()
    local t = world and world.game_time
    if not t or t < hit.tick or t - hit.tick >= 100 or jockey(e) ~= hit.id then return end
    lce.drop_item(e.level, e.x, e.y, e.z, "backport:music_disc_lava_chicken", 1)
  end)
end
return def
