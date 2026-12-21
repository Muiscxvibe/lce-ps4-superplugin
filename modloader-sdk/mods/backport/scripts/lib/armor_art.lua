-- Backport's own worn-armour layers (64x32, the humanoid layer UVs): a two-tone metal plate everywhere, so the parts
-- the model reads are covered. Private builds use Java's pictures instead (tools/import_java_art.py).
local M = {}
function M.layer(base, edge)
  local px = {}
  for y = 0, 31 do
    for x = 0, 63 do
      local c = ((x + y) % 4 == 0 or y % 8 == 0) and edge or base
      px[#px + 1] = string.char((c >> 16) & 0xff, (c >> 8) & 0xff, c & 0xff, 255)
    end
  end
  return table.concat(px)
end
return M
