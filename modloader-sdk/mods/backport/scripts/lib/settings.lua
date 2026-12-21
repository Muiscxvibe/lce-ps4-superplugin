-- Toggle resolution: which features are available right now. Pure Lua; the host tests drive it with fake readers.
-- Settings never decide what is registered (registry.lua registers everything), so they apply without a restart.
local S = {}

S.MASTER = "backport.enabled"
function S.update_key(id) return "update." .. id end
function S.feature_key(id) return "feature." .. id end

-- defs: ordered feature definitions (a feature comes after the ones it needs).
-- read(key, default) -> value (lce.store.config).
-- Returns master, active (ordered ids), is_active[id], state[id] = {status, reason}, hash.
function S.resolve(defs, read)
  local plan = {master = read(S.MASTER, false) == true, active = {}, is_active = {}, state = {}}
  for _, def in ipairs(defs) do
    local st
    if not plan.master then st = {status = "off", reason = "master switch"}
    elseif read(S.update_key(def.update), true) ~= true then st = {status = "off", reason = "update off"}
    elseif read(S.feature_key(def.id), true) ~= true then st = {status = "off", reason = "feature off"}   -- every feature is on with the main switch
    else
      for _, need in ipairs(def.needs or {}) do
        if not plan.is_active[need] then st = {status = "off", reason = "needs " .. need}; break end
      end
      if not st then
        st = {status = "active"}
        plan.is_active[def.id] = true
        plan.active[#plan.active + 1] = def.id
      end
    end
    plan.state[def.id] = st
  end
  plan.hash = S.hash(plan.active)
  return plan
end

-- FNV-1a over the sorted active ids: the profile a server and its players compare (README §4).
function S.hash(ids)
  local sorted = {}
  for i, v in ipairs(ids) do sorted[i] = v end
  table.sort(sorted)
  local h, text = 2166136261, table.concat(sorted, ",")
  for i = 1, #text do
    h = ((h ~ text:byte(i)) * 16777619) & 0xffffffff
  end
  return string.format("%08x", h)
end

return S
