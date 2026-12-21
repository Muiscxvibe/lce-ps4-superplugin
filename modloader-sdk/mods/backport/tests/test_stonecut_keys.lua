-- every stonecutting recipe key fits the registry (LCE_MAX_KEY 64 incl. NUL) and is unique; run from modloader-sdk
package.path = "mods/backport/scripts/?.lua;" .. package.path
local S = require("lib.stonecut")
local DATA = require("lib.stonecut_data")
local seen, total, long = {}, 0, 0
for owner in pairs(DATA) do
  for _, r in ipairs(S.recipes(owner)) do
    total = total + 1
    assert(#r.key <= 63, "key too long: " .. r.key)
    assert(not seen[r.key], "duplicate key: " .. r.key)
    seen[r.key] = true
    if not r.key:find("_stonecutting$") then long = long + 1 end
  end
end
assert(total >= 300, "stonecutting rows missing")
print(("stonecut keys: %d recipes, %d shortened, all <= 63 bytes and unique"):format(total, long))
