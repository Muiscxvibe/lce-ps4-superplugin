-- Java 1.21 mace (the heavy core is the block of tricky_trials/heavy_core). MaceItem: +5 attack damage (6 with the hand), durability 500, enchantability 15, repaired with a breeze rod; crafted from a
-- heavy core over a breeze rod. Smash attack (MaceItem.canSmashAttack: the attacker has fallen more than 1.5 blocks and is not gliding): bonus damage
-- 4 per block of the first 3, 2 per block of the next 5, 1 per block after (getAttackDamageBonus), then (hurtEnemy / postHurtEnemy) the attacker's
-- motion y becomes 0.01 and its fall distance resets, and everything living within 3.5 blocks of the target (not the attacker, not the target) is
-- pushed away with power (3.5 - distance) * 0.7 (doubled above 5 blocks of fall) * (1 - knockback resistance, not read: 1) at y 0.7.
-- Enchantments (mod.json "enchantments": Density max 5 weight 5, Breach max 4 weight 2, Wind Burst max 3 weight 2 treasure; the table and anvil list
-- them for the mace only: the item flag `mace` gives it an enchantment group of its own, applies_to "mace"): Density adds 0.5 * level per fallen block
-- (smash_damage_per_fallen_block); Breach scales the target's armour reduction by 1 - 0.15 * level (armor_effectiveness; applied as extra damage computed
-- from the armour and toughness attributes, so only for targets that report them); Wind Burst (post_attack explode at the attacker, radius 3.5, knockback
-- 1.2 / 1.75 / 2.2) launches the attacker and everything within 3.5 blocks. After a smash the attacker takes no fall damage until it lands
-- (setIgnoreFallDamageFromCurrentImpulse: the engine's causeFallDamage is waived once for the attacker; engines without the hook hold FallDistance at 0). Breach scales the
-- stock armour reduction exactly (getDamageAfterArmorAbsorb hook). Not done: the smash sounds and particles.
local art = require("art.items")
local A = require("lib.art")
local c = A.c
local MACE, CORE, ROD = "backport:mace", "backport:heavy_core", "backport:breeze_rod"   -- the heavy core is blocks-A's block (tricky_trials/heavy_core)
local def = {
  id = "mace", update = "tricky_trials", java = "1.21", title = "Mace", default = true, needs = {"breeze", "heavy_core"},
  textures = {
    {key = MACE, atlas = "items", art = A.paint(art.TEMPLATES.sword, {o = c(0x22262b), d = c(0x4a525c), m = c(0x7b8794), l = c(0xb4bec9), h = c(0xe6edf3), S = c(0x6b4a2a), s = c(0x3d2a17)})},
  },
  items = {
    {key = MACE, name = "Mace", texture = MACE, kind = 2, tier = 3, max_stack = 1, max_damage = 500, attack_bonus_milli = 0, enchantability = 15,
     repair_item = ROD, creative_tab = "minecraft:combat", mace = true},
  },
  recipes = {{key = MACE, result = MACE, count = 1, width = 1, height = 2, cells = {CORE, ROD}}},
}
local W = require("lib.wind")
def.MIN_FALL, def.RADIUS = 1.5, 3.5
def.WIND_BURST_KB = {1.2, 1.75, 2.2}
def.WAIVE_TICKS = 400

-- levels from an item's "ench" list: id -> level
function def.parse_enchants(text)
  local out = {}
  if type(text) ~= "string" then return out end
  for body in text:gmatch("{(.-)}") do
    local id = tonumber(body:match("id:(%d+)"))
    local lvl = tonumber(body:match("lvl:(%d+)"))
    if id and lvl then out[id] = lvl end
  end
  return out
end
-- Breach: the extra damage after armour for a hit of `damage` on a target with `armor` and `toughness` (CombatRules.getDamageAfterAbsorb with the reduction
-- scaled by 1 - 0.15 * level)
function def.breach_extra(damage, armor, toughness, level)
  if level <= 0 or armor <= 0 then return 0 end
  local f = 2 + toughness / 4
  local g = math.min(20, math.max(armor - damage / f, armor * 0.2))
  local reduction = g / 25
  local eff = math.max(0, math.min(1, 1 - 0.15 * level))
  return damage * (reduction - reduction * eff), reduction
end

-- MaceItem.getAttackDamageBonus without enchantments
function def.damage_bonus(fall)
  if fall <= 3 then return 4 * fall end
  if fall <= 8 then return 12 + 2 * (fall - 3) end
  return 22 + (fall - 8)
end
-- MaceItem.getKnockbackPower: (3.5 - distance) * 0.7 * (fall > 5 ? 2 : 1)
function def.knockback_power(dist, fall)
  return math.max(0, (def.RADIUS - dist) * 0.7 * (fall > 5 and 2 or 1))
end

function def.behaviour(ctx)
  local mace_id
  local waive = {}   -- player handle -> ticks of fall-damage waiver left
  ctx.on("ServerTick", function()
    if not ctx.live() or next(waive) == nil then return end
    for p, left in pairs(waive) do
      local ok, ground = pcall(lce.nbt.value, p, "OnGround")
      if left <= 1 or (ok and ground and left < def.WAIVE_TICKS - 5) then waive[p] = nil
      else waive[p] = left - 1; pcall(lce.nbt.merge, p, "{FallDistance:0f}") end
    end
  end)
  ctx.on("EntityDamage", function(e)
    if not ctx.live() or not e.entity or not e.attacker or e.projectile or e.fire or e.explosion then return end
    mace_id = mace_id or (lce.resolve_item and lce.resolve_item(MACE))
    local player
    for _, p in ipairs(lce.player.list() or {}) do if p == e.attacker then player = p break end end
    if not player or not mace_id then return end
    local ps = lce.player.state(player)
    local held = ps and lce.player.get_slot(player, ps.selected_slot)
    if not held or held.item_id ~= mace_id then return end
    local ok, fall = pcall(lce.nbt.value, player, "FallDistance")
    if not ok or type(fall) ~= "number" or fall <= def.MIN_FALL then return end
    -- the smash: the bonus damage as a second hit, the attacker stays up, the neighbours are thrown
    local lv = {}
    if lce.nbt and lce.nbt.get and lce.enchantment_info then
      local ok2, text = pcall(lce.nbt.get, {player = player, slot = ps.selected_slot}, "ench")
      local all = ok2 and def.parse_enchants(text) or {}
      for _, name in ipairs({"density", "breach", "wind_burst"}) do
        local info = lce.enchantment_info("backport:" .. name)
        lv[name] = info and all[info.id] or 0
      end
    end
    local bonus = def.damage_bonus(fall) + (lv.density or 0) * 0.5 * fall   -- Density: 0.5 per level per fallen block
    -- Breach: the engine's getDamageAfterArmorAbsorb takes only 1 - 0.15 * level of its reduction, for this hit and the smash bonus
    local eff = (lv.breach or 0) > 0 and math.max(0, 1 - 0.15 * lv.breach) or nil
    local exact = eff and lce.entity and lce.entity.set_armor_effectiveness
    if exact then pcall(lce.entity.set_armor_effectiveness, eff) end
    pcall(lce.damage_entity, e.entity, math.floor(bonus * 1000), player)
    if exact and pcall(lce.entity.set_armor_effectiveness, eff) then
      -- exact: the stock hit that follows this event is scaled too
    elseif eff and lce.entity and lce.entity.get_attribute then   -- engines without the hook: the extra damage computed from the attributes
      local okA, armor = pcall(lce.entity.get_attribute, e.entity, "armor")
      local okT, tough = pcall(lce.entity.get_attribute, e.entity, "armor_toughness")
      if okA and type(armor) == "number" then
        local total = (e.amount_milli or 0) / 1000 + bonus
        local extra, reduction = def.breach_extra(total, armor, okT and type(tough) == "number" and tough or 0, lv.breach)
        if extra > 0 and reduction < 1 then pcall(lce.damage_entity, e.entity, math.floor(extra / (1 - reduction) * 1000), player) end
      end
    end
    pcall(lce.nbt.merge, player, "{FallDistance:0f}")
    pcall(lce.set_motion, player, 0, 0.01, 0)
    -- setIgnoreFallDamageFromCurrentImpulse: the engine skips the next landing's fall damage; without the hook, hold FallDistance at 0
    local okIg, st = pcall(lce.entity and lce.entity.ignore_fall_damage or function() return -1 end, player)
    if not (okIg and st == 0) then waive[player] = def.WAIVE_TICKS end
    if (lv.wind_burst or 0) > 0 then   -- the explosion at the attacker: radius 3.5, knockback 1.2 / 1.75 / 2.2 by level
      local kb = def.WIND_BURST_KB[math.min(3, lv.wind_burst)]
      local vx, vy, vz = W.push(ps.x, ps.y, ps.z, ps.x, ps.y + 1.62, ps.z, def.RADIUS, kb)
      pcall(lce.set_motion, player, vx, vy, vz)
      W.burst(e.level, ps.x, ps.y, ps.z, def.RADIUS, kb)
    end
    for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, math.ceil(def.RADIUS), 16) or {}) do
      if n.entity and n.entity ~= e.entity and n.entity ~= player and n.x then
        local dx, dz = n.x - e.x, n.z - e.z
        local dist = math.sqrt(dx * dx + (n.y - e.y) ^ 2 + dz * dz)
        local power = def.knockback_power(dist, fall)
        if power > 0 and dist > 1e-6 then pcall(lce.set_motion, n.entity, dx / dist * power, 0.7, dz / dist * power) end
      end
    end
    if lce.play_sound then pcall(lce.play_sound, e.level, e.x, e.y, e.z, "backport:mace_smash") end
  end)
end
return def
