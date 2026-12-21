-- Java 1.15: bee. Its model, skin and animation are Java's own: models/bee.geo.json is generated from the 26.3 client's
-- AdultBeeModel.createBodyLayer by tools/java_model_geo.py, animations/bee.animation.json is BeeModel.setupAnim +
-- bobUpAndDown (wings +-27 degrees at 120.32 degrees a tick, legs tucked to 45, body bob 0.9 px), and private builds use
-- Java's bee.png (tools/import_java_art.py). Java's bee flies with FlyingMoveControl and FlyingPathNavigation, as the
-- parrot does, so the parrot is the base: 10 health, follow range 48 (Bee.createAttributes).
-- behaviour "java:bee" is Java's bee AI on the parrot class (modules/entities195/bee195.inc): it hovers (no landing),
-- wanders (BeeWanderGoal) and pollinates flowers (BeePollinateGoal: hovers over a flower ~20 s, then has nectar); the
-- parrot's own goals, taming, cookies and imitation sounds are gone. Bees go home to nests and hives (with nectar, at
-- night, in rain) and fill them with honey. A bee that is hit gets angry for 20..39 s with every bee around, chases at
-- 1.4, stings for 2 (attack 2) with poison (Normal 10 s, Hard 18 s), then has stung: it calms down and dies a while later.
-- Not yet: harvesting a hive angering the bees, growing crops, breeding and following flowers, the nectar and angry
-- looks, stingers stuck in players, natural spawns with nests, bee sounds.
local KEY = "backport:bee"
local def
-- Model states (the clips of animations/bee.animation.json, generated from Java by tools/gen_pose_clips.py): 1 on the ground, 2 rolling, 3 angry; aux 1 = the stinger is gone.
def = {
  id = "bee", update = "buzzy_bees", java = "1.15", title = "Bee", default = true,
  entities = {
    -- the name labels the spawn egg ("Spawn Bee") only: no custom name, so no floating name tag (Java bees have none)
    {key = KEY, name = "Bee", no_name_tag = true, base_mob = "minecraft:parrot", behaviour = "java:bee", model = "bee",
     category = 0, spawn_egg = true,
     max_health_milli = 10000, follow_range_milli = 16000, move_speed_milli = 300,
     drops = {{item = "minecraft:stick", min = 0, max = 0}}},   -- attack 2: java:bee registers it (a parrot has none)
  },
}
return def
