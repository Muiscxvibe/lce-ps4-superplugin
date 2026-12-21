-- Java 1.21.6: the dried ghast (DriedGhastBlock). A block with a hydration level 0..3 (four keys here; the item is the dry one) and a waterlogged flag.
-- Every HYDRATION_TICK_DELAY (5000) ticks: waterlogged and not yet fully hydrated -> hydration + 1; waterlogged and hydrated (level 3) -> the block goes and a
-- ghastling (a baby happy ghast) hatches; not waterlogged -> hydration - 1. 1.95 blocks cannot be waterlogged, so "waterlogged" is "a water block touches
-- it", and Java's scheduled tick is a random tick with chance 1 in 4 (about the same 5000 ticks on average).
-- Not here: Java's 3 x 3 x 3 box shape with a face (a full cube with a drawn face), the bubble / smoke particles and sounds, the waterlog state of its own.
local D = require("lib.blockdef")
local A = require("lib.art")
local c = A.c
local K = {"backport:dried_ghast", "backport:dried_ghast_1", "backport:dried_ghast_2", "backport:dried_ghast_3"}
local GHASTLING = "backport:happy_ghast"
local function face(level)   -- a pale grey-brown shell; the wetter, the lighter and the smoother, with a closed-eyed face
  local base = {c(0x8a8478), c(0x9c9a92), c(0xb4b6b4), c(0xd2d6da)}
  local pal = {a = base[level + 1], b = c(0x6a665c), d = c(0x4a4640), e = c(0x2c2a28)}
  local rows, state = {}, 0xd51ed + level
  for y = 1, 16 do
    local row = {}
    for x = 1, 16 do
      state = (state * 1103515245 + 12345) & 0x7fffffff
      local r = (state >> 8) % 100
      local ch = r < 70 - level * 12 and "a" or r < 92 and "b" or "d"
      if y == 7 and ((x >= 4 and x <= 6) or (x >= 11 and x <= 13)) then ch = "e" end   -- the shut eyes
      if y == 11 and x >= 7 and x <= 10 then ch = "e" end                                -- the mouth
      row[#row + 1] = ch
    end
    rows[#rows + 1] = table.concat(row)
  end
  return A.paint(rows, pal)
end
local function block(i)
  local b = D.block(K[i], "Dried Ghast", {hardness = 0, resistance = 0, tool = "pickaxe", tier = 0, material = 3, sound = 3, tab = "minecraft:decorations"})
  b.harvest_tool, b.harvest_tier = nil, 0
  b.random_tick = true
  if i > 1 then b.no_item = true; b.drop = K[1] end
  return b
end
local def = {
  id = "dried_ghast", update = "chase_the_skies", java = "1.21.6", title = "Dried ghast", default = true,
  needs = {"happy_ghast"},
  textures = {D.tex(K[1], face(0)), D.tex(K[2], face(1)), D.tex(K[3], face(2)), D.tex(K[4], face(3))},
  blocks = {block(1), block(2), block(3), block(4)},
}
local function wet(level, x, y, z)   -- "waterlogged": water on any side
  for _, d in ipairs({{0, 1, 0}, {0, -1, 0}, {1, 0, 0}, {-1, 0, 0}, {0, 0, 1}, {0, 0, -1}}) do
    local id = lce.get_block(level, x + d[1], y + d[2], z + d[3])
    if id == 8 or id == 9 then return true end
  end
  return false
end
function def.behaviour(ctx)
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local key = st and st.key
    local lvl
    for i, k in ipairs(K) do if k == key then lvl = i - 1 end end
    if not lvl or math.random(4) ~= 1 then return end
    if wet(e.level, e.x, e.y, e.z) then
      if lvl < 3 then
        lce.set_block(e.level, e.x, e.y, e.z, K[lvl + 2], 0)
      else   -- DriedGhastBlock.spawnGhastling
        lce.set_block(e.level, e.x, e.y, e.z, "minecraft:water", 0)
        local status, baby = lce.spawn_entity(e.level, GHASTLING, e.x, e.y, e.z)
        if status == 0 and baby then lce.entity.set_age(baby, -24000) end
      end
    elseif lvl > 0 then
      lce.set_block(e.level, e.x, e.y, e.z, K[lvl], 0)
    end
  end)
end
return def
