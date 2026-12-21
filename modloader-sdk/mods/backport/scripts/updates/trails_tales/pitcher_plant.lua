-- Java 1.20 pitcher plant (hardness 0, drops itself; a two-block flower) and its pod (an item with Java's own picture). Used on
-- farmland the pod plants a crop that grows through four stages (random ticks, light 9, 1 in 5) into the pitcher plant (the bottom
-- half, with the top half above it when there is room). Java gets pods from the sniffer, which is not here: they are in the
-- Creative menu, and breaking a crop drops the pod. The pictures are Java's stage pictures (the plant is the last stage).
local D = require("lib.blockdef")
local art = require("art.wood")
local plants = require("lib.plants")
local POD = "backport:pitcher_pod"
local STAGES = {"backport:pitcher_crop_bottom_stage_1", "backport:pitcher_crop_bottom_stage_2", "backport:pitcher_crop_bottom_stage_3",
                "backport:pitcher_crop_bottom_stage_4"}
local PLANT, TOP = "backport:pitcher_plant", "backport:pitcher_plant_top"
local def = {id = "pitcher_plant", update = "trails_tales", java = "1.20", title = "Pitcher plant", default = true,
             textures = {{key = POD, atlas = "items", art = art.seeds(0x5a8a6a)}}, blocks = {},
             items = {{key = POD, name = "Pitcher Pod", texture = POD, creative_tab = "minecraft:materials"}}}
local SAPLINGS, PLANTS = {}, {}
for i, key in ipairs(STAGES) do
  def.textures[#def.textures + 1] = D.tex(key, art.sapling(0x4a8a7a))
  def.blocks[#def.blocks + 1] = D.plant(key, "Pitcher Crop", key, {random_tick = true, no_item = true, drop = POD})
  local nxt = STAGES[i + 1]
  SAPLINGS[key] = {item = POD, next = nxt or PLANT, next_upper = not nxt and TOP or nil, soil = "farmland", chance = 5}
end
def.textures[#def.textures + 1] = D.tex(PLANT, art.flower(0x4a6ae0, 0xe0a0f0))
def.textures[#def.textures + 1] = D.tex(TOP, art.flower(0x4a6ae0, 0xe0a0f0))
def.blocks[#def.blocks + 1] = D.plant(PLANT, "Pitcher Plant", PLANT, {flammability = 100, ignite_odds = 60})
def.blocks[#def.blocks + 1] = D.plant(TOP, "Pitcher Plant", TOP, {no_item = true, drop = PLANT, flammability = 100, ignite_odds = 60})
PLANTS[PLANT] = {item = PLANT}
PLANTS[TOP] = {item = PLANT, upper = true}
def.SAPLINGS, def.PLANTS = SAPLINGS, PLANTS
function def.behaviour(ctx)
  plants.behaviour(ctx, {plants = PLANTS, saplings = SAPLINGS})
  plants.plant_item(ctx, {item = POD, place = STAGES[1], soil = "farmland"})
  ctx.on("BlockBroken", function(e)   -- the two halves go together (Java DoublePlantBlock)
    if not ctx.live() then return end
    local bottom, top = lce.resolve_block(PLANT), lce.resolve_block(TOP)
    if e.block_id == bottom then
      local up = lce.block_state(e.level, e.x, e.y + 1, e.z)
      if up and up.key == TOP then lce.set_block(e.level, e.x, e.y + 1, e.z, "minecraft:air", 0) end
    elseif e.block_id == top then
      local down = lce.block_state(e.level, e.x, e.y - 1, e.z)
      if down and down.key == PLANT then lce.set_block(e.level, e.x, e.y - 1, e.z, "minecraft:air", 0) end
    end
  end)
end
return def
