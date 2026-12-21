-- Backport mob descriptor checks against Java 26.3 (Lua 5.4, mock lce). Run: lua54 tests/test_mobs.lua <mod dir> <vanilla_195.json>
-- Every number below is read from the 26.3 client jar (<Mob>.createAttributes, BiomeDefaultFeatures / OverworldBiomes
-- addSpawn(type, weight, min, max), data/minecraft/loot_table/entities/<mob>.json); the comment says where.
local MOD, VANILLA = arg[1], arg[2]
package.path = MOD .. "/scripts/?.lua;" .. MOD .. "/tests/?.lua;" .. package.path
local Mock = require("mock_lce")
local names = Mock.vanilla_names(VANILLA)

local checks, fails = 0, 0
local function check(cond, what)
  checks = checks + 1
  if not cond then fails = fails + 1; print("FAIL " .. what) end
end
local function eq(a, b, what) check(a == b, ("%s: got %s, want %s"):format(what, tostring(a), tostring(b))) end

local C = require("lib.catalog")
local BREED_SAME_TYPE = 11

-- key -> {Java reference}. health / speed / attack are createAttributes values times 1000.
local JAVA = {
  ["backport:goat"] = {file = "caves_cliffs_1/goat", base = "minecraft:cow", behaviour = "java:goat", health = 10000, speed = 200,
                       drops = 1, spawn = {weight = 5, min = 1, max = 3},   -- OverworldBiomes basePeaks / snowySlopes: addSpawn(GOAT, 5, 1, 3)
                       offspring = true, model = "goat"},
  -- Fox.createAttributes (MOVEMENT_SPEED 0.3, MAX_HEALTH 10, ATTACK_DAMAGE 2, FOLLOW_RANGE 32); entities/fox.json is empty;
  -- OverworldBiomes.taiga / oldGrowthTaiga: addSpawn(FOX, 8, 2, 4)
  ["backport:fox"] = {file = "vp_leftovers/fox", base = "minecraft:polar_bear", behaviour = "java:fox", health = 10000, speed = 300,
                      drops = 0, spawn = {weight = 8, min = 2, max = 4}, offspring = true, model = "fox", follow = 32000},
  -- Frog.createAttributes (MAX_HEALTH 10, ATTACK_DAMAGE 10); entities/frog.json is empty; BiomeDefaultFeatures.swampSpawns:
  -- addSpawn(FROG, 10, 2, 5)
  ["backport:frog"] = {file = "wild/frog", base = "minecraft:rabbit", behaviour = "java:frog", health = 10000,
                       drops = 0, spawn = {weight = 10, min = 2, max = 5}, model = "frog"},
  -- Armadillo.createAttributes (MAX_HEALTH 12, MOVEMENT_SPEED 0.14); OverworldBiomes.savanna addSpawn(ARMADILLO, 10, 2, 3);
  -- entities/armadillo.json is empty (the scute comes from the shedding timer, gameplay/armadillo_shed)
  ["backport:armadillo"] = {file = "armored_paws/armadillo", base = "minecraft:pig", behaviour = "java:armadillo", health = 12000, speed = 140,
                            drops = 1, spawn = {weight = 10, min = 2, max = 3}, offspring = true, model = "armadillo"},
  -- Axolotl.createAttributes (MAX_HEALTH 14, ATTACK_DAMAGE 2); entities/axolotl.json is empty; no lush caves in 1.95: no natural spawn
  ["backport:axolotl"] = {file = "caves_cliffs_1/axolotl", base = "minecraft:cod", behaviour = "java:axolotl", health = 14000,
                          drops = 0, model = "axolotl"},
  -- GlowSquid: Squid.createAttributes MAX_HEALTH 10; entities/glow_squid.json: glow ink sac 1-3; natural spawn weight 10, groups 4-6 (UNDERGROUND_WATER_CREATURE), rule in cavespawn195.inc
  ["backport:glow_squid"] = {file = "caves_cliffs_1/glow_squid", base = "minecraft:squid", behaviour = "java:glow_squid", health = 10000, drops = 1, model = "glow_squid"},
  -- Allay.createAttributes (MAX_HEALTH 20, FLYING_SPEED 0.1, MOVEMENT_SPEED 0.1); entities/allay.json is empty; no natural spawn
  ["backport:allay"] = {file = "wild/allay", base = "minecraft:parrot", behaviour = "java:allay", health = 20000, drops = 0, model = "allay"},
  -- Tadpole: MAX_HEALTH 6; entities/tadpole.json is empty; no natural spawn (frogspawn is not in 1.95)
  ["backport:tadpole"] = {file = "wild/tadpole", base = "minecraft:cod", health = 6000, drops = 0, model = "tadpole"},
  -- Sniffer.createAttributes (MAX_HEALTH 14, MOVEMENT_SPEED 0.1); entities/sniffer.json is empty (the dug seeds are drops[0] / drops[1]); no natural spawn
  ["backport:sniffer"] = {file = "trails_tales/sniffer", base = "minecraft:polar_bear", behaviour = "java:sniffer", health = 14000, speed = 100,
                          drops = 2, offspring = true, model = "sniffer"},
  -- Camel.createAttributes (MAX_HEALTH 32, MOVEMENT_SPEED 0.09); no loot of its own beyond the horse's
  ["backport:camel"] = {file = "trails_tales/camel", base = "minecraft:horse", behaviour = "java:camel", health = 32000, speed = 90, drops = 0, model = "camel",
                        spawn = {weight = 1, min = 1, max = 1}, offspring = true},   -- cactus breeding: BREED_SAME_TYPE with minecraft:cactus
  -- AbstractNautilus.createAttributes (MAX_HEALTH 15, ATTACK_DAMAGE 3, KNOCKBACK_RESISTANCE 0.3); no natural spawn rule in 1.95
  ["backport:nautilus"] = {file = "mounts_of_mayhem/nautilus", base = "minecraft:cod", behaviour = "java:nautilus", health = 15000, drops = 0, model = "nautilus"},
  ["backport:zombie_nautilus"] = {file = "mounts_of_mayhem/nautilus", base = "minecraft:cod", behaviour = "java:nautilus", health = 15000, drops = 1, model = "zombie_nautilus"},
  -- HappyGhast.createAttributes (MAX_HEALTH 20, FLYING_SPEED 0.05, MOVEMENT_SPEED 0.05); no natural spawn (dried ghasts only)
  ["backport:happy_ghast"] = {file = "chase_the_skies/happy_ghast", base = "minecraft:parrot", behaviour = "java:happy_ghast", health = 20000, drops = 0, model = "happy_ghast"},
  -- Hoglin.createAttributes / Zoglin.createAttributes (MAX_HEALTH 40, MOVEMENT_SPEED 0.3, KNOCKBACK_RESISTANCE 0.6); loot tables
  -- entities/hoglin.json (porkchop 2-4, leather 0-1) and entities/zoglin.json (rotten flesh 1-3); no natural spawn in 1.95
  ["backport:hoglin"] = {file = "nether/hoglin", base = "minecraft:polar_bear", behaviour = "java:hoglin", health = 40000, speed = 300,
                         drops = 2, model = "hoglin", knockback = 600, follow = 16000},
  ["backport:zoglin"] = {file = "nether/hoglin", base = "minecraft:polar_bear", behaviour = "java:zoglin", health = 40000, speed = 300,
                         drops = 1, model = "zoglin", knockback = 600, follow = 16000},
  -- Piglin / PiglinBrute.createAttributes (16 / 50 health, speed 0.35, attack 5 / 7, follow range 16 / 12; the Java oracle agrees); a zombie pigman underneath, the AI is Lua (nether/piglin.lua)
  ["backport:piglin"] = {file = "nether/piglin", base = "minecraft:zombie_pigman", health = 16000, speed = 350, attack = 5000, drops = 0, model = "piglin", follow = 16000},
  ["backport:piglin_brute"] = {file = "nether/piglin", base = "minecraft:zombie_pigman", health = 50000, speed = 350, attack = 7000, drops = 0, model = "piglin_brute", follow = 12000},
}

local seen = {}
for _, path in ipairs(C.FEATURES) do
  local def = require("updates." .. path:gsub("/", "."))
  for _, e in ipairs(def.entities or {}) do
    local want = JAVA[e.key]
    if want then
      seen[e.key] = true
      eq(path, want.file, e.key .. ": feature file")
      eq(e.base_mob, want.base, e.key .. ": base mob")
      eq(e.behaviour, want.behaviour, e.key .. ": behaviour")
      eq(e.max_health_milli, want.health, e.key .. ": Java max health")
      eq(e.move_speed_milli, want.speed, e.key .. ": Java movement speed")
      eq(e.attack_damage_milli, want.attack, e.key .. ": Java attack damage")
      eq(e.knockback_resistance_milli, want.knockback, e.key .. ": Java knockback resistance")
      eq(e.follow_range_milli, want.follow, e.key .. ": Java follow range")
      eq(e.model, want.model, e.key .. ": model")
      check(e.spawn_egg == true and e.no_name_tag == true, e.key .. ": spawn egg, no floating name")
      local real = 0
      for _, d in ipairs(e.drops or {}) do if (d.max or 1) > 0 then real = real + 1 end end   -- a 0..0 entry only replaces the base mob's stock loot
      eq(real, want.drops, e.key .. ": drops (the goat horn it drops from a ram; Java's loot table is empty)")
      if want.spawn then
        eq(e.spawn_weight, want.spawn.weight, e.key .. ": Java spawn weight")
        eq(e.min_group, want.spawn.min, e.key .. ": Java min group")
        eq(e.max_group, want.spawn.max, e.key .. ": Java max group")
        check(#(e.spawn_biomes or {}) > 0, e.key .. ": spawn biomes")
        for _, b in ipairs(e.spawn_biomes or {}) do
          local name = b:match("^minecraft:([a-z_]+)$")
          if e.key == "backport:armadillo" and b:match("^minecraft:mesa") then
            name = b:match("^minecraft:(mesa[a-z_]*)#6%.1%.2$")
          end
          check(name ~= nil, e.key .. ": biome key " .. b)
        end
      end
      local has_offspring = false
      for _, g in ipairs(e.goals or {}) do if g.kind == BREED_SAME_TYPE then has_offspring = true end end
      eq(has_offspring, want.offspring or false, e.key .. ": own-type offspring goal")
      for _, k in ipairs({"sound_ambient", "sound_hurt", "sound_death"}) do
        local vanilla = e[k] and (e[k]:match("#(.+)$") and "minecraft:" .. e[k]:match("#(.+)$") or e[k])   -- "backport:<mob>_<role>#entity.<mob>.<kind>": the mod's own sounds with a vanilla fallback
        check(e[k] == nil or (vanilla:match("^minecraft:entity%.[a-z_]+%.[a-z]+$") ~= nil and (e[k] == vanilla or e[k]:match("^backport:[a-z_]+#") ~= nil)),
              e.key .. ": " .. k .. " is a stock mob sound, or mod sounds with a stock fallback")
      end
    end
  end
end
for key in pairs(JAVA) do check(seen[key], key .. ": registered by a catalog feature") end

-- OverworldBiomes.badlands has its own spawn weight and group range.
do
  local d = require("updates.armored_paws.armadillo").entities[1]
  local seen_biome = {}
  for _, entry in ipairs(d.spawn_biomes) do seen_biome[entry] = true end
  for _, biome in ipairs({"mesa", "mesa_plateau", "mesa_plateau_stone", "mesa_bryce", "mesa_plateau_stone_mutated", "mesa_plateau_mutated"}) do
    check(seen_biome["minecraft:" .. biome .. "#6.1.2"], "badlands group 1..2: " .. biome)
  end
  for _, biome in ipairs({"savanna", "savanna_plateau", "savanna_mutated", "savanna_plateau_mutated"}) do
    check(seen_biome["minecraft:" .. biome], "savanna group 2..3: " .. biome)
  end
end

-- Through the mock register path (the same refusals entities195 gives): every mob registers with all switches on.
do
  for k in pairs(package.loaded) do
    if k:match("^lib%.") or k:match("^updates%.") or k:match("^shared%.") or k:match("^art%.") or k == "main" then package.loaded[k] = nil end
  end
  local L = Mock.new({vanilla = names, global = {["config.backport.enabled"] = true}})
  _G.lce, _G.BACKPORT = L.lce, nil
  dofile(MOD .. "/scripts/main.lua")
  eq(#L.refusals, 0, "mobs: no registration refusals (" .. table.concat(L.refusals, "; ") .. ")")
  for key in pairs(JAVA) do
    local found = false
    for _, d in ipairs(L.reg.entity or {}) do if d.key == key then found = true end end
    check(found, key .. ": registered")
  end
end

print(("backport mob tests: %d checks, %d failures"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
