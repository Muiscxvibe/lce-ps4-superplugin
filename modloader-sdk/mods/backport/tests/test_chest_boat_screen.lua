-- Chest boat storage survives the real Screens 1.1 close callback contract.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local feature = require("updates.wild.chest_boats")
local entity_tags, screens, slot_tags, next_screen = {boat = {"backport:cbBirch"}}, {}, {}, 0
local active_close, lost_close, screen_minor = nil, false, 1
local logs = {}
local player = {sneaking = true, x = 10, y = 64, z = 10}
local callbacks = {}
lce = {
  extension_version = function(name, major, minor)
    if name == "lce:screens" and major == 1 and minor <= screen_minor then return 1, screen_minor end
  end,
  resolve_item = function(key) return key == "backport:birch_chest_boat" and 300 or -1 end,
  player = {state = function() return player end},
  world = {nearby = function() return {{entity = "boat", key = "minecraft:boat", x = 10, y = 63, z = 10}} end},
  spawn_entity = function() return 0, "carrier" end,
  entity = {mount = function() return 0 end},
  schedule = function(_, fn) fn(); return 0 end,
  nbt = {
    get = function(target, key)
      if type(target) == "table" and target.screen then return slot_tags[target.screen][target.slot] or "", 0 end
      if target == "boat" and key == "Tags" then
        local out = {}; for _, tag in ipairs(entity_tags.boat) do out[#out + 1] = '"' .. tag .. '"' end
        return "{Tags:[" .. table.concat(out, ",") .. "]}"
      end
    end,
    merge = function(target, text)
      if target == "boat" then
        entity_tags.boat = {}
        for tag in text:gmatch('"(.-)"') do entity_tags.boat[#entity_tags.boat + 1] = tag end
        return 0
      end
      if type(target) == "table" and target.screen then
        slot_tags[target.screen][target.slot] = (slot_tags[target.screen][target.slot] or "") .. text
        return 0
      end
      return -1
    end,
  },
  screen = {
    open = function(desc)
      next_screen = next_screen + 1
      screens[next_screen] = {desc = desc, closed = false, slots = {}}
      slot_tags[next_screen] = {}
      return next_screen, 0
    end,
    set = function(id, slot, item, aux, count)
      local s = screens[id]
      if not s or (s.closed and active_close ~= id) then return -10 end
      s.slots[slot] = count > 0 and {item = item, aux = aux, count = count} or nil
      slot_tags[id][slot] = nil
      return 0
    end,
    get = function(id, slot)
      local s = screens[id]
      if not s or (s.closed and (active_close ~= id or lost_close)) then return nil, -10 end
      return s.slots[slot], 0
    end,
  },
  log = function(message) logs[#logs + 1] = message end,
}
local ctx = {live = function() return true end, on = function(name, fn) callbacks[name] = fn end}
feature.behaviour(ctx)

local function interact()
  return callbacks.EntityInteract({entity = "boat", attacker = player})
end
assert(interact() == true and screens[1], "Screens 1.1 opens the chest boat")
local first = screens[1]
lce.screen.set(1, 4, 310, 0, 7)
lce.nbt.merge({screen = 1, slot = 4}, '{display:{Name:"Marked cargo"}}')
first.desc.on_click({screen = 1, player = player})
first.closed = true
active_close = 1
first.desc.on_close({screen = 1, player = player, reason = 0})
active_close = nil
local saved = require("lib.entity_data").get_map("boat", "cbi")
local item, aux, count, tag = feature.unpack_slot(saved["4"])
assert(item == 310 and aux == 0 and count == 7 and tag and tag:find("Marked cargo", 1, true),
  "owner close reads and persists the real stack and its metadata after the menu is marked closed")

-- A LOST close cannot read its slots. It must leave the last saved cargo alone rather than save an empty boat.
assert(interact() == true and screens[2], "the boat reopens after a normal close")
lce.screen.set(2, 5, 311, 2, 1)
screens[2].closed = true
lost_close = true
screens[2].desc.on_close({screen = 2, player = nil, reason = 2})
lost_close, active_close = false, nil
local still_saved = require("lib.entity_data").get_map("boat", "cbi")
assert(still_saved["4"] == saved["4"] and still_saved["5"] == nil,
  "LOST close cannot replace saved contents with an unreadable empty screen")

screen_minor = 0
assert(interact() == true and screens[3] == nil,
  "older Screens APIs do not open a storage window whose close callback cannot save its slots")
assert(logs[#logs] == "backport: chest boat requires lce:screens 1.1 close-time slot access")
print("chest boat screen: ok")
