-- Java 26.3 poplar sapling (hardness 0). It grows into a sample of Java's own poplar trees (red, orange or yellow leaves as the real
-- TreeFeature rolled them; baked into lib/tree_data.lua).
return require("lib.sapling").def{id = "poplar_sapling", update = "wilderness_bound", java = "26.3", title = "Poplar sapling", needs = {"poplar_wood"},
  wood = "poplar", name = "Poplar Sapling", rgb = 0xd9bb3c,
  tree = "poplar"}
