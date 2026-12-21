-- Leaf decay as Java's LeavesBlock: leaves that are not persistent decay on a random tick when no log is within 6 leaves of them
-- (distance 7). Java keeps the distance as a block state updated on every neighbour change; the result is the same shortest path
-- through leaf blocks to a log, so it is computed here on the random tick instead (a breadth-first walk of at most 5 steps).
-- A tree grows `<leaf>_natural` leaves (lib/trees.lua); the leaf item a player places is the persistent block and never decays.
--   L.behaviour(ctx, natural)   natural = {[natural key] = {persistent = key, loot = {entries as the block's loot}}}
-- A decaying leaf drops its loot as Java's dropResources with no tool (sapling 5 percent, sticks 2 percent, ...).
local M = {}

M.LOG_WOODS = {"cherry", "mangrove", "pale_oak", "poplar"}
local STEP = {{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}}

M.ALL = {}   -- every feature's natural leaves: [natural key] = {persistent, loot}
local logs, leaves
local function sets()
  if logs then return end
  logs, leaves = {[17] = true, [162] = true}, {[18] = true, [161] = true}   -- stock logs and leaves
  local function add(set, key) local id = lce.resolve_block(key); if id and id > 0 then set[id] = true end end
  for _, w in ipairs(M.LOG_WOODS) do
    for _, k in ipairs({"_log", "_wood"}) do add(logs, "backport:" .. w .. k); add(logs, "backport:stripped_" .. w .. k) end
  end
  add(logs, "backport:bamboo_block"); add(logs, "backport:stripped_bamboo_block")
  for key, n in pairs(M.ALL) do add(leaves, key); add(leaves, n.persistent) end
end
function M.reset() logs, leaves = nil, nil end

-- true when a log is within 6 blocks of leaf-to-leaf walking (Java distance <= 6) of the leaf at x, y, z
function M.supported(level, x, y, z)
  local seen = {[x .. "," .. y .. "," .. z] = true}
  local frontier = {{x, y, z}}
  for _ = 0, 5 do   -- a leaf k steps away with a log beside it gives distance k + 1 (<= 6 for k <= 5)
    local nextf = {}
    for _, c in ipairs(frontier) do
      for _, s in ipairs(STEP) do
        local nx, ny, nz = c[1] + s[1], c[2] + s[2], c[3] + s[3]
        local k = nx .. "," .. ny .. "," .. nz
        if not seen[k] then
          seen[k] = true
          local v = lce.get_block(level, nx, ny, nz)
          if not v or v < 0 then return true end   -- unloaded: do not decay what cannot be read
          local id = v & 0xfff
          if logs[id] then return true end
          if leaves[id] then nextf[#nextf + 1] = {nx, ny, nz} end
        end
      end
    end
    frontier = nextf
    if #frontier == 0 then break end
  end
  return false
end

-- Decay has no tool: an entry that needs Silk Touch or shears is skipped, one that needs neither runs; `alt` entries run only when no earlier
-- entry of their chain dropped (the same rules the game's drop path applies, API 1.39).
function M.roll(entries, rand)
  rand = rand or math.random
  local out, dropped = {}, false
  for _, e in ipairs(entries or {}) do
    if not e.alt then dropped = false end
    local when = type(e.when) == "table" and e.when or {e.when}
    local ok = not (e.alt and dropped)
    for _, w in ipairs(when) do if w == "silk" or w == "shears" then ok = false end end
    if ok then
      local ppm = e.chance_ppm
      ppm = type(ppm) == "table" and ppm[1] or ppm
      if not ppm or ppm >= 1000000 or rand(1000000) <= ppm then
        local lo = e.min or 1
        local n = lo + ((e.max or lo) > lo and rand(0, (e.max or lo) - lo) or 0)
        out[#out + 1] = {item = e.item, n = n}
        dropped = true
      end
    end
  end
  return out
end

function M.behaviour(ctx, natural)
  for k, v in pairs(natural) do M.ALL[k] = v end
  M.reset()
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local n = st and natural[st.key]
    if not n then return end
    sets()
    if M.supported(e.level, e.x, e.y, e.z) then return end
    -- The support walk reads several cells; recheck the leaf before removing it
    -- so an intervening player placement is not cleared. A refused or silent
    -- setter must not award drops while the leaf remains.
    local current = lce.block_state(e.level, e.x, e.y, e.z)
    if not current or current.key ~= st.key or (current.data or 0) ~= (st.data or 0) then return end
    if lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0) ~= 0 then return end
    local after = lce.get_block(e.level, e.x, e.y, e.z)
    if not after or after < 0 or (after & 0xfff) ~= 0 then return end
    for _, d in ipairs(M.roll(n.loot)) do lce.drop_item(e.level, e.x, e.y, e.z, d.item, d.n) end
  end)
end

return M
