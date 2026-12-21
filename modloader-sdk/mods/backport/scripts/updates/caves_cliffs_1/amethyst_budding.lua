-- Java 1.17: budding amethyst (BuddingAmethystBlock). Strength 1.5, any pickaxe, amethyst sound, drops nothing (it is the
-- block of geodes; mined with Silk Touch it drops itself). Each random tick (Java: 1 in 5 gets past the first roll) it picks
-- one of the six directions: if that neighbour is air a small bud grows there facing that direction; if it is a bud facing that
-- direction it becomes the next size (small -> medium -> large -> cluster).
-- Not Java: it has an item (Java has one too but hides it from the Creative menu), water neighbours are not used (no
-- waterlogging), and it is not generated (geodes are not yet).
local art = require("lib.art")
local D = require("lib.blockdef")
local K = "backport:budding_amethyst"
local STAGE = {"backport:small_amethyst_bud", "backport:medium_amethyst_bud", "backport:large_amethyst_bud", "backport:amethyst_cluster"}
local NEXT = {}
for i = 1, 3 do NEXT[STAGE[i]] = STAGE[i + 1] end
local PAL = {d = art.c(0x4c3378), m = art.c(0x6a47a0), l = art.c(0x7c58b8), h = art.c(0xb99ae6), x = art.c(0x2b1d46)}
local rows = {}
for y = 0, 15 do
  local row = {}
  for x = 0, 15 do
    local k = (x * 5 + y * 3) % 7
    row[#row + 1] = ((x == 0 or y == 0 or x == 15 or y == 15) and "x") or (((x + y) % 5 == 0) and "h") or (k < 2 and "d") or (k < 5 and "m") or "l"
  end
  rows[#rows + 1] = table.concat(row)
end

local def = {
  id = "amethyst_budding", update = "caves_cliffs_1", java = "1.17", title = "Budding amethyst", default = true,
  needs = {"amethyst_clusters"},
  textures = {D.tex(K, art.paint(rows, PAL))},
  blocks = {},
}
local b = D.block(K, "Budding Amethyst", {hardness = 1500, resistance = 1500, tool = "pickaxe", tier = 1, material = 0, sound = 5})
b.random_tick, b.no_drop = true, true
def.blocks[1] = b
def.STAGE, def.NEXT = STAGE, NEXT

-- D U N S W E (data of the facing-6 buds) -> the step to the neighbour
local STEP = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
-- BuddingAmethystBlock.randomTick given the rolls: first roll 0..4 (only 0 grows), direction 0..5, what is in that cell
-- (nil = air, else a block key) and its data. Returns (key, data) to place, or nil.
function def.grow(roll, dir, cell_key, cell_data)
  if roll ~= 0 then return nil end
  if cell_key == nil then return STAGE[1], dir end
  local nxt = NEXT[cell_key]
  if nxt and (cell_data & 7) == dir then return nxt, dir end
  return nil
end
function def.step(dir) return STEP[dir + 1] end

function def.behaviour(ctx)
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= K then return end
    local dir = math.random(0, 5)
    local s = STEP[dir + 1]
    local x, y, z = e.x + s[1], e.y + s[2], e.z + s[3]
    if y < 0 or y > 255 then return end
    local cell = lce.block_state(e.level, x, y, z)
    local id = lce.get_block(e.level, x, y, z)
    local key, data
    if cell then key, data = def.grow(math.random(0, 4), dir, cell.key, cell.data)
    elseif id == 0 then key, data = def.grow(math.random(0, 4), dir, nil, 0) end
    if key then lce.set_block(e.level, x, y, z, key, data) end
  end)
end

return def
