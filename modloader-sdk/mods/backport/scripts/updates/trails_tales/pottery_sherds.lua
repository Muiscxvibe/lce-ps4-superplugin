-- Java 1.20 pottery sherds (23): the items the brush finds in archaeology blocks and that decorated pots take as faces. Plain stack-of-64 items with
-- Java's pictures (item/<name>_pottery_sherd); their loot weights are in archaeology.lua, their use is lib/pottery.lua / decorated_pot.lua.
local art = require("lib.art")
local A = art.c
local NAMES = {"angler", "archer", "arms_up", "blade", "brewer", "burn", "danger", "explorer", "flow", "friend", "guster", "heart", "heartbreak", "howl",
               "miner", "mourner", "plenty", "prize", "scrape", "sheaf", "shelter", "skull", "snort"}
local def = {
  id = "pottery_sherds", update = "trails_tales", java = "1.20", title = "Pottery sherds", default = true,
  textures = {}, items = {},
}
local function pic(i)   -- a clay shard with the pattern's mark (own art; the importer replaces it with Java's picture)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      local inside = x >= 2 and x <= 13 and y >= 2 and y <= 13 and not ((x < 4 and y < 4) or (x > 11 and y > 11))
      local mark = inside and (x + y * 3 + i) % 7 == 0
      row[#row + 1] = inside and (mark and "d" or ((x + y) % 5 == 0 and "l" or "m")) or "."
    end
    rows[#rows + 1] = table.concat(row)
  end
  return art.paint(rows, {m = A(0xa8634a), l = A(0xbb7658), d = A(0x6a3b2a)})
end
local function title(n) return (n:gsub("_", " "):gsub("(%a)([%w]*)", function(a, b) return a:upper() .. b end)) end
def.NAMES = NAMES
for i, n in ipairs(NAMES) do
  local key = "backport:" .. n .. "_pottery_sherd"
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = pic(i)}
  def.items[#def.items + 1] = {key = key, name = title(n) .. " Pottery Sherd", texture = key, creative_tab = "minecraft:materials"}
end
return def
