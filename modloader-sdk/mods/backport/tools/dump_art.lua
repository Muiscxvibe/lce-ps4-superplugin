-- Prints every art entry as "<name> <2048 hex chars>" (lua54 tools/dump_art.lua <scripts dir>).
package.path = arg[1] .. "/?.lua;" .. package.path
local A = require("lib.art")
for _, mod in ipairs({"art.items", "art.blocks"}) do
  local m = require(mod)
  local names = {}
  for k, v in pairs(m) do if type(v) == "table" and v.rows and v.pal then names[#names + 1] = k end end
  table.sort(names)
  for _, k in ipairs(names) do
    local s = A.rgba(m[k])
    io.write(mod:sub(5), "/", k, " ", (s:gsub(".", function(ch) return string.format("%02x", ch:byte()) end)), "\n")
  end
end
