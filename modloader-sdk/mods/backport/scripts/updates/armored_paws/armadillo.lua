-- Java 1.20.5: armadillo. Java's model (26.3 AdultArmadilloModel.createBodyLayer; its rolled-up "cube" part is hidden: the animation
-- scales it to nothing), a simple walk (legs swing, head follows the look; Java's keyframe walk is not ported) and, in private
-- builds, Java's armadillo.png and armadillo_scute.png (tools/import_java_art.py); own drawn art otherwise.
-- "java:armadillo" (modules/entities195/armadillo195.inc) is the pig class with its goals replaced: swim, panic 2.0, breed 1.0,
-- tempt (spider eye) 1.0, follow the parent 1.0, stroll 1.0, look at players; it drops the shed scute every 6000 + nextInt(6000)
-- ticks (the first delay is picked at spawn), and nothing at death (Java's loot table is empty; the scute is drops[0]).
-- Attributes: 12 health, speed 0.14. Spawns: savanna weight 10 groups 2-3, badlands weight 6 groups 1-2 (OverworldBiomes).
-- Roll and danger detection are shared with armadillo195.inc. Brush interactions are in brush.lua.
-- The 1.95 savanna and mesa variants map to Java's savanna and badlands groups.
local art = require("art.items")
local KEY, SCUTE = "backport:armadillo", "backport:armadillo_scute"
local BREED_SAME_TYPE = 11   -- lce_ai_goal_kind
local def = {
  id = "armadillo", update = "armored_paws", java = "1.20.5", title = "Armadillo", default = true,
  textures = {{key = SCUTE, atlas = "items", art = art.armadillo_scute}},
  items = {{key = SCUTE, name = "Armadillo Scute", texture = SCUTE, creative_tab = "minecraft:materials"}},
  entities = {
    {key = KEY, name = "Armadillo", no_name_tag = true, base_mob = "minecraft:pig", behaviour = "java:armadillo", model = "armadillo",
     category = 0, spawn_egg = true, max_health_milli = 12000, move_speed_milli = 140,
     sound_ambient = "backport:armadillo_ambient#entity.pig.ambient", sound_hurt = "backport:armadillo_hurt#entity.pig.hurt", sound_death = "backport:armadillo_death#entity.pig.death",
     goals = {{kind = BREED_SAME_TYPE, priority = 3, speed_milli = 1000, param = "minecraft:spider_eye"}},
     drops = {{item = SCUTE, min = 1, max = 1}},
     spawn_weight = 10, min_group = 2, max_group = 3,
     spawn_biomes = {"minecraft:savanna", "minecraft:savanna_plateau", "minecraft:savanna_mutated", "minecraft:savanna_plateau_mutated",
                     "minecraft:mesa#6.1.2", "minecraft:mesa_plateau#6.1.2", "minecraft:mesa_plateau_stone#6.1.2", "minecraft:mesa_bryce#6.1.2",
                     "minecraft:mesa_plateau_stone_mutated#6.1.2", "minecraft:mesa_plateau_mutated#6.1.2"}},
  },
}

-- Armadillo.isScaredBy (every 80 ticks, SCARE_CHECK_INTERVAL): a living entity inside the armadillo's box inflated by 7 x 2 x 7 that is undead, or a
-- player (not a spectator) who is sprinting or riding. EntityTick has no sprint flag: a player counts as sprinting while it moves faster than
-- 0.245 blocks a tick (walking 0.216, sprinting 0.28) over the last 4 ticks. A scare is told to the native state machine through the variant (1).
local UNDEAD = {["minecraft:zombie"] = true, ["minecraft:skeleton"] = true, ["minecraft:wither_skeleton"] = true, ["minecraft:zombie_pigman"] = true,
  ["minecraft:wither"] = true, ["minecraft:drowned"] = true, ["backport:bogged"] = true, ["backport:zoglin"] = true}
function def.behaviour(ctx)
  local st = {}   -- per armadillo: its tick count, the last position and the tick each player was last seen sprinting
  ctx.on("EntityDeath", function(e) st[e.entity] = nil end)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not lce.world or not lce.world.nearby then return end
    local m = st[e.entity]
    if not m then m = {clock = 0, last = {}, sprint = {}}; st[e.entity] = m end
    m.clock = m.clock + 1
    local clock, last, sprint = m.clock, m.last, m.sprint
    if clock % 4 ~= 0 then return end
    local near = lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 7.5, 32)
    local me
    for _, n in ipairs(near or {}) do if n.entity == e.entity then me = n end end
    if not me or me.key ~= KEY then return end
    for _, n in ipairs(near) do   -- speed over 4 ticks: above 0.245 blocks a tick is sprinting
      if n.player then
        local prev = last[n.entity_id]
        if prev and clock - prev[3] <= 8 and math.sqrt((n.x - prev[1]) ^ 2 + (n.z - prev[2]) ^ 2) / (clock - prev[3]) > 0.245 then sprint[n.entity_id] = clock end
        last[n.entity_id] = {n.x, n.z, clock}
      end
    end
    if clock % 80 ~= 0 then return end
    for _, n in ipairs(near) do
      if n ~= me and n.living and math.abs(n.y - me.y) <= 3 and math.abs(n.x - me.x) <= 7.5 and math.abs(n.z - me.z) <= 7.5 then
        if UNDEAD[n.key] or (n.player and sprint[n.entity_id] and clock - sprint[n.entity_id] <= 8) then
          lce.entity.set_variant(e.entity, 1)
          return
        end
      end
    end
  end)
end
return def
