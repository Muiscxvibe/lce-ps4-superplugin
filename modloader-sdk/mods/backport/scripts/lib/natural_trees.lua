-- Fixed, source-baked Java tree samples for surface world generation (API 1.55).
-- Ground-provider entries are omitted: surface_structure uses the live biome's soil instead.
local Trees = require("lib.trees")
local Data = require("lib.tree_data")
local M = {}

function M.supported()
  return lce and type(lce.extension_version) == "function" and
    lce.extension_version("lce:surface_structure", 1, 0) ~= nil
end

function M.metadata_supported()
  return M.supported() and lce.STRUCTURE_PALETTE_DATA == true
end

local function centered_extent(lo, hi, limit)
  for n = 1, limit do
    local center = n // 2
    if -center <= lo and hi <= n - 1 - center then return n, center end
  end
  return nil
end

function M.template(tree, key, sample_index)
  local source = assert(Data[tree], "unknown Java tree sample " .. tostring(tree))
  local sample = assert(source.samples[sample_index or 1], "unknown Java tree sample index")
  local decoded = Trees.decode(sample, source.palette)
  local minx, maxx, minz, maxz, maxy = 0, 0, 0, 0, 0
  for _, c in ipairs(decoded) do
    local e = c[4]
    if e[3] ~= "ground" then
      assert(c[2] >= 0, "surface tree sample contains non-ground blocks below its root")
      minx, maxx = math.min(minx, c[1]), math.max(maxx, c[1])
      minz, maxz = math.min(minz, c[3]), math.max(maxz, c[3])
      maxy = math.max(maxy, c[2])
    end
  end
  -- The live cherry placer centres the trunk in the loaded population
  -- window. A branch can extend eight cells either side of the trunk.
  local limit = tree == "cherry" and lce and lce.CHERRY_POPULATION_WINDOW and 17 or 16
  local sx, cx = centered_extent(minx, maxx, limit)
  local sz, cz = centered_extent(minz, maxz, limit)
  assert(sx and sz, "Java tree sample exceeds the available placement window")
  local sy, blocks = maxy + 1, {}
  for i = 1, sx * sy * sz do blocks[i] = 0 end
  local palette, palette_data, indices = {"minecraft:air"}, {0}, {}
  local function palette_index(entry)
    local block = entry[1]
    -- TreeFeature leaves are non-persistent. Backport registers an item-bearing persistent block
    -- and its natural twin separately, so preserve that Java state here.
    if entry[3] == "leaf" and block:find("_leaves$") then block = block .. "_natural" end
    local data = entry[2] or 0
    local id = block .. ":" .. data
    if not indices[id] then
      assert(#palette < 256, "Java tree sample exceeds the surface palette limit")
      indices[id] = #palette
      palette[#palette + 1], palette_data[#palette + 1] = block, data
    end
    return indices[id]
  end
  local root = false
  for _, c in ipairs(decoded) do
    local e = c[4]
    if e[3] ~= "ground" then
      local x, z = c[1] + cx, c[3] + cz
      local index = (c[2] * sz + z) * sx + x + 1
      assert(blocks[index] == 0, "Java tree sample has duplicate placement coordinates")
      blocks[index] = palette_index(e)
      if c[1] == 0 and c[2] == 0 and c[3] == 0 then root = true end
    end
  end
  assert(root and blocks[(sz // 2) * sx + (sx // 2) + 1] ~= 0,
         "surface tree sample root must be the nonempty centered base cell")
  return {key = key, size_x = sx, size_y = sy, size_z = sz, palette = palette,
          palette_data = palette_data, blocks = blocks}
end

function M.feature(key, structure, biome, rarity)
  return {key = key, kind = 8, dimension = 0, structure = structure, per_chunk = 1, rarity = rarity, biomes = {biome}}
end

-- Each feature key seeds a separate surface stream. Keep the first keys stable
-- and name additional shapes by their baked sample, independent of list order.
function M.grove(def, biome, samples)
  def.biomes, def.structures, def.worldgen = {biome}, {}, {}
  biome.features = {}
  for i, spec in ipairs(samples) do
    local suffix = spec.variant and ("_" .. spec.sample) or ""
    local structure = spec.structure .. suffix
    local feature = spec.feature .. suffix
    def.structures[i] = M.template(spec.tree, structure, spec.sample)
    def.worldgen[i] = M.feature(feature, structure, biome.key, spec.rarity)
    biome.features[i] = feature
  end
end

return M
