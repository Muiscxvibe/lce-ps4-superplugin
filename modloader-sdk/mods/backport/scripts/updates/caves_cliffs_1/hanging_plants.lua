-- Java 1.17 hanging roots (burn odds 30 / 60) and spore blossom (60 / 100): hardness 0, drop themselves, they hang from the block
-- above and drop when it goes (lib/plants.lua; 1.95 has no sturdy-face query, so any solid block holds them). The spore blossom
-- drifts green spores below it: Java does it with client particles, here a tinted stock particle (the registered particle clones
-- the game's mobspell) from its random ticks.
local CrossSet = require("lib.crossset")
local W = require("art.wood")
local def = CrossSet.new{id = "hanging_plants", update = "caves_cliffs_1", java = "1.17", title = "Hanging roots, blossom", needs = {}}
def.add("backport:hanging_roots", "Hanging Roots", W.hanging(0x8a6a4a, 1, 13), {hang = true, flammability = 60, ignite_odds = 30})
def.add("backport:spore_blossom", "Spore Blossom", W.flower(0xf080c0, 0xf8d0e8), {hang = true, flammability = 100, ignite_odds = 60, random_tick = true})
local PARTICLE = "backport:spore_blossom"
local base = def.behaviour
-- SporeBlossomBlock.animateTick: one falling_spore_blossom at (x + random, y + 0.7, z + random), then 14 tries at (x + -10..10, y - 0..9, z + -10..10): where the
-- cell is not a solid block, a spore_blossom_air particle somewhere inside it. Java does this every client frame in range; here it runs on the block's random
-- ticks (the server), so there are fewer of them. Without lce:particle the tinted stock particle stands in.
function def.behaviour(ctx)
  base(ctx)
  local MP = require("lib.mod_particles")
  local modded = MP.register()
  if not modded and lce.register_particle then pcall(lce.register_particle, {key = PARTICLE, clone_of = "minecraft:mobspell", tint_rgb = 0x6fcf4f}) end
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not (st and st.key == "backport:spore_blossom") then return end
    if modded then
      MP.spawn(e.level, "backport:falling_spore_blossom", e.x + math.random(), e.y + 0.7, e.z + math.random(), 0, 0, 0, 0, 1)
      for _ = 1, 14 do
        local x, y, z = e.x + math.random(-10, 10), e.y - math.random(0, 9), e.z + math.random(-10, 10)
        local id = lce.get_block(e.level, x, y, z)
        if not id or id == 0 then   -- not a full block (1.95 has no collision-shape query: air stands for it)
          MP.spawn(e.level, "backport:spore_blossom_air", x + math.random(), y + math.random(), z + math.random(), 0, -0.8, 0, 0, 1)
        end
      end
    elseif lce.spawn_registered_particle then
      pcall(lce.spawn_registered_particle, e.level, PARTICLE, e.x + 0.5, e.y - 0.2, e.z + 0.5, 3, 1)
    end
  end)
end
require("lib.blockdef").loot_rules(def, {["backport:hanging_roots"] = {"shears_only"}})   -- Java hanging_roots loot: tool/can_shear
return def
