-- Named values kept in an entity's scoreboard Tags ("<name>=<value>", the value ASCII without quotes), so a mob mod's state is saved with the entity and read back
-- after a load. get(h, name) -> string | nil; set(h, name, value | nil) replaces (nil removes) that one tag and keeps the others. Needs lce.nbt (get + merge).
local T = {}
local function parts_without(h, name)
  local text = lce.nbt.get(h, "Tags")
  local parts = {}
  for t in (type(text) == "string" and text or ""):gmatch('"(.-)"') do
    if t:sub(1, #name + 1) ~= name .. "=" then parts[#parts + 1] = '"' .. t:gsub('"', "") .. '"' end
  end
  return parts
end
function T.get(h, name)
  if not (lce.nbt and lce.nbt.get) then return nil end
  local text = lce.nbt.get(h, "Tags")
  for t in (type(text) == "string" and text or ""):gmatch('"(.-)"') do
    local v = t:match("^" .. name:gsub("%p", "%%%0") .. "=(.*)$")
    if v then return v end
  end
  return nil
end
function T.set(h, name, value)
  if not (lce.nbt and lce.nbt.get and lce.nbt.merge) then return false end
  local parts = parts_without(h, name)
  if value ~= nil then parts[#parts + 1] = '"' .. name .. "=" .. tostring(value):gsub('"', "") .. '"' end
  lce.nbt.merge(h, "{Tags:[" .. table.concat(parts, ",") .. "]}")
  return true
end
return T
