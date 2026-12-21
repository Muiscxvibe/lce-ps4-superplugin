-- Java 1.20: sniffer. Java's model (26.3 SnifferModel.createBodyLayer) and keyframe animations (SnifferAnimation: scenting, sniffing,
-- walk, sniff-search, dig, stand-up), an own drawn stand-in skin (private builds use Java's sniffer.png: tools/import_java_art.py).
-- "java:sniffer" (modules/entities195/sniffer195.inc) is the polar bear class (1.3 x 1.4 box) with its goals replaced: swim, panic 2.0,
-- breed 1.0 with torchflower seeds (own type), tempt with them, follow the parent, stroll 0.4, look at players; and Java's dig cycle:
-- a 500..700 tick pause, 40 ticks scenting, 60 ticks sniffing, a walk to a grass block / dirt within 4 blocks, 160 ticks of digging
-- with the seed at tick 120 (a torchflower seed or a pitcher pod: drops[0] / drops[1]), then 60 ticks of rising.
-- Attributes: 14 health, speed 0.1 (Sniffer.createAttributes). Java's loot table is empty (the two drops are the dug seeds). No natural
-- spawn (Java sniffers only come from eggs).
-- Not exact: no sniffer egg (breeding makes a baby directly; no egg block), no happy state, no moss / mud (not in 1.95), no
-- digging sound / particles, no explored-spot memory, cow sounds.
local KEY, SEEDS, POD = "backport:sniffer", "backport:torchflower_seeds", "backport:pitcher_pod"
local BREED_SAME_TYPE = 11   -- lce_ai_goal_kind
return {
  id = "sniffer", update = "trails_tales", java = "1.20", title = "Sniffer", default = true,
  needs = {"torchflower", "pitcher_plant"},
  entities = {
    {key = KEY, name = "Sniffer", no_name_tag = true, base_mob = "minecraft:polar_bear", behaviour = "java:sniffer", model = "sniffer",
     category = 0, spawn_egg = true, max_health_milli = 14000, move_speed_milli = 100,
     sound_ambient = "backport:sniffer_ambient#entity.cow.ambient", sound_hurt = "backport:sniffer_hurt#entity.cow.hurt",
     sound_death = "backport:sniffer_death#entity.cow.death",
     goals = {{kind = BREED_SAME_TYPE, priority = 3, speed_milli = 1000, param = SEEDS}},
     drops = {{item = SEEDS, min = 1, max = 1}, {item = POD, min = 1, max = 1}}},
  },
}
