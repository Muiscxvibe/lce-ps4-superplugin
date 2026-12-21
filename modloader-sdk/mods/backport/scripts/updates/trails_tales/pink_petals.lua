-- Java 1.20 pink petals (hardness 0, burn odds 60 / 100): a flower bed of 1 to 4 petals, 3 sixteenths high, no collision, on dirt-like
-- ground (lib/flowerbed.lua). Using the item on a bed adds a petal (up to 4); a bed of n petals drops n.
-- Java has one block with a petal count and a facing; Backport has one block per count (the item is the 1-petal block) and a fixed
-- arrangement of the petals. Bone meal, and the cherry grove they grow in, are not here.
local art = require("art.wood")
return require("lib.flowerbed").def{id = "pink_petals", update = "trails_tales", java = "1.20", title = "Pink petals", key = "backport:pink_petals",
  name = "Pink Petals", art = art.petals, height = 3, flammability = 100, ignite_odds = 60}
