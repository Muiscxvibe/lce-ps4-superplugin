-- The Backport's own particle types (lce:particle, modules/particles195): Java's pictures with Java's lifetime, motion, size and colour rules.
-- M.register() runs once on every side (same order, so the ids match); M.spawn(...) shows a type to every client through the particle packet and returns
-- false when the engine has no lce:particle (callers then use the stock particle they used before).
local M = {}
local SPECS = {
  {key = "backport:electric_spark", texture = "backport:particle_glow", preset = "electric_spark"},
  {key = "backport:falling_spore_blossom", texture = "backport:particle_drip_fall", preset = "falling_spore_blossom"},
  {key = "backport:spore_blossom_air", texture = "backport:particle_drip_fall", preset = "spore_blossom_air"},
}
for level = 0, 15 do
  SPECS[#SPECS + 1] = {key = "backport:light_marker_" .. level, texture = "backport:light_" .. level, preset = "block_marker"}
end
-- API 1.69 (appended: earlier ids stay): pictures "backport:particle_dust_0" .. "_7" (updates/caves_cliffs_1/particle_sprites.lua)
SPECS[#SPECS + 1] = {key = "backport:dust_plume", texture = "backport:particle_dust", preset = "dust_plume"}
local registered, ok = false, false

function M.register()
  if registered then return ok end
  registered = true
  if not lce.register_particle_type then return false end
  ok = true
  for _, s in ipairs(SPECS) do
    local id = lce.register_particle_type(s)
    if not id then ok = false end
  end
  return ok
end

-- (level, key, x, y, z, dx, dy, dz, count, speed): count 0 = one particle with the velocity (dx, dy, dz) * speed
function M.spawn(level, key, x, y, z, dx, dy, dz, count, speed)
  if not (registered and ok and lce.spawn_particle) then return false end
  return lce.spawn_particle(level, key, x, y, z, dx or 0, dy or 0, dz or 0, count or 0, speed or 1) == 0
end

function M.marker_key(level_of_light) return "backport:light_marker_" .. level_of_light end
return M
