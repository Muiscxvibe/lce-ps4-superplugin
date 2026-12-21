-- Contact damage state must not outlive the entity or world that created it.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local handlers, cells, damages, fires, hud = {}, {}, {}, {}, {}
local tick = 100
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
local player = "player-1"
lce = {
  block_state = function(_, x, y, z) return cells[pos(x, y, z)] end,
  damage_entity = function(entity, amount) damages[#damages + 1] = {entity, amount} end,
  set_fire = function(entity, ticks) fires[#fires + 1] = {entity, ticks} end,
  entity = {get_motion = function() return 0, 0, 0 end},
  world = {state = function() return {game_time = tick} end},
  player = {list = function() return {player} end, state = function() return {local_pad = 0} end, get_slot = function() return nil end},
  hud = {
    set = function(e) hud[e.id] = true end,
    remove = function(id) hud[id] = nil end,
  },
}
local ctx = {live = function() return true end, on = function(name, fn)
  handlers[name] = handlers[name] or {}
  handlers[name][#handlers[name] + 1] = fn
end}
local function emit(name, event)
  for _, fn in ipairs(handlers[name] or {}) do fn(event or {}) end
end
local snow = require("updates.caves_cliffs_1.powder_snow")
local fire = require("updates.nether.soul_fire_torch")
snow.behaviour(ctx)
fire.behaviour(ctx)

-- Build a fully frozen player at tick 239, then despawn the entity immediately before tick 240. Without despawn cleanup,
-- the stale counter is treated as contact and invokes the freeze damage callback on the removed entity.
for _ = 1, 99 do emit("ServerTick") end
cells[pos(0, 64, 0)] = {key = "backport:powder_snow", id = 77, data = 0}
for _ = 1, 140 do
  emit("BlockEntityInside", {level = 1, x = 0, y = 64, z = 0, entity = player, block_id = 77})
  emit("ServerTick")
end
assert(#hud > 0 or next(hud) ~= nil, "freeze overlay was displayed during contact")
assert(#damages == 0, "the freeze damage beat at tick 200 was before full freezing")
-- A despawn must clear both the fully frozen state and its overlay before tick 240.
local before_despawn = #damages
emit("EntityDespawn", {entity = player})
emit("ServerTick")
assert(#damages == before_despawn, "a despawned entity receives no tick-240 freeze damage")
assert(next(hud) == nil, "despawn removes the local frost overlay")

-- Partial freeze and its HUD also must be removed synchronously at world unload.
for _ = 1, 8 do
  emit("BlockEntityInside", {level = 1, x = 0, y = 64, z = 0, entity = player, block_id = 77})
  emit("ServerTick")
end
assert(next(hud) ~= nil, "partial freeze displayed frost before unload")
emit("WorldUnload")
assert(next(hud) == nil, "world unload removes all frost elements")
emit("ServerTick")
assert(#damages == before_despawn, "old-world freeze state does not damage after unload")

-- Soul-fire's per-entity 10-tick damage limiter must also forget despawned handles and reset on world unload.
cells[pos(1, 64, 0)] = {key = "backport:soul_fire", id = 88, data = 0}
local function burn() emit("BlockEntityInside", {level = 1, x = 1, y = 64, z = 0, entity = player, block_id = 88}) end
burn()
assert(#damages == before_despawn + 1 and fires[#fires][2] == 160, "soul fire harms and ignites on contact")
emit("EntityDespawn", {entity = player})
burn()
assert(#damages == before_despawn + 2, "a new entity reusing a despawned handle is not suppressed by stale cooldown")
emit("WorldUnload")
burn()
assert(#damages == before_despawn + 3, "world unload clears the soul-fire cooldown")
print("Powder snow and soul-fire lifecycle cleanup passed")
