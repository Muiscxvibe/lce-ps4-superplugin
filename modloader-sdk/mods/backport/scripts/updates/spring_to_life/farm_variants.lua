-- Java 1.21.5 (26.3 data): warm and cold cows, pigs and chickens, and the blue and brown eggs. Java gives every cow / pig / chicken a variant from the biome it spawns in
-- (data/minecraft/{cow,pig,chicken}_variant/*.json: cold in the biomes of #spawns_cold_variant_farm_animals, warm in #spawns_warm_variant_farm_animals, else temperate = the stock look) and draws it with
-- its own model and picture (ColdCowModel / WarmCowModel, ColdPigModel / PigModel, ColdChickenModel / AdultChickenModel, one baby model per animal, 64 x 64 / 32 x 32 / 16 x 16 pictures;
-- tools/gen_farm_variants.py from the jar, private builds import Java's pictures). The 1.95 mobs cannot be drawn with another model, so each variant is a clone type of the stock mob
-- ("backport:cold_cow" ... "backport:warm_chicken": same class, AI, sounds and loot) and every stock cow / pig / chicken that spawns or loads in a cold or warm biome is replaced by its clone
-- (health, age, saddle are kept). Cold chickens lay blue eggs and warm ones brown eggs (Java's chicken_lay table): the stock egg timer is parked and the script lays the egg
-- (6000 + nextInt(6000) ticks, not as a baby). Blue / brown eggs are thrown like an egg: 1 in 8 hatches, 1 in 32 of those four chicks, baby chickens of the egg's variant.
-- A replaced animal keeps health, age, saddle, custom name and a fence leash; the egg timer is saved with the chicken (tag) every 200 ticks; a baby takes the variant of one of its two parents
-- at random (Chicken / Cow / Pig.getBreedOffspring: nextBoolean ? this : partner, the parents being the two nearest grown animals of its kind within 4 blocks); an egg of the stock kind always
-- gives temperate chicks (a stock chick that appears within 6 ticks of a stock egg hitting the spot is left alone); the wings flap as Chicken.aiStep / ChickenModel.setupAnim (model factor 0).
-- Not exact: a leash that holds the animal to a mob or player is lost (the game saves it by UUID, which the script cannot read), no armour exists on these animals in Java, a stock baby of an
-- unknown origin takes the biome's variant, a mooshroom stays stock, babies from two clones near a third animal may pick that one.
local art = require("art.items")
local D = require("lib.farm_variant_data")
local def = {
  id = "farm_variants", update = "spring_to_life", java = "1.21.5", title = "Farm animal variants", default = true,
  textures = {{key = "backport:blue_egg", atlas = "items", art = art.blue_egg}, {key = "backport:brown_egg", atlas = "items", art = art.brown_egg}},
  items = {
    {key = "backport:blue_egg", name = "Blue Egg", texture = "backport:blue_egg", max_stack = 16, creative_tab = "minecraft:materials", throwable = {speed = 1.5, inaccuracy = 1.0, damage = 0}},
    {key = "backport:brown_egg", name = "Brown Egg", texture = "backport:brown_egg", max_stack = 16, creative_tab = "minecraft:materials", throwable = {speed = 1.5, inaccuracy = 1.0, damage = 0}},
  },
  entities = {},
}
def.MOBS = {cow = "minecraft:cow", pig = "minecraft:pig", chicken = "minecraft:chicken"}
def.EGG = {cold = "backport:blue_egg", warm = "backport:brown_egg"}
def.EGG_HATCH = {chance = 8, four = 32}   -- ThrownEgg.onHit: nextInt(8) == 0, then nextInt(32) == 0 -> 4
for _, kind in ipairs({"cold", "warm"}) do
  for _, mob in ipairs({"cow", "pig", "chicken"}) do
    def.entities[#def.entities + 1] = {key = "backport:" .. kind .. "_" .. mob, name = (kind == "cold" and "Cold " or "Warm ") .. mob:sub(1, 1):upper() .. mob:sub(2), no_name_tag = true,
      base_mob = def.MOBS[mob], model = kind .. "_" .. mob, category = 0, spawn_egg = false}
  end
end

-- pure: the variant of a Java biome key ("minecraft:desert" or "desert") -> "cold" | "warm" | nil (temperate)
function def.variant_of_biome(key)
  if type(key) ~= "string" then return nil end
  local n = key:gsub("^minecraft:", "")
  if D.cold[n] then return "cold" elseif D.warm[n] then return "warm" end
  return nil
end
-- pure: the egg a chicken of this variant lays (Java's chicken_lay: temperate egg, warm brown_egg, cold blue_egg)
function def.egg_of(variant) return def.EGG[variant] or "minecraft:egg" end
-- pure: hatch roll of a thrown egg: how many chicks (0, 1 or 4); rnd(n) -> 0..n-1
function def.hatch(rnd)
  if rnd(def.EGG_HATCH.chance) ~= 0 then return 0 end
  return rnd(def.EGG_HATCH.four) == 0 and 4 or 1
end
-- pure: Chicken.aiStep's flap state, one tick: state {flap, speed, flapping} -> the new state and the wing angle ChickenModel.setupAnim uses ((sin(flap) + 1) * flapSpeed, radians)
function def.flap_step(st, on_ground)
  local speed = st.speed + (on_ground and -1.0 or 4.0) * 0.3
  speed = math.max(0.0, math.min(1.0, speed))
  local flapping = st.flapping
  if not on_ground and flapping < 1.0 then flapping = 1.0 end
  flapping = flapping * 0.9
  local flap = st.flap + flapping * 2.0
  return {flap = flap, speed = speed, flapping = flapping}, (math.sin(flap) + 1.0) * speed
end
-- pure: the variant of a baby from the variants of its parents (nil = temperate); picks by rnd(2)
function def.child_variant(parents, rnd)
  if #parents == 0 then return nil end
  if #parents == 1 then return parents[1] ~= "temperate" and parents[1] or nil end
  local v = parents[rnd(2) + 1]
  return v ~= "temperate" and v or nil
end
function def.lay_time(rnd) return rnd(6000) + 6000 end   -- Chicken.eggTime
function def.lays(baby, jockey, time_left) return not baby and not jockey and time_left <= 0 end

function def.behaviour(ctx)
  local ED = require("lib.entity_data")
  local seen, kind_of_key, egg_left = {}, {}, {}
  local function rnd(n) return math.random(0, n - 1) end
  local function key_of(e)
    local v = kind_of_key[e.entity]
    if v ~= nil then return v end
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 4, 24) or {}) do if n.entity == e.entity then v = n.key end end
    end
    if v then kind_of_key[e.entity] = v end
    return v
  end
  local function forget(e) if e.entity then seen[e.entity], kind_of_key[e.entity], egg_left[e.entity] = nil, nil, nil end end
  ctx.on("EntityDeath", forget); ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function() seen, kind_of_key, egg_left = {}, {}, {} end)
  local function nbt(h, path) if lce.entity_nbt_get then local ok, v = pcall(lce.entity_nbt_get, h, path); if ok then return v end end return nil end
  local function biome_variant(e)
    if not (lce.world and lce.world.biome_at and lce.biome_info) then return nil end
    local ok, id = pcall(lce.world.biome_at, math.floor(e.x), math.floor(e.z))
    local info = ok and id and lce.biome_info(id)
    return info and def.variant_of_biome(info.key) or nil
  end
  local tickn = 0
  ctx.on("ServerTick", function() tickn = tickn + 1 end)
  local egg_hits = {}   -- stock eggs that just hit: {x, y, z, tick}
  local stock_egg
  ctx.on("ProjectileHit", function(e)
    if not ctx.live() or not lce.resolve_item then return end
    if not stock_egg or stock_egg <= 0 then stock_egg = lce.resolve_item("minecraft:egg") end
    if stock_egg and stock_egg > 0 and e.item_id == stock_egg then egg_hits[#egg_hits + 1] = {e.x, e.y, e.z, tickn} end
  end)
  local function from_stock_egg(e)
    for i = #egg_hits, 1, -1 do
      local h = egg_hits[i]
      if tickn - h[4] > 6 then table.remove(egg_hits, i)
      elseif math.abs(h[1] - e.x) <= 2 and math.abs(h[2] - e.y) <= 3 and math.abs(h[3] - e.z) <= 2 then return true end
    end
    return false
  end
  -- the variants of the two nearest grown animals of the same kind (a breeding baby appears at its parents)
  local function parent_variants(e, mob)
    local found = {}
    for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 4, 16) or {}) do
      if n.entity ~= e.entity and n.living and (n.key == def.MOBS[mob] or (n.key or ""):match("^backport:%a+_" .. mob .. "$")) then
        local age = lce.entity.get_age and lce.entity.get_age(n.entity) or 0
        if age >= 0 then found[#found + 1] = (n.key:match("^backport:(%a+)_")) or "temperate" end
      end
      if #found >= 2 then break end
    end
    return found
  end
  local function replace(e, mob, variant, age)
    local health, saddle = nbt(e.entity, "Health"), mob == "pig" and nbt(e.entity, "Saddle") or nil
    local name, visible = nbt(e.entity, "CustomName"), nbt(e.entity, "CustomNameVisible")
    local lx, ly, lz = nbt(e.entity, "Leash/X"), nbt(e.entity, "Leash/Y"), nbt(e.entity, "Leash/Z")
    local st, clone = lce.spawn_entity(e.level, "backport:" .. variant .. "_" .. mob, math.floor(e.x), math.floor(e.y), math.floor(e.z))
    if st ~= 0 or not clone then return end
    if age and age < 0 and lce.entity.set_age then pcall(lce.entity.set_age, clone, age) end
    local tag = {}
    if health and health > 0 then tag[#tag + 1] = string.format("Health:%.3ff", health) end
    if saddle and saddle ~= 0 then tag[#tag + 1] = "Saddle:1b" end
    if type(name) == "string" and name ~= "" then tag[#tag + 1] = 'CustomName:"' .. name:gsub('[\\"]', "") .. '"'; if visible and visible ~= 0 then tag[#tag + 1] = "CustomNameVisible:1b" end end
    if lx and ly and lz then tag[#tag + 1] = string.format("Leash:{X:%d,Y:%d,Z:%d}", lx, ly, lz) end   -- a fence knot (a leash to a mob is saved by UUID: lost)
    if mob == "chicken" then tag[#tag + 1] = "EggLayTime:2147000000" end   -- the script lays the variant's egg instead
    if #tag > 0 and lce.nbt then pcall(lce.nbt.merge, clone, "{" .. table.concat(tag, ",") .. "}") end
    pcall(lce.entity.despawn, e.entity)
  end
  ctx.on("EntitySpawn", function(e)
    local mob = e.type
    if not ctx.live() or not e.entity or not def.MOBS[mob] or seen[e.entity] then return end
    seen[e.entity] = true
    local from_egg = mob == "chicken" and from_stock_egg(e)   -- decided now: the replacement runs two ticks later
    local function go()
      local k = key_of(e)
      if k == def.MOBS[mob] then   -- the stock animal
        if from_egg then return end   -- Java: an egg's chick has no variant (temperate)
        local age = lce.entity.get_age and lce.entity.get_age(e.entity) or 0
        local variant
        if age < 0 then variant = def.child_variant(parent_variants(e, mob), rnd) or (#parent_variants(e, mob) == 0 and biome_variant(e) or nil)
        else variant = biome_variant(e) end
        if variant then replace(e, mob, variant, age) end
      elseif mob == "chicken" and k and k:match("^backport:%a+_chicken$") and lce.nbt then
        pcall(lce.nbt.merge, e.entity, "{EggLayTime:2147000000}")   -- a loaded clone chicken: the stock timer stays parked
      end
    end
    if lce.schedule then lce.schedule(2, go) else go() end
  end)
  local flaps, MS = {}, require("lib.model_state")
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity then return end
    local k = kind_of_key[e.entity]
    if not k or not k:match("^backport:%a+_chicken$") then return end
    local variant = k:match("^backport:(%a+)_chicken$")
    local f = flaps[e.entity]
    if not f then
      f = {st = {flap = 0.0, speed = 0.0, flapping = 0.0}, y = e.y, n = 0, shown = -1}
      flaps[e.entity] = f
      egg_left[e.entity] = tonumber(require("lib.etags").get(e.entity, "egg_t") or "") or def.lay_time(rnd)   -- saved with the chicken
    end
    f.n = f.n + 1
    local on_ground = math.abs(e.y - f.y) < 1e-3
    f.y = e.y
    local angle
    f.st, angle = def.flap_step(f.st, on_ground)
    local q = math.floor(math.max(0.0, math.min(1.0, angle / 2.0)) * 255 + 0.5)
    if q ~= f.shown then f.shown = q; MS.factor(e.entity, 0, q / 255) end
    local left = egg_left[e.entity] - 1
    local baby = lce.entity.get_age and (lce.entity.get_age(e.entity) or 0) < 0
    if def.lays(baby, false, left) then
      if lce.drop_item then pcall(lce.drop_item, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), def.egg_of(variant), 1) end
      if lce.play_sound then pcall(lce.play_sound, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), "mob.chicken.plop") end
      left = def.lay_time(rnd)
    end
    egg_left[e.entity] = left
    if f.n % 200 == 0 then require("lib.etags").set(e.entity, "egg_t", left) end
  end)
  -- thrown blue / brown eggs
  local ids
  ctx.on("ProjectileHit", function(e)
    if not ctx.live() or not lce.resolve_item then return end
    ids = ids or {[lce.resolve_item(def.EGG.cold)] = "cold", [lce.resolve_item(def.EGG.warm)] = "warm"}
    local variant = ids[e.item_id]
    if not variant or not lce.spawn_entity then return end
    for _ = 1, def.hatch(rnd) do
      local st, chick = lce.spawn_entity(e.level, "backport:" .. variant .. "_chicken", math.floor(e.x), math.floor(e.y), math.floor(e.z))
      if st == 0 and chick and lce.entity.set_age then pcall(lce.entity.set_age, chick, -24000) end
    end
  end)
end
return def
