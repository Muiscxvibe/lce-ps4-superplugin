-- Blocks several features share. One SDK block carries many variants so Backport spends few of the 19 shared block
-- slots (README §6). A shared block is registered with ALL its variants whenever any active or dormant feature uses
-- it, so a variant whose feature is off still loads and renders (README §5). Variant data values never change.
local art = require("art.blocks")

local M = {}

local function tex(key, a) return {key = key, atlas = "terrain", art = a} end

---------------------------------------------------------------- copper palette (12 states)
-- data value = family * 4 + stage; family 0 block, 1 cut, 2 chiseled; stage 0 fresh .. 3 oxidized.
M.COPPER_FAMILIES = {
  {art = "copper_block", name = "Block of Copper", names = {"Block of Copper", "Exposed Copper", "Weathered Copper", "Oxidized Copper"}},
  {art = "cut_copper", names = {"Cut Copper", "Exposed Cut Copper", "Weathered Cut Copper", "Oxidized Cut Copper"}},
  {art = "chiseled_copper", names = {"Chiseled Copper", "Exposed Chiseled Copper", "Weathered Chiseled Copper", "Oxidized Chiseled Copper"}},
}
do
  local textures, variants = {}, {}
  for f, fam in ipairs(M.COPPER_FAMILIES) do
    for stage = 0, 3 do
      local key = ("backport:%s_%d"):format(fam.art, stage)
      textures[#textures + 1] = tex(key, art[fam.art .. "_" .. stage])
      if f == 1 and stage == 0 then variants[#variants + 1] = {}
      else variants[#variants + 1] = {name = fam.names[stage + 1], texture = key} end
    end
  end
  M.copper_palette = {
    textures = textures,
    block = {key = "backport:copper", name = "Block of Copper", texture = "backport:copper_block_0",
             hardness_milli = 3000, resistance_milli = 6000, material = 2, sound = 4,
             harvest_tool = "pickaxe", harvest_tier = 2, random_tick = true, variants = variants,
             creative_tab = "minecraft:building_blocks"},
  }
end
function M.copper_data(family, stage) return family * 4 + stage end

-- Waxed twin of the palette (Java waxed_copper_block, waxed_cut_copper, waxed_chiseled_copper in four stages): the same 12
-- variants and pictures (Java reuses them), no random tick so a waxed block never ages. Same data values as the palette.
do
  local variants = {}
  for f, fam in ipairs(M.COPPER_FAMILIES) do
    for stage = 0, 3 do
      local key = ("backport:%s_%d"):format(fam.art, stage)
      local name = "Waxed " .. fam.names[stage + 1]
      if f == 1 and stage == 0 then variants[#variants + 1] = {} else variants[#variants + 1] = {name = name, texture = key} end
    end
  end
  M.waxed_copper_palette = {
    textures = {},
    block = {key = "backport:waxed_copper", name = "Waxed Block of Copper", texture = "backport:copper_block_0",
             hardness_milli = 3000, resistance_milli = 6000, material = 2, sound = 4,
             harvest_tool = "pickaxe", harvest_tier = 2, variants = variants,
             creative_tab = "minecraft:building_blocks"},
  }
end

-- ---- Java ids of the palette cells (lce:block_alias, API 1.59) ----
-- Each data value of the two palette blocks is a Java block of its own (copper_block, exposed_copper, ..., cut_copper, ..., chiseled_copper, ...,
-- and waxed_ of each). Its key is `backport:<java id>` and resolves to (palette block, data): recipes, loot, give / set_block and
-- `lce.block_state(...).key` all use it. Data 0 of each palette is the shared block itself (`backport:copper` = copper_block,
-- `backport:waxed_copper` = waxed_copper_block): a member key may not be a block key. A member keeps its (block, data) for ever (the id ledger).
local STAGE_PREFIX = {"", "exposed_", "weathered_", "oxidized_"}
function M.copper_java_id(data, waxed)
  local family, stage = data // 4, data % 4
  local id
  if family == 0 then id = stage == 0 and "copper_block" or STAGE_PREFIX[stage + 1] .. "copper"
  else id = STAGE_PREFIX[stage + 1] .. (family == 1 and "cut_copper" or "chiseled_copper") end
  if waxed then return "waxed_" .. id end
  return id
end
M.PALETTE, M.WAXED_PALETTE = "backport:copper", "backport:waxed_copper"
M.copper_aliases = {}   -- {key, target, data, java}: in registration order (plain then waxed, data 1..11)
for _, waxed in ipairs({false, true}) do
  for data = 1, 11 do
    local java = M.copper_java_id(data, waxed)
    M.copper_aliases[#M.copper_aliases + 1] = {key = "backport:" .. java, target = waxed and M.WAXED_PALETTE or M.PALETTE, data = data, java = java}
  end
end
local ALIAS_AT = {}
for _, a in ipairs(M.copper_aliases) do ALIAS_AT[a.target .. "|" .. a.data] = a.key end
-- The key a (palette block, data) cell is known by once its aliases are registered (the block's own key for data 0).
function M.copper_member_key(key, data) return ALIAS_AT[key .. "|" .. data] or key end
-- A block_state table of a palette cell -> (palette key, data), whether or not the loader reports aliases (`shared_key` is set only for a member key).
function M.palette_cell(st)
  if not st then return nil end
  local key = st.shared_key or st.key
  if key ~= M.PALETTE and key ~= M.WAXED_PALETTE then return nil end
  return key, st.variant or st.data or 0
end

---------------------------------------------------------------- tuff palette (5 blocks)
M.TUFF = {"tuff", "polished_tuff", "tuff_bricks", "chiseled_tuff", "chiseled_tuff_bricks"}
M.TUFF_NAMES = {"Tuff", "Polished Tuff", "Tuff Bricks", "Chiseled Tuff", "Chiseled Tuff Bricks"}
do
  local textures, variants = {}, {}
  for i, name in ipairs(M.TUFF) do
    textures[#textures + 1] = tex("backport:" .. name, art[name])
    local tex = "backport:" .. name
    if name:find("^chiseled") then tex = {up = tex .. "_top", down = tex .. "_top", side = tex} end   -- Java: its own top picture
    variants[#variants + 1] = i == 1 and {} or {name = M.TUFF_NAMES[i], texture = tex}
  end
  M.tuff_palette = {
    textures = textures,
    block = {key = "backport:tuff", name = "Tuff", texture = "backport:tuff",
             hardness_milli = 1500, resistance_milli = 6000, material = 0, sound = 0,
             harvest_tool = "pickaxe", harvest_tier = 1, variants = variants,
             creative_tab = "minecraft:building_blocks"},
  }
end
function M.tuff_data(name)
  for i, n in ipairs(M.TUFF) do if n == name then return i - 1 end end
  error("tuff_data: unknown " .. tostring(name))
end

return M
