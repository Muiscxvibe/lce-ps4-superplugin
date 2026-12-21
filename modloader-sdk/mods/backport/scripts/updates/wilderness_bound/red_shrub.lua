-- Java 26.3 red shrub (hardness 0, drops itself, burn odds 60 / 100): a cross plant on dirt-like ground. (The shelf mushroom, which
-- bounces, is a wall block with its own behaviour and is not here.)
local CrossSet = require("lib.crossset")
local W = require("art.wood")
local def = CrossSet.new{id = "red_shrub", update = "wilderness_bound", java = "26.3", title = "Red shrub", needs = {}}
def.add("backport:red_shrub", "Red Shrub", W.sapling(0xb83a2a), {flammability = 100, ignite_odds = 60})
return def
