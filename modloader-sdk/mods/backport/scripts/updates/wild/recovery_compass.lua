-- Java 1.19 recovery compass: eight echo shards around a compass; its needle points to where the holder last died (in the same dimension; elsewhere, or with no death
-- yet, it spins). Java's needle angle (CompassItemPropertyFunction / the 32 sprites): angle = 0.5 - (yaw / 360 - 0.25 - atan2(dz, dx) / 2pi) mod 1, the sprite is
-- the angle in 32nds, 0 = needle ahead. 1.95 draws an item from one picture, so the 32 needle positions are 32 hidden items (`backport:recovery_compass_f01` ... f31
-- and the visible `backport:recovery_compass` = f00, all named Recovery Compass) and every 4 ticks each compass in a player's inventory is replaced by the item of
-- its needle. The last death (position and dimension) is stored per player (lce.store.player_set "backport_death"), so it is saved with the world.
-- Echo shards are an item here (Java finds them in ancient city chests, which 1.95 has no structure for): Creative menu only. Not done: Java's smoothing of the needle
-- (it jumps between sprites), the needle in item frames and on the ground (a dropped compass keeps the frame it had), dropped compasses.
local A = require("lib.art")
local c = A.c
local KEY, SHARD = "backport:recovery_compass", "backport:echo_shard"
local FRAMES = 32
local function frame_key(k) return k == 0 and KEY or string.format("%s_f%02d", KEY, k) end

local PAL = {o = c(0x16282c), r = c(0x3e6e74), m = c(0x1f4a52), n = c(0xcfe9ef), t = c(0x7fb3bd)}
-- the dial with its needle at k / 32 turns clockwise from up
local function rows_for(k)
  local ang = k / FRAMES * 2 * math.pi
  local dx, dy = math.sin(ang), -math.cos(ang)
  local grid = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      local px, py = x - 7.5, y - 7.5
      local d = math.sqrt(px * px + py * py)
      row[#row + 1] = d <= 6.1 and "m" or d <= 7.3 and "r" or d <= 7.9 and "o" or "."
    end
    grid[y + 1] = row
  end
  local function plot(t, sym)
    local x, y = math.floor(7.5 + dx * t + 0.5), math.floor(7.5 + dy * t + 0.5)
    if x >= 0 and x <= 15 and y >= 0 and y <= 15 and grid[y + 1][x + 1] ~= "." then grid[y + 1][x + 1] = sym end
  end
  for t10 = -22, 55, 3 do plot(t10 / 10, t10 < 0 and "t" or "n") end
  local rows = {}
  for y = 1, 16 do rows[y] = table.concat(grid[y]) end
  return rows
end

local textures, items = {}, {}
for k = 0, FRAMES - 1 do
  textures[#textures + 1] = {key = frame_key(k), atlas = "items", art = A.paint(rows_for(k), PAL)}
  items[#items + 1] = {key = frame_key(k), name = "Recovery Compass", texture = frame_key(k), max_stack = 1, creative_tab = k == 0 and "minecraft:tools" or nil}
end
local SHARD_ROWS = {
  "................", "................", ".......oo.......", "......ohho......", ".....ohllmo.....", "....ohllmmdo....", "...ohlmmmddo....", "...ohmmmdddo....",
  "....omddddo.....", ".....odddo......", "......ooo.......", "................", "................", "................", "................", "................",
}
textures[#textures + 1] = {key = SHARD, atlas = "items", art = A.paint(SHARD_ROWS, {o = c(0x0e2530), d = c(0x1f5560), m = c(0x2f8091), l = c(0x58b3c4), h = c(0xb2e8f0)})}
items[#items + 1] = {key = SHARD, name = "Echo Shard", texture = SHARD, max_stack = 64, creative_tab = "minecraft:materials"}

local def = {
  id = "recovery_compass", update = "wild", java = "1.19", title = "Recovery Compass", default = true,
  textures = textures, items = items,
  recipes = {{key = KEY, result = KEY, count = 1, width = 3, height = 3, cells = {SHARD, SHARD, SHARD, SHARD, "minecraft:compass", SHARD, SHARD, SHARD, SHARD}}},
  FRAMES = FRAMES, TICKS = 4,
}
def.frame_key = frame_key

-- Java's needle: the sprite (0..31, 0 = ahead) of a holder at (px, pz) facing yaw (degrees, 0 = south) for a target at (tx, tz)
function def.frame_for(px, pz, yaw, tx, tz)
  local d = (yaw / 360) % 1.0
  local e = math.atan(tz - pz, tx - px) / (2 * math.pi)
  local a = (0.5 - (d - 0.25 - e)) % 1.0
  return math.floor(a * FRAMES + 0.5) % FRAMES
end

function def.behaviour(ctx)
  local ids, byid = {}, {}   -- frame -> item id, item id -> frame
  local function resolve()
    if #ids == FRAMES then return true end
    ids, byid = {}, {}
    for k = 0, FRAMES - 1 do
      local id = lce.resolve_item(frame_key(k))
      if not id or id <= 0 then ids, byid = {}, {}; return false end
      ids[k + 1] = id; byid[id] = k
    end
    return true
  end
  ctx.on("PlayerDeath", function(e)
    if not e.name or not e.x then return end
    lce.store.player_set(e, "backport_death", {x = e.x, y = e.y, z = e.z, dim = e.dimension})   -- kept while the master switch is off: the compass works again when it is on
  end)
  local spin = {}   -- player name -> the needle of a compass with nothing to point at
  local tick = 0
  ctx.on("ServerTick", function()
    tick = tick + 1
    if tick % def.TICKS ~= 0 or not ctx.live() or not resolve() then return end
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.name then
        local frame
        local death = lce.store.player_get({name = ps.name, player = p}, "backport_death")
        if type(death) == "table" and death.dim == ps.dimension then
          frame = def.frame_for(ps.x, ps.z, ps.yaw or 0, death.x, death.z)
        else
          spin[ps.name] = ((spin[ps.name] or math.random(0, FRAMES - 1)) + math.random(-1, 2)) % FRAMES   -- Java's wobble: it hunts around
          frame = spin[ps.name]
        end
        for slot = 0, 40 do
          local st = lce.player.get_slot(p, slot)
          local have = st and byid[st.item_id]
          if have ~= nil and have ~= frame then lce.player.set_slot(p, slot, ids[frame + 1], st.count, st.aux) end
        end
      end
    end
  end)
end
return def
