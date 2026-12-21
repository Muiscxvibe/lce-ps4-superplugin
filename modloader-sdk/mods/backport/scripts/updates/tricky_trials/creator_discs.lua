-- Java 1.21 Creator, Creator (Music Box) and Precipice (Creator in ominous vaults, Precipice in normal vaults, Music Box still Creative only).
-- See lib/record_discs.lua: the game's RecordItem, the song streamed from Java's own Ogg (private/sounds, from your game files).
local R = require("lib.record_discs")
return R.feature({id = "creator_discs", update = "tricky_trials", java = "1.21", title = "Creator, Precipice discs", default = true}, {"creator", "creator_music_box", "precipice"})
