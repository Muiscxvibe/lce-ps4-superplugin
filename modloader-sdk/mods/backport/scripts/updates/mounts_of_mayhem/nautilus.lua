-- Java 1.21.11 / 26.3: the nautilus and the zombie nautilus. Java's model (26.3 NautilusModel.createBodyMesh: a shell with its body and three mouth parts) and its swim
-- animation (NautilusAnimation, played with the walk like QuadrupedModel), own drawn stand-in skins (private builds use Java's nautilus.png / zombie_nautilus[_coral].png).
-- "java:nautilus" (modules/entities195/nautilus195.inc) is the fish class with its goals replaced like the axolotl's: swim, panic 1.6 and swim about at 1.0
-- (NautilusAi: RandomStroll.swim(1.0)); attributes 15 health, attack damage 3, knockback resistance 0.3 (AbstractNautilus.createAttributes).
-- State: the entity's model variant is a bit set (1 tamed, 2 saddled, 4 in love, 8 coral skin, 16 x material armour) and its age a side table (a baby swims at half size).
--   * Taming: a right click with a pufferfish (raw fish, data 3) feeds a wild adult and tames it one time in three (tryToTame).
--   * Saddle: a saddle on a tamed adult; shears take the armour and then the saddle off again (Java: its inventory screen). An empty hand on a saddled one climbs on;
--     the rider swims it along its look, and holding jump then letting go dashes (native: executeRidersJump, 40 tick cooldown).
--   * Armour: copper, iron, gold, diamond and netherite nautilus armour (BODY armour 4, 5, 7, 11, 19 of ArmorMaterials) is put on a tamed adult with a right click and takes
--     defence / 25 off the damage it suffers. Only the netherite one is crafted in Java (smithing: diamond armour + netherite ingot, here a 2 cell recipe); the others are
--     loot in Java and creative items here. The armour is drawn (Java's NautilusArmorModel as a layer per material: the mob's layer variant bits gate it), and so is the saddle (NautilusSaddleModel).
--   * Breeding: a tamed adult fed any fish goes into love mode (600 ticks); a second one in love within 8 blocks makes a baby (age -24000) at once and both wait 6000 ticks
--     (Animal.spawnChildFromBreeding without the pathfinding to each other). A baby fed fish grows up faster (10 percent of its remaining time).
--   * Natural spawns: Java's water_creature spawner, groups of 1: weight 5 in the ocean, deep ocean, lukewarm, deep lukewarm and warm oceans and 2 in the cold, deep cold, frozen
--     and deep frozen ones (one spawn entry per biome: "biome#weight"). The zombie nautilus has no biome spawner in Java.
-- The zombie nautilus (ZombieNautilus: movement speed 1.1, rotten flesh 0-3 on a player kill) takes the same taming, saddle and riding; its coral skin (warm ocean) is a
-- texture variant picked when it is spawned in a warm ocean. It cannot be a baby.
-- The baby is Java's NautilusModel.createBabyBodyLayer (64 x 64) with its own skin; the zombie nautilus' coral decoration is ZombieNautilusCoralModel's corals tree as a layer (warm variant).
-- Everything above (tame, saddle, armour, age, love, the coral skin) is saved with the entity ("bpvar" / "bpage", modules/entities195 persistence).
-- Not exact: no inventory screen or chest, no Breath of the Nautilus effect for its rider, armour without toughness, cod sounds as the fallback (the zombie one has none of its own).
local art = require("art.items")
local KEY, ZKEY = "backport:nautilus", "backport:zombie_nautilus"
local MATERIALS = {"copper", "iron", "gold", "diamond", "netherite"}
local METAL_RGB = {0xc07050, 0xd8d8d8, 0xf0d040, 0x40d8d0, 0x4a4450}
local def = {
  id = "nautilus", update = "mounts_of_mayhem", java = "1.21.11", title = "Nautilus", default = true,
  textures = {}, items = {}, recipes = {},
  entities = {
    {key = KEY, name = "Nautilus", no_name_tag = true, base_mob = "minecraft:cod", behaviour = "java:nautilus", model = "nautilus",
     category = 2, spawn_egg = true, max_health_milli = 15000,
     sound_ambient = "backport:nautilus_ambient#entity.cod.ambient", sound_hurt = "backport:nautilus_hurt#entity.cod.hurt",
     sound_death = "backport:nautilus_death#entity.cod.death",
     spawn_weight = 5, min_group = 1, max_group = 1,   -- "biome#weight": a spawn entry per biome (BiomeDefaultFeatures: 5 in the temperate and warm oceans, 2 in the cold and frozen ones)
     spawn_biomes = {"minecraft:ocean", "minecraft:deep_ocean", "minecraft:lukewarm_ocean", "minecraft:deep_lukewarm_ocean", "minecraft:warm_ocean",
                     "minecraft:cold_ocean#2", "minecraft:deep_cold_ocean#2", "minecraft:frozen_ocean#2", "minecraft:deep_frozen_ocean#2"}},
    {key = ZKEY, name = "Zombie Nautilus", no_name_tag = true, base_mob = "minecraft:cod", behaviour = "java:nautilus", model = "zombie_nautilus",
     category = 2, spawn_egg = true, max_health_milli = 15000,
     sound_ambient = "backport:zombie_nautilus_ambient#entity.cod.ambient", sound_hurt = "backport:zombie_nautilus_hurt#entity.cod.hurt",
     sound_death = "backport:zombie_nautilus_death#entity.cod.death",
     drops = {{item = "minecraft:rotten_flesh", min = 0, max = 3, looting_bonus = 1}}},
  },
}
for i, m in ipairs(MATERIALS) do
  local key = "backport:" .. m .. "_nautilus_armor"
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = art.harness(METAL_RGB[i])}
  def.items[#def.items + 1] = {key = key, name = m:sub(1, 1):upper() .. m:sub(2) .. " Nautilus Armor", texture = key, max_stack = 1, creative_tab = "minecraft:tools"}
end
def.recipes[1] = {key = "backport:netherite_nautilus_armor_recipe", result = "backport:netherite_nautilus_armor", count = 1, width = 2, height = 1,
                  cells = {"backport:diamond_nautilus_armor", "backport:netherite_ingot"}}
local TAMED, SADDLED, LOVE, CORAL = 1, 2, 4, 8
local BORN, COOLDOWN = -24000, 6000
local WARM_OCEAN = 42   -- spawns_coral_variant_zombie_nautilus is #minecraft:warm_ocean only
function def.behaviour(ctx)
  local saddle, fish, shears, armour_ids
  local function init()
    if saddle then return end
    saddle = lce.resolve_item("minecraft:saddle") or -1
    fish = lce.resolve_item("minecraft:fish") or -1
    shears = lce.resolve_item("minecraft:shears") or -1
    armour_ids = {}
    for i, m in ipairs(MATERIALS) do
      local id = lce.resolve_item("backport:" .. m .. "_nautilus_armor")
      if id and id > 0 then armour_ids[id] = i end
    end
  end
  local function key_of(e)
    for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 6, 16) or {}) do
      if n.entity == e.entity then return n.key end
    end
  end
  -- a zombie nautilus spawned in a warm ocean takes the coral skin (ZombieNautilusVariant spawn_conditions)
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or e.type ~= "cod" then return end
    if key_of({x = e.x, y = e.y, z = e.z, entity = e.entity}) ~= ZKEY then return end
    if lce.world.biome_at(math.floor(e.x), math.floor(e.z)) == WARM_OCEAN then
      lce.entity.set_variant(e.entity, (lce.entity.get_variant(e.entity) or 0) | CORAL)
    end
  end)
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.attacker then return end
    init()
    local key = key_of(e)
    if key ~= KEY and key ~= ZKEY then return end
    local v = lce.entity.get_variant(e.entity) or 0
    local held = e.attacker_item_id or 0
    local age = lce.entity.get_age(e.entity) or 0
    local adult = age >= 0
    local ps = lce.player.state(e.attacker)
    local slot = held ~= 0 and ps and lce.player.get_slot(e.attacker, ps.selected_slot) or nil
    local puffer = held == fish and slot and slot.aux == 3
    if v & TAMED == 0 then
      if puffer and adult then                                       -- the taming food: one feeding in three tames it
        lce.consume_held_item(e.attacker, 1)
        if math.random(3) == 1 then lce.entity.set_variant(e.entity, v | TAMED) end
        return true
      end
      return
    end
    if held == fish then                                             -- NAUTILUS_FOOD (the fishes): a baby grows, an adult goes into love
      if not adult then
        lce.consume_held_item(e.attacker, 1)
        lce.entity.set_age(e.entity, age + math.floor(-age * 0.1))
        return true
      end
      if key == KEY and age == 0 and v & LOVE == 0 then
        lce.consume_held_item(e.attacker, 1)
        v = v | LOVE
        lce.entity.set_variant(e.entity, v)
        for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 8, 32) or {}) do
          if n.entity ~= e.entity and n.key == KEY and (lce.entity.get_variant(n.entity) or 0) & LOVE ~= 0 and (lce.entity.get_age(n.entity) or 1) == 0 then
            local status, baby = lce.spawn_entity(e.level, KEY, e.x, e.y, e.z)   -- Animal.spawnChildFromBreeding
            if status == 0 and baby then lce.entity.set_age(baby, BORN) end
            lce.entity.set_variant(e.entity, v & ~LOVE); lce.entity.set_age(e.entity, COOLDOWN)
            lce.entity.set_variant(n.entity, (lce.entity.get_variant(n.entity) or 0) & ~LOVE); lce.entity.set_age(n.entity, COOLDOWN)
            break
          end
        end
        return true
      end
    end
    if adult and v & SADDLED == 0 and held == saddle then
      lce.entity.set_variant(e.entity, v | SADDLED)
      lce.consume_held_item(e.attacker, 1)
      return true
    end
    if adult and armour_ids[held] and (v >> 4) & 7 == 0 then       -- armour on a tamed adult
      lce.entity.set_variant(e.entity, v | (armour_ids[held] << 4))
      lce.consume_held_item(e.attacker, 1)
      return true
    end
    if held == shears and (v & SADDLED ~= 0 or (v >> 4) & 7 ~= 0) then   -- shears take the armour, then the saddle, off again
      local passengers = lce.entity.passengers(e.entity)
      if passengers and #passengers > 0 then return end
      local material = (v >> 4) & 7
      if material ~= 0 then
        lce.entity.set_variant(e.entity, v & ~(7 << 4))
        lce.give_item(e.attacker, "backport:" .. MATERIALS[material] .. "_nautilus_armor", 1)
      else
        lce.entity.set_variant(e.entity, v & ~SADDLED)
        lce.give_item(e.attacker, "minecraft:saddle", 1)
      end
      return true
    end
    if v & SADDLED ~= 0 and adult and held == 0 then                 -- an empty hand climbs on
      lce.entity.mount(e.attacker, e.entity)
      return true
    end
  end)
end
return def
