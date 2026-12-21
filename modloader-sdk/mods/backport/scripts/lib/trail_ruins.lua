-- The native generator rotates this courtyard and adds two terraced houses along buried lanes.
-- Keep x/z outside radius 5 and the upper corners (|x| >= 3, y >= 4) free for those pieces.
local M = {}
local W, H = 11, 17
local palette = {
  "minecraft:stone",  -- index 0 leaves the existing terrain in place
  "minecraft:gravel", "backport:mud_bricks", "backport:packed_mud",  -- 1..3 consumed by the weathering rules
  "minecraft:hardened_clay", "minecraft:brick_block", "minecraft:stonebrick", "minecraft:red_sandstone",
}
local cells = {}
for y = 0, H - 1 do
  for z = -5, 5 do
    for x = -5, 5 do
      local ax, az = math.abs(x), math.abs(z)
      local r = math.max(ax, az)
      local f = (x * 17 + z * 31 + y * 23 + x * z * 13) % 19
      local c = 0
      if y == 0 then
        if r < 5 or (x == 0 and z == 5) then c = (ax == 0 or az == 0) and 5 or 3 end
      elseif y < 4 and r >= 3 then
        if r == 4 and y == 1 and f < 15 and x ~= 0 then c = 2
        elseif (r < 5 and f < 18 - y * 4) or (ax <= 1 and z == 5 and y == 1) then c = 1 end
      elseif r == 2 then
        local top = 14 + (x * 7 + z * 3) % 3
        if y <= top and not (x == 0 and z == 2 and y < 4) then
          if ax == az then c = y % 4 == 0 and 5 or 4
          elseif y == 4 or y == 10 or y == 14 then c = 7
          elseif y == 7 and (x == 0 or z == 0) then c = 6
          elseif f < 15 then c = y < 6 and 2 or 4 end
        end
      elseif r < 2 and (y < 5 or f < 9) then
        c = (y == 5 or y == 11) and 3 or 1
      end
      cells[#cells + 1] = c
    end
  end
end
M.template = {key = "backport:trail_ruins_tower", size_x = W, size_y = H, size_z = W, palette = palette, blocks = cells}
-- The Java tag includes taiga, snowy taiga, old growth pine/spruce taiga, old growth birch forest and jungle.
-- Rarity provides a density fallback for older hosts that only understand surface structures.
M.feature = {key = "backport:trail_ruins", kind = 5, dimension = 0, structure = M.template.key,
             block = "backport:suspicious_gravel", per_chunk = 1, rarity = 34 * 34, when = "mud",
             biomes = {"minecraft:taiga", "minecraft:taiga_hills", "minecraft:taiga_mutated",
                       "minecraft:cold_taiga", "minecraft:cold_taiga_hills", "minecraft:cold_taiga_mutated",
                       "minecraft:mega_taiga", "minecraft:mega_taiga_hills", "minecraft:mega_spruce_taiga", "minecraft:redwood_taiga_hills_mutated",
                       "minecraft:birch_forest_mutated", "minecraft:birch_forest_hills_mutated",
                       "minecraft:jungle", "minecraft:jungle_hills", "minecraft:jungle_mutated"}}
return M
