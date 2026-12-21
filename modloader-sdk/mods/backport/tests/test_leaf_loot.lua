-- Java 26.3 leaf and sapling loot tables: tools, Fortune, and persistent/natural block variants.
package.path = "scripts/?.lua;" .. package.path

local decay = require("lib.leafdecay")
local defs = {
  require("updates.trails_tales.cherry_wood"),
  require("updates.garden_awakens.pale_oak_wood"),
  require("updates.wild.mangrove_wood"),
  require("updates.wilderness_bound.poplar_wood"),
  (require("updates.caves_cliffs_1.azalea_leaves")),
}

local sapling_chances = {50000, 62500, 83333, 100000}
local stick_chances = {20000, 22222, 25000, 33333, 100000}
local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do if a[i] ~= b[i] then return false end end
  return true
end

for _, def in ipairs(defs) do
  assert(type(def) == "table" and type(def.blocks) == "table", "a supported wood/leaf definition has a blocks list: " .. tostring(def and def.id))
  local count = 0
  for _, leaf in ipairs(def.blocks) do
    if leaf.key:match("_leaves$") then
      count = count + 1
      local natural
      for _, b in ipairs(def.blocks) do if b.key == leaf.key .. "_natural" then natural = b end end
      assert(natural and natural.no_item and natural.random_tick, leaf.key .. " has a hidden random-ticking natural twin")
      assert(not leaf.no_item and not leaf.random_tick, leaf.key .. " stays persistent when player placed")

      local loot = leaf.loot
      assert(loot[1].item == leaf.key and loot[1].when == "silk" and not loot[1].alt,
        leaf.key .. " Silk Touch drops the leaf")
      assert(loot[2].item == leaf.key and loot[2].when == "shears" and loot[2].alt,
        leaf.key .. " shears alternative drops the leaf")
      local sticks = loot[#loot]
      assert(sticks.item == "minecraft:stick" and not sticks.alt and sticks.when[1] == "no_silk" and sticks.when[2] == "no_shears",
        leaf.key .. " drops sticks only without Silk Touch or shears")
      assert(same(sticks.chance_ppm, stick_chances), leaf.key .. " Fortune stick table matches Java 26.3")

      if def.id == "mangrove_wood" then
        assert(#loot == 3, leaf.key .. " does not drop mangrove propagules")
      else
        assert(#loot == 4, leaf.key .. " has the sapling alternative and stick pool")
        assert(loot[3].alt and loot[3].item:match("^backport:") and loot[3].min == 1 and loot[3].max == 1,
          leaf.key .. " Fortune alternative drops exactly one species sapling or azalea")
        assert(same(loot[3].chance_ppm, sapling_chances), leaf.key .. " Fortune sapling table matches Java 26.3")
      end
      assert(natural.loot == leaf.loot, leaf.key .. " uses the same tool-aware table when manually broken")

      local rolled = decay.roll(natural.loot, function() return 1 end)
      if def.id == "mangrove_wood" then
        assert(#rolled == 1 and rolled[1].item == "minecraft:stick", leaf.key .. " decay has no sapling drop")
      else
        assert(#rolled == 2 and rolled[1].item == loot[3].item and rolled[2].item == "minecraft:stick",
          leaf.key .. " decay uses no-tool Fortune-0 sapling and stick drops")
      end
    end
  end
  assert(count > 0, def.id .. " exposes its leaves for parity checks")
end

for _, name in ipairs({"updates.trails_tales.cherry_sapling", "updates.garden_awakens.pale_oak_sapling",
                        "updates.wild.mangrove_propagule", "updates.wilderness_bound.poplar_sapling"}) do
  local def = require(name)
  local first, stage1 = def.blocks[1], def.blocks[2]
  assert(first and not first.no_item and first.key:match("_%w+$"), name .. " creates a placeable sapling/propagule item")
  assert(stage1 and stage1.no_item and stage1.drop == first.key,
    name .. " stage 1 drops the ordinary sapling/propagule item")
end

print("leaf loot: passed")
