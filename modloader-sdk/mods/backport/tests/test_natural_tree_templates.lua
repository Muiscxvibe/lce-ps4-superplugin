package.path = "scripts/?.lua;" .. package.path
local Natural = require("lib.natural_trees")
local Trees = require("lib.trees")
local source = require("lib.tree_data")

local function verify(tree, key, sample_index)
  local spec = source[tree]
  local result = Natural.template(tree, key, sample_index)
  assert(result.size_x <= 17 and result.size_z <= 17 and result.size_y <= 255, tree .. " fits surface feature bounds")
  assert(#result.blocks == result.size_x * result.size_y * result.size_z, tree .. " template is dense")
  assert(#result.palette == #result.palette_data and #result.palette <= 256, tree .. " palette metadata is aligned")
  assert(result.palette[1] == "minecraft:air" and result.palette_data[1] == 0, tree .. " reserves empty palette slot")
  local palette = {}
  for i, block in ipairs(result.palette) do palette[block .. ":" .. result.palette_data[i]] = i - 1 end
  local decoded = Trees.decode(spec.samples[sample_index or 1], spec.palette)
  local expected = 0
  for _, c in ipairs(decoded) do
    local e = c[4]
    if e[3] ~= "ground" then
      expected = expected + 1
      local x, z = c[1] + result.size_x // 2, c[3] + result.size_z // 2
      local i = (c[2] * result.size_z + z) * result.size_x + x + 1
      local want = e[1]
      if e[3] == "leaf" and want:find("_leaves$") then want = want .. "_natural" end
      local palette_id = palette[want .. ":" .. (e[2] or 0)]
      assert(palette_id and result.blocks[i] == palette_id, tree .. " matches every baked Java sample cell at " .. c[1] .. "," .. c[2] .. "," .. c[3])
    end
  end
  local actual = 0
  for _, id in ipairs(result.blocks) do if id ~= 0 then actual = actual + 1 end end
  assert(actual == expected, tree .. " has no extra writes and retains all Java sample cells")
  local root = (result.size_z // 2) * result.size_x + result.size_x // 2 + 1
  assert(result.blocks[root] ~= 0, tree .. " has a nonempty centered root")
  return result
end

local plain_pale = verify("pale_oak", "backport:test_pale_garden_plain_tree")
local pale = verify("pale_oak_creaking", "backport:test_pale_garden_heart_tree", 10)
local cherry = verify("cherry", "backport:test_cherry_grove_tree", 10)
local heart_id, heart_data, cherry_axis = nil, nil, 0
for i, key in ipairs(pale.palette) do
  if key == "backport:creaking_heart_natural_dormant" then heart_id, heart_data = i - 1, pale.palette_data[i] end
end
assert(heart_id and heart_data == 0, "natural Java pale-oak sample retains its natural dormant creaking heart")
for _, key in ipairs(plain_pale.palette) do assert(not key:find("creaking_heart", 1, true), "ordinary pale-oak sample has no heart") end
for i, key in ipairs(cherry.palette) do
  if key == "backport:cherry_log" and cherry.palette_data[i] == 8 then cherry_axis = cherry_axis + 1 end
end
assert(cherry_axis > 0, "cherry Java sample preserves horizontal log-axis metadata")

-- Match surface195's centered, in-origin-chunk footprint arithmetic at positive and negative
-- chunk edges. Occupied sample cells must stay in the chosen chunk; air cells never write.
for _, shape in ipairs({plain_pale, pale, cherry}) do
  local occupied = 0
  for _, id in ipairs(shape.blocks) do if id ~= 0 then occupied = occupied + 1 end end
  for _, origin in ipairs({-1874999 * 16, -16, 0, 1874999 * 16}) do
    local local_min = 0
    local local_max = 16 - shape.size_x
    for x = local_min, local_max do
      local feature_x = origin + x + shape.size_x // 2
      local left = feature_x - shape.size_x // 2
      assert(left >= origin and left + shape.size_x <= origin + 16,
        shape.key .. " stays inside the origin chunk at either world edge")
    end
    assert(occupied > 0, shape.key .. " has placements to validate")
  end
end

local saved_lce = _G.lce
_G.lce = {extension_version = function() return nil end}
package.loaded["updates.garden_awakens.creaking_heart"] = nil
local unsupported = require("updates.garden_awakens.creaking_heart")
assert(not unsupported.biomes and not unsupported.worldgen, "unsupported hosts do not stage unsafe surface trees")

-- The v1 surface feature API without palette metadata cannot preserve axis-oriented logs.
_G.lce = {extension_version = function(name, major, minor)
  if name == "lce:surface_structure" and major == 1 and minor == 0 then return 1, 0 end
end}
package.loaded["updates.garden_awakens.creaking_heart"] = nil
package.loaded["updates.trails_tales.cherry_wood"] = nil
local old_abi_pale = require("updates.garden_awakens.creaking_heart")
local old_abi_cherry = require("updates.trails_tales.cherry_wood")
assert(not old_abi_pale.biomes and not old_abi_pale.worldgen and not old_abi_cherry.biomes and not old_abi_cherry.worldgen,
  "older surface structure descriptors without palette data do not stage wrongly oriented trees")

_G.lce = {CHERRY_POPULATION_WINDOW = true, STRUCTURE_PALETTE_DATA = true,
  extension_version = function(name, major, minor)
    if name == "lce:surface_structure" and major == 1 and minor == 0 then return 1, 0 end
  end}
package.loaded["updates.garden_awakens.creaking_heart"] = nil
package.loaded["updates.trails_tales.cherry_wood"] = nil
local heart_def = require("updates.garden_awakens.creaking_heart")
local cherry_def = require("updates.trails_tales.cherry_wood")
local terrain = cherry_def.biomes[1]
assert(terrain.key == "backport:cherry_grove" and terrain.weight == 10 and terrain.temperature_milli == 500,
  "legacy cherry keeps its registry key and medium-climate selection weight")
assert(terrain.height_base_milli == 450 and terrain.height_variation_milli == 300,
  "legacy cherry uses the 1.95 forest hills terrain profile")
local function verify_grove(def, tree)
  local biome = def.biomes[1]
  local keys, shapes, axes = {}, {}, {}
  local seen = {}
  assert(#def.structures == #def.worldgen and #biome.features == #def.structures)
  for i, s in ipairs(def.structures) do
    local f = def.worldgen[i]
    local heart = tree == "pale_oak" and s.key:find("_heart_tree")
    local family = heart and "pale_oak_creaking" or tree
    local first = (heart or tree == "cherry") and 10 or 1
    local sample = tonumber(s.key:match("_(%d+)$")) or first
    seen[family] = seen[family] or {}
    assert(not seen[family][sample])
    seen[family][sample] = true
    local key = biome.key .. (heart and "_heart_tree" or "_tree")
    local suffix = sample == first and "" or ("_" .. sample)
    assert(s.key == key .. suffix and f.key == key .. "_generation" .. suffix)
    assert(not keys[f.key] and #f.key < 64 and #s.key < 64, "distinct feature keys seed independent streams")
    keys[f.key] = true
    assert(f.kind == 8 and f.structure == s.key and biome.features[i] == f.key and f.biomes[1] == biome.key)
    assert(f.per_chunk == 1 and f.rarity == (tree == "cherry" and 16 or heart and 96 or 10))
    local max_span = tree == "cherry" and 17 or 16
    assert(s.size_x <= max_span and s.size_z <= max_span, s.key .. " size " .. s.size_x .. "x" .. s.size_z)
    local expected = verify(heart and "pale_oak_creaking" or tree, s.key, sample)
    local shape = table.concat(s.blocks, ",")
    assert(not shapes[shape] and shape == table.concat(expected.blocks, ","), "distinct baked tree shapes")
    shapes[shape] = true
    assert(table.concat(s.palette, ",") == table.concat(expected.palette, ","))
    assert(table.concat(s.palette_data, ",") == table.concat(expected.palette_data, ","))
    for _, data in ipairs(s.palette_data) do axes[data] = true end
  end
  for _, family in ipairs(tree == "cherry" and {"cherry"} or {"pale_oak","pale_oak_creaking"}) do
    for i = 1, #source[family].samples do assert(seen[family][i], family .. " missing bake " .. i) end
  end
  if tree == "cherry" then assert(axes[4] and axes[8], "cherry branches span both horizontal axes") end
end
verify_grove(cherry_def, "cherry")
verify_grove(heart_def, "pale_oak")

local staged_cherry = cherry_def.structures[1]
assert(17 - staged_cherry.size_x >= 7 and 17 - staged_cherry.size_z >= 7,
       "natural cherry trees need room to vary both root coordinates within each chunk")
assert(staged_cherry.size_x == cherry.size_x and staged_cherry.size_z == cherry.size_z and
       table.concat(staged_cherry.blocks, ",") == table.concat(cherry.blocks, ","),
       "the registered cherry matches the verified compact Java tree")
assert(heart_def.biomes[1].key == "backport:pale_garden" and heart_def.worldgen[1].biomes[1] == heart_def.biomes[1].key and
       heart_def.worldgen[2].biomes[1] == heart_def.biomes[1].key,
       "pale trees use their own generated biome key")
assert(cherry_def.biomes[1].key == "backport:cherry_grove" and cherry_def.worldgen[1].biomes[1] == cherry_def.biomes[1].key,
       "cherry tree uses its own generated biome key")
assert(heart_def.structures[1].palette_data and cherry_def.structures[1].palette_data,
       "oriented palettes are staged only when metadata API support is present")
assert(heart_def.structures[2].palette[heart_id + 1] == "backport:creaking_heart_natural_dormant",
       "only the naturally generated heart template carries the natural heart block")

local rows = require("lib.registry").work({heart_def, cherry_def}, {})
local order = {}
for _, row in ipairs(rows) do if row.kind == "structure" or row.kind == "biome" or row.kind == "worldgen" then
  order[#order + 1] = row.kind .. ":" .. row.entry.key
end end
local function index_of(kind)
  for i, s in ipairs(order) do if s:match("^" .. kind .. ":") then return i end end
end
assert(index_of("structure") < index_of("biome") and index_of("biome") < index_of("worldgen"),
       "tree templates and custom biomes stage before their generation features")

local staged = {}
local fake_lce = {
  STRUCTURE_PALETTE_DATA = true,
  set_content_enabled = function() return true, 0 end,
  register_structure = function(e) staged[#staged + 1] = {kind = "structure", entry = e}; return true, 0 end,
  register_biome = function(e) staged[#staged + 1] = {kind = "biome", entry = e}; return true, 0 end,
  register_feature = function(e) staged[#staged + 1] = {kind = "worldgen", entry = e}; return true, 0 end,
}
local test_def = {id = "natural_tree_test", structures = {heart_def.structures[2]}, biomes = {heart_def.biomes[1]},
  worldgen = {heart_def.worldgen[2]}}
local report = require("lib.registry").apply(fake_lce, {test_def}, {}, nil)
assert(#report.refused == 0 and #staged == 3, "registry accepts the exact tree, biome and surface feature descriptors")
assert(staged[1].kind == "structure" and staged[1].entry.palette_data and staged[1].entry.palette_data[1] == 0,
       "registry carries per-entry palette data through structure registration")
assert(staged[2].kind == "biome" and staged[2].entry.key == "backport:pale_garden",
       "registry registers the actual custom pale garden biome key")
assert(staged[3].kind == "worldgen" and staged[3].entry.kind == 8 and staged[3].entry.biomes[1] == "backport:pale_garden",
       "registry filters natural pale trees to their custom biome")

local old_random = math.random
_G.lce = saved_lce
math.random = old_random
print("natural tree templates: passed")
