-- Original 16x16 art for the Java 1.19 / 1.20 / 1.21.4 wood sets (no Mojang asset): leaves with cut-out holes, bamboo
-- stalks, roots. Plain planks / bark / bricks come from art.blocks.
local A = require("lib.art")
local c = A.c

local W = {}

local function shades(rgb)
  local r, g, b = (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255
  local function k(f) return c((math.min(255, math.floor(r * f)) << 16) | (math.min(255, math.floor(g * f)) << 8) | math.min(255, math.floor(b * f))) end
  return {d = k(0.72), m = k(1.0), l = k(1.18), h = k(1.34)}
end
local function grid(f)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do row[#row + 1] = f(x, y) end
    rows[#rows + 1] = table.concat(row)
  end
  return rows
end

-- Leaves: a leafy pattern with a few cut-out holes (alpha 0) like the game's fancy leaves.
function W.leaves(seed, rgb)
  return A.paint(grid(function(x, y)
    local n = (x * 37 + y * 91 + seed * 13 + (x * y) * 7) % 23
    if n == 0 or n == 11 then return "." end
    if n < 6 then return "d" end
    if n < 15 then return "m" end
    if n < 21 then return "l" end
    return "h"
  end), shades(rgb))
end

-- Bamboo block bark (vertical stalks) and its end (rings).
function W.bamboo_side(rgb)
  return A.paint(grid(function(x, y)
    if x % 8 == 0 then return "d" end
    if x % 8 == 1 then return "h" end
    if y % 8 == 3 and x % 8 ~= 7 then return "l" end
    return "m"
  end), shades(rgb))
end
function W.bamboo_top(rgb)
  return A.paint(grid(function(x, y)
    if x == 0 or y == 0 or x == 15 or y == 15 then return "d" end
    if x == 7 or x == 8 then return "l" end
    return "m"
  end), shades(rgb))
end
-- Bamboo mosaic: woven small squares.
function W.mosaic(rgb)
  return A.paint(grid(function(x, y)
    if x % 4 == 3 or y % 4 == 3 then return "d" end
    if (x // 4 + y // 4) % 2 == 0 then return (y % 4 == 0) and "l" or "m" end
    return (x % 4 == 0) and "l" or "m"
  end), shades(rgb))
end

-- Mangrove roots: gnarled strands with gaps.
function W.roots(rgb, seed)
  return A.paint(grid(function(x, y)
    local n = (x * 5 + y * 3 + seed) % 11
    if n == 0 then return "." end
    if (x + y) % 5 == 0 then return "d" end
    return n < 6 and "m" or "l"
  end), shades(rgb))
end

-- A sapling: a thin stem with a clump of leaves; a flower: a stem, two leaves and a head. 16x16 with transparent corners.
function W.sapling(rgb)
  return A.paint(grid(function(x, y)
    if x >= 7 and x <= 8 and y >= 8 then return "s" end
    local dx, dy = x - 7.5, y - 5
    local d2 = dx * dx + (dy * 1.25) * (dy * 1.25)
    if d2 < 20 then return (x * 3 + y * 5) % 7 == 0 and "d" or ((x + y) % 3 == 0 and "l" or "m") end
    return "."
  end), {s = A.c(0x4a6a2a), d = shades(rgb).d, m = shades(rgb).m, l = shades(rgb).l})
end
function W.flower(rgb, centre)
  local pal = shades(rgb)
  pal.s, pal.g, pal.c = A.c(0x3f7a2c), A.c(0x58a040), A.c(centre or 0xf2d23a)
  return A.paint(grid(function(x, y)
    if (x == 7 or x == 8) and y >= 7 then return "s" end
    if y >= 9 and y <= 11 and (x == 5 or x == 6 or x == 9 or x == 10) then return "g" end
    local dx, dy = x - 7.5, y - 4.5
    if dx * dx + dy * dy < 3 then return "c" end
    if dx * dx + dy * dy < 14 then return ((x + y) % 2 == 0) and "m" or "l" end
    return "."
  end), pal)
end

-- Pink petals with n petals (1..4), one per quadrant of the block, on a transparent ground.
function W.petals(n, rgb, centre)
  local pal = shades(rgb or 0xf4a6c8)
  pal.c = A.c(centre or 0xf7d94a)
  local QUAD = {{0, 0}, {8, 0}, {8, 8}, {0, 8}}
  return A.paint(grid(function(x, y)
    for i = 1, n do
      local qx, qy = QUAD[i][1], QUAD[i][2]
      local dx, dy = x - (qx + 3.5), y - (qy + 3.5)
      if dx * dx + dy * dy < 1.5 then return "c" end
      if dx * dx + dy * dy < 12 then return ((x + y) % 3 == 0) and "d" or (((x * y) % 4 == 0) and "l" or "m") end
    end
    return "."
  end), pal)
end

-- Tufts of grass / roots: n blades fanning out of the bottom row.
function W.grass(rgb, seed, blades)
  local pal = shades(rgb)
  return A.paint(grid(function(x, y)
    for i = 1, blades or 5 do
      local bx = 2 + (i * 5 + seed) % 12
      local top = 3 + (i * 7 + seed) % 7
      local lean = ((i + seed) % 3 - 1) * (15 - y) / 8
      if y >= top and math.abs(x - (bx + lean)) < 0.9 then return (y % 3 == 0) and "l" or "m" end
    end
    return "."
  end), pal)
end
-- A hanging strand (roots, vines, moss): a thin line from the top with small tufts.
function W.hanging(rgb, seed, len)
  local pal = shades(rgb)
  return A.paint(grid(function(x, y)
    for i = 0, 3 do
      local cx = 2 + i * 4 + (seed + i) % 3
      local l = (len or 12) - ((i + seed) % 3) * 2
      if y < l and math.abs(x - cx) < 0.6 then return (y % 4 == 0) and "d" or "m" end
      if y == l - 1 and math.abs(x - cx) < 1.6 then return "l" end
    end
    return "."
  end), pal)
end
-- A bamboo stalk (thin vertical column with joints) for the item and the block.
function W.stalk(rgb)
  local pal = shades(rgb)
  return A.paint(grid(function(x, y)
    if x >= 6 and x <= 9 then
      if y % 5 == 0 then return "d" end
      return (x == 6) and "l" or ((x == 9) and "d" or "m")
    end
    if y == 3 and (x == 10 or x == 11) then return "m" end
    if y == 9 and (x == 4 or x == 5) then return "m" end
    return "."
  end), pal)
end

-- Seeds (item): a few seeds lying in a corner.
function W.seeds(rgb)
  local pal = shades(rgb)
  return A.paint(grid(function(x, y)
    for _, b in ipairs({{5, 10}, {8, 9}, {10, 11}, {7, 12}, {11, 8}}) do
      local dx, dy = (x - b[1]) * 0.8, (y - b[2]) * 1.3
      if dx * dx + dy * dy < 1.6 then return ((x + y) % 2 == 0) and "l" or "m" end
    end
    return "."
  end), pal)
end
-- Sweet berries (item): a cluster of three berries with a leaf.
function W.berries(rgb)
  local pal = shades(rgb)
  pal.g = A.c(0x3f7a2c)
  return A.paint(grid(function(x, y)
    for _, b in ipairs({{5, 9}, {10, 9}, {7.5, 5}}) do
      local dx, dy = x - b[1], y - b[2]
      if dx * dx + dy * dy < 7 then return (dx < 0 and dy < 0) and "h" or ((dx + dy > 1) and "d" or "m") end
    end
    if y >= 2 and y <= 4 and x >= 8 and x <= 12 then return "g" end
    return "."
  end), pal)
end
-- A sweet berry bush at age 0..3: a bushier clump each stage, red berries from age 2.
function W.bush(rgb, age)
  local pal = shades(rgb)
  pal.r = A.c(0xc02a3a)
  return A.paint(grid(function(x, y)
    local top = 12 - age * 3
    local dx = math.abs(x - 7.5)
    if y >= top and dx < 3 + age * 1.3 + (y - top) * 0.25 then
      if age >= 2 and (x * 5 + y * 3) % 11 == 0 then return "r" end
      return ((x + y) % 3 == 0) and "d" or (((x * y) % 5 == 0) and "l" or "m")
    end
    return "."
  end), pal)
end

return W
