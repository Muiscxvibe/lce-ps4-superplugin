-- Java 1.21.5 leaf litter (hardness 0, burn odds 60 / 100): a flower bed of 1 to 4 leaf piles, one sixteenth high (lib/flowerbed.lua).
local art = require("art.wood")
return require("lib.flowerbed").def{id = "leaf_litter", update = "spring_to_life", java = "1.21.5", title = "Leaf litter", key = "backport:leaf_litter",
  name = "Leaf Litter", art = function(n) return art.petals(n, 0xb06a2a, 0xe0a050) end, height = 1, flammability = 100, ignite_odds = 60}
