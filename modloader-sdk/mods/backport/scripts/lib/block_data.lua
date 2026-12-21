-- Persistent data for blocks (what a vanilla block entity keeps in NBT): lce.store, world scope, one key per 16x16 chunk column
-- and dimension, "bd:<dim>:<cx>:<cz>" -> {["x,y,z"] = {field = value}}. The values stay small (8 KiB a key, 64 KiB a world file), so
-- a block keeps a few numbers, not a list. A write that the store refuses (full) returns false.
local M = {}
-- a dimension as the game's number (0 overworld, -1 nether, 1 end); some APIs give its name instead
local DIM = {overworld = 0, nether = -1, the_nether = -1, ["end"] = 1, the_end = 1}
local function dimnum(dim)
  if type(dim) == "number" then return dim // 1 end
  if type(dim) == "string" then return DIM[dim:gsub("^minecraft:", "")] or tonumber(dim) or 0 end
  return 0
end
M.dimnum = dimnum
local function ckey(dim, x, z) return ("bd:%d:%d:%d"):format(dimnum(dim), x >> 4, z >> 4) end
local function pkey(x, y, z) return x .. "," .. y .. "," .. z end

function M.get(dim, x, y, z, field, default)
  local col = lce.store.get(ckey(dim, x, z))
  local e = col and col[pkey(x, y, z)]
  local v = e and e[field]
  if v == nil then return default end
  return v
end
function M.entry(dim, x, y, z)
  local col = lce.store.get(ckey(dim, x, z))
  return col and col[pkey(x, y, z)]
end
-- Commit a complete block record in one store operation. Keep the old
-- column unchanged if a size limit prevents the write.
function M.replace(dim, x, y, z, entry)
  local k = ckey(dim, x, z)
  local col = {}
  for pos, record in pairs(lce.store.get(k) or {}) do col[pos] = record end
  col[pkey(x, y, z)] = entry
  return lce.store.set(k, next(col) and col or nil)
end
function M.set(dim, x, y, z, field, value)
  local k = ckey(dim, x, z)
  local col = lce.store.get(k) or {}
  local p = pkey(x, y, z)
  local e = col[p] or {}
  e[field] = value
  if next(e) == nil then col[p] = nil else col[p] = e end
  if next(col) == nil then return lce.store.set(k, nil) end
  col[p] = col[p]
  return lce.store.set(k, col)
end
function M.remove(dim, x, y, z)
  local k = ckey(dim, x, z)
  local col = lce.store.get(k)
  if not col or col[pkey(x, y, z)] == nil then return true end
  col[pkey(x, y, z)] = nil
  if next(col) == nil then return lce.store.set(k, nil) end
  return lce.store.set(k, col)
end
-- every block of a dimension that has `field`: fn(x, y, z, value)
function M.each(dim, field, fn)
  local prefix = ("bd:%d:"):format(dimnum(dim))
  for _, k in ipairs(lce.store.keys() or {}) do
    if k:sub(1, #prefix) == prefix then
      for p, e in pairs(lce.store.get(k) or {}) do
        if e[field] ~= nil then
          local x, y, z = p:match("^(-?%d+),(-?%d+),(-?%d+)$")
          if x then fn(tonumber(x), tonumber(y), tonumber(z), e[field]) end
        end
      end
    end
  end
end
return M
