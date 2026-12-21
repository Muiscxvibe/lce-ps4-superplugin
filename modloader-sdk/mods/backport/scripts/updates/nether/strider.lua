-- Java 1.16: the strider. Java's model (26.3 AdultStriderModel / BabyStriderModel from the jar: a body with six bristles and two legs), its walk animation (StriderModel.setupAnim: body sway and bob,
-- legs swing and lift, the bristles flap with the walk and sway with age; tools/draw_entity_art.py strider_art for the own stand-in skins, tools/import_java_art.py maps Java's four pictures
-- for private builds) and the cold skin while it is not in lava.
-- It is a pig underneath (20 health, speed 0.175, a saddle and the pig's walking AI; the pig's drops are replaced by 2 to 5 string, +1 per Looting level, as the loot table). Breeding food is the warped fungus.
-- Lava: the game has no standing on a fluid, so a script floats it (Strider.floatStrider: in lava its motion is halved and pushed up by 0.05 each tick, which keeps it on the surface and bobbing)
-- and gives it Fire Resistance, so lava does not hurt it. Out of lava (not in it and not on it) it takes the cold skin (Strider.isSuffocating); its temperature changes the speed and animation.
-- Natural spawns: the pig class only spawns on grass, so the mod spawns striders itself: every 5 seconds a player in the Nether has a chance to get 1 or 2 striders on a lava lake 24 to 48 blocks
-- away (Java: weight 60 in the five Nether biomes), at most 6 within 64 blocks.
-- Out of lava it shivers (the clip) and is 34 percent slower, as Strider.setSuffocating.
-- Steering is Java's (Strider.getControllingPassenger, ItemBasedSteering, FoodOnAStickItem): the native behaviour "java:strider" (modules/entities195/strider195.inc) lets a saddled strider be steered by a
-- player rider who holds warped fungus on a stick (the pig's carrot on a stick does nothing here), at movement speed * 0.55 (0.35 out of lava) * the boost factor; using the stick while riding starts a boost
-- of 140 + nextInt(841) ticks (factor 1 + 1.15 * sin(pi * time / total)) and costs 1 durability (nothing in creative; a broken stick becomes a fishing rod with the same tag).
local KEY = "backport:strider"
local STICK = "backport:warped_fungus_on_a_stick"
local BREED_SAME_TYPE = 11   -- lce_ai_goal_kind
local def = {
  id = "strider", update = "nether", java = "1.16", title = "Strider", default = true, needs = {"nether_fungi"},
  entities = {
    {key = KEY, name = "Strider", no_name_tag = true, base_mob = "minecraft:pig", behaviour = "java:strider", steer_item = STICK, model = "strider", category = 0, spawn_egg = true,
     max_health_milli = 20000, move_speed_milli = 175,
     sound_ambient = "backport:strider_ambient#entity.pig.ambient", sound_hurt = "backport:strider_hurt#entity.pig.hurt", sound_death = "backport:strider_death#entity.pig.death",
     goals = {{kind = BREED_SAME_TYPE, priority = 2, speed_milli = 1000, param = "backport:warped_fungus"}},
     drops = {{item = "minecraft:string", min = 2, max = 5, looting_bonus = 1}}},
  },
}
-- Warped fungus on a stick (Java: durability 100, fishing rod + warped fungus, shaped "# " / " X"). The jockey's zombified piglin holds it.
def.textures = {{key = STICK, atlas = "items", art = require("art.items").warped_fungus_on_a_stick}}
def.items = {{key = STICK, name = "Warped Fungus on a Stick", texture = STICK, max_stack = 1, max_damage = 100, handheld = true, flat = false, creative_tab = "minecraft:tools"}}
def.recipes = {{key = STICK, result = STICK, count = 1, width = 2, height = 2, cells = {{item = "minecraft:fishing_rod", aux = -1}, false, false, "backport:warped_fungus"}}}
def.LAVA = {[10] = true, [11] = true}   -- flowing and still lava (the native block ids)
def.COLD, def.WARM = 1, 0
def.SPEED, def.COLD_MODIFIER = 0.175, -0.34                -- the model's texture variants
def.MAX_NEAR, def.SPAWN_EVERY, def.SPAWN_CHANCE_PERCENT = 6, 100, 30
-- pure: which jockey a fresh adult gets from the rolls nextInt(30) and nextInt(10) (Strider.finalizeSpawn)
function def.jockey_kind(r30, r10) if r30 == 0 then return "piglin" elseif r10 == 0 then return "baby" end return nil end
function def.baby_zombie(r) return r < 0.05 end   -- Zombie.getSpawnAsBabyOdds
-- pure: Strider.floatStrider: the motion while in lava
function def.float_motion(mx, my, mz) return mx * 0.5, my * 0.5 + 0.05, mz * 0.5 end
-- pure: the cold skin is for a strider that is neither in lava nor on it (the blocks at its feet and just below)
function def.is_warm(at_feet, below) return def.LAVA[at_feet] == true or def.LAVA[below] == true end
-- pure: a lava surface spot in a column: the lowest y with lava below air, scanning up; get(y) -> native block id
function def.find_surface(get, y0, y1)
  for y = y0, y1 do
    if def.LAVA[get(y)] and get(y + 1) == 0 then return y + 1 end
  end
  return nil
end

-- pure: Java's hurtAndConvertOnBreak: the stack is gone after the hurt (the item vanished from its slot)
function def.broke(after) return after ~= nil and after.item_id == 0 end
function def.creative(gamemode) return gamemode == 1 or gamemode == "creative" end

function def.behaviour(ctx)
  local MS = require("lib.model_state")
  MS.setup(ctx)
  local identified, warm, resist = {}, {}, {}
  local tick = 0
  local function is_strider(src, x, y, z)
    local v = identified[src]
    if v ~= nil then return v end
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(x, y, z, 24, 32) or {}) do if n.entity == src then v = n.key == KEY end end
    end
    -- A new spawn or a crowded query can omit this mob. Retry on the next observation.
    if v ~= nil then identified[src] = v end
    return v
  end
  local function id_at(level, x, y, z)
    local v = lce.get_block and lce.get_block(level, math.floor(x), math.floor(y), math.floor(z))
    return v and (v & 0xfff) or 0
  end
  local function forget(e)
    if e.entity then identified[e.entity], warm[e.entity], resist[e.entity] = nil, nil, nil end
  end
  ctx.on("EntityDeath", forget)
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function() identified, warm, resist, tick = {}, {}, {}, 0 end)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_strider(e.entity, e.x, e.y, e.z) then return end
    local feet, below = id_at(e.level, e.x, e.y + 0.1, e.z), id_at(e.level, e.x, e.y - 0.3, e.z)
    local in_lava = def.LAVA[feet] == true
    if in_lava and lce.entity and lce.entity.get_motion and lce.set_motion then
      local mx, my, mz = lce.entity.get_motion(e.entity)
      if mx then pcall(lce.set_motion, e.entity, def.float_motion(mx, my, mz)) end
    end
    local w = def.is_warm(feet, below)
    if warm[e.entity] ~= w then
      warm[e.entity] = w
      if lce.entity and lce.entity.set_variant then pcall(lce.entity.set_variant, e.entity, w and def.WARM or def.COLD) end
      MS.set(e.entity, w and 0 or 1)   -- shivering while cold (StriderRenderer.setupRotations: the body turns cos(age * 3.25) * pi * 0.4 degrees)
      -- Strider.setSuffocating adds the SUFFOCATING_MODIFIER (-0.34, add multiplied base): 0.175 * 0.66 out of lava
      if lce.entity and lce.entity.set_attribute then pcall(lce.entity.set_attribute, e.entity, "movement_speed", w and def.SPEED or def.SPEED * (1 + def.COLD_MODIFIER)) end
    end
    if (resist[e.entity] or 0) <= tick and lce.add_effect then   -- Fire Resistance, renewed before it ends
      resist[e.entity] = tick + 900
      pcall(lce.add_effect, e.entity, {effect = "minecraft:fire_resistance", duration_ticks = 1200, amplifier = 0})
    end
  end)
  -- FoodOnAStickItem.use (consumeItemDamage 1): a rider on a strider uses the stick: the strider boosts; the stick takes 1 damage and becomes a fishing rod when it breaks
  local stick_id
  ctx.on("ItemUse", function(e)
    if not ctx.live() or not e.player or not (lce.entity and lce.entity.vehicle and lce.entity.boost) then return end
    stick_id = stick_id or lce.resolve_item(STICK)
    if not stick_id or stick_id <= 0 or e.item_id ~= stick_id then return end
    local ps = lce.player.state(e.player)
    local vehicle = ps and ps.riding and lce.entity.vehicle(e.player)
    if not vehicle or not is_strider(vehicle, ps.x, ps.y, ps.z) then return end
    local slot = ps.selected_slot
    if e.hand == 1 then slot = lce.player.SLOT and lce.player.SLOT.OFFHAND end
    local held = slot and lce.player.get_slot(e.player, slot)
    if not held or held.item_id ~= stick_id or (held.count or 0) < 1 then return end
    if not lce.entity.boost(vehicle) or def.creative(ps.gamemode) then return end
    local target = {player = e.player, slot = slot}
    local ok, tag
    if lce.nbt and lce.nbt.get then ok, tag = pcall(lce.nbt.get, target, "") end
    if not lce.player.damage_slot(e.player, slot, 1) then return end
    local after = lce.player.get_slot(e.player, slot)
    -- A failed read or a different stack is not an empty slot. Never replace either.
    if def.broke(after) and lce.player.set_slot(e.player, slot, "minecraft:fishing_rod", 1, 0) == 0 then
      if ok and type(tag) == "string" and tag ~= "" and tag ~= "{}" and lce.nbt.merge then pcall(lce.nbt.merge, target, tag) end
    end
  end)
  -- Strider.finalizeSpawn (an adult that was not bred): 1 in 30 a zombified piglin rides it with warped fungus on a stick and the strider wears a saddle; else 1 in 10 a baby strider rides it
  local ED = require("lib.entity_data")
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or e.type ~= "pig" or not lce.spawn_entity or not (lce.entity and lce.entity.mount) then return end
    if not is_strider(e.entity, e.x, e.y, e.z) or ED.get(e.entity, "jockey_rolled") then return end
    ED.set(e.entity, "jockey_rolled", true)
    if (lce.entity.get_age and lce.entity.get_age(e.entity) or 0) < 0 then return end   -- isBaby: no jockey
    local kind = def.jockey_kind(math.random(0, 29), math.random(0, 9))
    if kind == "piglin" then
      local st, rider = lce.spawn_entity(e.level, "minecraft:zombie_pigman", e.x, e.y, e.z)
      if st == 0 and rider then
        lce.entity.mount(rider, e.entity)
        local stick = lce.resolve_item(STICK)
        if stick and stick > 0 and lce.entity.set_held_item then pcall(lce.entity.set_held_item, rider, stick, 0, 1) end
        if def.baby_zombie(math.random()) and lce.nbt then pcall(lce.nbt.merge, rider, "{IsBaby:1b}") end
        if lce.nbt then pcall(lce.nbt.merge, e.entity, "{Saddle:1b}") end
      end
    elseif kind == "baby" then
      local st, baby = lce.spawn_entity(e.level, KEY, e.x, e.y, e.z)
      if st == 0 and baby then
        ED.set(baby, "jockey_rolled", true)
        if lce.entity.set_age then pcall(lce.entity.set_age, baby, -24000) end
        lce.entity.mount(baby, e.entity)
      end
    end
  end)
  -- natural spawns on lava lakes near players in the Nether
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    tick = tick + 1
    if tick % def.SPAWN_EVERY ~= 0 or not (lce.world and lce.world.nearby and lce.spawn_entity and lce.get_block) then return end
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false and ps.dimension == "nether" and math.random(0, 99) < def.SPAWN_CHANCE_PERCENT then
        local near = 0
        for _, n in ipairs(lce.world.nearby(ps.x, ps.y, ps.z, 64, 64) or {}) do if n.key == KEY then near = near + 1 end end
        if near < def.MAX_NEAR then
          for _ = 1, 8 do
            local ang, dist = math.random() * 2 * math.pi, 24 + math.random() * 24
            local x, z = math.floor(ps.x + math.cos(ang) * dist), math.floor(ps.z + math.sin(ang) * dist)
            local y = def.find_surface(function(yy) return id_at(nil, x, yy, z) end, 20, 100)
            if y then
              for _ = 1, math.random(1, 2) do lce.spawn_entity(nil, KEY, x + 0.5, y, z + 0.5) end
              break
            end
          end
        end
      end
    end
  end)
end
return def
