-- Allay item collecting / delivery / jukebox duplication (Java AllayAi) against a fake lce. Run: lua54 test_allay_collect.lua <mod dir>
local MOD = arg[1]
package.path = MOD .. "/scripts/?.lua;" .. package.path
local fails, n = 0, 0
local function check(c, m) n = n + 1; if not c then fails = fails + 1; print("FAIL " .. m) end end
local T = 1000
local hand = {item = 264, aux = 0, count = 1}
local items = {{entity = "i1", x = 5, y = 64, z = 0, id = 264, aux = 0, count = 3}, {entity = "i2", x = 6, y = 64, z = 0, id = 265, aux = 0, count = 2}}
local moved, drops, spawned, consumed = {}, {}, {}, 0
local jukebox, reads, refuse = false, 0, false
local tags, plays, persistent = {}, {}, {}
lce = {
  resolve_item = function(k) return k == "backport:amethyst_shard" and 9000 or 1 end,
  entity = {get_held_item = function() return hand end, set_held_item = function(_, id, aux, c) hand = {item = id, aux = aux, count = c}; return 0 end,
            move_to = function(_, x, y, z, s) moved[#moved + 1] = {x, y, z, s} end},
  world = {state = function() return {game_time = T} end,
           nearby = function() local o = {{entity="B", key="backport:allay", x=0, y=64, z=0}, {entity="C", key="backport:camel", x=5,y=64,z=0}, {entity = "A", key = "backport:allay", living = true, x = 0, y = 64, z = 0}}
             for _, i in ipairs(items) do o[#o + 1] = {entity = i.entity, x = i.x, y = i.y, z = i.z, key = "minecraft:item"} end return o end,
           item_info = function(h) for _, i in ipairs(items) do if i.entity == h then return i.id, i.aux, i.count end end end,
           item_take = function(h) for k, i in ipairs(items) do if i.entity == h then table.remove(items, k); return i.id, i.aux, i.count end end end,
           note_plays = function() local r = plays; plays = {}; return r end,
           get_block = function(x, y, z) reads = reads + 1; if jukebox and x == 1 and y == 64 and z == 0 then return 84 + 4096 end return 0 end},
  player = {state = function() return {x = 10, y = 64, z = 0, gamemode = "survival", name = "Pn"} end, list = function() return {"P"} end},
  container = {drop = function(x, y, z, id, aux, c) drops[#drops + 1] = {id, c} end},
  consume_held_item = function() consumed = consumed + 1 end,
  spawn_entity = function(...) if refuse then return -1 end; spawned[#spawned + 1] = {...}; return 0, "B" end,
  entity_id = function() return nil end,
  nbt = {get = function(h, path) return tags[h] end,
         merge = function(h, snbt)
           if snbt == "{PersistenceRequired:1b}" then persistent[h] = true
           else tags[h] = snbt:match("%[(.*)%]") end
         end},
}
local def = require("updates.wild.allay")
local handlers = {}
def.behaviour({live = function() return true end, on = function(n, f) handlers[n] = f end})
local A = {entity = "A", x = 0, y = 64, z = 0, level = 0}
local function tick() A.tick = (A.tick or 0) + 10; handlers.EntityTick(A) end
-- A different mod mob must never enter the allay AI or inspect nearby jukeboxes.
handlers.EntityTick({entity="C", x=0,y=64,z=0,level=0,tick=20})
check(reads==0 and #moved==0 and #items==2 and hand.count==1,"unrelated mobs skip allay sensing and collection")
moved={}
-- give it a diamond: takes one and likes P
local r = handlers.EntityInteract({entity = "A", attacker = "P", attacker_item_id = 264, x = 0, y = 64, z = 0, level = 0})
hand = {item = 264, aux = 0, count = 1}
tick()   -- a diamond stack lies 5 blocks away: it flies there
check(#moved == 1 and moved[1][1] == 5 and moved[1][4] == 1.75, "goes to the matching item at 1.75")
A.x = 5; tick()
check(hand.count == 4 and #items == 1, "picked up the whole stack of 3 into its hand count")
tick()   -- the iron ingot does not match: it brings the diamonds to the player at 2.25
check(moved[#moved][4] == 2.25, "flies to the liked player at 2.25")
A.x = 9; tick()
check(#drops == 1 and drops[1][1] == 264 and drops[1][2] == 3 and hand.count == 1, "throws the collected 3, keeps 1 in hand")
items[#items + 1] = {entity = "i3", x = 9, y = 64, z = 0, id = 264, aux = 0, count = 1}
tick(); check(hand.count == 1, "pickup cooldown of 60 ticks")
T = T + 61; tick(); check(hand.count == 2, "collects again after the cooldown")
-- dancing and duplication
jukebox = true; A.x, A.tick = 0, 20; handlers.EntityTick(A)
local function split(h)
  handlers.EntityInteract({entity=h, attacker="P", attacker_item_id=9000, x=0, y=64, z=0, level=0})
end
refuse=true
split("A")
check(#spawned==0 and consumed==0,"a refused spawn leaves the amethyst and cooldown alone")
refuse=false
split("A")
check(#spawned == 1 and consumed == 1, "dancing allay duplicates with an amethyst shard")
handlers.EntityInteract({entity = "A", attacker = "P", attacker_item_id = 9000, x = 0, y = 64, z = 0, level = 0})
check(#spawned == 1, "6000 tick cooldown")
-- saved state and note block liking
local ET = require("lib.etags")
check(ET.get("B","bp_dcool")=="6000","the duplicate starts with the same cooldown")
local B={entity="B", x=0, y=64, z=0, level=0, tick=20}
check(persistent.B and not persistent.A, "only the new allay is marked persistent")
T=T+100
B.tick=100
handlers.EntityTick(B)
check(ET.get("B","bp_dcool")=="5900","a late first tick does not restart the child's cooldown")
split("B")
check(#spawned==1 and consumed==1,"the dancing duplicate cannot immediately duplicate again")
check(tags.A and tags.A:find('bp_liked=') and tags.A:find('bp_dcool=6000'), "liked player and duplication cooldown are saved in Tags: " .. tostring(tags.A))
check(ET.get("A", "bp_dcool") == "6000" and ET.get("A", "nope") == nil, "etags read back")
ET.set("A", "bp_dcool", nil); check(not tags.A:find("bp_dcool") and tags.A:find("bp_liked"), "etags remove one tag, keep the others")
jukebox = false; T = T + 100; hand = {item = 264, aux = 0, count = 3}; drops = {}
plays[1] = {x = 4, y = 64, z = 4, instrument = 0, note = 5}
A.x, A.y, A.z = 0, 64, 0; tick()
A.x, A.z = 4, 4; tick()
check(#drops == 1 and drops[1][2] == 2, "delivers the collected items at the note block it likes: " .. #drops)
if handlers.WorldUnload then handlers.WorldUnload({}) end
jukebox=true
T=T+200
handlers.EntityTick(B)
split("B")
check(#spawned==1,"the duplicate retains its cooldown on reload")
T=T+5900
handlers.EntityTick(B)
check(ET.get("B","bp_dcool")==nil,"expired cooldowns stay expired after reload")
local before=reads
B.tick=nil
T=8201
handlers.EntityTick(B)
check(reads==before,"the host tick without e.tick respects the scan interval")
T=8220
handlers.EntityTick(B)
check(reads>before,"the host scans on the next scheduled tick")
print(string.format("allay collect tests: %d checks, %d failures", n, fails))
os.exit(fails == 0 and 0 or 1)
