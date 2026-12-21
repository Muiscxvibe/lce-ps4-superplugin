-- Java 1.16 Nether Update: target block (hardness 0.5, hay-like). TargetBlock: an arrow that hits it gives a redstone
-- signal of 1..15 by how near the face's centre it lands (getRedstoneStrength: 15 x (0.5 - the larger distance from the
-- centre along the face) / 0.5, rounded up, at least 1), on every side, for 20 ticks; another hit while that lasts does
-- nothing (hasScheduledTick). Native: blocks195 b195_target_* (API 1.12 LCE_BLOCK_REDSTONE_TARGET).
-- One block per power (16, a block family): only power 0 has an item; every power drops it.
-- Recipe: 4 redstone around a hay bale (" R " / "RHR" / " R ").
-- Not yet: snowballs, eggs and other thrown projectiles (1.95 only tells blocks about arrows), the hit point is the
-- arrow's resting place (within 0.05 of Java's exact hit point).
local art = require("art.blocks")
local D = require("lib.blockdef")
local T = "backport:target"
local def = {
  id = "target", update = "nether", java = "1.16", title = "Target block", default = true,
  textures = {D.tex("backport:target_side", art.chiseled(0xe8d8c8)), D.tex("backport:target_top", art.tiles(0xd8c0a8))},
  blocks = {},
  recipes = {{key = T, result = T, count = 1, width = 3, height = 3,
              cells = {false, "minecraft:redstone", false, "minecraft:redstone", "minecraft:hay_block", "minecraft:redstone",
                       false, "minecraft:redstone", false}}},
}
for power = 0, 15 do
  local key = power == 0 and T or (T .. "_power_" .. power)
  local b = D.block(key, "Target", {hardness = 500, resistance = 500, tool = false, material = 3, sound = 1, tab = "minecraft:redstone",
    texture = {up = "backport:target_top", down = "backport:target_top", side = "backport:target_side"}})
  b.target = true
  b.flammability = 20             -- FireBlock: target 15 / 20
  b.ignite_odds = 15
  b.redstone_signal = power
  if power > 0 then b.family = T; b.no_item = true; b.drop = T end
  def.blocks[#def.blocks + 1] = b
end
return def
