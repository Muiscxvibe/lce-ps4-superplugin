-- Decorated pot behaviour on the Lua event path (Java DecoratedPotBlock): inserting, the fail click, comparator, breaking with and without a cracking tool, creative,
-- Silk Touch, a placed item with mixed sides turned by the placer's facing, and the break that gives the item back with the same sides.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local P = require("updates.trails_tales.decorated_pot")
local nbt_drops, pitches = {}, {}
local be_cells, be_merges = {}, {}   -- one-slot block entities by "x,y,z": {item, aux, count, tag}
local handlers, world, store, drops, tagged, sounds, consumed, set_blocks, suppressed = {}, {}, {}, {}, {}, {}, 0, {}, {}
local ITEMS = {["backport:decorated_pot"] = 500, ["backport:decorated_pot_b"] = 501, ["minecraft:brick"] = 336, ["minecraft:iron_pickaxe"] = 257, ["minecraft:stick"] = 280,
               ["minecraft:diamond_sword"] = 276, ["minecraft:dirt"] = 3, ["backport:angler_pottery_sherd"] = 600, ["backport:archer_pottery_sherd"] = 601,
               ["backport:arms_up_pottery_sherd"] = 602, ["backport:blade_pottery_sherd"] = 603}
for i, n in ipairs(P.PATTERNS) do if i > 1 then ITEMS["backport:" .. n .. "_pottery_sherd"] = 600 + i - 2 end end
local BLOCKS = {["backport:decorated_pot"] = 300, ["backport:decorated_pot_b"] = 301, ["backport:decorated_pot_mixed"] = 302}
local held, gm, tag, yaw, silk = {item_id = 0, count = 0}, 0, nil, 0, false
lce = {
  store = {get = function(k) return store[k] end, set = function(k, v) store[k] = v; return true end},
  resolve_item = function(k) return ITEMS[k] or -1 end,
  resolve_block = function(k) return BLOCKS[k] or -1 end,
  block_state = function(_, x, y, z) return world[x .. "," .. y .. "," .. z] end,
  set_block = function(_, x, y, z, key, data) world[x .. "," .. y .. "," .. z] = key ~= "minecraft:air" and {key = key, data = data} or nil; set_blocks[#set_blocks + 1] = key; return 0 end,
  consume_held_item = function(_, n) consumed = consumed + n; held.count = held.count - n; return 0 end,
  play_sound = function(_, _, _, _, k, o) sounds[#sounds + 1] = k; if o then pitches[#pitches + 1] = o.pitch end return 0 end,
  item_tag_get = function(_, k) return tag end,
  player = {state = function() return {gamemode = gm, selected_slot = 0, yaw = yaw, sneaking = false} end, get_slot = function() return held end, SLOT = {}},
  nbt = {get = function(target, path)
    if type(target) == "table" and target.x then   -- a block entity
      local c = be_cells[target.x .. "," .. target.y .. "," .. target.z]
      if path == "Items[0]/tag" and c and c.tag then return c.tag, 0 end
      return nil, -3
    end
    if path == "" then return "{display:{Name:\"x\"}}", 0 end return silk and "[{id:33s,lvl:1s}]" or "[]" end,
    merge = function(target, snbt)
      if type(target) == "table" and target.x then
        local c = be_cells[target.x .. "," .. target.y .. "," .. target.z]
        be_merges[#be_merges + 1] = snbt
        if c then c.tag = snbt:match("tag:(.*)}%]}") end
        return 0
      end
      return 0
    end},
  container = {
    drop = function(x, y, z, item, aux, n) drops[#drops + 1] = {item = item, aux = aux, n = n} end,
    drop_nbt = function(x, y, z, item, aux, n, snbt) nbt_drops[#nbt_drops + 1] = {item = item, n = n, snbt = snbt}; return 0 end,
    drop_tagged = function(x, y, z, item, aux, n, k, v) tagged[#tagged + 1] = {item = item, k = k, v = v}; return 0 end,
    set_model_faces = function() return 0 end,
    size = function(x, y, z) if be_cells[x .. "," .. y .. "," .. z] then return 1, 0 end return nil, -3 end,
    get = function(x, y, z, slot) local c = be_cells[x .. "," .. y .. "," .. z]; if not c then return nil end return {item = c.item or 0, aux = c.aux or 0, count = c.count or 0} end,
    set = function(x, y, z, slot, item, aux, count) local c = be_cells[x .. "," .. y .. "," .. z]; if not c then return -3 end
      c.item, c.aux, c.count, c.tag = item, aux, count, nil; return 0 end,
    suppress_drops = function(id) suppressed[#suppressed + 1] = id; return 0 end,
  },
}
local ctx = {live = function() return true end, on = function(n, f) handlers[n] = f end}
P.behaviour(ctx)
local function check(c, m) if not c then error("FAIL: " .. m, 2) end end
local function count_item(item) local n = 0 for _, d in ipairs(drops) do if d.item == item then n = n + d.n end end return n end
local function reset() drops, tagged, sounds, set_blocks, suppressed = {}, {}, {}, {}, {} end
local function pot(x, key, data) world[x .. ",64,0"] = {key = key or "backport:decorated_pot", data = data or 0} end
local function use(x) return handlers.BlockUse({level = 1, x = x, y = 64, z = 0, player = 1, key = world[x .. ",64,0"].key, data = world[x .. ",64,0"].data}) end
local function broke(x, key, aux) local st = world[x .. ",64,0"]; world[x .. ",64,0"] = nil
  handlers.BlockBroken({level = 1, x = x, y = 64, z = 0, player = 1, block_id = BLOCKS[key], aux = aux or 0}) end

-- insert: an empty pot takes one item of the held stack; the same item up to its own stack size
pot(0)
held = {item_id = 3, count = 5, aux = 0, max_stack = 64}
check(use(0) == true and consumed == 1, "one dirt goes in")
check(sounds[1] and sounds[1]:find("pot_insert_%d_3") and pitches[1] and pitches[1] > 0.7 and pitches[1] < 0.72, "the insert sound plays at Java's pitch 0.7 + 0.5 * fill")
local e = {level = 1, x = 0, y = 64, z = 0, key = "backport:decorated_pot", signal = 0}
handlers.BlockAnalog(e)
check(e.signal == 1 + math.floor(14 / 64), "comparator 1 + floor(14 * 1 / 64) = 1")
for _ = 1, 31 do use(0) end
e.signal = 0; handlers.BlockAnalog(e)
check(e.signal == 1 + math.floor(14 * 32 / 64), "32 of 64: signal 8")
-- another item: Java plays insert_fail and consumes nothing
reset(); consumed = 0
held = {item_id = 280, count = 3, aux = 0, max_stack = 64}
use(0)
check(consumed == 0 and sounds[1]:find("pot_insert_fail_"), "a different item: the fail sound, nothing consumed")
-- empty hand: fail sound
reset(); held = {item_id = 0, count = 0}
use(0)
check(sounds[1]:find("pot_insert_fail_"), "an empty hand: the fail sound")
-- an item that stacks to 1 only goes in once (its own stack size)
pot(1)
held = {item_id = 257, count = 1, aux = 7, max_stack = 1, has_tag = false}
consumed = 0; use(1); local before = consumed
held = {item_id = 257, count = 1, aux = 7, max_stack = 1}
use(1)
check(before == 1 and consumed == 1, "a pickaxe stack of 1 holds one")
e = {level = 1, x = 1, y = 64, z = 0, key = "backport:decorated_pot", signal = 0}; handlers.BlockAnalog(e)
check(e.signal == 15, "1 of 1: signal 15")
-- an item with NBT goes in with its tag; a stack without that tag is refused; the tag comes back with the items
pot(2); held = {item_id = 3, count = 1, aux = 0, max_stack = 64, has_tag = true}; consumed = 0; reset(); use(2)
check(consumed == 1, "a tagged stack goes in")
held = {item_id = 3, count = 1, aux = 0, max_stack = 64}; use(2)
check(consumed == 1 and sounds[#sounds]:find("fail"), "the same item without the tag is refused (Java: different components)")
held = {item_id = 0, count = 0}; reset(); nbt_drops = {}
broke(2, "backport:decorated_pot", 0)
check(#nbt_drops == 1 and nbt_drops[1].item == 3 and nbt_drops[1].snbt:find("display", 1, true) and count_item(3) == 0, "the stored stack's tag comes back with its drop")

-- breaking: by hand the pot drops with its pattern; contents fall out
reset(); gm = 0; held = {item_id = 0, count = 0}
pot(3, "backport:decorated_pot_b", 6)   -- pattern 22
world["3,64,0"] = {key = "backport:decorated_pot_b", data = 6}
local b = lce.block_state
held = {item_id = 3, count = 1, aux = 0, max_stack = 64}; use(3)
held = {item_id = 0, count = 0}
broke(3, "backport:decorated_pot_b", 6)
check(count_item(501) == 0 and #suppressed == 0, "by hand: the stock drop gives the pot (aux and all), the script drops nothing and cancels nothing")
check(count_item(3) == 1, "the dirt falls out")
-- a cracking tool without Silk Touch: the four sherds instead
reset(); pot(4, "backport:decorated_pot", 3)   -- pattern 3 = arms_up? index 3 -> PATTERNS[4]
local pat = P.pattern_of("backport:decorated_pot", 3)
held = {item_id = 257, count = 1, aux = 0}
broke(4, "backport:decorated_pot", 3)
check(count_item(ITEMS[P.ingredient(pat)]) == 4 and count_item(500) == 0, "an iron pickaxe cracks it: four sherds of its pattern, no pot from the script")
check(#suppressed == 1 and suppressed[1] == 300, "and the stock pot drop of that break is cancelled")
check(sounds[1] and sounds[1]:find("pot_shatter_"), "the shatter sound")
-- with Silk Touch the pot comes back
reset(); pot(5, "backport:decorated_pot", 3); silk = true; held = {item_id = 257, count = 1, aux = 0, has_tag = true}
broke(5, "backport:decorated_pot", 3)
check(count_item(ITEMS[P.ingredient(pat)]) == 0 and #suppressed == 0, "Silk Touch keeps the stock pot drop")
silk = false
-- a stick does not crack it
reset(); pot(6, "backport:decorated_pot", 0); held = {item_id = 280, count = 1, aux = 0}
broke(6, "backport:decorated_pot", 0)
check(count_item(ITEMS[P.ingredient(0)]) == 0 and #suppressed == 0, "a stick leaves the pot whole (the stock drop)")
-- creative: nothing but the contents
reset(); gm = 1; pot(7, "backport:decorated_pot", 0); held = {item_id = 0, count = 0}
broke(7, "backport:decorated_pot", 0)
check(#drops == 0 and #suppressed == 0, "creative: nothing from the script")
-- plain pot cracked: four bricks
reset(); gm = 0; held = {item_id = 276, count = 1, aux = 0}; pot(8, "backport:decorated_pot", 0)
broke(8, "backport:decorated_pot", 0)
check(count_item(336) == 4, "a plain pot gives four bricks")

-- placing a pot item with sides turns them by the placer's facing, breaking returns them in the item's order
reset(); gm = 0; held = {item_id = 500, count = 1, aux = 0}
tag = "1,2,3,4"; yaw = 180   -- facing north
pot(9)
handlers.BlockPlace({level = 1, x = 9, y = 64, z = 0, player = 1})
check(world["9,64,0"].key == "backport:decorated_pot_mixed", "a tagged item makes a mixed pot")
local bd = require("lib.block_data")
check(bd.get(0, 9, 64, 0, "faces") == "2,1,3,4", "looking north: front on the south side")
check(bd.get(0, 9, 64, 0, "dir") == 2, "its facing is stored")
reset(); held = {item_id = 0, count = 0}
broke(9, "backport:decorated_pot_mixed", 0)
check(tagged[1] and tagged[1].v == "1,2,3,4", "the item gets its front, back, left, right back")
-- the same on a pickaxe: the four sherds of the four sides
reset(); tag = "1,2,3,4"; yaw = 0; held = {item_id = 500, count = 1, aux = 0}; pot(10)
handlers.BlockPlace({level = 1, x = 10, y = 64, z = 0, player = 1})
held = {item_id = 257, count = 1, aux = 0}; reset()
broke(10, "backport:decorated_pot_mixed", 0)
check(#tagged == 0 and count_item(ITEMS[P.ingredient(1)]) == 1 and count_item(ITEMS[P.ingredient(4)]) == 1, "cracked mixed pot: one of each side")
-- API 1.69: the pot is a one-slot container block: the stack lives in the block entity (hoppers and comparators see it), block_data keeps the metadata
reset(); gm = 0; be_cells["20,64,0"] = {}; pot(20)
held = {item_id = 3, count = 5, aux = 2, max_stack = 16}; consumed = 0
use(20); use(20)
check(be_cells["20,64,0"].item == 3 and be_cells["20,64,0"].aux == 2 and be_cells["20,64,0"].count == 2, "the stack is in the block entity slot")
check(require("lib.block_data").entry(0, 20, 64, 0).item == nil and require("lib.block_data").entry(0, 20, 64, 0).max_stack == 16, "block_data keeps only the metadata (the item's stack size)")
e = {level = 1, x = 20, y = 64, z = 0, key = "backport:decorated_pot", signal = 0}; handlers.BlockAnalog(e)
check(e.signal == 1 + math.floor(14 * 2 / 16), "the comparator reads the block entity slot with the item's own stack size")
-- another item is refused (the fail click), a hopper-style change of the slot is seen
held = {item_id = 280, count = 1, aux = 0, max_stack = 64}; consumed = 0; reset(); use(20)
check(consumed == 0 and sounds[1]:find("fail"), "a different item is refused against the block entity stack")
be_cells["20,64,0"].count = 16   -- a hopper filled it
held = {item_id = 3, count = 1, aux = 2, max_stack = 16}; consumed = 0; reset(); use(20)
check(consumed == 0 and sounds[1]:find("fail"), "a full block entity stack refuses more")
-- breaking: the game drops the block entity's contents itself, the script adds none
held = {item_id = 0, count = 0}; reset()
broke(20, "backport:decorated_pot", 0)
check(#drops == 0, "the pot item and the stack are the stock drops: the script drops nothing (no second copy)")
-- a stack an older build kept in block_data moves into the block entity on first use
do
  local BDm = require("lib.block_data")
  reset(); be_cells["21,64,0"] = {}; pot(21)
  BDm.replace(0, 21, 64, 0, {item = 3, aux = 0, count = 7, max_stack = 64})
  held = {item_id = 3, count = 1, aux = 0, max_stack = 64}; use(21)
  check(be_cells["21,64,0"].count == 8 and be_cells["21,64,0"].item == 3, "an old block_data stack moved into the slot, then one more went in")
  check(BDm.entry(0, 21, 64, 0).item == nil, "and block_data no longer holds it")
  -- the old stack's tag travels too
  be_cells["22,64,0"] = {}; pot(22)
  BDm.replace(0, 22, 64, 0, {item = 3, aux = 0, count = 2, max_stack = 64, tag = "{display:{Name:\"x\"}}"})
  e = {level = 1, x = 22, y = 64, z = 0, key = "backport:decorated_pot", signal = 0}; handlers.BlockAnalog(e)
  check(be_cells["22,64,0"].count == 2 and be_cells["22,64,0"].tag and be_cells["22,64,0"].tag:find("display", 1, true) and #be_merges >= 1, "an old stack with a tag keeps it (block entity NBT merge)")
end
-- an engine without the cancel API: the pot drops as before and no sherds are added (no duplicated items)
reset(); local saved = lce.container.suppress_drops; lce.container.suppress_drops = nil
gm = 0; held = {item_id = 276, count = 1, aux = 0}; pot(11, "backport:decorated_pot", 0)
broke(11, "backport:decorated_pot", 0)
check(#drops == 0, "no cancel API: nothing is dropped by the script")
lce.container.suppress_drops = saved
print("pottery tests passed")
