-- Java 1.21.4 pale hanging moss (hardness 0, drops itself, burn odds 5 / 100): hangs from the block above (lib/plants.lua). Java
-- grows it in strands with a tip block and the creaking heart's pale garden spreads it; here it is a single block.
local CrossSet = require("lib.crossset")
local W = require("art.wood")
local def = CrossSet.new{id = "pale_hanging_moss", update = "garden_awakens", java = "1.21.4", title = "Pale hanging moss", needs = {}}
def.add("backport:pale_hanging_moss", "Pale Hanging Moss", W.hanging(0x9aa890, 2, 14), {hang = true, flammability = 100, ignite_odds = 5})
require("lib.blockdef").loot_rules(def, {["backport:pale_hanging_moss"] = {"shears_or_silk"}})   -- Java loot: shears or Silk Touch
return def
