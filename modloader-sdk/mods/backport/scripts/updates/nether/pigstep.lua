-- Java 1.16 Pigstep (found in bastion chests; here only through Creative).
-- See lib/record_discs.lua: the game's RecordItem, the song streamed from Java's own Ogg (private/sounds, from your game files).
local R = require("lib.record_discs")
return R.feature({id = "pigstep", update = "nether", java = "1.16", title = "Pigstep music disc", default = true}, {"pigstep"})
