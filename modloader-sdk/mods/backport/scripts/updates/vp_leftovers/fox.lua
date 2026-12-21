-- Java 1.14: fox. Java's model (26.3 AdultFoxModel.createBodyLayer), its walk and head animation (the walking pose of
-- FoxModel.setupAnim: legs cos(walk * 0.6662) * 1.4 * speed, head follows the look) and, in private builds, Java's fox.png and
-- fox_snow.png (tools/import_java_art.py); own drawn art otherwise.
-- "java:fox" (modules/entities195/fox195.inc) is the polar bear class with its goals replaced by Java's Fox.registerGoals list:
-- swim, panic 2.2, breed 1.0, avoid players (16 blocks, 1.6 / 1.4) and wolves and polar bears (8), melee 1.2, follow the parent
-- 1.25, leap 0.4, stroll 1.0, look at players 24, targets chicken and rabbit (priority 4) and fish (6). Attributes are
-- Fox.createAttributes: 10 health, speed 0.3, attack 2, follow range 32. Java's fox loot table is empty (a fox only drops what
-- it holds). Its food is sweet berries (BREED_SAME_TYPE: the offspring of two foxes is a fox).
-- Spawns: taiga, old growth taiga and snowy taiga, weight 8, groups of 2-4 (OverworldBiomes.taiga / oldGrowthTaiga); 1.95's
-- taiga, cold taiga and mega taiga (and their hills).
-- Not exact: no stalking, pouncing, sleeping, perching, face-planting, shelter seeking, berry eating, item picking, trusting
-- (Java lets the players that bred a fox come close; here every player is avoided), no sleeping / crouching / pouncing pose in the
-- model, the variant (red or snow) is rolled 1 in 2 instead of following the biome, no turtle targets, ocelot sounds.
local KEY = "backport:fox"
local BREED_SAME_TYPE = 11   -- lce_ai_goal_kind
return {
  id = "fox", update = "vp_leftovers", java = "1.14", title = "Fox", default = true,
  entities = {
    {key = KEY, name = "Fox", no_name_tag = true, base_mob = "minecraft:polar_bear", behaviour = "java:fox", model = "fox",
     category = 0, spawn_egg = true,
     max_health_milli = 10000, move_speed_milli = 300, follow_range_milli = 32000,
     sound_ambient = "backport:fox_ambient#entity.ocelot.ambient", sound_hurt = "backport:fox_hurt#entity.ocelot.hurt", sound_death = "backport:fox_death#entity.ocelot.death",
     goals = {{kind = BREED_SAME_TYPE, priority = 3, speed_milli = 1000, param = "minecraft:sweet_berries"}},
     spawn_weight = 8, min_group = 2, max_group = 4,
     spawn_biomes = {"minecraft:taiga", "minecraft:taiga_hills", "minecraft:cold_taiga", "minecraft:cold_taiga_hills",
                     "minecraft:mega_taiga", "minecraft:mega_taiga_hills"}},
  },
}
