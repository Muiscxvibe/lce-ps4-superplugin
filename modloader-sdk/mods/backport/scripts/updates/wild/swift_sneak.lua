-- Java 1.19 Swift Sneak (leggings, max level 3, weight 1, treasure: books and the anvil only; enchanting cost 25 + 25 per level above the first,
-- maximum 75 + 25 per level above the first, as `Enchantment.dynamicCost`). Java adds `level * 0.15` to the `sneaking_speed` attribute (base 0.3,
-- clamped to 0..1) and LocalPlayer multiplies the sneaking input by it, so a sneaking player walks at (0.3 + 0.15 * level) / 0.3 of the stock
-- sneaking pace: 1.5x, 2x, 2.5x. 1.95 has no sneaking_speed attribute, so while a player sneaks wearing the enchantment this scales the walk
-- speed ability (lce.player.set_abilities walk_speed) by that ratio and puts the old value back the moment the player stops sneaking, takes the
-- leggings off or leaves. The ability is saved with the player, so a value left by a crash (exactly 0.15 / 0.2 / 0.25) is reset to 0.1 on the next
-- tick of a player who is not sneaking. Not done: the enchantment cannot be applied to other armour; the ability is the player's whole walking speed, so a
-- potion of speed still stacks on it (Java's attribute stacks too).
local LEGGINGS_SLOT, MASK_LEGGINGS = 37, 1 << 9
local KEY = "backport:swift_sneak"
local def = {
  id = "swift_sneak", update = "wild", java = "1.19", title = "Swift Sneak", default = true,
  enchantments = {{key = KEY, name = "Swift Sneak", max_level = 3, weight = 1, applies_to = MASK_LEGGINGS, treasure = true,
                   min_cost = 25, min_step = 25, max_cost = 75, max_step = 25}},
  BASE_ABILITY = 0.1, SNEAK_BASE = 0.3, PER_LEVEL = 0.15,
}
-- the walk speed ability while sneaking at an enchantment level: base * min(1, 0.3 + 0.15 * level) / 0.3
function def.speed_for(base, level)
  if level <= 0 then return base end
  return base * math.min(1, def.SNEAK_BASE + def.PER_LEVEL * level) / def.SNEAK_BASE
end
-- a speed that only this feature writes (a crash left it saved)
function def.is_ours(speed)
  for lvl = 1, 3 do if math.abs(speed - def.speed_for(def.BASE_ABILITY, lvl)) < 1e-4 then return true end end
  return false
end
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
  WS.declare("swift_sneak", {1.5, 2, 2.5})
  local function level(p)
    local info = lce.enchantment_info and lce.enchantment_info(KEY)
    if not info then return 0 end
    local ok, text = pcall(lce.nbt.get, {player = p, slot = LEGGINGS_SLOT}, "ench")
    return ok and level_of(text, info.id) or 0
  end
  ctx.on("ServerTick", function()
    local any = false
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      local name = ps and ps.name
      if name then
        any = true
        local lv = (ctx.live() and ps.sneaking) and level(p) or 0
        if lv > 0 then
          WS.set(p, name, "swift_sneak", math.min(1, def.SNEAK_BASE + def.PER_LEVEL * lv) / def.SNEAK_BASE)
        elseif WS.active(name, "swift_sneak") then
          WS.set(p, name, "swift_sneak", nil)
        else
          WS.reset_residue(p, name)
        end
      end
    end
  end)
end
return def
