-- Java MangrovePropaguleBlock waterlogging, dirt tag plus clay survival, and roots' fluid rule.
package.path = "scripts/?.lua;" .. package.path

local blocks = {}
local ids = {
  ["minecraft:air"] = 0, ["minecraft:stone"] = 1,
  ["minecraft:clay"] = 82,
  ["backport:moss_block"] = 300, ["backport:rooted_dirt"] = 301,
  ["backport:mud"] = 302, ["backport:muddy_mangrove_roots"] = 303,
  ["backport:pale_moss_block"] = 304,
}
_G.lce = {
  resolve_block = function(key) return ids[key] end,
  get_block = function(_, x, y, z) return blocks[x .. "," .. y .. "," .. z] or 0 end,
}

local propagule = require("updates.wild.mangrove_propagule")
assert(propagule.blocks[1].waterloggable and propagule.blocks[2].waterloggable,
  "both planted growth stages preserve source water like Java MangrovePropaguleBlock")
local wood = require("updates.wild.mangrove_wood")
local root_flags = {}
for _, b in ipairs(wood.blocks) do root_flags[b.key] = b.waterloggable end
assert(root_flags["backport:mangrove_roots"] == true, "MangroveRootsBlock holds water")
assert(not root_flags["backport:muddy_mangrove_roots"], "MuddyMangroveRootsBlock is dry")

local plants = require("lib.plants")
for _, soil in ipairs({2, 3, 60, 110, 82, 300, 301, 302, 303, 304}) do
  blocks["0,63,0"] = soil
  assert(plants.on_soil("level", 0, 64, 0, "dirt_clay"), "propagules survive on supported dirt/clay soil id " .. soil)
end
blocks["0,63,0"] = 1
assert(not plants.on_soil("level", 0, 64, 0, "dirt_clay"), "stone does not support a propagule")

print("mangrove propagule: passed")
