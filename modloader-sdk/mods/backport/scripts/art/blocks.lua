-- Original 16x16 block art for Backport (no Mojang asset). Stone-like faces come from a fixed-seed noise so the
-- art is the same on every boot; metal faces are drawn templates. Shades: d dark, m mid, l light, h highlight,
-- x/y accents.
local A = require("lib.art")
local c = A.c

local B = {}

-- Deterministic noise rows: weights {symbol = n, ...} picked by a 31-bit LCG.
local function noise(seed, weights, order)
  local total = 0
  for _, s in ipairs(order) do total = total + weights[s] end
  local state, rows = seed, {}
  for _ = 1, 16 do
    local row = {}
    for _ = 1, 16 do
      state = (state * 1103515245 + 12345) & 0x7fffffff
      local r = (state >> 8) % total
      for _, s in ipairs(order) do
        r = r - weights[s]
        if r < 0 then row[#row + 1] = s; break end
      end
    end
    rows[#rows + 1] = table.concat(row)
  end
  return rows
end

-- Overlay: replace cells of `rows` where `mask` has a symbol other than '.'.
local function overlay(rows, mask)
  local out = {}
  for y = 1, 16 do
    local a, m, row = rows[y], mask[y], {}
    for x = 1, 16 do
      local s = m:sub(x, x)
      row[x] = s ~= "." and s or a:sub(x, x)
    end
    out[y] = table.concat(row)
  end
  return out
end

-- Rows from a function f(x, y) -> symbol (0-based coordinates).
local function grid(f)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do row[#row + 1] = f(x, y) end
    rows[#rows + 1] = table.concat(row)
  end
  return rows
end

-- Two-by-two tiling of an 8x8 tile.
local function tile2(t)
  local rows = {}
  for i = 1, 16 do local r = t[(i - 1) % 8 + 1]; rows[i] = r .. r end
  return rows
end

---------------------------------------------------------------- copper (four oxidation stages)
B.COPPER_STAGES = {
  {name = "", d = 0x8f4a2a, m = 0xc06b3f, l = 0xd9845a, h = 0xeda57d},
  {name = "Exposed ", d = 0x8a6551, m = 0xa7826a, l = 0xbd9a80, h = 0xd3b49b},
  {name = "Weathered ", d = 0x4d7d5f, m = 0x669c7b, l = 0x80b391, h = 0x9cc8a9},
  {name = "Oxidized ", d = 0x347d6c, m = 0x479c87, l = 0x5fb39d, h = 0x85cbb8},
}
local function stage_pal(s) return {d = c(s.d), m = c(s.m), l = c(s.l), h = c(s.h)} end

B.copper_block_rows = {
  "hhhhhhhhhhhhhhhm",
  "hlllllllllllllmd",
  "hllmlllllllmllmd",
  "hlllllllllllllmd",
  "hllllllmllllllmd",
  "hlmllllllllllmmd",
  "hlllllllllmlllmd",
  "hllllmllllllllmd",
  "hlllllllllllllmd",
  "hllllllllmllllmd",
  "hlmlllllllllllmd",
  "hlllllmlllllmlmd",
  "hlllllllllllllmd",
  "hllmlllllmllllmd",
  "hmmmmmmmmmmmmmmd",
  "mddddddddddddddd",
}
B.cut_copper_rows = tile2({
  "hhhhhhhd",
  "hlllllmd",
  "hlllllmd",
  "hllmllmd",
  "hlllllmd",
  "hlllllmd",
  "hmmmmmmd",
  "dddddddd",
})
-- Concentric frame with a carved centre cross.
B.chiseled_copper_rows = grid(function(x, y)
  local r = math.min(x, y, 15 - x, 15 - y)
  if r == 0 then return (x == 15 or y == 15) and "d" or "h" end
  if r == 1 then return "l" end
  if r == 2 then return (x == 13 or y == 13) and "h" or "d" end
  if r == 3 then return "m" end
  if (x == 7 or x == 8 or y == 7 or y == 8) then return "d" end
  return r == 4 and "l" or "m"
end)

for i, s in ipairs(B.COPPER_STAGES) do
  local pal = stage_pal(s)
  B["copper_block_" .. i - 1] = A.paint(B.copper_block_rows, pal)
  B["cut_copper_" .. i - 1] = A.paint(B.cut_copper_rows, pal)
  B["chiseled_copper_" .. i - 1] = A.paint(B.chiseled_copper_rows, pal)
end

---------------------------------------------------------------- stone, copper ore
local STONE = {d = c(0x6a6a6a), m = c(0x7c7c7c), l = c(0x8d8d8d), h = c(0x9a9a9a)}
local stone_rows = noise(0x5eed, {d = 3, m = 9, l = 4}, {"d", "m", "l"})
B.copper_ore = A.paint(overlay(stone_rows, {
  "................",
  "..xy............",
  ".xyyz......xy...",
  "..zx......xyyz..",
  "...........zx...",
  "......xy........",
  ".....xyyz.......",
  "......zz........",
  "..............x.",
  "..xy.........xyz",
  ".xyy..........z.",
  "..z......xy.....",
  ".........yyz....",
  "........xzz.....",
  "................",
  "................",
}), A.palette(STONE, {x = c(0xe0905f), y = c(0xbf6a3d), z = c(0x5f9c7f)}))

---------------------------------------------------------------- tuff family
local TUFF = {d = c(0x53554c), m = c(0x676a60), l = c(0x7b7e73), h = c(0x8f9286)}
B.tuff = A.paint(noise(0x7af7, {d = 4, m = 8, l = 4, h = 1}, {"d", "m", "l", "h"}), TUFF)
local smooth = noise(0x9013, {m = 14, l = 2}, {"m", "l"})
B.polished_tuff = A.paint(overlay(smooth, grid(function(x, y)
  if y == 0 or x == 0 then return "h" end
  if y == 15 or x == 15 then return "d" end
  if y == 1 or x == 1 then return "l" end
  return "."
end)), TUFF)
B.tuff_bricks = A.paint(grid(function(x, y)
  local row = y // 4
  local off = (row % 2 == 0) and 0 or 4
  if y % 4 == 3 then return "d" end
  if (x + off) % 8 == 7 then return "d" end
  if y % 4 == 0 then return "l" end
  return ((x * 3 + y * 5) % 7 == 0) and "h" or "m"
end), TUFF)
B.chiseled_tuff = A.paint(overlay(smooth, grid(function(x, y)
  if y == 0 or y == 15 then return "d" end
  if y == 1 or y == 14 then return "h" end
  if y >= 5 and y <= 10 then
    if y == 5 or y == 10 then return "d" end
    return ((x // 2 + y) % 2 == 0) and "l" or "d"
  end
  return "."
end)), TUFF)
B.chiseled_tuff_bricks = A.paint(grid(function(x, y)
  local r = math.min(x, y, 15 - x, 15 - y)
  if r == 0 then return "d" end
  if r == 1 then return "l" end
  if r >= 4 then return (r == 4) and "d" or (((x + y) % 2 == 0) and "h" or "m") end
  return ((x * 7 + y * 3) % 5 == 0) and "l" or "m"
end), TUFF)

---------------------------------------------------------------- ancient debris, netherite block
local DEBRIS = {d = c(0x3d2b26), m = c(0x5c4038), l = c(0x7a584b), h = c(0x9c7a68), x = c(0x2a1c19)}
B.ancient_debris_side = A.paint(grid(function(x, y)
  local band = (y + ((x * 5) // 7) % 3) % 5
  if band == 0 then return "x" end
  if band == 1 then return "d" end
  if band == 2 then return ((x + y) % 4 == 0) and "h" or "m" end
  if band == 3 then return "l" end
  return "m"
end), DEBRIS)
B.ancient_debris_top = A.paint(grid(function(x, y)
  local dx, dy = x - 7.5, y - 7.5
  local ring = math.floor(math.sqrt(dx * dx + dy * dy) + ((x * 3 + y) % 3) * 0.35)
  local k = ring % 4
  if k == 0 then return "x" end
  if k == 1 then return "m" end
  if k == 2 then return "l" end
  return "d"
end), DEBRIS)
local NETHERITE = {d = c(0x2a252a), m = c(0x3d373d), l = c(0x534b53), h = c(0x6c626c), x = c(0x1c191c)}
B.netherite_block = A.paint(grid(function(x, y)
  if x == 0 or y == 0 then return "h" end
  if x == 15 or y == 15 then return "x" end
  if x == 1 or y == 1 then return "l" end
  if x == 14 or y == 14 then return "d" end
  if (x == 7 or x == 8) and (y == 7 or y == 8) then return "h" end
  if x == y or x == 15 - y then return "d" end
  return "m"
end), NETHERITE)

B.noise, B.overlay, B.grid, B.tile2 = noise, overlay, grid, tile2
-- Caves & Cliffs stone blocks (own art; the real pictures come from java.lua in private builds).
local CALCITE = {d = c(0xc7c6c1), m = c(0xdcdbd5), l = c(0xe8e7e2), h = c(0xf4f3ee)}
B.calcite = A.paint(noise(0xca1c, {d = 2, m = 9, l = 5, h = 2}, {"d", "m", "l", "h"}), CALCITE)
local BASALT = {d = c(0x3f3f45), m = c(0x4b4b51), l = c(0x58585e), h = c(0x66666c)}
B.smooth_basalt = A.paint(noise(0xba5a, {d = 3, m = 10, l = 3, h = 1}, {"d", "m", "l", "h"}), BASALT)
local DRIPSTONE = {d = c(0x6e5546), m = c(0x86695a), l = c(0x9c7d6b), h = c(0xae8f7c)}
B.dripstone_block = A.paint(grid(function(x, y)
  local wave = (y + ((x * 5) % 7)) % 8
  if wave == 0 then return "d" end
  if wave == 1 or wave == 7 then return "m" end
  if (x * 7 + y * 3) % 11 == 0 then return "h" end
  return "l"
end), DRIPSTONE)
local AMETHYST = {d = c(0x5a3d8c), m = c(0x7a56b4), l = c(0x9c79d6), h = c(0xc9b0f2)}
B.amethyst_block = A.paint(grid(function(x, y)
  local k = (x * 3 + y * 5) % 9
  if (x + y) % 6 == 0 then return "h" end
  if k < 2 then return "d" end
  if k < 5 then return "m" end
  return "l"
end), AMETHYST)
local RAW_COPPER = {d = c(0x8a4426), m = c(0xa65733), l = c(0xc26f48), h = c(0xd98c62)}
B.raw_copper_block = A.paint(noise(0xc0ffe, {d = 4, m = 7, l = 4, h = 2}, {"d", "m", "l", "h"}), RAW_COPPER)
local DEEPSLATE = {d = c(0x2f2f33), m = c(0x3f3f44), l = c(0x505055), h = c(0x5f5f64)}
B.deepslate = A.paint(grid(function(x, y)
  local row = (y + (x // 4)) % 4
  if row == 0 then return "d" end
  if (x * 13 + y * 7) % 17 == 0 then return "h" end
  if row == 2 then return "l" end
  return "m"
end), DEEPSLATE)
B.deepslate_top = A.paint(noise(0xdee9, {d = 3, m = 9, l = 4}, {"d", "m", "l"}), DEEPSLATE)
B.cobbled_deepslate = A.paint(grid(function(x, y)
  local cx, cy = (x + 2 * (y // 5)) % 6, y % 5
  if cx == 0 or cy == 0 then return "d" end
  if cx == 1 and cy == 1 then return "h" end
  if (x + y) % 3 == 0 then return "l" end
  return "m"
end), DEEPSLATE)

-- Basalt pillars (1.16): vertical grooves on the side, a ring on the end.
local BAS = {d = c(0x2f2f34), m = c(0x44444a), l = c(0x58585e), h = c(0x6c6c72)}
B.basalt_side = A.paint(grid(function(x, y)
  local col = (x + (y // 5)) % 4
  if col == 0 then return "d" end
  if (x * 5 + y * 3) % 13 == 0 then return "h" end
  if col == 2 then return "l" end
  return "m"
end), BAS)
B.basalt_top = A.paint(grid(function(x, y)
  local dx, dy = x - 7.5, y - 7.5
  local r = math.floor(math.sqrt(dx * dx + dy * dy))
  if r % 3 == 0 then return "d" end
  if (x + y) % 5 == 0 then return "l" end
  return "m"
end), BAS)
local PBAS = {d = c(0x3a3a3f), m = c(0x4f4f55), l = c(0x66666c), h = c(0x7d7d83)}
B.polished_basalt_side = A.paint(grid(function(x, y)
  if x == 0 or x == 15 then return "d" end
  if x == 1 then return "h" end
  if x % 5 == 0 then return "l" end
  return "m"
end), PBAS)
B.polished_basalt_top = A.paint(grid(function(x, y)
  if x == 0 or y == 0 or x == 15 or y == 15 then return "d" end
  if x == 1 or y == 1 then return "h" end
  local dx, dy = x - 7.5, y - 7.5
  if math.floor(math.sqrt(dx * dx + dy * dy)) == 4 then return "l" end
  return "m"
end), PBAS)

-- Generic own art for plain blocks: four shades of one colour, as noise, bricks, tiles or a framed (polished) face.
local function shades(rgb)
  local r, g, b = (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255
  local function k(f) return c((math.min(255, math.floor(r * f)) << 16) | (math.min(255, math.floor(g * f)) << 8) | math.min(255, math.floor(b * f))) end
  return {d = k(0.72), m = k(1.0), l = k(1.18), h = k(1.34)}
end
function B.plain(seed, rgb) return A.paint(noise(seed, {d = 3, m = 9, l = 4, h = 1}, {"d", "m", "l", "h"}), shades(rgb)) end
function B.bricks(rgb, cracked)
  return A.paint(grid(function(x, y)
    local row = y // 4
    local off = (row % 2) * 4
    if y % 4 == 3 or (x + off) % 8 == 7 then return "d" end
    if cracked and ((x * 7 + y * 11) % 17 == 0 or (x == y + 3 and y % 4 ~= 3)) then return "d" end
    if y % 4 == 0 then return "l" end
    return (x * 3 + y) % 7 == 0 and "h" or "m"
  end), shades(rgb))
end
function B.tiles(rgb, cracked)
  return A.paint(grid(function(x, y)
    if x % 8 == 7 or y % 8 == 7 then return "d" end
    if cracked and (x * 5 + y * 3) % 13 == 0 then return "d" end
    if x % 8 == 0 or y % 8 == 0 then return "l" end
    return "m"
  end), shades(rgb))
end
function B.polished(rgb)
  return A.paint(grid(function(x, y)
    if x == 0 or y == 0 then return "h" end
    if x == 15 or y == 15 then return "d" end
    if (x * 7 + y * 5) % 23 == 0 then return "l" end
    return "m"
  end), shades(rgb))
end
function B.chiseled(rgb)
  return A.paint(grid(function(x, y)
    if x == 0 or y == 0 or x == 15 or y == 15 then return "d" end
    if x == 2 or y == 2 or x == 13 or y == 13 then return "h" end
    if (x >= 5 and x <= 10 and y >= 5 and y <= 10) and (x + y) % 2 == 0 then return "l" end
    return "m"
  end), shades(rgb))
end

return B
