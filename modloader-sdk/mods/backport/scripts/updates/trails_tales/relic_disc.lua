-- Java 1.20 Relic (rare trail ruins archaeology pool).
-- See lib/record_discs.lua: the game's RecordItem, the song streamed from Java's own Ogg (private/sounds, from your game files).
local R = require("lib.record_discs")
return R.feature({id = "relic_disc", update = "trails_tales", java = "1.20", title = "Relic music disc", default = true}, {"relic"})
