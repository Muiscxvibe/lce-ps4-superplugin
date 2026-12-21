-- Java 26.2 Bounce.
-- See lib/record_discs.lua: the game's RecordItem, the song streamed from Java's own Ogg (private/sounds, from your game files).
local R = require("lib.record_discs")
return R.feature({id = "bounce_disc", update = "chaos_cubed", java = "26.2", title = "Bounce music disc", default = true}, {"bounce"})
