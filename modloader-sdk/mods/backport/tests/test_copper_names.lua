-- Every copper block and item Backport registers carries exactly Java's English name (26.3 en_us.json, tests/data/copper_names_26_3.json),
-- in every oxidation stage, waxed or not. Each registered block / variant / item is mapped to its Java id and compared; a wrong name fails.
-- Run: lua54 tests/test_copper_names.lua <mod dir> <vanilla_195.json>   (from modloader-sdk)
local MOD, VANILLA = arg[1] or "mods/backport", arg[2] or "tools/data/vanilla_195.json"
package.path = MOD .. "/scripts/?.lua;" .. MOD .. "/tests/?.lua;" .. package.path
local Mock = require("mock_lce")

local JAVA = {}
do
  local f = assert(io.open(MOD .. "/tests/data/copper_names_26_3.json", "r"))
  local text = f:read("a"); f:close()
  text = text:gsub('^.-"names"', "")
  for id, name in text:gmatch('"([%w_]+)": "([^"]*)"') do JAVA[id] = name end
end

local L = Mock.new({vanilla = Mock.vanilla_names(VANILLA)})
_G.lce, _G.BACKPORT = L.lce, nil
dofile(MOD .. "/scripts/main.lua")

local fails, checked = 0, 0
local function bad(msg) fails = fails + 1; print("FAIL " .. msg) end

-- palette data -> Java id: family 0 block, 1 cut, 2 chiseled; stage 0..3
local STAGE = {"", "exposed_", "weathered_", "oxidized_"}
local function palette_id(data, waxed)
  local family, stage = data // 4, data % 4
  local base = ({"copper", "cut_copper", "chiseled_copper"})[family + 1]
  local id
  if family == 0 then id = stage == 0 and "copper_block" or STAGE[stage + 1] .. "copper"
  else id = STAGE[stage + 1] .. base end
  if waxed then
    if family == 0 and stage == 0 then return "waxed_copper_block" end
    return "waxed_" .. id
  end
  return id
end

-- block key -> Java id of its (non-palette) name. Returns nil for keys that are not copper content.
local SUFFIX = {"_lit_powered", "_lit", "_powered", "_on", "_block"}
local function java_id(key)
  local name = key:match("^backport:(.*)$")
  if not name then return nil end
  local waxed = false
  if name:sub(1, 6) == "waxed_" then waxed, name = true, name:sub(7) end
  local stage = ""
  for _, s in ipairs(STAGE) do if s ~= "" and name:sub(1, #s) == s then stage, name = s, name:sub(#s + 1); break end end
  for _, suf in ipairs(SUFFIX) do
    if name:sub(-#suf) == suf and name ~= "copper_block" then name = name:sub(1, -#suf - 1); break end
  end
  local base = {copper_door = 1, copper_trapdoor = 1, copper_grate = 1, copper_bulb = 1, copper_chest = 1, copper_golem_statue = 1,
    lightning_rod = 1, cut_copper_stairs = 1, cut_copper_slab = 1, copper_bars = 1, copper_chain = 1, copper_lantern = 1, copper_torch = 1}
  if not base[name] then return nil end
  if base[name] and name == "copper_torch" then return stage == "" and not waxed and "copper_torch" or nil end
  return (waxed and "waxed_" or "") .. stage .. name
end

local function expect(what, id, got)
  checked = checked + 1
  local want = JAVA[id]
  if not want then bad(("%s: no Java name for id %s"):format(what, id)) return end
  if got ~= want then bad(("%s: name %q, Java %s is %q"):format(what, tostring(got), id, want)) end
end

local seen = {}
for _, b in ipairs(L.reg.block or {}) do
  if b.key == "backport:copper" or b.key == "backport:waxed_copper" then
    local waxed = b.key == "backport:waxed_copper"
    for data = 0, 11 do
      local v = b.variants[data + 1]
      local name = data == 0 and b.name or (v and v.name)
      expect(b.key .. " data " .. data, palette_id(data, waxed), name)
      seen[palette_id(data, waxed)] = true
    end
  elseif b.key:find("stairs_base", 1, true) then
    if not b.no_item then bad(b.key .. ": hidden stair base must have no item") end
  else
    local id = java_id(b.key)
    if id then
      expect(b.key, id, b.name)
      seen[id] = true
      for i, v in ipairs(b.variants or {}) do   -- statue / lantern variants: a named variant carries the same Java name
        if v.name then expect(b.key .. " variant " .. (i - 1), id, v.name) end
      end
    end
  end
end
for _, it in ipairs(L.reg.item or {}) do
  local id = java_id(it.key)
  if id then expect("item " .. it.key, id, it.name); seen[id] = true end
end

-- Every Java copper id of a family Backport registers must have been seen (a missing stage or waxed twin fails).
local FAMILIES = {"copper_door", "copper_trapdoor", "copper_grate", "copper_bulb", "copper_chest", "copper_golem_statue", "lightning_rod",
  "cut_copper_stairs", "cut_copper_slab", "copper_bars", "copper_chain", "copper_lantern"}
for _, base in ipairs(FAMILIES) do
  for _, waxed in ipairs({false, true}) do
    for _, s in ipairs(STAGE) do
      local id = (waxed and "waxed_" or "") .. s .. base
      checked = checked + 1
      if not seen[id] then bad("no registered block or item for Java id " .. id) end
    end
  end
end
for data = 0, 11 do for _, waxed in ipairs({false, true}) do
  checked = checked + 1
  if not seen[palette_id(data, waxed)] then bad("palette id missing " .. palette_id(data, waxed)) end
end end

print(("test_copper_names: %d checks, %d failures"):format(checked, fails))
os.exit(fails == 0 and 0 or 1)
