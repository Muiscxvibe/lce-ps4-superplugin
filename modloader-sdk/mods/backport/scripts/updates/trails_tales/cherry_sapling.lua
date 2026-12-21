-- Java 1.20 cherry sapling (hardness 0). It grows into a sample of Java's own cherry tree (branching trunk, wide canopy; baked from
-- the real TreeFeature into lib/tree_data.lua). Falls from cherry leaves (5, 6.25, 8.33, 10 percent by Fortune).
return require("lib.sapling").def{id = "cherry_sapling", update = "trails_tales", java = "1.20", title = "Cherry sapling", needs = {"cherry_wood"},
  wood = "cherry", name = "Cherry Sapling", rgb = 0xf0a8c8,
  tree = "cherry"}
