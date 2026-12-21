-- Java SoundType assignment (API 1.32 `sound_type`). The 1.95 sound bank has only the old stock sounds, so every Java type is the nearest
-- stock event set at a pitch that sets it apart (listed in PARITY.md); it is Java's break / step / place / hit / fall split exactly.
local M = {}
local function t(dig, step, vol, pitch)
  return {["break"] = dig, step = step, place = dig, hit = step, fall = step, volume = vol, pitch = pitch}
end
local P = {
  copper = t("dig.stone", "step.stone", 1.0, 1.3), amethyst = t("random.glass", "step.stone", 1.0, 1.5),
  deepslate = t("dig.stone", "step.stone", 1.0, 0.8), deepslate_bricks = t("dig.stone", "step.stone", 1.0, 0.85),
  polished_deepslate = t("dig.stone", "step.stone", 1.0, 0.9), tuff = t("dig.stone", "step.stone", 1.0, 0.9),
  tuff_bricks = t("dig.stone", "step.stone", 1.0, 1.0), calcite = t("dig.stone", "step.stone", 1.0, 1.2),
  mud = t("dig.gravel", "step.gravel", 1.0, 0.7), packed_mud = t("dig.stone", "step.stone", 1.0, 1.1),
  mud_bricks = t("dig.stone", "step.stone", 1.0, 1.1), moss = t("dig.grass", "step.grass", 1.0, 0.8),
  moss_carpet = t("dig.grass", "step.grass", 1.0, 0.9), cherry_wood = t("dig.wood", "step.wood", 1.0, 1.2),
  cherry_leaves = t("dig.grass", "step.grass", 1.0, 1.1), bamboo_wood = t("dig.wood", "step.wood", 1.0, 1.4),
  roots = t("dig.gravel", "step.gravel", 1.0, 0.9), sculk = t("dig.cloth", "step.cloth", 1.0, 0.8),
  -- API 1.64: Java's own decorated pot sounds (block.decorated_pot.break / step: 4 and 5 files, a sound set each); the stock event after '#' covers a build without the audio
  decorated_pot = t("backport:pot_break#dig.stone", "backport:pot_step#step.stone", 1.0, 1.0),
}
-- First match wins; patterns run on the part of the key after "backport:".
local RULES = {
  {"^muddy_mangrove_roots", "mud"}, {"^mangrove_roots", "roots"}, {"^packed_mud", "packed_mud"}, {"^mud_brick", "mud_bricks"}, {"^mud$", "mud"},
  {"^moss_carpet", "moss_carpet"}, {"^moss", "moss"}, {"^cherry_leaves", "cherry_leaves"}, {"^cherry", "cherry_wood"},
  {"^bamboo_mosaic", "bamboo_wood"}, {"^bamboo_planks", "bamboo_wood"}, {"^bamboo_.*stairs", "bamboo_wood"}, {"^bamboo_.*slab", "bamboo_wood"},
  {"^bamboo_.*door", "bamboo_wood"}, {"^bamboo_.*sign", "bamboo_wood"}, {"^bamboo_.*button", "bamboo_wood"}, {"^bamboo_.*plate", "bamboo_wood"},
  {"^bamboo_.*fence", "bamboo_wood"}, {"^bamboo_block", "bamboo_wood"}, {"^stripped_bamboo", "bamboo_wood"},
  {"^polished_deepslate", "polished_deepslate"}, {"^deepslate_brick", "deepslate_bricks"}, {"^deepslate_tile", "deepslate_bricks"},
  {"^cracked_deepslate", "deepslate_bricks"}, {"^chiseled_deepslate", "deepslate_bricks"}, {"deepslate", "deepslate"},
  {"^tuff_brick", "tuff_bricks"}, {"^chiseled_tuff", "tuff_bricks"}, {"^polished_tuff", "tuff_bricks"}, {"^tuff", "tuff"},
  {"^decorated_pot", "decorated_pot"}, {"amethyst", "amethyst"}, {"^calcite", "calcite"}, {"^sculk", "sculk"},
}
local SKIP = {"copper_torch", "lantern", "chain", "copper_ore", "raw_copper"}
-- A key ("backport:name") -> a `sound_type` table or nil.
function M.for_key(key)
  local name = key:match("^backport:(.+)$")
  if not name then return nil end
  for _, r in ipairs(RULES) do if name:find(r[1]) then return P[r[2]] end end
  if name:find("copper") then
    for _, s in ipairs(SKIP) do if name:find(s, 1, true) then return nil end end
    return P.copper
  end
  return nil
end
-- Collision boxes under a full-cube outline (1/16): Java MudBlock.getCollisionShape is 14/16 high.
local COLLISION = {["backport:mud"] = {0, 0, 0, 16, 14, 16}}
function M.collision_for_key(key) return COLLISION[key] end
return M
