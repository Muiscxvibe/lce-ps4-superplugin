-- Dumps everything Backport registers (blocks, models, items, textures with their pixels) as JSON for tools/visual_audit.py.
-- From modloader-sdk/: build/host/backport/lua54 mods/backport/tools/dump_registry.lua mods/backport tools/data/vanilla_195.json > out.json
local MOD, VANILLA = arg[1] or "mods/backport", arg[2] or "tools/data/vanilla_195.json"
package.path = MOD .. "/scripts/?.lua;" .. MOD .. "/tests/?.lua;" .. package.path
local Mock = require("mock_lce")
local L = Mock.new({vanilla = Mock.vanilla_names(VANILLA)})
_G.lce, _G.BACKPORT = L.lce, nil
_G.NO_JAVA_PARITY = os.getenv("NO_JAVA_PARITY") ~= nil   -- the generator needs the registry without its own output
dofile(MOD .. "/scripts/main.lua")

local function esc(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    local m = {['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\t'] = '\\t', ['\r'] = '\\r'}
    return m[c] or ("\\u%04x"):format(c:byte())
  end) .. '"'
end
local function enc(v)
  local t = type(v)
  if t == "nil" then return "null" elseif t == "boolean" then return tostring(v)
  elseif t == "number" then return math.type(v) == "integer" and tostring(v) or ("%.6g"):format(v)
  elseif t == "string" then return esc(v)
  elseif t == "table" then
    if #v > 0 or next(v) == nil then
      local o = {}
      for i, x in ipairs(v) do o[i] = enc(x) end
      return "[" .. table.concat(o, ",") .. "]"
    end
    local ks = {}
    for k in pairs(v) do ks[#ks + 1] = k end
    table.sort(ks, function(a, b) return tostring(a) < tostring(b) end)
    local o = {}
    for _, k in ipairs(ks) do
      if type(v[k]) ~= "function" then o[#o + 1] = esc(tostring(k)) .. ":" .. enc(v[k]) end
    end
    return "{" .. table.concat(o, ",") .. "}"
  end
  return "null"
end
local function hex(s) return (s:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end

local tex = {}
for _, d in ipairs(L.reg.texture or {}) do
  tex[#tex + 1] = '{"key":' .. esc(d.key) .. ',"atlas":' .. esc(d.atlas) .. ',"frametime":' .. tostring(d.frametime or 0) .. ',"rgba":"' .. hex(d.rgba) .. '"}'
end
local models = {}
for _, d in ipairs(L.reg.model or {}) do
  models[#models + 1] = enc({block = d.block, layer = d.layer or "cutout", item = d.item, tint = d.tint, variant = d.variant, x = d.x, y = d.y, json = d.model.json})
end
local blocks, items = {}, {}
for _, d in ipairs(L.reg.block or {}) do blocks[#blocks + 1] = enc(d) end
for _, d in ipairs(L.reg.item or {}) do items[#items + 1] = enc(d) end
local recipes, smelts, ents = {}, {}, {}
for _, d in ipairs(L.reg.entity or {}) do
  local e = {}
  for k, v in pairs(d) do if type(v) ~= "function" and k ~= "behaviour" then e[k] = v end end
  ents[#ents + 1] = enc(e)
end
for _, d in ipairs(L.reg.recipe or {}) do   -- cells are a 3-wide grid with holes: write all nine, false for an empty one
  local c = {}
  for i = 1, 9 do c[i] = d.cells[i] or false end
  if d.shapeless then c = {} for i = 1, #d.cells do c[i] = d.cells[i] end end
  local e = {} for k, v in pairs(d) do e[k] = v end
  e.cells = c
  recipes[#recipes + 1] = enc(e)
end
for _, d in ipairs(L.reg.smelting or {}) do smelts[#smelts + 1] = enc(d) end
local misc = {}
for _, kind in ipairs({"enchantment", "effect", "potion", "brewing", "worldgen", "harvest"}) do
  local l = {}
  for _, d in ipairs(L.reg[kind] or {}) do l[#l + 1] = enc(d) end
  misc[#misc + 1] = '"' .. kind .. 's":[' .. table.concat(l, ",\n") .. ']'
end
-- Enchantments register only where their feature is on (the game lists every registered one), so read them from the feature files
do
  local C = require("lib.catalog")
  local l = {}
  for _, path in ipairs(C.FEATURES) do
    local ok, def = pcall(require, "updates." .. path:gsub("/", "."))
    if ok and type(def) == "table" then
      local consts = {}
      for k, v in pairs(def) do if type(v) == "number" then consts[k] = v end end
      for _, e in ipairs(def.enchantments or {}) do local c = {} for k, v in pairs(e) do c[k] = v end c.consts = consts l[#l + 1] = enc(c) end
    end
  end
  misc[#misc + 1] = '"enchantment_defs":[' .. table.concat(l, ",\n") .. ']'
end
io.write('{"textures":[', table.concat(tex, ",\n"), '],\n"models":[', table.concat(models, ",\n"), '],\n"blocks":[', table.concat(blocks, ",\n"),
  '],\n"items":[', table.concat(items, ",\n"), '],\n"recipes":[', table.concat(recipes, ",\n"), '],\n"smelting":[', table.concat(smelts, ",\n"), '],\n"entities":[', table.concat(ents, ",\n"), '],\n', table.concat(misc, ",\n"), '}\n')
for _, r in ipairs(L.refusals) do io.stderr:write("REFUSED " .. r .. "\n") end
io.stderr:write(("%d textures, %d models, %d blocks, %d items\n"):format(#tex, #models, #blocks, #items))
