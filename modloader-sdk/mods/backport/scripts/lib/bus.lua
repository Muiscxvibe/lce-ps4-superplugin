-- One lce.subscribe per event (the SDK keeps one callback per event and mod) fanned out to every feature.
-- A handler error is logged and does not stop the other handlers. Any handler returning true cancels.
local B = {}
B.__index = B

function B.new(log)
  return setmetatable({handlers = {}, order = {}, log = log, errors = 0}, B)
end

function B:on(event, owner, fn)
  local list = self.handlers[event]
  if not list then list = {}; self.handlers[event] = list; self.order[#self.order + 1] = event end
  list[#list + 1] = {owner = owner, fn = fn}
end

function B:dispatch(event, e)
  local cancel = false
  for _, h in ipairs(self.handlers[event] or {}) do
    local ok, r = pcall(h.fn, e)
    if not ok then
      self.errors = self.errors + 1
      if self.log and self.errors <= 20 then self.log(("BACKPORT %s error in %s: %s"):format(h.owner, event, tostring(r))) end
    elseif r == true then
      cancel = true
    end
  end
  return cancel
end

-- Subscribe once per event that has handlers. Returns the number of subscriptions made.
function B:install(subscribe)
  local n = 0
  for _, event in ipairs(self.order) do
    local ok, status = subscribe(event, function(e) return self:dispatch(event, e) end)
    if ok == false and self.log then self.log(("BACKPORT subscribe %s refused (status %s)"):format(event, tostring(status))) end
    n = n + 1
  end
  return n
end

return B
