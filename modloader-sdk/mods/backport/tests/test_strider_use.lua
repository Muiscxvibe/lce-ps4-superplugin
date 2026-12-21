package.path = "mods/backport/scripts/?.lua;" .. package.path
local S = require("updates.nether.strider")
local handlers, slots = {}, {}
local seen, kind, creative, running = false, "backport:strider", false, false
local boosts, charges, rods, tags = 0, 0, 0, 0
local mode = "normal"
local function stick() slots[40] = {item_id=51,count=1} end
stick()
lce = {
  world = {nearby = function() return seen and {{entity=1,key=kind}} or {} end},
  resolve_item = function() return 51 end,
  entity = {
    vehicle = function() return 1 end,
    boost = function() boosts=boosts+1; return not running end,
  },
  player = {
    SLOT = {OFFHAND=40},
    state = function() return {riding=true, selected_slot=0, gamemode=creative and 1 or 0} end,
    get_slot = function(_, slot) return slots[slot] end,
    damage_slot = function(_, slot, n)
      assert(slot == 40 and n == 1)
      charges = charges + 1
      if mode == "failed" then return false end
      if mode == "unreadable" then slots[slot] = nil
      elseif mode == "replaced" then slots[slot] = {item_id=8,count=1}
      elseif mode == "broken" then slots[slot] = {item_id=0,count=0} end
      return true
    end,
    set_slot = function(_, slot, k)
      assert(slot == 40 and k == "minecraft:fishing_rod")
      rods = rods + 1
      return 0
    end,
  },
  nbt = {
    get = function(t) assert(t.slot == 40); return "{custom:1}" end,
    merge = function(t,s) assert(t.slot == 40 and s == "{custom:1}"); tags = tags+1 end,
  }
}
S.behaviour({live=function() return true end, on=function(k,f) handlers[k]=f end})
local function use(hand) handlers.ItemUse({player=2, item_id=51, hand=hand or 1}) end
use()
seen = true
use(0)
assert(boosts == 0)
use()
assert(boosts == 1 and charges == 1)
running = true
use()
running, creative = false, true
use()
assert(boosts == 3 and charges == 1)
creative = false
for _,v in ipairs({"failed","unreadable","replaced","broken"}) do
  mode=v; stick(); use()
end
assert(rods == 1 and tags == 1 and charges == 5)
handlers.EntityDespawn({entity=1})
kind="minecraft:pig"; stick(); use()
assert(boosts == 7)
handlers.WorldUnload()
kind="backport:strider"; use()
assert(boosts == 8)
print("Strider offhand, charge refusal, slot changes, rod conversion and mount reuse passed")
