-- Java 1.16 Soul Speed, exactly as Java 26.3's data/minecraft/enchantment/soul_speed.json: boots, max level 3, weight 1, treasure (books, anvil, loot), anvil cost 8,
-- enchanting cost 10 + 10 per level above the first, maximum 25 + 10 per level above the first.
--   location_changed (the entity's block position changed, `LivingEntity.baseTick` -> `onChangedBlock`):
--     movement_speed add_value 0.0405 + 0.0105 per level above the first (base 0.1, so x1.405 / x1.51 / x1.615) and movement_efficiency +1 (the soul sand slowdown factor 0.4 is cancelled),
--     when the entity has no vehicle and either (a) the effect is active, it is not flying and (it is affected by soul sand / soul soil below it, or it is off the ground) or
--     (b) the effect is not active, it is not flying and it is affected by a soul_speed_blocks block (soul sand, soul soil). `movement_affected_by` is the block at
--     getBlockPosBelowThatAffectsMyMovement = floor(x, minY - 0.500001, z).
--     change_item_damage 1 on the boots with chance 0.04 * level while on the ground and affected.
-- 1.95 has no attribute modifiers, so the attribute add is the walk speed ability (lib/walk_speed.lua). 1.95's soul sand multiplies the motion by 0.4 in Block::entityInside
-- (before the 0.546 ground friction), where Java scales the speed factor, so while the player stands on soul sand the ability is scaled up by the ratio of the two steady
-- speeds (see def.SAND_COMP) to cancel it, which is what movement_efficiency does. Not done: the soul particles and soul_escape sound that tick every 5 ticks while moving
-- (no per-player level handle in a ServerTick), piglin bartering of soul speed boots / books, the soul_sand_valley loot (no bastion loot tables carry it in this mod).
local BOOTS_SLOT, MASK_BOOTS = 36, 1 << 10
local KEY = "backport:soul_speed"
local def = {
  id = "soul_speed", update = "nether", java = "1.16", title = "Soul Speed", default = true,
  enchantments = {{key = KEY, name = "Soul Speed", max_level = 3, weight = 1, applies_to = MASK_BOOTS, treasure = true,
                   min_cost = 10, min_step = 10, max_cost = 25, max_step = 10}},
  ADD_BASE = 0.0405, ADD_PER_LEVEL = 0.0105, BASE_ATTRIBUTE = 0.1, DAMAGE_CHANCE = 0.04,
  FRICTION = 0.546, SAND_SLOWDOWN = 0.4,
}
-- Java's attribute add as a ratio of the base speed: (0.1 + 0.0405 + 0.0105 * (level - 1)) / 0.1
function def.ratio(level)
  return (def.BASE_ATTRIBUTE + def.ADD_BASE + def.ADD_PER_LEVEL * (level - 1)) / def.BASE_ATTRIBUTE
end
-- steady distance per tick is a / (1 - friction) on ordinary ground (v = (v + a) * friction) and a / (1 - friction * 0.4) on 1.95's soul sand (v = (v + a) * 0.4 * friction):
-- the factor that gives a soul sand walker the same distance as one on ordinary ground
def.SAND_COMP = (1 - def.FRICTION) / (1 - def.FRICTION * def.SAND_SLOWDOWN)
function def.multiplier(level, on_sand)
  return def.ratio(level) * (on_sand and 1 / def.SAND_COMP or 1)
end
-- the multipliers this feature can write (crash residue detection in lib/walk_speed)
function def.all_multipliers()
  local out = {}
  for lv = 1, 3 do out[#out + 1] = def.multiplier(lv, false); out[#out + 1] = def.multiplier(lv, true) end
  return out
end
-- Java's requirement term for the attribute effect (all of its branches)
function def.requirement(active, flying, riding, affected, on_ground)
  if riding or flying then return false end
  if active then return affected or not on_ground end
  return affected
end
-- the item damage effect's requirement besides the chance roll
function def.wears(on_ground, affected) return on_ground and affected end
local function level_of(text, id)
  if type(text) ~= "string" then return 0 end
  for body in text:gmatch("{(.-)}") do
    if tonumber(body:match("id:(%d+)")) == id then return tonumber(body:match("lvl:(%d+)")) or 0 end
  end
  return 0
end
def.level_of = level_of

function def.behaviour(ctx)
  local WS = require("lib.walk_speed")
  WS.declare("soul_speed", def.all_multipliers())
  local sand, soil
  local state = {}   -- player name -> {pos = "x,y,z", active = bool}
  local function level(p)
    local info = lce.enchantment_info and lce.enchantment_info(KEY)
    if not info then return 0 end
    local ok, text = pcall(lce.nbt.get, {player = p, slot = BOOTS_SLOT}, "ench")
    return ok and level_of(text, info.id) or 0
  end
  local function kind(v)   -- block_below native state -> "sand", "soil" or nil
    if not v then return nil end
    sand = sand or lce.resolve_block("minecraft:soul_sand")
    soil = soil or lce.resolve_block("backport:soul_soil")
    local id = v & 0xfff
    if sand and id == sand then return "sand" end
    if soil and id == soil then return "soil" end
    return nil
  end
  ctx.on("ServerTick", function()
    if not ctx.live() and next(state) == nil then return end
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      local name = ps and ps.name
      if name then
        local lv = ctx.live() and level(p) or 0
        local s = state[name]
        if lv == 0 then
          if s then WS.set(p, name, "soul_speed", nil); state[name] = nil end
          if not WS.any(name) then WS.reset_residue(p, name) end
        else
          if not s then s = {active = false}; state[name] = s end
          local k = kind(ps.block_below)
          local affected = k ~= nil
          local pos = math.floor(ps.x) .. "," .. math.floor(ps.y) .. "," .. math.floor(ps.z)
          if ps.block_below ~= nil and s.pos ~= pos then   -- location_changed (also the first look at a player)
            s.pos = pos
            local a = lce.player.get_abilities(p)
            local flying = a and a.flying or false
            s.active = def.requirement(s.active, flying, ps.riding, affected, ps.on_ground)
            if def.wears(ps.on_ground, affected) and math.random() < def.DAMAGE_CHANCE * lv then lce.player.damage_slot(p, BOOTS_SLOT, 1) end
          end
          if s.active then WS.set(p, name, "soul_speed", def.multiplier(lv, k == "sand"))
          elseif WS.active(name, "soul_speed") then WS.set(p, name, "soul_speed", nil) end
        end
      end
    end
  end)
  ctx.on("PlayerLeave", function(e) if e.name then state[e.name] = nil; WS.forget(e.name) end end)
end
return def
