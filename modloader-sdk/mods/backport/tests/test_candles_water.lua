-- candles and the fluid layer (API 1.32 / world_access 1.12): water puts a lit candle out and blocks lighting; run from modloader-sdk
package.path = "mods/backport/scripts/?.lua;" .. package.path
local world, fluid, handlers = {}, {}, {}
local items = { ["minecraft:arrow"] = 262, ["minecraft:tipped_arrow"] = 440, ["minecraft:spectral_arrow"] = 439, ["minecraft:snowball"] = 332 }
local function k(x, y, z) return x .. "," .. y .. "," .. z end
lce = {
  block_state = function(_, x, y, z) return world[k(x, y, z)] end,
  get_block = function(_, x, y, z) return world[k(x, y, z)] and 1 or 0 end,
  set_block = function(_, x, y, z, key, d) world[k(x, y, z)] = key ~= "minecraft:air" and {key = key, data = d} or nil end,
  drop_item = function() end, resolve_item = function(key) return items[key] or 0 end, resolve_block = function() return 0 end,
  damage_held_item = function() end, consume_held_item = function() end,
  player = {state = function(p) return p end, get_slot = function(p) return p.held end},
  world = {get_fluid = function(x, y, z) return fluid[k(x, y, z)] end},
}
local candles = require("updates.caves_cliffs_1.candles")
candles.behaviour({live = function() return true end, on = function(n, f) handlers[n] = f end})
local lit_key, lit_d = candles.key_of("", 2, true)
local out_key = candles.key_of("", 2, false)
world[k(0, 4, 0)] = {key = "minecraft:stone"}
world[k(0, 5, 0)] = {key = lit_key, data = lit_d}
handlers.BlockNeighbor({level = 0, x = 0, y = 5, z = 0})
assert(world[k(0, 5, 0)].key == lit_key, "no water: stays lit")
fluid[k(0, 5, 0)] = 9
handlers.BlockNeighbor({level = 0, x = 0, y = 5, z = 0})
assert(world[k(0, 5, 0)].key == out_key, "still water puts the candle out: " .. tostring(world[k(0, 5, 0)].key))
local lit_again, lit_again_data = candles.key_of("", 2, true)
world[k(2, 5, 0)] = {key=lit_again,data=lit_again_data}
assert(handlers.ProjectileHit({level=0,x=2,y=5,z=0,item_id=332}) == true, "snowball impact extinguishes lit candles")
assert(world[k(2, 5, 0)].key == out_key, "snowball preserves the candle count")
local lit_arrow, lit_arrow_data = candles.key_of("", 1, true)
world[k(3, 5, 0)] = {key=lit_arrow,data=lit_arrow_data}
assert(not handlers.ProjectileHit({level=0,x=3,y=5,z=0,item_id=440}), "stock tipped arrows have no block-hit callback")
assert(world[k(3, 5, 0)].key == lit_arrow, "unreported stock arrow impact leaves candle lit")
world[k(4, 5, 0)] = {key=out_key,data=1}
assert(not handlers.ProjectileHit({level=0,x=4,y=5,z=0,item_id=262}), "unlit candles stay unchanged")
assert(not handlers.ProjectileHit({level=0,x=4,y=5,z=0,item_id=999}), "other projectiles do not extinguish candles")
world[k(4, 5, 0)] = {key=lit_arrow,data=lit_arrow_data}
assert(not handlers.ProjectileHit({level=0,x=4,y=5,z=0,item_id=262,entity=123}), "entity hits are not block impacts")
assert(world[k(4, 5, 0)].key == lit_arrow, "entity collision leaves candle lit")
fluid[k(0, 5, 0)] = 8 | (2 << 12)
assert(candles.waterlogged(0, 5, 0), "flowing water counts")
fluid[k(0, 5, 0)] = 0
assert(not candles.waterlogged(0, 5, 0), "empty layer")
lce.world.get_fluid = nil
assert(not candles.waterlogged(0, 5, 0), "no fluid API (server): never waterlogged")
-- Verify what reaches the SDK rather than inspecting the authors' input.
-- Retail glass-like transparent blocks displace water unless explicitly opted in.
local D, registry = require("lib.blockdef"), require("lib.registry")
local defs, blocks = {}, {}
for _, path in ipairs({"caves_cliffs_1.candles", "caves_cliffs_1.tinted_glass", "caves_cliffs_1.dripleaf",
                        "tricky_trials.copper_grate", "wild.mangrove_wood", "nether.chain_soul_lantern",
                        "copper_age.copper_lantern_chain"}) do
  local def = require("updates." .. path)
  defs[#defs + 1] = {id = def.id, blocks = def.blocks}
end
defs[#defs + 1] = {id = "dry_probe", blocks = {D.block("backport:dry_probe", "Dry", {no_fluid = true})}}
local report = registry.apply({register_block = function(b) blocks[b.key] = b; return true, 0 end}, defs, {})
assert(#report.refused == 0)
for _, b in ipairs(candles.blocks) do
  assert(blocks[b.key].waterloggable == true, "candle fluid flag lost: " .. b.key)
end
local function wet(key)
  local b = assert(blocks["backport:" .. key], key)
  assert(b.waterloggable and not b.no_fluid, key)
  return b
end
for _, stage in ipairs({"", "exposed_", "weathered_", "oxidized_"}) do
  for _, wax in ipairs({"", "waxed_"}) do
    local prefix = wax .. stage .. "copper_"
    assert(wet(prefix .. "grate").transparent)
    assert(wet(prefix .. "lantern").light_emission == 15)
    assert(wet(prefix .. "chain").placement == 2)
  end
end
assert(wet("soul_lantern").light_emission == 10 and wet("iron_chain").placement == 2)
for _, key in ipairs({"mangrove_roots", "big_dripleaf", "big_dripleaf_unstable", "big_dripleaf_partial",
                      "big_dripleaf_full", "big_dripleaf_stem"}) do assert(wet(key).transparent) end
assert(blocks["backport:dry_probe"].no_fluid and not blocks["backport:dry_probe"].waterloggable)
local tinted = blocks["backport:tinted_glass"]
assert(tinted.transparent and tinted.blocks_light and not tinted.waterloggable, "tinted glass must remain see-through but block light")
for key, b in pairs(blocks) do
  if key ~= "backport:tinted_glass" then assert(not b.blocks_light, key) end
end
assert(not blocks["backport:muddy_mangrove_roots"].waterloggable)
print("Candle extinguishing and registered waterlogging flags passed")
