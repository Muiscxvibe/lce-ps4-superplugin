-- Java 1.21.11 / 26.3: the camel husk, the undead camel (CamelHusk: a Camel that cannot breed or be a baby or be leashed, 32 health, speed 0.09, rotten flesh 2-3 with Looting; CamelHuskRenderer draws
-- the camel model with camel_husk.png). It is never a natural spawn of its own: Husk.finalizeSpawn gives the first husk of a natural group a 1 in 10 chance to come riding a camel husk with a
-- parched behind it (two seats). Here a husk that has just spawned and has no other husk within 16 blocks makes that roll once (the roll is saved with the husk as an entity tag so a reloaded chunk does
-- not roll again): on a hit a camel husk is spawned under it, the husk and a parched mount it.
-- "java:camel_husk" gives it the camel's seats, sitting, the dash and its own box (modules/entities195/camel195.inc); it is tamed from birth like the camel so a player can saddle and ride it.
-- A mob rider steers it (Java Mob.getControlledVehicle: the first passenger's getNavigation / getMoveControl are the vehicle's; modules/entities195/camelhusk195.inc): the husk's own goals move the camel
-- husk, the parched's too when it sits first. The parched type carries that from the start; a husk is given it (lce.entity.ride_control) when it mounts and again, a moment later, when a loaded husk
-- comes back riding one. It despawns when far away unless a player has used it (CamelHusk.removeWhenFarAway / interact), and dashes with the camel husk's sounds.
-- The husk gets Java's iron spear (Husk.finalizeSpawn: setItemSlot(MAINHAND, iron spear) on the same roll) and spears.lua runs SpearUseGoal for it with the camel husk's chargeSpeedModifier 4.0.
-- Not exact: no feeding (its food is the rabbit foot), no leash block while mob controlled, the horse's step sounds, and a natural group that Java builds before the game places the first husk is rolled here one tick later.
local KEY = "backport:camel_husk"
local def = {
  id = "camel_husk", update = "mounts_of_mayhem", java = "1.21.11", title = "Camel Husk", default = true, needs = {"parched"},
  entities = {
    {key = KEY, name = "Camel Husk", no_name_tag = true, base_mob = "minecraft:horse", behaviour = "java:camel_husk", model = "camel_husk",
     category = 0, spawn_egg = true, max_health_milli = 32000, move_speed_milli = 90,
     sound_ambient = "backport:camel_husk_ambient#entity.zombie_horse.ambient", sound_hurt = "backport:camel_husk_hurt#entity.zombie_horse.hurt",
     sound_death = "backport:camel_husk_death#entity.zombie_horse.death",
     drops = {{item = "minecraft:rotten_flesh", min = 2, max = 3, looting_bonus = 1}}},
  },
}
def.CHANCE_PERCENT = 10      -- Husk.finalizeSpawn: random.nextFloat() < 0.1
def.GROUP_RADIUS = 16

-- pure: does a spawning husk try for a camel husk? `others` = husks of this group already counted, `roll` = rnd in 0..99
function def.tries(others, roll) return others == 0 and roll < def.CHANCE_PERCENT end

def.ADOPT_DELAY = 40   -- ticks: a loaded husk's vehicle is linked a little after its spawn event

function def.behaviour(ctx)
  local ED = require("lib.entity_data")
  local seen = {}   -- entity handle -> true: handled this session
  -- a husk (or a parched) that is the first passenger of a camel husk is steered by its own goals
  local function control(rider)
    if lce.entity and lce.entity.ride_control then pcall(lce.entity.ride_control, rider) end
  end
  local function spear_goal(husk, x, y, z)   -- SpearUseGoal runs for a husk that holds a spear (spears.lua, when that feature is on)
    local ok, SP = pcall(require, "updates.mounts_of_mayhem.spears")
    if ok and type(SP) == "table" and SP.adopt and SP.running then pcall(SP.adopt, husk, x, y, z) end
  end
  local function adopt(e)
    if not (lce.entity and lce.entity.get_vehicle and lce.world and lce.world.nearby) then return end
    local vehicle = lce.entity.get_vehicle(e.entity)
    if not vehicle then return end
    for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 4, 16) or {}) do
      if n.entity == vehicle and n.key == KEY then control(e.entity); spear_goal(e.entity, e.x, e.y, e.z); return end
    end
  end
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or e.type ~= "husk" or seen[e.entity] then return end
    seen[e.entity] = true
    if not (lce.world and lce.world.nearby and lce.spawn_entity and lce.entity and lce.entity.mount) then return end
    if ED.get(e.entity, "husk_rolled") then
      if lce.schedule then lce.schedule(def.ADOPT_DELAY, function() adopt(e) end) end   -- a reloaded husk that rides a camel husk: its controls again
      return
    end
    ED.set(e.entity, "husk_rolled", true)
    if lce.entity.get_vehicle and lce.entity.get_vehicle(e.entity) then return end
    local others = 0
    for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, def.GROUP_RADIUS, 32) or {}) do
      if n.entity ~= e.entity and n.key == "minecraft:husk" then others = others + 1 end
    end
    if not def.tries(others, math.random(0, 99)) then return end
    local st, camel = lce.spawn_entity(e.level, KEY, e.x, e.y, e.z)
    if st ~= 0 or not camel then return end
    lce.entity.mount(e.entity, camel)
    control(e.entity)
    local spear = lce.resolve_item and lce.resolve_item("backport:iron_spear")   -- Husk.finalizeSpawn: the iron spear in the main hand (only while the spears feature is on)
    if spear and spear > 0 and lce.entity.set_held_item and pcall(lce.entity.set_held_item, e.entity, spear, 0, 1) then spear_goal(e.entity, e.x, e.y, e.z) end
    local st2, parched = lce.spawn_entity(e.level, "backport:parched", e.x, e.y, e.z)
    if st2 == 0 and parched then lce.entity.mount(parched, camel); control(parched) end
  end)
  ctx.on("EntityDeath", function(e) seen[e.entity] = nil end)
end
return def
