-- Guard the Backport feature catalog against importing test/demo packages.
-- Example Ruby ore mods remain in examples/ and must never become Backport defs.
local MOD = arg[1] or "mods/backport"
local VANILLA = arg[2] or "tools/data/vanilla_195.json"
package.path = MOD .. "/scripts/?.lua;" .. MOD .. "/tests/?.lua;" .. package.path
local Mock = require("mock_lce")
lce = Mock.new({vanilla = Mock.vanilla_names(VANILLA)}).lce
local C = require("lib.catalog")

local function clean(value, where)
  if type(value) ~= "string" then return end
  for token in value:lower():gmatch("[a-z0-9]+") do
    assert(token ~= "ruby" and token ~= "tester" and token ~= "test" and token ~= "demo",
      ("tester-only token %q found in %s (%s)"):format(token, where, value))
  end
end

local paths, ids = {}, {}
for _, update in ipairs(C.UPDATES) do
  clean(update.id, "update group id")
  clean(update.name, "update group name")
end
for _, path in ipairs(C.FEATURES) do
  clean(path, "catalog path")
  assert(not paths[path], "duplicate feature path: " .. path)
  paths[path] = true
  local d = require("updates." .. path:gsub("/", "."))
  clean(d.id, "feature id")
  assert(not ids[d.id], "duplicate feature id: " .. d.id)
  ids[d.id] = true
  for _, list in pairs({d.items, d.blocks, d.late_blocks, d.entities, d.recipes, d.smelting, d.worldgen, d.textures}) do
    for _, row in ipairs(list or {}) do
      for _, field in ipairs({"key", "name", "id", "result", "item", "block"}) do
        clean(row[field], d.id .. " content " .. field)
      end
    end
  end
end
print(("Backport tester-content guard passed (%d catalog features)"):format(#C.FEATURES))
