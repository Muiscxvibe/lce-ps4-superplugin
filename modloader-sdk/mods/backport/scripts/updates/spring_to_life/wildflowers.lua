-- Java 1.21.5 wildflowers (hardness 0, burn odds 60 / 100): a flower bed of 1 to 4 clusters, 3 sixteenths high, like pink petals
-- (lib/flowerbed.lua).
local art = require("art.wood")
return require("lib.flowerbed").def{id = "wildflowers", update = "spring_to_life", java = "1.21.5", title = "Wildflowers", key = "backport:wildflowers",
  name = "Wildflowers", art = function(n) return art.petals(n, 0xf0d040, 0xe8e8f0) end, height = 3, flammability = 100, ignite_odds = 60}
