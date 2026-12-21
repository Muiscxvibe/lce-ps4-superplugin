package.path = "scripts/?.lua;" .. package.path
lce = {CHERRY_POPULATION_WINDOW=true, STRUCTURE_PALETTE_DATA=true, extension_version=function(name)
  if name == "lce:surface_structure" then return 1,0 end
end}

local function quote(s)
  return '"' .. tostring(s):gsub('[%z\1-\31\\"]', function(c)
    local map = {['\\'] = '\\\\', ['"'] = '\\"', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t'}
    return map[c] or ("\\u%04x"):format(c:byte())
  end) .. '"'
end
local encode
local function array(t)
  local out = {}
  for i = 1, #t do out[i] = encode(t[i]) end
  return "[" .. table.concat(out, ",") .. "]"
end
encode = function(v)
  if type(v) == "string" then return quote(v) end
  if type(v) == "number" or type(v) == "boolean" then return tostring(v) end
  if type(v) ~= "table" then return "null" end
  local n = #v
  local is_array = true
  for k in pairs(v) do if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then is_array = false; break end end
  if is_array then return array(v) end
  local keys, out = {}, {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do out[#out + 1] = quote(k) .. ":" .. encode(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

-- Replay the exact descriptors seen by the registry, including their feature keys.
local rows = {}
local function append(def)
  for i, f in ipairs(def.worldgen) do
    local t = def.structures[i]
    assert(f.structure == t.key)
    local cherry = f.biomes[1] == "backport:cherry_grove"
    local heart = t.key:find("_heart_tree")
    local sample = tonumber(t.key:match("_(%d+)$")) or ((cherry or heart) and 10 or 1)
    rows[#rows+1] = {source=cherry and "cherry" or heart and "pale_oak_creaking" or "pale_oak",
                    sample=sample, biome=f.biomes[1], feature=f.key, rarity=f.rarity, structure=t}
  end
end
append(require("updates.garden_awakens.creaking_heart"))
append(require("updates.trails_tales.cherry_wood"))
io.write(encode({kind = "lce:surface_structure", version = 1, templates = rows}), "\n")
