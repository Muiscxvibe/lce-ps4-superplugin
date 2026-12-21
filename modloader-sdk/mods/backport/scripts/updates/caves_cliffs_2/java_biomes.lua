-- Java 26.3 biome placement (1.18 multi-noise). In a NEW tall world made with Backport's Java terrain (World Depth at least 16 rows below 0), the
-- plugin places biomes exactly as Java's MultiNoiseBiomeSource + BiomeManager do (worldgen195 jbiome: the game's own parameter tree, bit-exact
-- against the jar) instead of the 1.95 biome layers; the world's height marker records it, so older worlds never change.
-- 1.95 has no id for eight of Java's surface biomes: they are registered here with weight 0 (never picked by the 1.95 layers, only by the Java
-- placement), with Java's temperature, downfall and colours (data/minecraft/worldgen/biome/*.json) and the main material of Java's
-- material rules (worldgen/material_rule/overworld/biome_surface): snow block on groves, slopes and peaks, stone on stony peaks, mud in mangrove
-- swamps. Cherry grove and pale garden come from their own features. A switched-off biome is placed as the closest stock biome (logged).
-- Not yet Java: the material-rule noises (powder snow, packed ice, calcite patches, steep stone), the biomes' own features and mobs.
local EXACT = lce and lce.BIOME_CLIMATE_EXACT
local function biome(key, name, t_milli, t_bits, d_milli, d_bits, top, filler, water, sky, extra)
  local b = {key = key, name = name, weight = 0, temperature_milli = t_milli, rainfall_milli = d_milli,
             top_block = top, filler_block = filler, water_rgb = water, sky_rgb = sky}
  if EXACT then
    b.climate_flags = EXACT
    b.temperature_f32_bits = t_bits
    b.downfall_f32_bits = d_bits
    b.has_precipitation = true
  end
  for k, v in pairs(extra or {}) do b[k] = v end
  return b
end
return {
  id = "java_biomes", update = "caves_cliffs_2", java = "1.18", title = "Java biomes (new worlds)",
  default = true,   -- on with the main switch
  biomes = {
    biome("backport:meadow", "Meadow", 500, 0x3f000000, 800, 0x3f4ccccd, "minecraft:grass", "minecraft:dirt", 0x0e4ecf, 0x7ba4ff),
    biome("backport:grove", "Grove", 0, 0xbe4ccccd, 800, 0x3f4ccccd, "minecraft:snow", "minecraft:dirt", 0x3f76e4, 0x81a0ff),
    biome("backport:snowy_slopes", "Snowy Slopes", 0, 0xbe99999a, 900, 0x3f666666, "minecraft:snow", "minecraft:snow", 0x3f76e4, 0x829fff),
    biome("backport:jagged_peaks", "Jagged Peaks", 0, 0xbf333333, 900, 0x3f666666, "minecraft:snow", "minecraft:stone", 0x3f76e4, 0x859dff),
    biome("backport:frozen_peaks", "Frozen Peaks", 0, 0xbf333333, 900, 0x3f666666, "minecraft:snow", "minecraft:snow", 0x3f76e4, 0x859dff),
    biome("backport:stony_peaks", "Stony Peaks", 1000, 0x3f800000, 300, 0x3e99999a, "minecraft:stone", "minecraft:stone", 0x3f76e4, 0x76a8ff),
    biome("backport:mangrove_swamp", "Mangrove Swamp", 800, 0x3f4ccccd, 900, 0x3f666666, "backport:mud", "minecraft:dirt", 0x3a7a6a, 0x78a7ff,
          {foliage_rgb = 0x8db127}),
    biome("backport:dappled_forest", "Dappled Forest", 600, 0x3f19999a, 600, 0x3f19999a, "minecraft:grass", "minecraft:dirt", 0x375154, 0x7ca3ff,
          {grass_rgb = 0xdf6827, foliage_rgb = 0xe68e30}),
  },
}
