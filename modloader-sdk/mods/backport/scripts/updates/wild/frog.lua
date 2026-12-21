-- Java 1.19: frog. Java's model (26.3 FrogModel.createBodyLayer), a simplified walk (arms and legs swing, head follows the look;
-- Java's keyframe animations for walking, jumping, croaking, the tongue and swimming are not ported) and, in private builds,
-- Java's frog_temperate.png (tools/import_java_art.py); own drawn art otherwise.
-- "java:frog" (modules/entities195/frog195.inc) is the rabbit class (it hops like a frog) with its goals replaced: swim,
-- panic 2.0, stroll 1.0, look at players, and slimes and magma cubes as attack targets (bite 10; Java's tongue). Attributes:
-- 10 health, attack 10; Java's loot table is empty. Spawns: swamp, weight 10, groups of 2-5 (BiomeDefaultFeatures.swampSpawns).
-- Not exact: the speed is the rabbit's, no tongue, croak, lily-pad leaps, swimming, variant skins (Java's swamp frog is
-- temperate, the only one used here), frogspawn, tadpoles, froglights, eating only small slimes, breeding (slimeball).
local KEY = "backport:frog"
return {
  id = "frog", update = "wild", java = "1.19", title = "Frog", default = true,
  entities = {
    {key = KEY, name = "Frog", no_name_tag = true, base_mob = "minecraft:rabbit", behaviour = "java:frog", model = "frog",
     category = 0, spawn_egg = true, max_health_milli = 10000,
     sound_ambient = "backport:frog_ambient#entity.rabbit.ambient", sound_hurt = "backport:frog_hurt#entity.rabbit.hurt",
     sound_death = "backport:frog_death#entity.rabbit.death",
     spawn_weight = 10, min_group = 2, max_group = 5, spawn_biomes = {"minecraft:swampland", "minecraft:swampland_mutated"}},
  },
}
