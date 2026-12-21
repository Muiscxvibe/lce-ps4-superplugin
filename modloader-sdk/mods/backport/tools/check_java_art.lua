-- Usage: after tools/import_java_art.py, from modloader-sdk/: build/host/backport/lua54 mods/backport/tools/check_java_art.lua
-- Every texture key of every feature (and the shared palettes) must have a Java picture in art/java.lua.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local ok, java = pcall(require, "art.java")
if not ok then print("no art/java.lua"); os.exit(1) end
local C = require("lib.catalog")
local shared = require("shared.blocks")
local missing, n = {}, 0
local function check(t)
  n = n + 1
  local want = t.atlas == "armor" and 8192 or 1024
  if type(java[t.key]) ~= "string" or #java[t.key] % want ~= 0 or #java[t.key] < want then missing[#missing + 1] = t.key .. " (" .. t.atlas .. ")" end
end
local defs = {}
for _, p in ipairs(C.FEATURES) do defs[#defs + 1] = require("updates." .. p:gsub("/", ".")) end
require("lib.java_parity").apply(defs)   -- the pictures of the Java models and item icons
for _, d in ipairs(defs) do
  for _, t in ipairs(d.textures or {}) do check(t) end
end
for _, name in ipairs({"copper_palette", "tuff_palette"}) do
  for _, t in ipairs(shared[name].textures) do check(t) end
end
print(n .. " textures, " .. #missing .. " without a Java picture")
table.sort(missing)
for _, k in ipairs(missing) do print("  " .. k) end
