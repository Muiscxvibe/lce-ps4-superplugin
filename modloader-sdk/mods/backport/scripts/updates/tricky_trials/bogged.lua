-- Java 1.21 bogged: a skeleton variant of swamps and mangrove swamps (Bogged: 16 health; Skeleton goals; its arrows are tipped with Poison for
-- 5 s: Bogged.getArrow adds MobEffects.POISON 100 ticks). It spawns in swamps like the stock monsters (weight 30, groups of 4). Java BoggedModel
-- (mushrooms; tools/java_model_geo.py follows HumanoidModel.createMesh) with the walk swing, the bow-aiming arms while a player is within 15 blocks, shearing
-- (shears: 2 rolls of brown / red mushroom, the mushrooms vanish from the model; saved as an entity tag: lib/entity_data.lua) and the clothing overlay texture in private builds, drawn on the
-- g1_* bones: HumanoidModel.createMesh(CubeDeformation(0.2), 0) from tools/java_model_geo.py `... createMesh deform:0.2,0`, Java's BOGGED_OUTER_LAYER). The poison is
-- applied when a bogged's arrow hurts a living entity (EntityDamage: e.attacker is the arrow's owner; IndirectEntityDamageSource +0x40).
local KEY = "backport:bogged"
local def = {
  id = "bogged", update = "tricky_trials", java = "1.21", title = "Bogged", default = true,
  entities = {
    {key = KEY, name = "Bogged", base_mob = "minecraft:skeleton", model = "bogged", category = 0, spawn_egg = true, max_health_milli = 16000,
     spawn_weight = 30, min_group = 4, max_group = 4, spawn_biomes = {"minecraft:swampland", "minecraft:swampland_mutated"},
     sound_ambient = "backport:bogged_ambient#entity.skeleton.ambient", sound_hurt = "backport:bogged_hurt#entity.skeleton.hurt",
     sound_death = "backport:bogged_death#entity.skeleton.death"},
  },
}
def.POISON_TICKS = 100

-- Java's shearing loot (shearing/bogged): 2 rolls of brown or red mushroom
def.AIM_RANGE = 15
function def.shear_drops(rnd) local out = {} for i = 1, 2 do out[#out + 1] = rnd(2) == 0 and "minecraft:brown_mushroom" or "minecraft:red_mushroom" end return out end

function def.behaviour(ctx)
  local MS = require("lib.model_state")
  local ED = require("lib.entity_data")
  MS.setup(ctx)
  local identified, aiming, sheared, shears_id, checked = {}, {}, {}, nil, {}
  local function is_bogged(src, x, y, z)
    local v = identified[src]
    if v ~= nil then return v end
    v = false
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(x, y, z, 24, 32) or {}) do if n.entity == src then v = n.key == KEY end end
    end
    identified[src] = v
    return v
  end
  ctx.on("EntityDeath", function(e)
    if sheared[e.entity] then ED.forget(e.entity, "sheared") end
    identified[e.entity] = nil; aiming[e.entity] = nil; sheared[e.entity] = nil; checked[e.entity] = nil
  end)
  -- right-click with shears: the mushrooms come off (a mushroom-less model: the clip scales the bone with query.aux; saved by UUID in the world store)
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or sheared[e.entity] then return end
    shears_id = shears_id or (lce.resolve_item and lce.resolve_item("minecraft:shears"))
    if not shears_id or e.attacker_item_id ~= shears_id or not is_bogged(e.entity, e.x, e.y, e.z) then return end
    sheared[e.entity] = true
    ED.set(e.entity, "sheared", true)   -- saved with the entity (a scoreboard tag)
    MS.aux(e.entity, 1)
    for _, item in ipairs(def.shear_drops(function(n) return math.random(0, n - 1) end)) do
      if lce.drop_item then pcall(lce.drop_item, e.level, e.x, e.y + 1, e.z, item, 1) end
    end
    return true
  end)
  -- the bow pose: arms raised while a player is within range (HumanoidModel BOW_AND_ARROW for an aggressive skeleton)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_bogged(e.entity, e.x, e.y, e.z) then return end
    if checked[e.entity] == nil then   -- first tick of this entity since the load: restore the saved sheared state
      checked[e.entity] = true
      if ED.get(e.entity, "sheared") then sheared[e.entity] = true; MS.aux(e.entity, 1) end
    end
    local near = false
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false and ps.gamemode ~= 1 and ps.gamemode ~= 3 and (ps.x - e.x) ^ 2 + (ps.y - e.y) ^ 2 + (ps.z - e.z) ^ 2 <= def.AIM_RANGE ^ 2 then near = true end
    end
    if near ~= (aiming[e.entity] or false) then aiming[e.entity] = near; MS.set(e.entity, near and 1 or 0) end
  end)
  ctx.on("EntityDamage", function(e)
    if not ctx.live() or not e.entity or not e.attacker or not e.projectile then return end
    if is_bogged(e.attacker, e.x, e.y, e.z) and lce.add_effect then
      pcall(lce.add_effect, e.entity, {effect = "minecraft:poison", duration_ticks = def.POISON_TICKS, amplifier = 0})
    end
  end)
end
return def
