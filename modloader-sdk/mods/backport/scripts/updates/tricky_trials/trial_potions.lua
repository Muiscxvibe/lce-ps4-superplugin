-- Java 1.21 Tricky Trials: the Infested, Oozing and Weaving effects, their potions (3:00; the splash, lingering and
-- arrow forms come with every SDK potion) and Java's brewing: awkward potion + stone / slime block / cobweb.
--   Infested: when the entity is hurt, 10% chance to spawn 1-2 silverfish.
--   Oozing:   on death, two medium slimes appear.
--   Weaving:  on death, 2-3 cobwebs appear around the entity (on top of sturdy blocks, Java's placement).
-- Approximations (FEATURES.md): no effect icon (see below); Weaving's faster movement through cobwebs is not
-- done; player hurts are found by polling health on the server tick (the SDK has no player damage event);
-- spawning works where lce.spawn_entity does (the Overworld today).
-- Icons: the loader resolves icon_texture as a mod texture while effects195 accepts only stock effect keys, so no
-- icon_texture value loads today; the effects show the default frame.
local def = {
  id = "trial_potions", update = "tricky_trials", java = "1.21", title = "Trial potions", default = true,
  effects = {
    {key = "backport:infested", name = "Infested", color_rgb = 0x8c9b8c, beneficial = false},
    {key = "backport:oozing", name = "Oozing", color_rgb = 0x99ffa3, beneficial = false},
    {key = "backport:weaving", name = "Weaving", color_rgb = 0x78695a, beneficial = false},
  },
  potions = {
    {key = "backport:potion_infestation", name = "Potion of Infestation", splash = true, lingering = true,
     effects = {{effect = "backport:infested", duration_ticks = 3600}}},
    {key = "backport:potion_oozing", name = "Potion of Oozing", splash = true, lingering = true,
     effects = {{effect = "backport:oozing", duration_ticks = 3600}}},
    {key = "backport:potion_weaving", name = "Potion of Weaving", splash = true, lingering = true,
     effects = {{effect = "backport:weaving", duration_ticks = 3600}}},
  },
  brewing = {
    {key = "backport:brew_infestation", input = "minecraft:awkward", reagent = "minecraft:stone", output = "backport:potion_infestation"},
    {key = "backport:brew_oozing", input = "minecraft:awkward", reagent = "minecraft:slime", output = "backport:potion_oozing"},
    {key = "backport:brew_weaving", input = "minecraft:awkward", reagent = "minecraft:web", output = "backport:potion_weaving"},
  },
}

def.INFEST_CHANCE = 0.10
def.SEEN_TICKS = 45        -- EffectTick comes every 20 ticks for an effect without clone_of

-- Pure helpers (host-tested).
function def.silverfish_count(roll_hit, roll_count)
  if roll_hit >= def.INFEST_CHANCE then return 0 end
  return roll_count < 0.5 and 1 or 2
end
-- WeavingMobEffect.spawnCobwebsRandomlyAround: 2-3 cobwebs wanted; 15 random cells of the 3x3x3 cube around the entity,
-- each taken when no web was already chosen below it, it canBeReplaced() and the block below has a sturdy top face.
-- free(x, y, z) says the last two; rand() is a uniform [0,1) draw (the first one picks the count).
function def.web_cells(x, y, z, free, rand)
  local want = 2 + (rand() < 0.5 and 0 or 1)
  local out, seen = {}, {}
  local function at(a, b, c) return a .. "," .. b .. "," .. c end
  for _ = 1, 15 do
    local px, py, pz = x + math.min(2, math.floor(rand() * 3)) - 1, y + math.min(2, math.floor(rand() * 3)) - 1,
                       z + math.min(2, math.floor(rand() * 3)) - 1
    if not seen[at(px, py - 1, pz)] and free(px, py, pz) then
      if not seen[at(px, py, pz)] then   -- a Set: the same cell twice counts once
        seen[at(px, py, pz)] = true
        out[#out + 1] = {px, py, pz}
      end
      if #out >= want then break end
    end
  end
  return out
end
-- 1.95 block ids (no isFaceSturdy / canBeReplaced query exists): replaceable = air, water, lava, tall grass, dead bush,
-- fire, snow layer, vine; sturdy top = the full opaque / glass cubes.
local REPLACEABLE = {[0] = true, [8] = true, [9] = true, [10] = true, [11] = true, [31] = true, [32] = true, [51] = true,
                     [78] = true, [106] = true}
local STURDY = {}
for _, id in ipairs({1, 2, 3, 4, 5, 7, 12, 13, 14, 15, 16, 17, 19, 20, 21, 22, 23, 24, 25, 35, 41, 42, 43, 45, 46, 47, 48, 49, 56, 57,
                     58, 61, 62, 73, 74, 79, 80, 82, 84, 87, 89, 95, 97, 98, 112, 121, 123, 124, 129, 133, 152, 153, 155, 159, 165,
                     168, 169, 170, 172, 173, 174, 179}) do STURDY[id] = true end
def.REPLACEABLE, def.STURDY = REPLACEABLE, STURDY

function def.behaviour(ctx)
  local afflicted = {}   -- entity handle -> {effect key -> last tick seen}
  local tick = 0
  local health = {}      -- player name -> last health
  local function has(entity, key)
    local a = entity and afflicted[entity]
    return a ~= nil and a[key] ~= nil and tick - a[key] <= def.SEEN_TICKS
  end
  local function spawn_silverfish(level, x, y, z)
    local n = def.silverfish_count(math.random(), math.random())
    for _ = 1, n do lce.spawn_entity(level, "minecraft:silverfish", x, y, z) end   -- block coordinates (integers)
    return n
  end
  local function ooze(level, x, y, z)
    local before = {}
    for _, e in ipairs(lce.world.nearby(x + 0.5, y, z + 0.5, 3, 32) or {}) do before[e.entity_id] = true end
    lce.spawn_entity(level, "minecraft:slime", x, y, z)
    lce.spawn_entity(level, "minecraft:slime", x, y, z)
    for _, e in ipairs(lce.world.nearby(x + 0.5, y, z + 0.5, 3, 32) or {}) do
      local k = tostring(e.key or ""):lower()
      if not before[e.entity_id] and k:find("slime", 1, true) and not k:find("magma", 1, true) then
        lce.nbt.merge(e.entity, "{Size:1}")   -- medium, as in Java
      end
    end
  end
  local function weave(level, x, y, z)
    local cells = def.web_cells(x, y, z, function(cx, cy, cz)
      return cy >= 1 and cy <= 255 and REPLACEABLE[lce.get_block(level, cx, cy, cz)] == true and
             STURDY[lce.get_block(level, cx, cy - 1, cz)] == true
    end, math.random)
    for _, p in ipairs(cells) do lce.set_block(level, p[1], p[2], p[3], "minecraft:web") end
  end
  local function on_death(level, x, y, z, oozing, weaving)
    if oozing then ooze(level, x, y, z) end
    if weaving then weave(level, x, y, z) end
  end

  ctx.on("ServerTick", function()
    tick = tick + 1
    if tick % 200 == 0 then   -- forget entities whose effect ended or that left
      for ent, a in pairs(afflicted) do
        local any = false
        for k, t in pairs(a) do if tick - t > def.SEEN_TICKS then a[k] = nil else any = true end end
        if not any then afflicted[ent] = nil end
      end
    end
    if tick % 4 ~= 0 or not ctx.live() then return end
    for _, p in ipairs(lce.player.list() or {}) do
      local st = lce.player.state(p)
      if st and st.name then
        local last = health[st.name]
        health[st.name] = st.health
        if last and st.health < last and st.alive ~= false and (has(p, "backport:infested") or lce.player.has_effect(p, "backport:infested") == true) then
          spawn_silverfish(nil, math.floor(st.x), math.max(0, math.min(255, math.floor(st.y))), math.floor(st.z))
        end
      end
    end
  end)
  ctx.on("EffectTick", function(e)
    if not e.entity or not e.effect then return end
    local a = afflicted[e.entity]
    if not a then a = {}; afflicted[e.entity] = a end
    a[e.effect] = tick
  end)
  ctx.on("EntityDamage", function(e)
    if ctx.live() and has(e.entity, "backport:infested") then spawn_silverfish(e.level, e.x, e.y, e.z) end
  end)
  ctx.on("EntityDeath", function(e)
    if ctx.live() then on_death(e.level, e.x, e.y, e.z, has(e.entity, "backport:oozing"), has(e.entity, "backport:weaving")) end
    afflicted[e.entity or false] = nil
  end)
  ctx.on("PlayerDeath", function(e)
    if not ctx.live() then return end
    local function p_has(key) return has(e.player, key) or lce.player.has_effect(e.player, key) == true end
    local y = math.max(0, math.min(255, math.floor(e.y or 0)))   -- PlayerDeath carries doubles
    on_death(e.level, math.floor(e.x or 0), y, math.floor(e.z or 0), p_has("backport:oozing"), p_has("backport:weaving"))
  end)
end

return def
