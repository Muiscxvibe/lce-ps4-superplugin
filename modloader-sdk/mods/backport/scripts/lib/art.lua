-- 16x16 pixel art as text: 16 rows of 16 symbols plus a palette (symbol -> 0xRRGGBBAA). '.' is transparent unless
-- the palette names it. A template is drawn once with shade symbols and coloured per material with A.paint.
local A = {}

-- Merge palettes: later tables win.
function A.palette(...)
  local out = {}
  for _, p in ipairs({...}) do for k, v in pairs(p) do out[k] = v end end
  return out
end

-- {rows = template rows, pal = palette} for a template and a palette.
function A.paint(rows, pal) return {rows = rows, pal = pal} end

-- The 1024-byte RGBA string lce.register_texture takes (row-major, straight alpha).
function A.rgba(art)
  assert(type(art) == "table" and type(art.rows) == "table" and #art.rows == 16, "art: 16 rows")
  local out = {}
  for y = 1, 16 do
    local row = art.rows[y]
    assert(#row == 16, ("art: row %d has %d symbols"):format(y, #row))
    for x = 1, 16 do
      local sym = row:sub(x, x)
      local c = art.pal[sym]
      if c == nil then
        assert(sym == ".", ("art: symbol %q at %d,%d has no colour"):format(sym, x, y))
        c = 0
      end
      out[#out + 1] = string.char((c >> 24) & 255, (c >> 16) & 255, (c >> 8) & 255, c & 255)
    end
  end
  return table.concat(out)
end

-- Colour helpers: 0xRRGGBB -> opaque 0xRRGGBBAA.
function A.c(rgb) return (rgb << 8) | 0xff end

return A
