-- Java 1.17: goat. Java's model (26.3 GoatModel.createBodyLayer, with the goatee and both horns), its walk and head
-- animation (QuadrupedModel.setupAnim: legs cos(walk * 0.6662) * 1.4 * speed, head follows the look) and, in private
-- builds, Java's goat.png (tools/import_java_art.py); own drawn art otherwise.
-- Stats are Goat.createAttributes: 10 health, speed 0.2, attack damage 2. A goat is a cow underneath: the cow's AI is the
-- goat's idle AI (panic at 2.0, breed 1.0, follow wheat 1.25, baby follows its parent 1.25, stroll 1.0, look at players
-- within 6) and its bucket gives milk, as the goat's does. The goat's food is wheat, as the cow's. "java:goat"
-- (modules/entities195) drops nothing (goat.json is an empty loot table). BREED_SAME_TYPE (11) makes the offspring of two
-- goats a goat (stock cows would be born otherwise).
-- Natural spawns: Java puts goats in jagged and frozen peaks and snowy slopes (weight 5, groups of 1-3); 1.95 has no peaks,
-- so they spawn on the extreme hills and the snowy mountains.
-- "java:goat" also gives the ram attack (modules/entities195/goat195.inc: 4..7 block start, 20 tick wind-up, charge at 3.0,
-- hit for 2 with Java's knockback, cooldown 600..6000 ticks) and 1-in-50 screaming goats (cooldown 100..300).
-- Not yet: the lowered head while charging, ram sounds, the long jump, horns (item, drop on logs / stone), goat sounds (the sheep's are used).
local art = require("art.items")
local KEY, HORN = "backport:goat", "backport:goat_horn"
local BREED_SAME_TYPE = 11   -- lce_ai_goal_kind
local INSTRUMENTS = {"ponder", "sing", "seek", "feel", "admire", "call", "yearn", "dream"}
local COOLDOWN = 140   -- Java: the use duration of every regular horn is 7 s
local def = {
  id = "goat", update = "caves_cliffs_1", java = "1.17", title = "Goat", default = true,
  textures = {{key = HORN, atlas = "items", art = art.goat_horn}},
  items = {{key = HORN, name = "Goat Horn", texture = HORN, max_stack = 1, creative_tab = "minecraft:tools"}},
  entities = {
    {key = KEY, name = "Goat", no_name_tag = true, base_mob = "minecraft:cow", behaviour = "java:goat", model = "goat",
     category = 0, spawn_egg = true,
     max_health_milli = 10000, move_speed_milli = 200,
     sound_ambient = "backport:goat_ambient#entity.sheep.ambient", sound_hurt = "backport:goat_hurt#entity.sheep.hurt",
     sound_death = "backport:goat_death#entity.sheep.death",
     goals = {{kind = BREED_SAME_TYPE, priority = 3, speed_milli = 1000}},
     -- java:goat does not roll these on death (Java's goat loot table is empty): the first entry is the horn the goat drops
     -- when its ram hits a log, stone, packed ice or an ore (Goat.dropHorn, once per horn)
     drops = {{item = HORN, min = 1, max = 1}},
     spawn_weight = 5, min_group = 1, max_group = 3,
     spawn_biomes = {"minecraft:extreme_hills", "minecraft:extreme_hills_plus_trees", "minecraft:ice_mountains"}},
  },
}
def.INSTRUMENTS, def.COOLDOWN = INSTRUMENTS, COOLDOWN

-- Java's goat horn (InstrumentItem): right click plays the horn's instrument (a 7 second cooldown for the holder) at the holder, audible far beyond a normal sound
-- (Instrument.range 256); the instrument is a property of the horn (a goat's horn has one from the start). Ours: the horn picks one of the eight at random the first time
-- it is used and keeps it (item NBT `instrument`, shown as the tooltip line), the sounds are own synthesised stand-ins (tools/gen_horn_sounds.py: two-note motifs), the
-- range is the mod sound's normal fade, and there is no tooting animation (1.95 has no use animation for it) and no screaming goat variants.
function def.behaviour(ctx)
  local horn_id
  local ready = {}   -- player name -> the tick the horn works again
  local tick = 0
  ctx.on("ServerTick", function() tick = tick + 1 end)
  ctx.on("ItemUse", function(e)
    if not ctx.live() then return end
    horn_id = horn_id or lce.resolve_item(HORN)
    if not horn_id or e.item_id ~= horn_id then return end
    local ps = lce.player.state(e.player)
    if not ps or (ready[ps.name] or 0) > tick then return end
    local target = {player = e.player, slot = ps.selected_slot}
    local ok, name = pcall(lce.nbt.value, target, "instrument")
    if not ok or type(name) ~= "string" then
      name = INSTRUMENTS[math.random(1, #INSTRUMENTS)]
      pcall(lce.nbt.merge, target, '{instrument:"' .. name .. '",display:{Lore:["' .. name:sub(1, 1):upper() .. name:sub(2) .. '"]}}')
    end
    ready[ps.name] = tick + COOLDOWN
    lce.play_sound(e.level, ps.x, ps.y, ps.z, "backport:goat_horn_" .. name)
  end)
end
return def
