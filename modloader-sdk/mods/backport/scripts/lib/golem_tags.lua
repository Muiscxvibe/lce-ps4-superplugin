-- Safely classify chest slots before the scalar container API moves them.
-- It cannot carry item tags, so uncertain or tagged occupied slots fail closed.
local T = {}

local function deny(slots, tagged)
  for _, s in pairs(slots) do
    if s.count > 0 then
      s.tag_verified = false
      if tagged then s.tagged = true end
    end
  end
  return slots
end

function T.annotate(api, target, slots, size)
  if size > 27 or not (api and api.nbt and api.nbt.value and api.nbt.get) then
    return deny(slots)
  end
  local ok, length, rc = pcall(api.nbt.value, target, "Items[#]")
  if not ok or rc ~= 0 or type(length) ~= "number" or length < 0 or length > size then
    return deny(slots)
  end

  local found = {}
  for entry = 0, length - 1 do
    local path = ("Items[%d]"):format(entry)
    local slot_ok, slot, slot_rc = pcall(api.nbt.value, target, path .. "/Slot")
    if slot_ok and slot_rc == 0 and type(slot) == "number" and slots[slot] and slots[slot].count > 0 then
      local s = slots[slot]
      if found[slot] then
        s.tag_verified = false
      else
        local tag_ok, tag, tag_rc = pcall(api.nbt.get, target, path .. "/tag")
        if tag_ok and tag_rc == 0 and type(tag) == "string" then
          s.tagged, s.tag_verified = tag ~= "{}" and tag ~= "", true
        elseif tag_ok and tag == nil and tag_rc == -10 then
          s.tagged, s.tag_verified = false, true
        else
          s.tag_verified = false
        end
      end
      found[slot] = true
    end
  end
  for _, slot in ipairs((function()
    local keys = {}
    for i, s in pairs(slots) do if s.count > 0 then keys[#keys + 1] = i end end
    return keys
  end)()) do
    if not found[slot] then slots[slot].tag_verified = false end
  end
  return slots
end

-- A joined chest's native container uses 0..53 while each ChestBlockEntity's
-- NBT uses local slots 0..26. Verify both BE lists and their combined item
-- totals; slot order and the left/right choice then cannot cause a false
-- plain-stack classification. Neighbor selection is by reciprocal 54-slot
-- containers, so it works for all facings and rejects absent/ambiguous halves.
local function half_contents(api, target)
  local function value(path)
    local ok, v, rc = pcall(api.nbt.value, target, path)
    if not ok or rc ~= 0 then return nil end
    return v
  end
  local length = value("Items[#]")
  if type(length) ~= "number" or length < 0 or length > 27 then return nil end
  local totals, slots, has_tag = {}, {}, false
  for entry = 0, length - 1 do
    local path = ("Items[%d]"):format(entry)
    local slot, id = value(path .. "/Slot"), value(path .. "/id")
    local aux, count = value(path .. "/Damage"), value(path .. "/Count")
    if type(slot) ~= "number" or slot < 0 or slot >= 27 or slots[slot] or
       type(id) ~= "number" or id < 1 or type(aux) ~= "number" or type(count) ~= "number" or count < 1 then return nil end
    local tag_ok, tag, tag_rc = pcall(api.nbt.get, target, path .. "/tag")
    if tag_ok and tag_rc == 0 and type(tag) == "string" then
      if tag ~= "{}" and tag ~= "" then has_tag = true end
    elseif not (tag_ok and tag == nil and tag_rc == -10) then
      return nil
    end
    slots[slot] = true
    local key = id .. "," .. aux
    totals[key] = (totals[key] or 0) + count
  end
  return totals, has_tag
end

function T.annotate_pair(api, level, x, y, z, id, slots, size, get_block, container_size)
  if size ~= 54 or not (api and api.nbt and api.nbt.value and api.nbt.get and get_block and container_size) then
    return deny(slots)
  end
  local partner
  for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
    local px, pz = x + d[1], z + d[2]
    if get_block(px, y, pz) == id and container_size(px, y, pz) == 54 then
      if partner then return deny(slots) end
      partner = {x = px, y = y, z = pz}
    end
  end
  if not partner then return deny(slots) end
  local here, here_tag = half_contents(api, {x = x, y = y, z = z})
  local there, there_tag = half_contents(api, partner)
  if not here or not there then return deny(slots) end
  local combined, tagged = {}, false
  for key, count in pairs(here) do combined[key] = count end
  for key, count in pairs(there) do combined[key] = (combined[key] or 0) + count end
  -- A tag in either half means combined slot indices cannot safely identify
  -- which native slot owns it; refuse this whole mixed inventory.
  tagged = here_tag or there_tag
  local actual = {}
  for _, s in pairs(slots) do
    if s.count > 0 then
      local key = s.item .. "," .. s.aux
      actual[key] = (actual[key] or 0) + s.count
    end
  end
  for key, count in pairs(combined) do if actual[key] ~= count then return deny(slots, tagged) end end
  for key, count in pairs(actual) do if combined[key] ~= count then return deny(slots, tagged) end end
  for _, s in pairs(slots) do
    if s.count > 0 then s.tagged, s.tag_verified = tagged, true end
  end
  if tagged then return deny(slots, true) end
  return slots
end

return T
