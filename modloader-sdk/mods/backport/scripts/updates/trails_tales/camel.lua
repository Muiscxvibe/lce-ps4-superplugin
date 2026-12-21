-- Java 1.20: camel. Java's model (26.3 AdultCamelModel.createBodyLayer, a root bone over the body, hump, tail, head, ears and legs) and its keyframe
-- animations (CamelAnimation: walk, idle, sit down, sit pose, stand up, dash), an own drawn stand-in skin (private builds use Java's camel.png).
-- "java:camel" (modules/entities195/camel195.inc) is the horse class with TWO SEATS (canAddPassenger vt +0x390 and positionRider vt +0x310 on its
-- private vtable: the front seat is at z 0.5, the rear at -0.7, animals in a pair get +0.2, as Camel.getPassengerAttachmentPoint) and Java's
-- sitting: an idle camel sits down (40 ticks), stays sat and stands up (52 ticks); a rider makes it stand at once. Attributes: 32 health, speed 0.09,
-- fixed dash jump strength (Camel.createAttributes: MAX_HEALTH 32, MOVEMENT_SPEED 0.09, JUMP_STRENGTH 0.42).
-- Natural spawns: Java's desert (BiomeDefaultFeatures.desertSpawns: camel weight 1, groups of 1); the desert village spawn rule has no 1.95 counterpart (a village
-- is placed by the structure code, which has no per-structure mob list here).
-- The dash (the rider's jump: 22.2222 horizontal and 1.4285 vertical momentum, 55 tick cooldown, the dash clip) and cactus breeding (a cactus in hand puts
-- an adult into love mode; two in love make a baby camel) are native: see camel195.inc.
-- Camels start tame. The dash uses the live speed attribute and plays dash and ready sounds.
-- Missing the cooldown HUD, jump effects, surface speed factors and village-specific spawning.
local KEY = "backport:camel"
local BREED_SAME_TYPE = 11   -- lce_ai_goal_kind
return {
  id = "camel", update = "trails_tales", java = "1.20", title = "Camel", default = true,
  entities = {
    {key = KEY, name = "Camel", no_name_tag = true, base_mob = "minecraft:horse", behaviour = "java:camel", model = "camel",
     category = 0, spawn_egg = true, max_health_milli = 32000, move_speed_milli = 90,
     sound_ambient = "backport:camel_ambient#entity.horse.ambient", sound_hurt = "backport:camel_hurt#entity.horse.hurt",
     sound_death = "backport:camel_death#entity.horse.death",
     goals = {{kind = BREED_SAME_TYPE, priority = 3, speed_milli = 1000, param = "minecraft:cactus"}},
     spawn_weight = 1, min_group = 1, max_group = 1, spawn_biomes = {"minecraft:desert", "minecraft:desert_hills"}},
  },
}
