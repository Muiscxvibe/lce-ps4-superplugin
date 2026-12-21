-- Java 1.21.4 pale oak sapling (hardness 0). As in Java only four saplings in a 2x2 grow, into a sample of Java's own pale oak
-- tree (baked from the real TreeFeature: lib/tree_data.lua); a lone sapling does nothing.
return require("lib.sapling").def{id = "pale_oak_sapling", update = "garden_awakens", java = "1.21.4", title = "Pale oak sapling", needs = {"pale_oak_wood"},
  wood = "pale_oak", name = "Pale Oak Sapling", rgb = 0xa3b59a,
  tree = "pale_oak", mega = true}
