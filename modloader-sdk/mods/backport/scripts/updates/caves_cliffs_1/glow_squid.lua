-- Java 1.17: glow squid and glow ink sac. Java's model (26.3 SquidModel.createBodyLayer: a 12 x 16 x 12 body and eight 2 x 18 x 2 tentacles on a ring,
-- tools/gen_squid_geo.py), its tentacle pulse (Squid.aiStep: sin(t^2 pi) pi/4 over the first half of a 42 tick cycle, approximated by a clip), the full-
-- brightness skin as an emissive layer (GlowSquidRenderer: block light 15) and, in private builds, Java's glow_squid.png (tools/import_java_art.py);
-- own drawn art otherwise. The squid class underneath keeps its swimming, fleeing and ink behaviour; 10 health; drops 1 to 3 glow ink sacs (Looting +1).
-- Natural spawn (modules/entities195/cavespawn195.inc): weight 10, groups of 4-6 in the biomes the squid spawns in, only at Y <= sea level - 33 (30) in water, which in a tall world
-- includes the Java caves below 0. Not exact: Java also needs raw brightness 0 and only spawns in lush / dripstone cave biomes (neither is in 1.95), no dark flash when
-- hurt (darkTicksRemaining), no glow ink particles, the glow ink sac does not light up sign text, no glow item frame, no baby squid, squid sounds.
local art = require("art.items")
local KEY, SAC = "backport:glow_squid", "backport:glow_ink_sac"
return {
  id = "glow_squid", update = "caves_cliffs_1", java = "1.17", title = "Glow squid", default = true,
  textures = {{key = SAC, atlas = "items", art = art.glow_ink_sac}},
  items = {{key = SAC, name = "Glow Ink Sac", texture = SAC, creative_tab = "minecraft:materials"}},
  entities = {
    {key = KEY, name = "Glow Squid", no_name_tag = true, base_mob = "minecraft:squid", behaviour = "java:glow_squid", model = "glow_squid",
     spawn_weight = 10, min_group = 4, max_group = 6,   -- Java: UNDERGROUND_WATER_CREATURE GLOW_SQUID weight 10, group 4-6 (the squid's biomes; the rule is cavespawn195.inc)
     category = 2, spawn_egg = true, max_health_milli = 10000,
     sound_ambient = "backport:glow_squid_ambient#entity.squid.ambient", sound_hurt = "backport:glow_squid_hurt#entity.squid.hurt",
     sound_death = "backport:glow_squid_death#entity.squid.death",
     drops = {{item = SAC, min = 1, max = 3, looting_bonus = 1}}},
  },
}
