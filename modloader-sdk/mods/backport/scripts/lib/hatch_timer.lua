-- One persistent deadline per egg position. Random block ticks discover old saves,
-- while game time drives the actual hatching. A refusal retries after a second.
local BD = require("lib.block_data")
local Levels = require("lib.levels")
local M = {}
local function pos(level, x, y, z) return tostring(level) .. ":" .. x .. "," .. y .. "," .. z end
local function now()
  local w = lce.world.state()
  return w and w.game_time or 0
end
function M.new(ctx, field, delay, advance)
  local pending, earliest = {}, math.huge
  local function remember(level, x, y, z, dim, due)
    pending[pos(level, x, y, z)] = {level = level, x = x, y = y, z = z, dim = dim, due = due}
    earliest = math.min(earliest, due)
  end
  local function forget(k, r)
    pending[k] = nil
    BD.set(r.dim, r.x, r.y, r.z, field, nil)
  end
  Levels.on_new(function(level, dim)
    if not ctx.live() then return end
    BD.each(dim, field, function(x, y, z, due)
      if type(due) == "number" then remember(level, x, y, z, dim, due) end
    end)
  end)
  ctx.on("WorldUnload", function() pending, earliest = {}, math.huge end)
  local function cancel(e)
    if not next(pending) then return end
    local k = pos(e.level, e.x, e.y, e.z)
    if pending[k] then forget(k, pending[k]) end
  end
  ctx.on("BlockBroken", cancel)
  local function schedule(level, x, y, z, discover)
    local dim = Levels.touch(level) or 0
    if discover and pending[pos(level, x, y, z)] then return end
    local due = now() + delay(level, x, y, z)
    remember(level, x, y, z, dim, due)
    BD.set(dim, x, y, z, field, due)
  end
  ctx.on("ServerTick", function()
    if not next(pending) or not ctx.live() then return end
    local t = now()
    if t < earliest then return end
    earliest = math.huge
    for k, r in pairs(pending) do
      if t >= r.due then
        local st = lce.block_state(r.level, r.x, r.y, r.z)
        local id = not st and lce.get_block(r.level, r.x, r.y, r.z)
        if not st and (not id or id < 0) then r.due = t + 20
        elseif not st then forget(k, r)
        else
          local result = advance(r.level, r.x, r.y, r.z, st.key)
          if result == "retry" then r.due = t + 20
          elseif result == "next" then schedule(r.level, r.x, r.y, r.z)
          else forget(k, r) end
        end
      end
      if pending[k] then earliest = math.min(earliest, pending[k].due) end
    end
  end)
  return schedule, cancel
end
return M
