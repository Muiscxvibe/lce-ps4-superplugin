-- The pictures of the mod's own particles (lib/mod_particles.lua; modules/particles195): Java's particle/glow (electric_spark) and particle/drip_fall
-- (falling_spore_blossom / spore_blossom_air). The terrain atlas only holds a picture a block face uses, so this never-placed, item-less block names them on
-- two of its faces (the light block's `backport:light_N` pictures, the block_marker particles' sprites, are already used by the light blocks).
-- Own drawn here (a soft glow, a drop); private builds use Java's pictures (tools/import_java_art.py).
local D = require("lib.blockdef")
local art = require("lib.art")
local A = art.c
local def = {id = "particle_sprites", update = "caves_cliffs_1", java = "1.17", title = "Particle pictures", default = true, textures = {}, blocks = {}}
local function disc(inner, outer)
  local rows = {}
  for y = 0, 15 do
    local r = {}
    for x = 0, 15 do
      local d = math.sqrt((x - 7.5) ^ 2 + (y - 7.5) ^ 2)
      r[#r + 1] = d < inner and "w" or d < outer and "g" or "."
    end
    rows[#rows + 1] = table.concat(r)
  end
  return rows
end
def.textures[1] = D.tex("backport:particle_glow", art.paint(disc(2.5, 5.5), {w = A(0xffffff), g = A(0xc8c8c8)}))
def.textures[2] = D.tex("backport:particle_drip_fall", art.paint(disc(2.0, 3.5), {w = A(0xffffff), g = A(0xd0d0d0)}))
local b = D.block("backport:particle_sprites", "Particle pictures", {hardness = 1000000, resistance = 10000000, tool = false, sound = 5,
                                                                   texture = {up = "backport:particle_glow", down = "backport:particle_drip_fall", side = "backport:particle_glow"}})
b.no_item, b.no_drop, b.no_collision, b.invisible, b.unbreakable, b.harvest_tier = true, true, true, true, true, 0
b.drop = "minecraft:cobblestone"   -- an item-less block may not drop itself (never reached: nobody can place it)
def.blocks[1] = b
-- the dust plume's eight frames (Java particle/generic_7 .. generic_0): a second never-placed block names them, one picture per data value
local DUST = "backport:dust_plume_sprites"
local db = D.block(DUST, "Particle pictures", {hardness = 1000000, resistance = 10000000, tool = false, sound = 5, texture = "backport:particle_dust_0"})
db.no_item, db.no_drop, db.no_collision, db.unbreakable, db.harvest_tier = true, true, true, true, 0   -- (not `invisible`: the engine refuses variants on an invisible block; nothing can place it)
db.drop = "minecraft:cobblestone"
db.variants = {}
for i = 0, 7 do
  def.textures[#def.textures + 1] = D.tex("backport:particle_dust_" .. i, art.paint(disc(1.5 + i * 0.4, 3.0 + i * 0.5), {w = A(0xffffff), g = A(0xc8c8c8)}))
  db.variants[i + 1] = i == 0 and {} or {name = "Particle pictures", texture = "backport:particle_dust_" .. i}
end
def.blocks[2] = db
return def
