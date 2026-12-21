-- Java loot conditions the block descriptor cannot see: experience (a block break has no xp field) and shears. The item
-- drops themselves are the descriptor's `loot` (rolled by the game's own drop path, so Fortune and Silk Touch apply there).
--   M.chance(list)            Java table_bonus chances (fractions per Fortune level) -> parts per million
--   M.parse_ench(snbt)        the tag "ench" of a held item -> {[enchantment id] = level}
--   M.held(player)            {id, shears, silk, fortune} of the held stack
--   M.behaviour(ctx, spec)    spec.xp = {[block key] = {min, max}} (survival, not Silk Touch), spec.shears = {[block key] = true}
local M = {}

M.SILK_TOUCH, M.FORTUNE = 33, 35   -- 1.95 enchantment ids, as Java 1.8

-- {0.05, 0.0625, 0.083333336, 0.1} -> {50000, 62500, 83333, 100000}
function M.chance(list)
  local out = {}
  for i, f in ipairs(list) do out[i] = math.floor(f * 1000000 + 0.5) end
  return out
end

function M.parse_ench(snbt)
  local out = {}
  if type(snbt) ~= "string" then return out end
  for entry in snbt:gmatch("{[^{}]*}") do
    local id, lvl = entry:match("id:%s*(%d+)"), entry:match("lvl:%s*(%d+)")
    if id and lvl then out[tonumber(id)] = tonumber(lvl) end
  end
  return out
end

-- Java's #minecraft:cluster_max_harvestables: every pickaxe
M.PICKAXES = {"minecraft:wooden_pickaxe", "minecraft:stone_pickaxe", "minecraft:iron_pickaxe", "minecraft:golden_pickaxe",
              "minecraft:diamond_pickaxe", "backport:netherite_pickaxe", "backport:copper_pickaxe"}
local pick_ids
function M.is_pickaxe(id)
  if not pick_ids then
    pick_ids = {}
    for _, k in ipairs(M.PICKAXES) do local n = lce.resolve_item(k); if n and n > 0 then pick_ids[n] = true end end
  end
  return pick_ids[id] == true
end
-- Java apply_bonus ore_drops: count x (1 + max(0, nextInt(fortune + 2) - 1))
function M.ore_drops(count, fortune, rand)
  if fortune <= 0 then return count end
  local extra = (rand or math.random)(0, fortune + 1) - 1
  return count * ((extra < 0 and 0 or extra) + 1)
end
local shears_id
function M.held(player)
  local ps = lce.player and lce.player.state(player)
  local stack = ps and lce.player.get_slot(player, ps.selected_slot)
  local h = {id = stack and stack.item_id or 0, creative = ps and (ps.gamemode == "creative" or ps.gamemode == 1) or false, silk = 0, fortune = 0}
  if shears_id == nil then shears_id = lce.resolve_item("minecraft:shears") or false end
  h.shears = shears_id and h.id == shears_id or false
  if stack and stack.has_tag and lce.nbt then
    local snbt = lce.nbt.get({player = player, slot = ps.selected_slot}, "ench")
    local e = M.parse_ench(snbt)
    h.silk, h.fortune = e[M.SILK_TOUCH] or 0, e[M.FORTUNE] or 0
  end
  return h
end

function M.behaviour(ctx, spec)
  if spec.natural then require("lib.leafdecay").behaviour(ctx, spec.natural) end
  local by_id
  ctx.on("BlockBroken", function(e)
    if not ctx.live() or not e.player then return end
    if not by_id then
      by_id = {}
      for _, tbl in ipairs({spec.xp or {}, spec.shears or {}}) do
        for k in pairs(tbl) do local id = lce.resolve_block(k); if id and id > 0 then by_id[id] = k end end
      end
    end
    local key = by_id[e.block_id]
    if not key then return end
    local held = M.held(e.player)
    if held.creative then return end
    local xp = spec.xp and spec.xp[key]
    if xp and held.silk == 0 then
      local n = xp[1] + (xp[2] > xp[1] and math.random(0, xp[2] - xp[1]) or 0)
      if n > 0 then lce.player.add_xp(e.player, n) end
    end
    local target = spec.shears and spec.shears[key]
    if target and (held.shears or (target ~= true and held.silk > 0)) then
      -- Java: shears (and Silk Touch) take the block itself; a tree's natural leaves give the player's kind. For the player's own
      -- kind Silk Touch is the game's rule, so only shears act here.
      lce.drop_item(e.level, e.x, e.y, e.z, target == true and key or target, 1)
    end
  end)
end

return M
