-- Java 1.21.11 / 26.3: the zombie horseman. ZombieHorse.finalizeSpawn (a NATURAL spawn only): a zombie is created, given its own finalizeSpawn and an iron spear in the main hand and starts riding
-- the horse. The zombie horse is a natural monster in plains, sunflower plains, snowy plains, savanna, savanna plateau and windswept savanna (the jar's biome files: category monster, weight 5,
-- group 1; the 1.95 game spawns none by itself). Here "backport:zombie_horse" is a clone of the stock zombie horse that exists only for that natural spawn (no spawn egg: the stock zombie horse egg
-- keeps making an empty horse, as Java's egg does: only NATURAL spawns carry the rider), with Java's zombie horse loot (rotten flesh 2..3, Looting +0..1 each level). When one spawns, the
-- zombie with its iron spear (spears.lua runs the husk's SpearUseGoal for it when that feature is on) is created on top of it once (the roll is saved with the horse as an entity tag).
-- Not exact: the rider does not steer the horse (Java: not controlled either unless saddled and tamed); the zombie's baby roll and its random equipment are the game's own spawn path; Java spawns the
-- horseman through the monster category weight against all other monsters, so the clone competes with the stock lists the same way here.
local KEY = "backport:zombie_horse"
local def = {
  id = "zombie_horseman", update = "mounts_of_mayhem", java = "1.21.11", title = "Zombie horseman", default = true,
  entities = {
    {key = KEY, name = "Zombie Horse", no_name_tag = true, base_mob = "minecraft:zombie_horse", category = 1, spawn_egg = false,
     spawn_weight = 5, min_group = 1, max_group = 1,
     spawn_biomes = {"minecraft:plains", "minecraft:sunflower_plains", "minecraft:ice_plains", "minecraft:savanna", "minecraft:savanna_plateau", "minecraft:savanna_mutated",
                     "minecraft:savanna_plateau_mutated"},
     drops = {{item = "minecraft:rotten_flesh", min = 2, max = 3, looting_bonus = 1}}},
  },
}
def.RIDER = "minecraft:zombie"
def.SPEAR = "backport:iron_spear"
-- pure: does a freshly spawned clone of the horse get its rider (once: the roll is kept as a tag)
function def.wants_rider(rolled, has_passenger) return not rolled and not has_passenger end

function def.behaviour(ctx)
  local ED = require("lib.entity_data")
  local seen = {}
  local function spear_goal(rider, x, y, z)
    local ok, SP = pcall(require, "updates.mounts_of_mayhem.spears")
    if ok and type(SP) == "table" and SP.adopt and SP.running then pcall(SP.adopt, rider, x, y, z) end
  end
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or e.type ~= "zombie_horse" or seen[e.entity] then return end
    if not (lce.world and lce.world.nearby and lce.spawn_entity and lce.entity and lce.entity.mount) then return end
    local is_clone
    for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 4, 16) or {}) do if n.entity == e.entity then is_clone = n.key == KEY end end
    if not is_clone then return end   -- a stock zombie horse (egg, command, skeleton trap) never carries a rider
    seen[e.entity] = true
    local rolled = ED.get(e.entity, "horseman_rolled")
    if not def.wants_rider(rolled, false) then return end   -- a reloaded horse keeps the rider it was saved with
    ED.set(e.entity, "horseman_rolled", true)
    local st, zombie = lce.spawn_entity(e.level, def.RIDER, e.x, e.y, e.z)
    if st ~= 0 or not zombie then return end
    lce.entity.mount(zombie, e.entity)
    local spear = lce.resolve_item and lce.resolve_item(def.SPEAR)   -- ZombieHorse.finalizeSpawn: the iron spear in the main hand (only while the spears feature is on)
    if spear and spear > 0 and lce.entity.set_held_item and pcall(lce.entity.set_held_item, zombie, spear, 0, 1) then spear_goal(zombie, e.x, e.y, e.z) end
  end)
  ctx.on("EntityDeath", function(e) seen[e.entity] = nil end)
  ctx.on("EntityDespawn", function(e) seen[e.entity] = nil end)
end
return def
