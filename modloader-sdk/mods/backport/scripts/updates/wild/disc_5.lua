-- Java 1.19 music disc 5 (Java crafts it from nine disc fragments found in ancient cities, which 1.95 does not have: Creative only).
-- See lib/record_discs.lua: the game's RecordItem, the song streamed from Java's own Ogg (private/sounds, from your game files).
local R = require("lib.record_discs")
return R.feature({id = "disc_5", update = "wild", java = "1.19", title = "Music disc 5", default = true}, {"5"})
