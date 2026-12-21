-- Java 1.16: piglin and piglin brute (26.3 AdultPiglinModel through tools/java_model_geo.py, its limb swing and ear wiggle in animations/piglin.animation.json,
-- and in private builds Java's piglin.png / piglin_brute.png; own drawn art otherwise). Both are a zombie pigman underneath (it hits with its attribute damage, never
-- burns) and everything they decide is done here every 20 ticks (the pigman's own anger is kept):
--   * Piglin (16 health, speed 0.35, attack 5, golden sword): hostile on sight to every survival / adventure player within 16 blocks who wears no golden armour piece
--     (PiglinAi.isWearingSafeArmor: any golden helmet / chestplate / leggings / boots makes it leave that player alone unless the player hurt it); it hunts the nearest adult
--     hoglin within 8 blocks while it has no player target; a gold ingot used on an adult piglin (survival: one is used up) starts the barter: it stands still for 120
--     ticks (ADMIRE_DURATION) and then drops one roll of Java's gameplay/piglin_bartering table (26.3 weights and counts; the items 1.95 lacks are left out);
--   * Piglin brute (50 health, speed 0.35, attack 7, golden axe): always hostile to players, ignores gold, never barters and never hunts.
--   * Zombification: in the Overworld or the End (not the Nether) either one turns into a zombified piglin after 300 ticks (PiglinAi: convert after 300 ticks).
-- Not exact: no crossbow (the ranged half of the piglin: 1.95 pigmen have no bow AI), no dancing / admiring / celebrating animations, no pickup of gold items lying about, no
-- anger when a player opens a chest or mines gold, no group alert, babies hit like adults, the enchanted book (Soul Speed) and potion-less entries of the bartering table
-- without a 1.95 item (dried ghast, spectral arrow) are left out, barter loot drops at the piglin (Java throws it toward the player), no natural bastion spawn (1.95 has
-- no bastions): Nether wastes spawn them in groups of 4 (weight 15, as in Java), zombified conversion is the stock pigman, pig sounds (the pigman's).
local KEY, BRUTE = "backport:piglin", "backport:piglin_brute"
local def = {
  id = "piglin", update = "nether", java = "1.16", title = "Piglin, piglin brute", default = true,
  entities = {
    {key = KEY, name = "Piglin", no_name_tag = true, base_mob = "minecraft:zombie_pigman", model = "piglin", category = 0, spawn_egg = true,
     max_health_milli = 16000, move_speed_milli = 350, attack_damage_milli = 5000, follow_range_milli = 16000,
     sound_ambient = "backport:piglin_ambient#entity.zombie_pigman.ambient", sound_hurt = "backport:piglin_hurt#entity.zombie_pigman.hurt",
     sound_death = "backport:piglin_death#entity.zombie_pigman.death",
     spawn_weight = 15, min_group = 4, max_group = 4, spawn_biomes = {"minecraft:hell"},
     drops = {{item = "minecraft:stick", min = 0, max = 0}}},   -- Java loot table is empty: a 0..0 entry replaces the base mob's stock loot (the oracle compares it)
    {key = BRUTE, name = "Piglin Brute", no_name_tag = true, base_mob = "minecraft:zombie_pigman", model = "piglin_brute", category = 0, spawn_egg = true,
     max_health_milli = 50000, move_speed_milli = 350, attack_damage_milli = 7000, follow_range_milli = 12000,
     sound_ambient = "backport:piglin_brute_ambient#entity.zombie_pigman.ambient", sound_hurt = "backport:piglin_brute_hurt#entity.zombie_pigman.hurt",
     sound_death = "backport:piglin_brute_death#entity.zombie_pigman.death",
     drops = {{item = "minecraft:stick", min = 0, max = 0}}},   -- Java loot table is empty: a 0..0 entry replaces the base mob's stock loot (the oracle compares it)
  },
}
def.SIGHT, def.HUNT_RANGE, def.ADMIRE, def.CONVERT, def.CHECK = 16, 8, 120, 300, 20
def.GOLD_ARMOR = {"minecraft:golden_helmet", "minecraft:golden_chestplate", "minecraft:golden_leggings", "minecraft:golden_boots"}
-- gameplay/piglin_bartering (26.3): {item key, aux, min, max, weight}; the book, dried ghast and spectral arrow have no 1.95 item
def.BARTER = {
  {"minecraft:iron_boots", 0, 1, 1, 8}, {"minecraft:potion", 8195, 1, 1, 8}, {"minecraft:potion", 16387, 1, 1, 8}, {"minecraft:potion", 0, 1, 1, 10},
  {"minecraft:iron_nugget", 0, 10, 36, 10}, {"minecraft:ender_pearl", 0, 2, 4, 10}, {"minecraft:string", 0, 3, 9, 20}, {"minecraft:quartz", 0, 5, 12, 20},
  {"minecraft:obsidian", 0, 1, 1, 40}, {"backport:crying_obsidian", 0, 1, 3, 40}, {"minecraft:fire_charge", 0, 1, 1, 40}, {"minecraft:leather", 0, 2, 4, 40},
  {"minecraft:soul_sand", 0, 2, 8, 40}, {"minecraft:netherbrick", 0, 2, 8, 40}, {"minecraft:gravel", 0, 8, 16, 40}, {"backport:blackstone", 0, 8, 16, 40},
}
-- one roll: the entry (by weight) as {item id, aux, count}; `rnd(n)` returns 1..n. Entries whose item does not resolve are skipped.
function def.roll(rnd, resolve)
  local total, list = 0, {}
  for _, e in ipairs(def.BARTER) do
    local id = resolve(e[1])
    if id and id > 0 then list[#list + 1] = {id, e}; total = total + e[5] end
  end
  if total == 0 then return nil end
  local r = rnd(total)
  for _, p in ipairs(list) do
    r = r - p[2][5]
    if r <= 0 then return p[1], p[2][2], p[2][3] + (p[2][4] > p[2][3] and rnd(p[2][4] - p[2][3] + 1) - 1 or 0) end
  end
end
function def.wearing_gold(armor_ids, gold_ids)   -- PiglinAi.isWearingSafeArmor: any golden armour piece
  for _, id in ipairs(armor_ids) do if gold_ids[id] then return true end end
  return false
end
function def.behaviour(ctx)
  local state = {}   -- piglin -> {kind, brute, away = ticks outside the Nether, admire = ticks left, hurt = true after being hit}
  local gold_ids, gold_ingot
  local function ids()
    if gold_ids then return end
    gold_ids = {}
    for _, k in ipairs(def.GOLD_ARMOR) do local i = lce.resolve_item(k); if i and i > 0 then gold_ids[i] = true end end
    gold_ingot = lce.resolve_item("minecraft:gold_ingot")
  end
  local function key_of(e)
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 2, 8) or {}) do
        if n.entity == e.entity then return n.key end
      end
    end
  end
  local function get(e)
    local s = state[e.entity]
    if s ~= nil then return s or nil end
    local k = key_of(e)
    if k == KEY or k == BRUTE then s = {brute = k == BRUTE, away = 0, admire = 0} end
    state[e.entity] = s or false
    return s
  end
  local function survival(player)
    local ps = player and lce.player.state(player)
    return ps and not (ps.gamemode == "creative" or ps.gamemode == 1 or ps.gamemode == "spectator" or ps.gamemode == 3)
  end
  local function safe(player)   -- wears a golden armour piece
    local list = {}
    for i = 0, 3 do
      local s = lce.player.get_slot(player, 36 + i)
      if s and (s.item_id or 0) > 0 then list[#list + 1] = s.item_id end
    end
    return def.wearing_gold(list, gold_ids)
  end
  ctx.on("EntityDeath", function(e) state[e.entity] = nil end)
  ctx.on("EntityDamage", function(e)   -- a hit makes it hostile to that attacker whatever they wear
    if not ctx.live() or not e.entity then return end
    local s = state[e.entity]
    if s then s.hurt = true end
  end)
  ctx.on("EntityInteract", function(e)   -- a gold ingot starts the barter
    if not ctx.live() or not e.entity or not e.attacker then return end
    ids()
    if (e.attacker_item_id or 0) ~= gold_ingot or gold_ingot == nil or gold_ingot <= 0 then return end
    local s = get({entity = e.entity, x = e.x, y = e.y, z = e.z})
    if not s or s.brute or s.admire > 0 or (lce.entity.get_age and (lce.entity.get_age(e.entity) or 0) < 0) then return end
    if survival(e.attacker) then lce.consume_held_item(e.attacker, 1) end
    s.admire = def.ADMIRE
    pcall(lce.entity.set_target, e.entity, nil)
    pcall(lce.entity.set_attribute, e.entity, "movement_speed", 0.0)
    return true
  end)
  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or (e.tick or 0) % def.CHECK ~= 0 then return end
    local s = get(e)
    if not s then return end
    ids()
    if not s.armed then   -- Java PiglinAi.maybeWearArmor / equip: a golden sword (the brute an axe)
      s.armed = true
      local w = lce.resolve_item(s.brute and "minecraft:golden_axe" or "minecraft:golden_sword")
      if w and w > 0 and lce.entity.set_held_item then lce.entity.set_held_item(e.entity, w, 0, 1) end
    end
    local st = lce.world.state and lce.world.state()
    if st and st.dimension and st.dimension ~= "nether" then   -- zombification outside the Nether
      s.away = s.away + def.CHECK
      if s.away >= def.CONVERT then
        local x, y, z = math.floor(e.x), math.floor(e.y), math.floor(e.z)
        if lce.spawn_entity(e.level, "minecraft:zombie_pigman", x, y, z) == 0 then lce.entity.despawn(e.entity) end
        state[e.entity] = nil
        return
      end
    else
      s.away = 0
    end
    if s.admire > 0 then   -- the barter: stand still, then the loot
      s.admire = s.admire - def.CHECK
      if s.admire <= 0 then
        pcall(lce.entity.set_attribute, e.entity, "movement_speed", 0.35)
        local id, aux, count = def.roll(function(n) return math.random(n) end, lce.resolve_item)
        if id and lce.container and lce.container.drop then lce.container.drop(math.floor(e.x), math.floor(e.y), math.floor(e.z), id, aux, count) end
      end
      return
    end
    local cur = lce.entity.get_target and lce.entity.get_target(e.entity)
    if cur and not s.hurt and not s.brute then   -- a target that put gold on is let go (it was acquired by sight, not by a hit)
      local ps = lce.player.state(cur)
      if ps and ps.x and survival(cur) and safe(cur) then pcall(lce.entity.set_target, e.entity, nil); cur = nil end
    end
    if cur then return end
    local best, bd = nil, def.SIGHT * def.SIGHT
    for _, h in ipairs(lce.player.list and lce.player.list() or {}) do   -- hostile to players who wear no gold (the brute: all of them)
      local ps = lce.player.state(h)
      if ps and ps.x and survival(h) and (s.brute or not safe(h)) then
        local d = (ps.x - e.x) ^ 2 + (ps.y - e.y) ^ 2 + (ps.z - e.z) ^ 2
        if d < bd then best, bd = h, d end
      end
    end
    if best then pcall(lce.entity.set_target, e.entity, best); return end
    if not s.brute then   -- PiglinAi: hunt an adult hoglin
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, def.HUNT_RANGE, 16) or {}) do
        if n.key == "backport:hoglin" and (lce.entity.get_age(n.entity) or 0) >= 0 then pcall(lce.entity.set_target, e.entity, n.entity); break end
      end
    end
  end)
end
return def
