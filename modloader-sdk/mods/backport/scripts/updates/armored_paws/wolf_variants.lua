-- Java 1.20.5: the wolf variants. A wolf has one of nine skins by the biome it spawned in (Java wolf_variant/*.json, spawn_conditions on the biome): black in an old growth pine taiga,
-- chestnut in an old growth spruce taiga, rusty in jungles (jungle, sparse jungle, bamboo jungle), snowy in a grove, spotted in savannas, striped in badlands, ashen in a snowy taiga,
-- woods in a forest, and pale (the old grey wolf) anywhere else. Each has a wild, a tamed and an angry picture (Java wolf_<name>, _tame, _angry).
-- The stock wolf is the wolf: its renderer's texture lookup (WolfRenderer::getTextureLocation, models195 lm195_wolf_texloc) is replaced so a wolf this mod knows is drawn with its variant's
-- picture for its state (the collar, the model and the AI stay the game's). The variant is rolled the first time the mod sees a wolf and kept with it as an entity tag
-- ("backport:wv<n>", lib/entity_data.lua), so it survives saving, loading and taming. The skin is sent at spawn and refreshed every second for the wolves near a player (it lapses after 3 s)
-- and to the other consoles of a server over the "backport:model_state" channel (kind 7), which each console applies to its own wolf with that entity id.
-- A baby takes one of its parents' skins at random (Wolf.getBreedOffspring: the variant of this wolf or of the partner): the adult wolves within 8 blocks of a baby that appears are its parents.
-- The baby wolf is Java's: a young wolf (that this script keeps a skin entry for) is drawn with Java's BabyWolfModel boxes and pose (models195 lm195_wolf_model_render: WolfModel.setupAnim,
-- BabyWolfModel.shakeOffWater / setSittingPose, checked against Java's own model by tools/oracle/WolfBabyRef.java) and Java's wolf_baby / wolf_<skin>_baby / _tame_baby / _angry_baby /
-- wolf_collar_baby pictures (entity model "backport:wolf_baby"), at natural size instead of the adult model at half size. The pictures are Java's own (private/textures, tools/import_java_art.py).
-- Not exact: wolves that were in the world before the mod was switched on get a variant by where they stand; a baby wolf takes no wolf armour (Java's does not either).
local def = {id = "wolf_variants", update = "armored_paws", java = "1.20.5", title = "Wolf variants", default = true}
-- Java 26.3 variants in the engine's skin order 1..9; the biome lists are the spawn_conditions of the variant files (is_jungle, is_savanna, is_badlands are tags)
def.NAMES = {"pale", "spotted", "snowy", "black", "ashen", "rusty", "woods", "chestnut", "striped"}
def.BIOMES = {
  spotted = {savanna = true, savanna_plateau = true, windswept_savanna = true},
  snowy = {grove = true},
  black = {old_growth_pine_taiga = true},
  ashen = {snowy_taiga = true},
  rusty = {jungle = true, sparse_jungle = true, bamboo_jungle = true},
  woods = {forest = true},
  chestnut = {old_growth_spruce_taiga = true},
  striped = {badlands = true, eroded_badlands = true, wooded_badlands = true},
}
-- pure: a baby's skin from the skins of the adult wolves around it (rnd(n) in 0..n-1): one of the first two at random, else nil (no parents near)
function def.inherit(parents, rnd)
  if #parents == 0 then return nil end
  if #parents == 1 then return parents[1] end
  return parents[rnd(2) + 1]
end
-- pure: the skin number 1..9 for a Java biome key ("minecraft:forest" or "forest"); pale (1) is the default
function def.pick(key)
  local name = tostring(key or ""):gsub("^minecraft:", "")
  for i, n in ipairs(def.NAMES) do
    local set = def.BIOMES[n]
    if set and set[name] then return i end
  end
  return 1
end
def.REFRESH_TICKS = 20      -- the draw hook keeps a skin for 3 s: once a second is plenty
def.RADIUS = 48
def.PARENT_RADIUS = 8

function def.behaviour(ctx)
  local ED = require("lib.entity_data")
  local MS = require("lib.model_state")
  MS.setup(ctx)
  local skin = {}            -- entity handle -> skin number, this session
  local function biome_key(x, z)
    if not (lce.world and lce.world.biome_at and lce.biome_info) then return nil end
    local id = lce.world.biome_at(math.floor(x), math.floor(z))
    local info = id and lce.biome_info(id)
    return info and info.key
  end
  local function is_wolf(key)
    return key == "Wolf" or key == "minecraft:wolf" or key == "wolf"
  end
  local function saved_skin(h)
    local s = tonumber(ED.find(h, "wv")) or skin[h]
    if s and s >= 1 and s <= 9 and s % 1 == 0 then return s end
  end
  local function parent_skins(entity, x, y, z)   -- the adult wolves close to a baby, nearest first (at most two)
    local out = {}
    if not (lce.world and lce.world.nearby and lce.entity and lce.entity.get_age) then return out end
    for _, n in ipairs(lce.world.nearby(x, y, z, def.PARENT_RADIUS, 16) or {}) do
      if #out >= 2 then break end
      if is_wolf(n.key) and n.entity ~= entity then
        local age = lce.entity.get_age(n.entity)
        -- A newborn can arrive before the first periodic scan tags either parent.
        -- Resolve each adult at its own position, without guessing ages on read failure.
        if age and age >= 0 then
          out[#out + 1] = saved_skin(n.entity) or def.pick(biome_key(n.x, n.z))
        end
      end
    end
    return out
  end
  local function skin_of(entity, x, z, y)
    local s = skin[entity] or saved_skin(entity)
    if not s then
      local baby = lce.entity and lce.entity.get_age and (lce.entity.get_age(entity) or 0) < 0
      s = baby and def.inherit(parent_skins(entity, x, y or 64, z), function(n) return math.random(0, n - 1) end) or nil
      s = s or def.pick(biome_key(x, z))
      ED.put(entity, "wv", s)
    end
    skin[entity] = s
    return s
  end
  local tick = 0
  local function forget(e) if e.entity then skin[e.entity] = nil end end
  ctx.on("EntityDeath", forget)
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function() skin, tick = {}, 0 end)
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or not is_wolf(e.type) then return end
    -- The renderer switches to the baby model as soon as it knows the skin.
    -- Re-read saved tags even if an old entity used the same handle.
    forget(e)
    MS.skin(e.entity, skin_of(e.entity, e.x, e.z, e.y))
  end)
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    tick = tick + 1
    if tick % def.REFRESH_TICKS ~= 0 or not (lce.world and lce.world.nearby and lce.entity_id) then return end
    local seen = {}
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false then
        for _, n in ipairs(lce.world.nearby(ps.x, ps.y, ps.z, def.RADIUS, 64) or {}) do
          if is_wolf(n.key) and not seen[n.entity] then
            seen[n.entity] = true
            local s = skin_of(n.entity, n.x, n.z, n.y)
            MS.skin(n.entity, s)
          end
        end
      end
    end
  end)
end
return def
