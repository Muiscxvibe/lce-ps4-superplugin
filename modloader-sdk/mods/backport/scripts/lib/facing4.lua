-- Horizontal facing as a block's data value, for model blocks (1.95's own facing placement is only for opaque full cubes): data 0..3 =
-- north, east, south, west, as Java's blockstate "facing" with the model turned by y = 0, 90, 180, 270 (Java's own rotations) and the boxes turned
-- with it (rotate_boxes). The item places data 0; BlockPlace turns the new block to the player.
--   F.mark(b)                 the block gets four data values that turn its boxes
--   F.look(e)                 the way the placing player looks: 0..3, or nil
--   F.opposite(f)             the facing Java gives flower beds and dripleaf (the player's horizontal direction, opposite)
--   F.DX[f], F.DZ[f]          one step toward a facing
--   F.data(st)                the facing of a block_state
local F = {}
F.DX = {[0] = 0, 1, 0, -1}
F.DZ = {[0] = -1, 0, 1, 0}

function F.mark(b)
  b.variants = {{}, {name = b.name}, {name = b.name}, {name = b.name}}
  b.rotate_boxes = true
  return b
end

function F.look(e)
  local ps = e.player and lce.player.state(e.player)
  if not ps then return nil end
  local dx, dz = e.x + 0.5 - ps.x, e.z + 0.5 - ps.z
  if math.abs(dz) >= math.abs(dx) then return dz < 0 and 0 or 2 end
  return dx > 0 and 1 or 3
end

function F.opposite(f) return (f + 2) % 4 end

function F.data(st) return st and ((st.data or st.variant or 0) & 3) or 0 end

return F
