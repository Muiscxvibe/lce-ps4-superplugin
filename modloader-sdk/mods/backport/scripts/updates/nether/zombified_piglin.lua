-- Java 1.16 (model and name 26.3): the zombified piglin. Java 26.3 draws it with the piglin's own model (AdultZombifiedPiglinModel / BabyZombifiedPiglinModel create the piglin body layers: the wide
-- arms and the ears) and its own pictures (zombified_piglin.png / _baby.png; tools/import_java_art.py in private builds, a green stand-in otherwise), arms held out in front as a zombie's
-- (AnimationUtils.animateZombieArms: -pi / 2.25 passive, -pi / 1.5 aggressive, the swing terms, the arm bob; animations/zombified_piglin.animation.json, factor 1 = aggressive) and ears at 30 / 5 degrees.
-- The stock 1.95 zombie pigman keeps its old look (a renamed model would need a stock-mob renderer swap), so "backport:zombified_piglin" is a clone of it with that model, and every stock
-- pigman that spawns or loads is replaced by one (position, age and held item are kept; the next tick the clone is the one the player sees). It is the pigman underneath: stats, anger, gold sword,
-- sounds and loot are the stock pigman's (Java's zombified piglin has the same health 20, speed 0.23, attack 5; the oracle compares it).
-- Replacement keeps what the stock pigman had: health, anger time (NBT "Anger"), its target, age (IsBaby) and the held item. Loot is Java's table: rotten flesh 0..1 and gold nugget 0..1 (+ Looting) from the
-- game's drop list, and the gold ingot with its exact chance (killed by a player: 2.5 %, Looting I 3.5 %, +1 % per further level) rolled by the script. A baby that holds a weapon lowers its arms
-- (AnimationUtils.animateZombieArms: raiseArms = !isBaby || mainHand empty): model factor 2.
-- Not exact: armour does not render on the clone (the custom model has no armour layers: needs a models195 renderer that keeps the stock humanoid armour layer), worn armour is not carried over.
local KEY = "backport:zombified_piglin"
local def = {
  id = "zombified_piglin", update = "nether", java = "1.16", title = "Zombified piglin", default = true,
  entities = {
    {key = KEY, name = "Zombified Piglin", no_name_tag = true, base_mob = "minecraft:zombie_pigman", model = "zombified_piglin", category = 0, spawn_egg = true,
     max_health_milli = 20000, move_speed_milli = 230, attack_damage_milli = 5000,
     drops = {{item = "minecraft:rotten_flesh", min = 0, max = 1, looting_bonus = 1}, {item = "minecraft:gold_nugget", min = 0, max = 1, looting_bonus = 1}}},
  },
}
-- pure: should a pigman that just appeared be replaced? `key` = what the world says it is
function def.should_replace(key) return key == "minecraft:zombie_pigman" end
-- pure: the factor sent to the model for "aggressive" (ZombifiedPiglin.isAggressive: it has a target)
-- pure: the gold ingot chance of the loot table (random_chance_with_enchanted_bonus: unenchanted 0.025, enchanted linear 0.035 + 0.01 per level above the first)
function def.ingot_chance(looting) if (looting or 0) >= 1 then return 0.035 + 0.01 * (looting - 1) end return 0.025 end
-- pure: baby with a weapon lowers the arms
function def.arms_lowered(baby, held_item) return baby and held_item and held_item > 0 end
function def.aggressive_factor(has_target) return has_target and 1.0 or 0.0 end

function def.behaviour(ctx)
  local MS = require("lib.model_state")
  MS.setup(ctx)
  local seen, shown, key_of, tickn = {}, {}, {}, {}
  local function kind_of(e)
    local v = key_of[e.entity]
    if v ~= nil then return v end
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 4, 24) or {}) do if n.entity == e.entity then v = n.key end end
    end
    if v then key_of[e.entity] = v end
    return v
  end
  local function forget(e) if e.entity then seen[e.entity], shown[e.entity], key_of[e.entity] = nil, nil, nil end end
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function() seen, shown, key_of = {}, {}, {} end)
  local function nbt(h, path) if lce.entity_nbt_get then local ok, v = pcall(lce.entity_nbt_get, h, path); if ok then return v end end return nil end
  local function replace(e)
    if not (lce.spawn_entity and lce.entity and lce.entity.despawn) then return end
    local health, anger, baby = nbt(e.entity, "Health"), nbt(e.entity, "Anger"), nbt(e.entity, "IsBaby")
    local target = lce.entity.get_target and lce.entity.get_target(e.entity)
    local held = lce.entity.get_held_item and lce.entity.get_held_item(e.entity)
    local st, clone = lce.spawn_entity(e.level, KEY, math.floor(e.x), math.floor(e.y), math.floor(e.z))
    if st ~= 0 or not clone then return end
    local tag = {}
    if baby and baby ~= 0 then tag[#tag + 1] = "IsBaby:1b" end
    if health and health > 0 then tag[#tag + 1] = string.format("Health:%.3ff", health) end
    if anger and anger ~= 0 then tag[#tag + 1] = string.format("Anger:%ds", anger) end
    if #tag > 0 and lce.nbt then pcall(lce.nbt.merge, clone, "{" .. table.concat(tag, ",") .. "}") end
    if target and lce.entity.set_target then pcall(lce.entity.set_target, clone, target) end
    if held and held.item and held.item > 0 and lce.entity.set_held_item then pcall(lce.entity.set_held_item, clone, held.item, held.aux or 0, held.count or 1) end
    pcall(lce.entity.despawn, e.entity)
  end
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or e.type ~= "zombie_pigman" or seen[e.entity] then return end
    seen[e.entity] = true
    local function go() if def.should_replace(kind_of(e)) then replace(e) end end
    if lce.schedule then lce.schedule(2, go) else go() end   -- the world needs the new mob in its lists before it can name it
  end)
  -- the aggressive arms (model factor 1) follow the target; a baby with a weapon lowers them (factor 2)
  local shown2 = {}
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or key_of[e.entity] ~= KEY and kind_of(e) ~= KEY then return end
    local f = def.aggressive_factor(lce.entity.get_target and lce.entity.get_target(e.entity) ~= nil)
    if shown[e.entity] ~= f then shown[e.entity] = f; MS.factor(e.entity, 1, f) end
    tickn[e.entity] = (tickn[e.entity] or 0) + 1
    if tickn[e.entity] % 10 == 1 then
      local held = lce.entity.get_held_item and lce.entity.get_held_item(e.entity)
      local b = nbt(e.entity, "IsBaby")
      local low = def.arms_lowered(b and b ~= 0, held and held.item) and 1.0 or 0.0
      if shown2[e.entity] ~= low then shown2[e.entity] = low; MS.factor(e.entity, 2, low) end
    end
  end)
  -- Java's gold ingot: only when a player killed it
  ctx.on("EntityDeath", function(e)
    if e.entity and key_of[e.entity] == KEY and e.by_player and lce.drop_item and math.random() < def.ingot_chance(e.looting) then
      pcall(lce.drop_item, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), "minecraft:gold_ingot", 1)
    end
    forget(e); shown2[e.entity] = nil; tickn[e.entity] = nil
  end)
end
return def
