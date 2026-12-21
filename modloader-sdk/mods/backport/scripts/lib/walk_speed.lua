-- One owner of the walk speed ability (lce.player.set_abilities walk_speed) for every feature that scales it (Swift Sneak, Soul Speed ...).
-- 1.95 has no movement_speed attribute modifiers, so each feature registers a multiplier under its own source name; the ability is the base
-- speed times the product of all live multipliers, and the base is put back when the last one is cleared. The ability is saved with the
-- player, so a value a crash left behind (the base times any product of the declared multipliers) is recognised and reset on the next clear.
local M = {BASE = 0.1}
local live = {}      -- player name -> {base = number, mult = {source -> multiplier}}
local declared = {}  -- source -> list of the multipliers it can write

-- the multipliers a source may write, for crash residue detection
function M.declare(source, multipliers) declared[source] = multipliers end

local function products()
  local set = {1.0}
  for _, list in pairs(declared) do
    local nxt = {}
    for _, p in ipairs(set) do
      nxt[#nxt + 1] = p
      for _, m in ipairs(list) do nxt[#nxt + 1] = p * m end
    end
    set = nxt
  end
  return set
end

-- true when speed is the base times a product of declared multipliers (and so not a value a player or another mod chose)
function M.is_ours(speed)
  if math.abs(speed - M.BASE) < 1e-4 then return false end
  for _, p in ipairs(products()) do if math.abs(speed - M.BASE * p) < 1e-4 then return true end end
  return false
end

local function product(entry)
  local p = 1.0
  for _, m in pairs(entry.mult) do p = p * m end
  return p
end

-- Set (multiplier) or clear (nil) one source's multiplier for a player. Returns true when the ability now matches.
function M.set(player, name, source, multiplier)
  local entry = live[name]
  if multiplier == nil then
    if not entry or entry.mult[source] == nil then return true end
    entry.mult[source] = nil
    if next(entry.mult) == nil then
      live[name] = nil
      return lce.player.set_abilities(player, {walk_speed = entry.base}) == 0
    end
    return lce.player.set_abilities(player, {walk_speed = entry.base * product(entry)}) == 0
  end
  if not entry then
    local a = lce.player.get_abilities(player)
    if not (a and a.walk_speed) then return false end
    entry = {base = M.is_ours(a.walk_speed) and M.BASE or a.walk_speed, mult = {}}
    live[name] = entry
  end
  if entry.mult[source] == multiplier then return true end
  entry.mult[source] = multiplier
  return lce.player.set_abilities(player, {walk_speed = entry.base * product(entry)}) == 0
end

function M.active(name, source) local e = live[name]; return e ~= nil and e.mult[source] ~= nil end
function M.any(name) return live[name] ~= nil end

-- a player nothing is scaling whose saved speed is one of ours: back to the base
function M.reset_residue(player, name)
  if live[name] then return end
  local a = lce.player.get_abilities(player)
  if a and a.walk_speed and M.is_ours(a.walk_speed) then lce.player.set_abilities(player, {walk_speed = M.BASE}) end
end

-- a player left: forget (the ability is saved with the player; the next join resets residue)
function M.forget(name) live[name] = nil end

return M
