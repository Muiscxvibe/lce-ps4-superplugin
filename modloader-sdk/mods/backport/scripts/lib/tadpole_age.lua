-- Age in ticks, shared between tadpole growth and the bucket. Never keep a borrowed
-- spawn handle alive to write its tag on a later callback.
local ET = require("lib.etags")
local M = {age = {}}
local pending = {}
function M.reset()
  for h in pairs(M.age) do M.age[h] = nil end
  pending = {}
end
function M.save(h, age)
  M.age[h] = age
  ET.set(h, "bp_tpage", age)
end
function M.release(h, level, x, y, z, age)
  age = math.max(0, math.min(24000, age))
  if h then
    M.save(h, age)
  elseif age > 0 then
    -- Older hosts may return only a status. Limit inference to a short window in
    -- the same level and never overwrite an already tagged mob's age.
    pending[#pending + 1] = {level = level, x = x + 0.5, y = y, z = z + 0.5, age = age, ttl = 20}
  end
end
function M.tick()
  for i = #pending, 1, -1 do
    local q = pending[i]
    q.ttl = q.ttl - 1
    if q.ttl == 0 then table.remove(pending, i) end
  end
end
function M.get(e)
  local h = e.entity
  if M.age[h] then return M.age[h] end
  local age = tonumber(ET.get(h, "bp_tpage") or "")
  if not age then
    for i, q in ipairs(pending) do
      if q.level == e.level and (q.x-e.x)^2 + (q.y-e.y)^2 + (q.z-e.z)^2 <= 2.25 then
        table.remove(pending, i)
        M.save(h, q.age)
        return q.age
      end
    end
  end
  M.age[h] = age or 0
  return M.age[h]
end
return M
