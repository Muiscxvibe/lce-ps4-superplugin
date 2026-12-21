-- Java 1.17: axolotl. Java's model (26.3 AdultAxolotlModel.createBodyLayer), a small idle (tail and gills sway, head follows the
-- look) and, in private builds, Java's five skins (axolotl_lucy as the base skin, _wild, _gold, _cyan, _blue; tools/import_java_art.py);
-- own drawn art otherwise.
-- "java:axolotl" (modules/entities195/axolotl195.inc) is the cod class (a water mob) with its goals replaced: swim about (0.5), chase
-- and bite prey at 0.6 (fish, squid, drowned, guardians); attributes 14 health, attack 2; Java's loot table is empty. The skin is
-- rolled at spawn: lucy, wild, gold or cyan, and 1 in 1200 blue.
-- Playing dead (modules/entities195/axolotl195.inc): Java's hurt rolls, 200 ticks of Regeneration, the play dead pose. Axolotl bucket (one item per skin; a water bucket on an axolotl takes it, the bucket puts water and the axolotl back). Natural spawn: weight 10, groups of 4-6 in the cod's biomes on clay (modules/entities195/cavespawn195.inc; Java: lush caves only, which 1.95 has not, so clay on a lake or ocean floor counts here). Not exact: no slow land walk, no breeding, no swim animation, the speed is the cod's, cod sounds.
local art = require("art.items")
local KEY = "backport:axolotl"
local SKINS = {"lucy", "wild", "gold", "cyan", "blue"}   -- variant 0..4 (Axolotl.Variant)
local function bucket_key(v) return "backport:axolotl_bucket_" .. SKINS[v + 1] end
local textures, items = {}, {}
for v = 0, 4 do
  textures[#textures + 1] = {key = bucket_key(v), atlas = "items", art = art.axolotl_bucket[v + 1]}
  items[#items + 1] = {key = bucket_key(v), name = "Bucket of Axolotl", texture = bucket_key(v), max_stack = 1, creative_tab = "minecraft:misc"}
end
-- Axolotl bucket (Bucketable.bucketMobPickup / Bucket.emptyContents): a water bucket used on an axolotl takes it (the skin stays with the
-- bucket: one item per skin), and the bucket of axolotl puts water and the axolotl with its skin where it is used, leaving an empty bucket.
local def = {
  id = "axolotl", update = "caves_cliffs_1", java = "1.17", title = "Axolotl", default = true,
  textures = textures, items = items,
  entities = {
    {key = KEY, name = "Axolotl", no_name_tag = true, base_mob = "minecraft:cod", behaviour = "java:axolotl", model = "axolotl",
     category = 2, spawn_egg = true, max_health_milli = 14000,
     spawn_weight = 10, min_group = 4, max_group = 6,   -- Java: AXOLOTLS category, weight 10, group 4-6; rule: clay below (cavespawn195.inc)
     sound_hurt = "backport:axolotl_hurt#entity.cod.hurt", sound_death = "backport:axolotl_death#entity.cod.death"},
  },
}

local STEP = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}   -- face 0..5
function def.behaviour(ctx)
  local water, empty, bucket_ids
  local function ids()
    if not water then
      water, empty = lce.resolve_item("minecraft:water_bucket"), lce.resolve_item("minecraft:bucket")
      bucket_ids = {}
      for v = 0, 4 do local id = lce.resolve_item(bucket_key(v)); if id and id > 0 then bucket_ids[id] = v end end
    end
  end
  local function is_axolotl(e)
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 3, 16) or {}) do
        if n.entity == e.entity then return n.key == KEY end
      end
    end
    return false
  end
  local function survival(player)
    local ps = player and lce.player.state(player)
    return not (ps and (ps.gamemode == "creative" or ps.gamemode == 1))
  end
  -- Model blend factors (animations/axolotl.animation.json "blend", generated from Java's AdultAxolotlModel by tools/gen_pose_clips.py): the four BinaryAnimators of
  -- Axolotl (10 ticks, IN_OUT_SINE) for playing dead / in water / on ground / moving, ticked here and sent as lib/model_state.lua factors 0..3. In water wins over on
  -- ground; moving = the position changed since the last tick (Java: walkAnimation.isMoving or the rotation changed). Playing dead is driven by the mob's own state
  -- (no source yet: factor 0 stays 0).
  local MS = require("lib.model_state")
  MS.setup(ctx)
  local anim = {}   -- entity -> {ticks = {0,0,0,0}, last = {x, y, z}}
  local function ease(t) return -(math.cos(math.pi * t / 10) - 1) / 2 end
  ctx.on("EntityDeath", function(e) anim[e.entity] = nil end)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_axolotl(e) then return end
    local a = anim[e.entity]
    if not a then a = {ticks = {0, 0, 0, 0}, last = {e.x, e.y, e.z}}; anim[e.entity] = a end
    local fx, fy, fz = math.floor(e.x), math.floor(e.y), math.floor(e.z)
    local here = lce.get_block(e.level, fx, fy, fz)
    local below = lce.get_block(e.level, fx, math.floor(e.y - 0.01), fz)
    local in_water = here == 8 or here == 9
    local on_ground = not in_water and (e.y - math.floor(e.y)) < 0.02 and below and below ~= 0 and below ~= 8 and below ~= 9
    local moving = math.abs(e.x - a.last[1]) + math.abs(e.y - a.last[2]) + math.abs(e.z - a.last[3]) > 0.0005
    a.last = {e.x, e.y, e.z}
    local dead = false   -- no source for the playing-dead state yet
    local target = {dead, in_water and not dead, on_ground and not dead, moving}
    for i = 1, 4 do
      local t = a.ticks[i] + (target[i] and 1 or -1)
      a.ticks[i] = math.max(0, math.min(10, t))
      local f = ease(a.ticks[i])
      if a[i] ~= f then a[i] = f; MS.factor(e.entity, i - 1, f) end
    end
  end)
  ctx.on("EntityInteract", function(e)   -- a water bucket on an axolotl
    if not ctx.live() or not e.entity or not e.attacker then return end
    ids()
    if e.attacker_item_id ~= water or not is_axolotl(e) then return end
    local v = lce.entity.get_variant(e.entity) or 0
    if v > 4 then v = 0 end
    if lce.entity.despawn(e.entity) ~= 0 then return end
    if survival(e.attacker) then
      lce.consume_held_item(e.attacker, 1)
      lce.give_item(e.attacker, bucket_key(v), 1)
    else
      lce.give_item(e.attacker, bucket_key(v), 1)
    end
    return true
  end)
  ctx.on("ItemUseOn", function(e)   -- a bucket of axolotl on a block: water and the axolotl
    if not ctx.live() then return end
    ids()
    local v = bucket_ids[e.item_id]
    if v == nil or not e.face or e.face < 0 or e.face > 5 then return end
    local s = STEP[e.face + 1]
    local x, y, z = e.x + s[1], e.y + s[2], e.z + s[3]
    local here = lce.get_block(e.level, x, y, z)
    if here ~= 0 and here ~= 8 and here ~= 9 then return end   -- air or water only
    lce.set_block(e.level, x, y, z, "minecraft:water", 0)
    local st, handle = lce.spawn_entity(e.level, KEY, x, y, z)
    if st == 0 and handle then lce.entity.set_variant(handle, v) end
    if survival(e.player) then lce.consume_held_item(e.player, 1) end
    lce.give_item(e.player, "minecraft:bucket", 1)
    return true
  end)
end
return def
