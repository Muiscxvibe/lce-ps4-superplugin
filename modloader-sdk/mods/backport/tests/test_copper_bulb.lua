-- copper bulb: Java's toggle sound (turn_on / turn_off on each rising edge only) and the waxed-block recipes; run from modloader-sdk
package.path = "mods/backport/scripts/?.lua;" .. package.path
local world, sounds, power, handlers = {}, {}, {}, {}
local function k(x, y, z) return x .. "," .. y .. "," .. z end
lce = {
  block_state = function(_, x, y, z) return world[k(x, y, z)] end,
  set_block = function(_, x, y, z, key, d) world[k(x, y, z)] = {key = key, data = d} end,
  play_sound = function(_, _, _, _, name, o) sounds[#sounds + 1] = name .. (o and (":" .. o.pitch .. ":" .. o.range) or ""); return 0 end,
  world = {redstone = function(x, y, z) local on = power[k(x, y, z)]; return on and 15 or 0, on and true or false end},
  log = function() end,
}
local ctx = {live = function() return true end, on = function(n, f) handlers[n] = f end}
local bulb = require("updates.tricky_trials.copper_bulb")
bulb.behaviour(ctx)
local function reset(key) world, sounds, power = {["0,5,0"] = {key = key, data = 0}}, {}, {} end
local ev = {level = 0, x = 0, y = 5, z = 0}
-- the engine flips on a neighbour update; the handler only makes the sound for the toggle it is about to do
reset("backport:copper_bulb"); power["0,5,0"] = true; handlers.BlockNeighbor(ev)
assert(#sounds == 1 and sounds[1] == "backport:copper_bulb_toggle:1.0:6", "unlit bulb, power arrives: turn_on")
reset("backport:copper_bulb_lit"); power["0,5,0"] = true; handlers.BlockNeighbor(ev)
assert(#sounds == 1 and sounds[1] == "backport:copper_bulb_toggle:0.75:6", "lit bulb, power arrives: turn_off")
reset("backport:copper_bulb_lit_powered"); power["0,5,0"] = true; handlers.BlockNeighbor(ev)
assert(#sounds == 0, "already powered: holding the signal is silent")
reset("backport:copper_bulb"); handlers.BlockNeighbor(ev)
assert(#sounds == 0, "no power: silent")
reset("backport:copper_bulb_lit_powered"); handlers.BlockNeighbor(ev)
assert(#sounds == 0, "the falling edge keeps the light and is silent")
reset("backport:waxed_oxidized_copper_bulb"); power["0,5,0"] = true; handlers.BlockNeighbor(ev)
assert(sounds[1] == "backport:copper_bulb_toggle:1.0:6", "waxed / oxidized bulbs click too")
-- placed beside power: onPlace flips it and sounds
reset("backport:copper_bulb"); power["0,5,0"] = true; handlers.BlockPlace(ev)
assert(world["0,5,0"].key == "backport:copper_bulb_lit_powered" and sounds[1] == "backport:copper_bulb_toggle:1.0:6", "placed powered: lit and turn_on")
handlers.BlockPlace(ev); assert(#sounds == 1, "a powered bulb placed again does not toggle")
-- recipes: every waxed bulb has the honeycomb recipe and Java's waxed-block recipe (4 bulbs, " C " / "CBC" / " R ")
local from_block, from_honey = {}, {}
for _, r in ipairs(bulb.recipes) do
  if r.key:find("_from_waxed_block$") then from_block[r.result] = r else if r.shapeless then from_honey[r.result] = r end end
end
for stage = 0, 3 do
  local res = bulb.key_of(stage, true, false, false)
  local r = assert(from_block[res], "waxed-block recipe for " .. res)
  assert(r.count == 4 and r.width == 3 and r.height == 3, res)
  assert(r.cells[2].item == "backport:waxed_copper" and r.cells[2].aux == stage and r.cells[4].aux == stage and r.cells[6].aux == stage, "waxed block of stage " .. stage)
  assert(r.cells[5] == "minecraft:blaze_rod" and r.cells[8] == "minecraft:redstone" and not r.cells[1] and not r.cells[3] and not r.cells[7] and not r.cells[9], res)
  assert(from_honey[res], "honeycomb recipe kept for " .. res)
end
print("copper bulb: sounds and waxed recipes ok")
