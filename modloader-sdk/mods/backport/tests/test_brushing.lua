-- Exercise the Lua event path with two dimensions that share block coordinates.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local A = require("updates.trails_tales.archaeology")
local handlers, world, drops, wear, fail = {}, {}, {}, 0, false
local gravel = "backport:suspicious_gravel"
local function place(level)
  world[level] = {key = gravel, data = 0}
  handlers.BlockPlace({level = level, x = 0, y = 63, z = 0})
end
lce = {
  resolve_item = function(k)
    if k == "backport:brush" then return 1 end
    if k == "backport:music_disc_relic" or k == "minecraft:stick" then return 2 end
    return -1
  end,
  block_state = function(l) return world[l] end,
  set_block = function(l, _, _, _, key, data)
    if fail then return -1 end
    world[l] = {key = key, data = data}
    return 0
  end,
  damage_held_item = function(_, n) wear = wear + n end,
  drop_item = function(l, _, _, _, k, n) assert(n == 1); drops[#drops+1] = {l, k} end,
}
A.behaviour({live = function() return true end, on = function(n, f) handlers[n] = f end})
local function wait(n) for _ = 1, n do handlers.ServerTick() end end
local function stroke(l, face)
  assert(handlers.ItemUseOn({level = l, face = face, player = 1, item_id = 1, x = 0, y = 63, z = 0}))
end
place(1); place(2)
A.fill(1, 0, 63, 0, "trail_ruins_rare")
A.fill(2, 0, 63, 0, "desert_well")
for i = 1, 6 do
  if i > 1 then wait(10) end
  stroke(1); stroke(2)
  assert(world[1].data == A.dusted(i) and world[2].data == A.dusted(i))
end
assert(wear == 0 and #drops == 0)
wait(9); stroke(2) -- ignored during cooldown but extends the decay deadline
wait(30); assert(world[1].data == 3)
wait(1); assert(world[1].data == 2 and world[2].data == 3)
wait(4); assert(world[1].data == 1)
wait(4); assert(world[1].data == 0 and world[2].data == 3)
wait(1); assert(world[2].data == 2)
-- Four strokes remain on level 2. Resume immediately after decay.
for i = 1, 6 do stroke(2); wait(10) end
assert(world[2].key == "minecraft:gravel" and wear == 1)
assert(#drops == 1 and drops[1][1] == 2 and drops[1][2] == "minecraft:stick")
for i = 1, 9 do stroke(1); wait(10) end
fail = true; stroke(1); fail = false
assert(wear == 1 and #drops == 1 and world[1].key == gravel)
wait(10); stroke(1)
assert(wear == 2 and #drops == 2 and drops[2][2] == "backport:music_disc_relic")
place(1); A.fill(1, 0, 63, 0, "desert_well"); stroke(1)
handlers.BlockBroken({level = 1, x = 0, y = 63, z = 0})
place(1); wait(60)
assert(wear == 2 and #drops == 2 and world[1].data == 0)
-- 26.3 trail_ruins_common: fourteen double-weight items and seventeen singles.
for i, aux in ipairs({11, 4, 12, 15, 14}) do
  for offset = 0, 1 do
    local item, data = A.roll("trail_ruins_common", function(n) assert(n == 45); return 9 + i * 2 + offset end)
    assert(item == "minecraft:dye" and data == aux)
  end
end
for i, aux in ipairs({2, 6, 11, 3, 14, 4, 10}) do
  local item, data = A.roll("trail_ruins_common", function() return 28 + i end)
  assert(item == "minecraft:stained_glass_pane" and data == aux)
end
assert(A.roll("trail_ruins_common", function() return 7 end) == "minecraft:clay")
assert(A.roll("trail_ruins_common", function() return 36 end) == "backport:spruce_hanging_sign")
assert(A.roll("trail_ruins_common", function() return 37 end) == "backport:oak_hanging_sign")
assert(A.roll("ocean_ruin_warm", function(n) assert(n == 15); return 4 end) == "backport:sniffer_egg")
for i, effect in ipairs({"night_vision", "jump_boost", "weakness", "blindness", "poison", "saturation"}) do
  assert(A.roll("desert_well", function(n) return n == 8 and 8 or i end) == "backport:suspicious_stew_" .. effect)
end
assert(A.roll("desert_well", function(n) assert(n == 7); return n end,
  function(item) return not item:find("stew") end) == "minecraft:stick")
-- Metadata must survive from the first stroke to the actual drop.
local function only_dye(k) return k == "backport:brush" and 1 or k == "minecraft:dye" and 351 or -1 end
local aux_drops = 0
lce.resolve_item = only_dye
lce.container = {drop = function(x, y, z, id, aux, count)
  assert(x == -1 and y == 63 and z == 0 and id == 351 and aux == 11 and count == 1)
  aux_drops = aux_drops + 1
end}
place(1); A.fill(1, 0, 63, 0, "trail_ruins_common")
local old = math.random
math.random = function(n) assert(n == 10); return 1 end
stroke(1, 4)
math.random = old
for i = 1, 9 do wait(10); stroke(1) end
assert(aux_drops == 1 and wear == 3)
-- Let the old stroke decay. The first new face controls the drop even after changing sides.
lce.resolve_item = function(k) return k == "backport:brush" and 1 or k == "minecraft:stick" and 2 or -1 end
local exits = {{0,62,0}, {0,64,0}, {0,63,-1}, {0,63,1}, {-1,63,0}, {1,63,0}}
for face, pos in ipairs(exits) do
  local count = 0
  lce.drop_item = function(_, x, y, z, item)
    assert(item == "minecraft:stick" and x == pos[1] and y == pos[2] and z == pos[3])
    count = count + 1
  end
  place(1); A.fill(1, 0, 63, 0, "desert_well")
  stroke(1, face % 6); wait(40)
  stroke(1, face - 1)
  for i = 1, 9 do wait(10); stroke(1, face % 6) end
  assert(count == 1)
end
print("Backport archaeology: cooldown, decay, wear, isolation and drop checks passed")

-- Armadillo.brushOffScute rejects babies. Positive breeding cooldowns still count as adult.
local age, scutes, damage = -1, 0, 0
lce.world = {nearby = function() return {{entity = 10, key = "backport:armadillo"}} end}
lce.entity = {get_age = function(entity) assert(entity == 10); return age end}
lce.drop_item = function(_, _, _, _, item, count) assert(item == "backport:armadillo_scute"); scutes = scutes + count end
lce.damage_held_item = function(_, n) damage = damage + n end
require("updates.armored_paws.brush").behaviour({live = function() return true end, on = function(n, f) handlers[n] = f end})
local function brush_mob()
  return handlers.EntityInteract({entity = 10, attacker = 1, attacker_item_id = 1, level = 1, x = 0, y = 1, z = 0})
end
assert(not brush_mob() and scutes == 0 and damage == 0)
age = nil; assert(not brush_mob() and scutes == 0 and damage == 0)
age = 0; assert(brush_mob() and scutes == 1 and damage == 16)
age = 200; assert(brush_mob() and scutes == 2 and damage == 32)
print("Backport armadillo brushing: age and durability checks passed")
