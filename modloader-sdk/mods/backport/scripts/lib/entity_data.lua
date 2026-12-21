-- Persistent per-entity flags for mod entities: Entity scoreboard tags. The 1.95 save writes only the fields it knows, but "Tags" (a std::set of wide
-- strings at Entity +0x360) is saved by Entity::saveWithoutId and read back by Entity::load (at most 1024), so a flag is the tag "backport:<name>".
-- (The UUID is not a usable key: 1.95 saves a "UUID" value, not the UUIDMost / UUIDLeast pair.) lce.nbt.merge replaces a list wholesale, so the
-- current tags are read first and the flag added to them.
local E = {}
local PREFIX = "backport:"
local function tags(entity)
  if not (lce.nbt and lce.nbt.get) then return nil end
  local text = lce.nbt.get(entity, "Tags")
  if type(text) ~= "string" then return {} end
  local out = {}
  for t in text:gmatch('"(.-)"') do out[#out + 1] = t end
  return out
end
local function write(entity, list)
  local parts = {}
  for _, t in ipairs(list) do parts[#parts + 1] = '"' .. t:gsub('"', "") .. '"' end
  local rc = lce.nbt.merge(entity, "{Tags:[" .. table.concat(parts, ",") .. "]}")
  return rc == 0 or rc == true
end
function E.get(entity, name)
  local list = tags(entity)
  if not list then return nil end
  for _, t in ipairs(list) do if t == PREFIX .. name then return true end end
  return nil
end
function E.set(entity, name, value)
  local list = tags(entity)
  if not list then return false end
  local kept, had = {}, false
  for _, t in ipairs(list) do if t == PREFIX .. name then had = true else kept[#kept + 1] = t end end
  if value then kept[#kept + 1] = PREFIX .. name end
  if (value and had) or (not value and not had) then return true end
  return write(entity, kept)
end
-- the text after "backport:<prefix>" of the first tag that starts so (a value kept in a tag: "wv3"), or nil
function E.find(entity, prefix)
  local list = tags(entity)
  if not list then return nil end
  local want = PREFIX .. prefix
  for _, t in ipairs(list) do if t:sub(1, #want) == want then return t:sub(#want + 1) end end
  return nil
end
-- remember a value under the prefix (replaces an earlier one); value nil removes it
function E.put(entity, prefix, value)
  local list = tags(entity)
  if not list then return false end
  local want, kept = PREFIX .. prefix, {}
  for _, t in ipairs(list) do if t:sub(1, #want) ~= want then kept[#kept + 1] = t end end
  if value ~= nil then kept[#kept + 1] = want .. tostring(value) end
  return write(entity, kept)
end
-- every value stored under "<prefix><key>" as a table key -> text, and replace them all at once: E.get_map(entity, "cbi") / E.set_map(entity, "cbi", {["0"] = "5,0,3", ...})
function E.get_map(entity, prefix)
  local list = tags(entity)
  if not list then return nil end
  local want, out = PREFIX .. prefix, {}
  for _, t in ipairs(list) do
    if t:sub(1, #want) == want then
      local k, v = t:sub(#want + 1):match("^([^=]+)=(.*)$")
      if k then out[k] = v end
    end
  end
  return out
end
function E.set_map(entity, prefix, map)
  local list = tags(entity)
  if not list then return false end
  local want, kept = PREFIX .. prefix, {}
  for _, t in ipairs(list) do if t:sub(1, #want) ~= want then kept[#kept + 1] = t end end
  local keys = {}
  for k in pairs(map) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do kept[#kept + 1] = want .. k .. "=" .. map[k] end
  return write(kept and entity or entity, kept)
end
function E.forget(entity, name) return E.set(entity, name, nil) end
return E
