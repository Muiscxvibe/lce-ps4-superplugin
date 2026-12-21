-- Original 16x16 art (no Mojang asset) for deepslate ores, tinted glass and lodestone.
local A = require("lib.art")
local c = A.c
local O = {}

local function grid(f)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do row[#row + 1] = f(x, y) end
    rows[#rows + 1] = table.concat(row)
  end
  return rows
end
local function hash(x, y, s) return ((x * 73856093) ~ (y * 19349663) ~ (s * 83492791)) & 0xffff end

-- Deepslate with five blobs of an ore colour.
function O.ore(seed, rgb)
  local spots = {}
  for i = 1, 5 do spots[i] = {2 + hash(i, 1, seed) % 12, 2 + hash(i, 2, seed) % 12} end
  local r, g, b = (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255
  local hi = c((math.min(255, r + 60) << 16) | (math.min(255, g + 60) << 8) | math.min(255, b + 60))
  return A.paint(grid(function(x, y)
    for _, s in ipairs(spots) do
      local dx, dy = x - s[1], y - s[2]
      if dx * dx + dy * dy <= 2 then return (dx + dy) % 2 == 0 and "x" or "h" end
    end
    local n = hash(x, y, seed + 7) % 10
    if n < 3 then return "d" elseif n < 8 then return "m" else return "l" end
  end), {d = c(0x2b2b31), m = c(0x3a3a42), l = c(0x4b4b54), x = c(rgb), h = hi})
end

-- Tinted glass: a dark, see-through violet pane with a lighter frame.
function O.tinted_glass()
  return A.paint(grid(function(x, y)
    if x == 0 or y == 0 or x == 15 or y == 15 then return "f" end
    if (x + y) % 7 == 0 then return "s" end
    return "t"
  end), {f = 0x55435fe0, s = 0x7a6a86c0, t = 0x2a1f3390})
end

-- Lodestone: a metal-banded block (side) and a ringed top.
function O.lodestone_side()
  return A.paint(grid(function(x, y)
    if y < 2 or y > 13 then return "b" end
    if x == 0 or x == 15 then return "d" end
    return (hash(x, y, 3) % 5 == 0) and "l" or "m"
  end), {b = c(0x8a8f96), d = c(0x3b3a40), m = c(0x55555c), l = c(0x6a6a72)})
end
function O.lodestone_top()
  return A.paint(grid(function(x, y)
    local dx, dy = x - 7.5, y - 7.5
    local d = math.floor(math.sqrt(dx * dx + dy * dy))
    if d == 6 or d == 3 then return "b" end
    if d < 2 then return "l" end
    return "m"
  end), {b = c(0x8a8f96), m = c(0x55555c), l = c(0x9aa0a8)})
end

return O
