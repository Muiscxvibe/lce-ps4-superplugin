-- Java 1.19 mangrove propagule (hardness 0, drops itself): planted on dirt, grass, podzol, mud, clay and the like, it grows like a
-- sapling (two random-tick stages, light 9, 1 in 7) into a sample of Java's own mangrove trees (roots, vines; baked into
-- lib/tree_data.lua). Java also grows propagules hanging from
-- mangrove leaves (age 0-4, and only a fully grown one drops itself); there are no natural mangrove trees here, so only the
-- planted propagule exists.
return require("lib.sapling").def{id = "mangrove_propagule", update = "wild", java = "1.19", title = "Mangrove propagule", needs = {"mangrove_wood"},
  wood = "mangrove", suffix = "propagule", name = "Mangrove Propagule", rgb = 0x5f9a3c, soil = "dirt_clay",
  tree = "mangrove", waterloggable = true}
