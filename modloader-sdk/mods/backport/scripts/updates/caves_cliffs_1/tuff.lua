-- Java 1.18+ ore_tuff: two size-64 veins, uniformly from the world floor to Y 0 inclusive.
-- A legacy world with no deep layer has only Y 0 for vein centres.
local shared = require("shared.blocks")
return {
  id = "tuff", update = "caves_cliffs_1", java = "1.17", title = "Tuff", default = true,
  uses = {"tuff_palette"},
  worldgen = {
    {key = "backport:tuff_blobs", kind = 1, dimension = 0, block = "backport:tuff", size = 64, per_chunk = 2, min_y = 0, min_anchor = "above_bottom", max_y = 0},
  },
  data = shared.tuff_data("tuff"),
}
