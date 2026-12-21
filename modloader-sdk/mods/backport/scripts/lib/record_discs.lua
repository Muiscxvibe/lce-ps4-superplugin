-- Java music discs (jukebox_song of the 26.3 jar): one item per disc with Java's name text, its picture and its streamed Ogg sound. The item is the game's
-- own RecordItem (API 1.44 record_sound / record_name / record_analog), so the stock jukebox plays it: a use on a jukebox starts the song, the "now
-- playing" line shows the name, a second use ejects it. The audio is Mojang's own file, never in the repository: private/sounds/record_<name>.ogg
-- (tools/import_java_sounds.py, from your own game files) feeds the optional sound "backport:record_<name>"; without it the disc is silent but still exists.
-- Not done: the comparator output of a mod disc (Java: comparator_output 8..15; the stock jukebox derives it from the item id), a creeper killed by a skeleton
-- dropping them (the stock tag has the twelve old discs), remaining structure loot (bastions, trial chamber pots, ancient cities).
-- Normal and ominous vaults can eject Precipice and Creator. Relic is a rare find in buried trail ruins.
local items = require("art.items")
local M = {}
-- name, Java display text (jukebox_song.minecraft.<name>), comparator_output, length in seconds
M.DISCS = {
  pigstep = {"Lena Raine - Pigstep", 13, 149}, otherside = {"Lena Raine - otherside", 14, 195}, ["5"] = {"Samuel \xc3\x85berg - 5", 15, 178},
  relic = {"Aaron Cherof - Relic", 14, 218}, creator = {"Lena Raine - Creator", 12, 176}, creator_music_box = {"Lena Raine - Creator (Music Box)", 11, 73},
  precipice = {"Aaron Cherof - Precipice", 13, 299}, tears = {"Amos Roddy - Tears", 10, 175}, lava_chicken = {"Hyper Potions - Lava Chicken", 9, 134},
  bounce = {"fingerspit - Bounce", 8, 234},
}
-- def: the feature table of one update; names: the discs it adds, in order
function M.feature(def, names)
  def.textures, def.items = def.textures or {}, def.items or {}
  for _, n in ipairs(names) do
    local d = M.DISCS[n]
    local key = "backport:music_disc_" .. n
    def.textures[#def.textures + 1] = {key = key, atlas = "items", art = items["music_disc_" .. n] or items.music_disc_pigstep}
    def.items[#def.items + 1] = {key = key, name = "Music Disc", texture = key, creative_tab = "minecraft:misc", max_stack = 1,
                                 record_sound = "backport:record_" .. n, record_name = d[1], record_analog = d[2]}
  end
  return def
end
return M
