-- Java 1.21.11 / 26.3: the parched, a desert skeleton (Parched: AbstractSkeleton with 16 health; its arrows add Weakness for 600 ticks, Parched.getArrow: MobEffectInstance(WEAKNESS, 600);
-- shooting interval 70 ticks, 50 on hard; it cannot be weakened itself). Java's model is the skeleton's (SkeletonModel; ParchedRenderer): the bogged's body without its mushrooms and clothing layer
-- (tools/draw_entity_art.py desert_mobs), the walk swing and the bow aim while a player is within 15 blocks, an own drawn sand coloured stand-in skin (private builds use Java's parched.png).
-- It spawns in deserts like the stock monsters (Java: desert weight 50, groups of 4) and as the second rider of a camel husk (see camel_husk.lua).
-- "java:parched" (modules/entities195/parched195.inc) is Java's Parched.canBeAffected: no Weakness from any source (arrows, potions, beacons). Not exact: no tipped (weakness) arrow drop (there are no tipped arrows), the attack interval is the skeleton's.
local KEY = "backport:parched"
local def = {
  id = "parched", update = "mounts_of_mayhem", java = "1.21.11", title = "Parched", default = true,
  entities = {
    {key = KEY, name = "Parched", base_mob = "minecraft:skeleton", model = "parched", behaviour = "java:parched", category = 1, spawn_egg = true, max_health_milli = 16000,
     spawn_weight = 50, min_group = 4, max_group = 4, spawn_biomes = {"minecraft:desert", "minecraft:desert_hills"},
     sound_ambient = "backport:parched_ambient#entity.skeleton.ambient", sound_hurt = "backport:parched_hurt#entity.skeleton.hurt",
     sound_death = "backport:parched_death#entity.skeleton.death"},
  },
}
def.WEAKNESS_TICKS = 600
def.AIM_RANGE = 15

function def.behaviour(ctx)
  local MS = require("lib.model_state")
  MS.setup(ctx)
  local identified, aiming = {}, {}
  local function is_parched(src, x, y, z)
    local v = identified[src]
    if v ~= nil then return v end
    v = false
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(x, y, z, 24, 32) or {}) do if n.entity == src then v = n.key == KEY end end
    end
    identified[src] = v
    return v
  end
  ctx.on("EntityDeath", function(e) identified[e.entity] = nil; aiming[e.entity] = nil end)
  -- the bow pose: arms raised while a player is within range (HumanoidModel BOW_AND_ARROW for an aggressive skeleton)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_parched(e.entity, e.x, e.y, e.z) then return end
    local near = false
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false and ps.gamemode ~= 1 and ps.gamemode ~= 3 and (ps.x - e.x) ^ 2 + (ps.y - e.y) ^ 2 + (ps.z - e.z) ^ 2 <= def.AIM_RANGE ^ 2 then near = true end
    end
    if near ~= (aiming[e.entity] or false) then aiming[e.entity] = near; MS.set(e.entity, near and 1 or 0) end
  end)
  ctx.on("EntityDamage", function(e)
    if not ctx.live() or not e.entity or not e.attacker or not e.projectile then return end
    if is_parched(e.attacker, e.x, e.y, e.z) and lce.add_effect then   -- a parched cannot be weakened by anything: the "java:parched" behaviour (modules/entities195/parched195.inc) refuses Weakness in canBeAffected
      pcall(lce.add_effect, e.entity, {effect = "minecraft:weakness", duration_ticks = def.WEAKNESS_TICKS, amplifier = 0})
    end
  end)
end
return def
