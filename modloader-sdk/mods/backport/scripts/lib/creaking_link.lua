-- The link between a creaking heart (garden_awakens/creaking_heart.lua) and the creakings it spawned (garden_awakens/creaking.lua):
--   bound[entity] = "x,y,z"   the heart a creaking is bound to (its home): while bound it takes no damage (Java: it is hurt only by the
--                             heart tearing down), a hit calls the heart's hurt hook (resin spreads)
--   hearts[pos]   = {level, x, y, z, entity}   the creaking a heart keeps (at most one)
local M = {bound = {}, hearts = {}, hooks = {}}

function M.key(x, y, z) return x .. "," .. y .. "," .. z end
function M.bind(entity, h) M.bound[entity] = M.key(h.x, h.y, h.z); h.entity = entity end
function M.unbind(entity)
  local k = M.bound[entity]
  M.bound[entity] = nil
  local h = k and M.hearts[k]
  if h and h.entity == entity then h.entity = nil end
end
-- A bound creaking was hit: tell the heart (Java CreakingHeartBlockEntity.creakingHurt). Returns true when it was bound.
function M.hurt(entity)
  local k = M.bound[entity]
  if not k then return false end
  local h = M.hearts[k]
  if h and M.hooks.hurt then M.hooks.hurt(h) end
  return true
end

return M
