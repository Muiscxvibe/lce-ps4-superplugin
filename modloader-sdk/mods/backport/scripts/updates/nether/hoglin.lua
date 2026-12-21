-- Java 1.16: hoglin and zoglin. Java's model (26.3 HoglinModel.createBodyLayer), its walk and ear animation (HoglinModel.setupAnim:
-- legs cos(walk) * 1.2 * speed, ears swing with sin(walk)) and, in private builds, Java's hoglin.png / zoglin.png
-- (tools/import_java_art.py); own drawn art otherwise.
-- Both are "java:hoglin" / "java:zoglin" (modules/entities195/hoglin195.inc) on the polar bear class, with its goals replaced by
-- Java's: swim, melee at speed 1.0, a baby follows its parent at 0.6, stroll 0.4, look at players, hurt-by with alerting,
-- and the target: a hoglin attacks the nearest visible player, a zoglin any living entity that is not a zoglin. Attributes:
-- 40 health, speed 0.3, knockback resistance 0.6, attack 6 (set natively), follow range 32 (hoglin) / 16 (zoglin). A hit
-- does attack / 2 + nextInt(attack) damage and throws the target. Drops (26.3 loot tables): hoglin 2-4 porkchop and 0-1
-- leather, each +0..1 per Looting level; zoglin 1-3 rotten flesh (+0..1 per level).
-- Not exact: no natural spawns (Java spawns hoglins in crimson forests and bastions, which 1.95 does not generate), no
-- breeding (crimson fungus is not an item here), no repellents, no zombification, no headbutt animation, cooked porkchop
-- when burning is not dropped, pig sounds (1.95 has no hoglin sounds), babies hit like adults.
local HOGLIN, ZOGLIN = "backport:hoglin", "backport:zoglin"
return {
  id = "hoglin", update = "nether", java = "1.16", title = "Hoglin, zoglin", default = true,
  entities = {
    {key = HOGLIN, name = "Hoglin", no_name_tag = true, base_mob = "minecraft:polar_bear", behaviour = "java:hoglin", model = "hoglin",
     category = 1, spawn_egg = true,
     max_health_milli = 40000, move_speed_milli = 300, knockback_resistance_milli = 600, follow_range_milli = 16000,
     sound_ambient = "backport:hoglin_ambient#entity.pig.ambient", sound_hurt = "backport:hoglin_hurt#entity.pig.hurt",
     sound_death = "backport:hoglin_death#entity.pig.death",
     drops = {{item = "minecraft:porkchop", min = 2, max = 4, looting_bonus = 1},
              {item = "minecraft:leather", min = 0, max = 1, looting_bonus = 1}}},
    {key = ZOGLIN, name = "Zoglin", no_name_tag = true, base_mob = "minecraft:polar_bear", behaviour = "java:zoglin", model = "zoglin",
     category = 1, spawn_egg = true,
     max_health_milli = 40000, move_speed_milli = 300, knockback_resistance_milli = 600, follow_range_milli = 16000,
     sound_ambient = "backport:zoglin_ambient#entity.pig.ambient", sound_hurt = "backport:zoglin_hurt#entity.pig.hurt",
     sound_death = "backport:zoglin_death#entity.pig.death",
     drops = {{item = "minecraft:rotten_flesh", min = 1, max = 3, looting_bonus = 1}}},
  },
}
