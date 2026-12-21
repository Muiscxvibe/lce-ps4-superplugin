-- Java 1.18 otherside.
-- See lib/record_discs.lua: the game's RecordItem, the song streamed from Java's own Ogg (private/sounds, from your game files).
local R = require("lib.record_discs")
return R.feature({id = "otherside", update = "caves_cliffs_2", java = "1.18", title = "Otherside music disc", default = true}, {"otherside"})
