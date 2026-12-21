-- Java 1.21.4 open and closed eyeblossom (hardness 0, drop themselves, burn odds 60 / 100): cross plants that open at night and
-- close by day (a random tick swaps them to match the time: Java's EyeblossomBlock.tick). Not here: the creaking heart's
-- pale garden, the open one's effect on a nearby creaking and its suspicious-stew effect.
local CrossSet = require("lib.crossset")
local W = require("art.wood")
local OPEN, CLOSED = "backport:open_eyeblossom", "backport:closed_eyeblossom"
local def = CrossSet.new{id = "eyeblossoms", update = "garden_awakens", java = "1.21.4", title = "Eyeblossoms", needs = {}}
def.add(OPEN, "Open Eyeblossom", W.flower(0xe0602a, 0x70c0ff), {flammability = 100, ignite_odds = 60})
def.add(CLOSED, "Closed Eyeblossom", W.flower(0x8a8a9a, 0x606070), {flammability = 100, ignite_odds = 60})
for _, b in ipairs(def.blocks) do b.random_tick = true end
local base = def.behaviour
function def.is_night(t) t = t % 24000; return t >= 13000 and t < 23000 end
function def.behaviour(ctx)
  base(ctx)
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or (st.key ~= OPEN and st.key ~= CLOSED) then return end
    local w = lce.world and lce.world.state and lce.world.state()
    local t = w and (w.time_of_day or w.day_time)
    if not t then return end
    local want = def.is_night(t) and OPEN or CLOSED
    if want ~= st.key then lce.set_block(e.level, e.x, e.y, e.z, want, 0) end
  end)
end
return def
