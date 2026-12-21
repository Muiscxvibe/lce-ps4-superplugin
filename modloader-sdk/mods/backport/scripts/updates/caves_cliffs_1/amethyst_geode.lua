-- Java 1.17 amethyst geodes, Java-exact (API 1.36 LCE_FEATURE_GEODE, worldgen195): Java's GeodeFeature with the amethyst_geode parameters
-- (3..4 random distribution points, shells of budding / amethyst, calcite and smooth basalt around an air hollow shaped by NormalNoise, a crack
-- 95% of the time, buds and a cluster on the inner wall), one chunk in 24, centre Y -58..30 (above_bottom 6 .. 30: Y 6..30 in a normal world).
-- The geode is replayed by the chunks around its origin chunk like the mod ores, so it crosses chunk edges and is the same in any generation order.
-- Differences from Java: see PARITY.md (point validity read from the origin chunk, no waterlogged buds, placement stream).
local def = {
  id = "amethyst_geode", update = "caves_cliffs_1", java = "1.17", title = "Amethyst geodes", default = true,
  needs = {"amethyst", "calcite", "amethyst_budding"},
  worldgen = {{key = "backport:amethyst_geode", kind = 7, dimension = 0, per_chunk = 1, min_y = 6, max_y = 30, min_anchor = "above_bottom", rarity = 24,
               geode_blocks = {"minecraft:air", "backport:amethyst_block", "backport:budding_amethyst", "backport:calcite", "backport:smooth_basalt",
                               "backport:small_amethyst_bud", "backport:medium_amethyst_bud", "backport:large_amethyst_bud", "backport:amethyst_cluster"}}},
}
return def
