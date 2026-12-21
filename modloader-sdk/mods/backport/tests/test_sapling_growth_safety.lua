-- Tree ticks must wait for loaded support / canopy cells and leave failed saplings alone.
package.path = "scripts/?.lua;" .. package.path

local states, ids, unloaded, writes = {}, { ["minecraft:air"] = 0, ["minecraft:dirt"] = 3, ["minecraft:stone"] = 1 }, {}, {}
local next_id = 500
local function pos(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function put(x, y, z, key, data)
  states[pos(x, y, z)] = {key = key, data = data or 0, id = resolve(key)}
end
local function reset()
  states, unloaded, writes = {}, {}, {}
end
_G.lce = {
  resolve_block = resolve,
  get_block = function(_, x, y, z)
    local p = pos(x, y, z)
    if unloaded[p] then return -1 end
    local s = states[p]
    return s and (s.id | (s.data << 12)) or 0
  end,
  block_state = function(_, x, y, z)
    if unloaded[pos(x, y, z)] then return nil end
    return states[pos(x, y, z)]
  end,
  set_block = function(_, x, y, z, key, data)
    writes[#writes + 1] = {pos(x, y, z), key}
    if key == "minecraft:air" then states[pos(x, y, z)] = nil else put(x, y, z, key, data) end
    return 0
  end,
  drop_item = function() end,
  give_item = function() end,
  world = {light_at = function() return {combined = 15} end},
}

local Trees, Data = require("lib.trees"), require("lib.tree_data")
local function sample(name) return Trees.decode(Data[name].samples[1], Data[name].palette) end
local function find(cells, kind, pred)
  for _, c in ipairs(cells) do if c[4][3] == kind and (not pred or pred(c)) then return c end end
end
local function bind(def)
  local events = {}
  def.behaviour({on = function(k, fn) events[k] = fn end, live = function() return true end})
  return events
end
local old_random = math.random
math.random = function(n) if n then return 1 end return 0 end

local Mangrove = require("updates.wild.mangrove_propagule")
local mangrove_events = bind(Mangrove)
local mangrove = sample("mangrove")
local mangrove_solid = assert(find(mangrove, "solid", function(c) return c[1] ~= 0 or c[2] ~= 0 or c[3] ~= 0 end))
local mangrove_leaf = assert(find(mangrove, "leaf", function(c) return c[1] ~= 0 or c[2] ~= 0 or c[3] ~= 0 end))
local function plant_mangrove(stage)
  put(15, 64, -16, "minecraft:dirt")
  put(15, 65, -16, "backport:mangrove_propagule" .. (stage and "_stage1" or ""))
end
local function mangrove_tick() mangrove_events.BlockTick({level = "level", x = 15, y = 65, z = -16}) end

-- An unloaded supporting cell cannot advance either propagule stage or consume the planted state.
reset(); plant_mangrove(false); unloaded[pos(15, 64, -16)] = true
mangrove_tick()
assert(#writes == 0 and states[pos(15, 65, -16)].key == "backport:mangrove_propagule",
  "mangrove stage 0 waits for its unreadable substrate")

-- An unloaded feature cell and a solid obstruction both leave the stage-1 propagule in place.
reset(); plant_mangrove(true); unloaded[pos(15 + mangrove_leaf[1], 65 + mangrove_leaf[2], -16 + mangrove_leaf[3])] = true
mangrove_tick()
assert(#writes == 0 and states[pos(15, 65, -16)].key == "backport:mangrove_propagule_stage1",
  "mangrove growth waits for an adjacent chunk without partial writes")
reset(); plant_mangrove(true); put(15 + mangrove_solid[1], 65 + mangrove_solid[2], -16 + mangrove_solid[3], "minecraft:stone")
mangrove_tick()
assert(#writes == 0 and states[pos(15, 65, -16)].key == "backport:mangrove_propagule_stage1",
  "blocked mangrove growth preserves its stage-1 propagule")

local Pale = require("updates.garden_awakens.pale_oak_sapling")
local pale_events = bind(Pale)
local pale = sample("pale_oak")
local own = {["0,0"] = true, ["1,0"] = true, ["0,1"] = true, ["1,1"] = true}
local pale_solid = assert(find(pale, "solid", function(c) return not own[c[1] .. "," .. c[3]] end))
local pale_leaf = assert(find(pale, "leaf"))
local px, py, pz = 15, 70, -16
local corners = {{px, pz}, {px + 1, pz}, {px, pz + 1}, {px + 1, pz + 1}}
local function plant_pale()
  for i, c in ipairs(corners) do
    put(c[1], py - 1, c[2], "minecraft:dirt")
    put(c[1], py, c[2], i % 2 == 0 and "backport:pale_oak_sapling_stage1" or "backport:pale_oak_sapling")
  end
end
local function pale_tick() pale_events.BlockTick({level = "level", x = px + 1, y = py, z = pz + 1}) end
local function assert_pale_kept(msg)
  for i, c in ipairs(corners) do
    local want = i % 2 == 0 and "backport:pale_oak_sapling_stage1" or "backport:pale_oak_sapling"
    assert(states[pos(c[1], py, c[2])].key == want, msg .. ": " .. pos(c[1], py, c[2]))
  end
end

-- The initiating sapling's soil is readable, but the other three soil checks must also be known before a 2x2 grows.
reset(); plant_pale(); unloaded[pos(px, py - 1, pz)] = true
pale_tick()
assert(#writes == 0, "pale oak defers when a different 2x2 sapling's substrate is unloaded; writes=" .. #writes .. (writes[1] and (" " .. writes[1][1] .. " " .. writes[1][2]) or ""))
assert_pale_kept("unloaded 2x2 soil preserves every mixed stage")

-- The same ownership set survives unavailable canopy cells and obstructed trunks.
reset(); plant_pale(); unloaded[pos(px + pale_leaf[1], py + pale_leaf[2], pz + pale_leaf[3])] = true
pale_tick()
assert(#writes == 0, "pale oak does not partially write across an unloaded neighboring chunk")
assert_pale_kept("unloaded pale canopy retains all four saplings")
reset(); plant_pale(); put(px + pale_solid[1], py + pale_solid[2], pz + pale_solid[3], "minecraft:stone")
pale_tick()
assert(#writes == 0, "pale oak trunk obstruction fails before any write")
assert_pale_kept("blocked pale oak retains all four mixed-stage saplings")

math.random = old_random
print("sapling growth safety: passed")
