-- Java 1.20 bamboo (the item and the plant; hardness 1, burn odds 60 / 60, fuel 50 ticks): a thin stalk that stands on dirt, sand,
-- gravel and the like or on another bamboo, and grows upward by random ticks (light 9, 1 in 3) up to 16 high, as Java's
-- BambooStalkBlock without the leaf sizes and the age bit. Recipes: 9 bamboo -> block of bamboo, 2 bamboo (one above the other)
-- -> 1 stick. Not here: the bamboo jungle, the leaf tufts and Java's random offset of the stalk inside its block.
local D = require("lib.blockdef")
local W = require("art.wood")
local plants = require("lib.plants")
local K = "backport:bamboo"
local MAX = 16
local b = D.block(K, "Bamboo", {hardness = 1000, resistance = 1000, tool = "axe", material = 1, sound = 1, transparent = true,
                                flammability = 60, ignite_odds = 60, tab = "minecraft:decorations"})
b.boxes = {{6, 0, 6, 10, 16, 10}}
b.random_tick = true
local PLANTS = {[K] = {item = K, soil = "bamboo", stack = true}}
local def = {
  id = "bamboo_plant", update = "trails_tales", java = "1.20", title = "Bamboo", default = true, needs = {"bamboo_wood"},
  textures = {{key = K, atlas = "terrain", art = W.stalk(0x7ea030)}}, blocks = {b},
  fuels = {{item = K, burn_ticks = 50}},
  recipes = {
    {key = "backport:bamboo_block", result = "backport:bamboo_block", count = 1, width = 3, height = 3, cells = {K, K, K, K, K, K, K, K, K}},
    {key = "backport:stick_from_bamboo", result = "minecraft:stick", count = 1, width = 1, height = 2, cells = {K, K}},
  },
  PLANTS = PLANTS,
}
-- the stalk height under (and including) a stalk at y
function def.height(level, x, y, z)
  local n = 1
  while n < MAX + 1 do
    local st = lce.block_state(level, x, y - n, z)
    if not st or st.key ~= K then break end
    n = n + 1
  end
  return n
end
function def.behaviour(ctx)
  plants.behaviour(ctx, {plants = PLANTS})
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= K or math.random(3) ~= 1 then return end
    local above = lce.get_block(e.level, e.x, e.y + 1, e.z)
    if above ~= 0 or def.height(e.level, e.x, e.y, e.z) >= MAX then return end   -- only the top stalk grows
    local light = lce.world and lce.world.light_at and lce.world.light_at(e.x, e.y + 1, e.z)
    if light and light.combined and light.combined < 9 then return end
    lce.set_block(e.level, e.x, e.y + 1, e.z, K, 0)
  end)
end
return def
