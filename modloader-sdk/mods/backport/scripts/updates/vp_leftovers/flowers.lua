-- Java 1.14 flowers: cornflower, lily of the valley and wither rose (hardness 0, drop themselves, burn odds 60 / 100), drawn as
-- crossed planes, placed on dirt, grass, podzol, farmland, moss and the like (lib/plants.lua). Standing in a wither rose
-- gives Wither I for 2 seconds to living things (Java WitherRoseBlock.entityInside; peaceful and invulnerable skipped by
-- the game). No flowers are generated, no dyes (1.95's blue dye is lapis) and no suspicious stew.
local D = require("lib.blockdef")
local art = require("art.wood")
local plants = require("lib.plants")
local KINDS = {
  {"cornflower", "Cornflower", 0x4a6fe0, 0xdfe6ff},
  {"lily_of_the_valley", "Lily of the Valley", 0xf4f4f0, 0xf0f0c0},
  {"wither_rose", "Wither Rose", 0x1a1718, 0x3a3436},
}
local def = {id = "flowers", update = "vp_leftovers", java = "1.14", title = "Flowers", default = true, textures = {}, blocks = {}}
local PLANTS = {}
for _, k in ipairs(KINDS) do
  local key = "backport:" .. k[1]
  def.textures[#def.textures + 1] = D.tex(key, art.flower(k[3], k[4]))
  def.blocks[#def.blocks + 1] = D.plant(key, k[2], key, {flammability = 100, ignite_odds = 60})
  PLANTS[key] = {item = key}
end
def.PLANTS = PLANTS
function def.behaviour(ctx)
  plants.behaviour(ctx, {plants = PLANTS})
  ctx.on("BlockEntityInside", function(e)
    if not ctx.live() or not e.entity then return end
    local st = D.contact_state(e)
    if st and st.key == "backport:wither_rose" then
      lce.add_effect(e.entity, {effect = "minecraft:wither", duration_ticks = 40, amplifier = 0})
    end
  end)
end
return def
