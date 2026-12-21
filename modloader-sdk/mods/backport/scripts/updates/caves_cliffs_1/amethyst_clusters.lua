-- Java 1.17: amethyst cluster and its three buds (small, medium, large). Each is one block that faces the face it was
-- placed on (LCE_PLACE_FACING_6: Java context.getClickedFace()), drawn from Java's own cross model (block/cross, turned
-- by the blockstate x / y), with Java's collision and outline per facing: AmethystClusterBlock(height, xzOffset) =
-- cluster 7 / 3, large bud 5 / 3, medium bud 4 / 3, small bud 3 / 4.
-- Java properties: strength 1.5, no tool needed, amethyst-cluster sound; light 5 / 4 / 2 / 1 (cluster / large / medium /
-- small). Loot: the cluster drops 4 amethyst shards with a pickaxe (Fortune adds more) and 2 with anything else; the
-- buds drop nothing unless mined with Silk Touch. A cluster or bud with no solid block behind it breaks (and drops its
-- loot), as AmethystClusterBlock.updateShape does.
-- Not yet: budding amethyst growth (it only exists in geodes, which are not generated), waterlogging, the cluster's
-- chime when a projectile hits it.
local art = require("lib.art")
local D = require("lib.blockdef")
local A = art.c
local KINDS = {
  {id = "amethyst_cluster", name = "Amethyst Cluster", height = 7, offset = 3, light = 5, spikes = {{8, 0, 3}, {4, 5, 3}, {12, 4, 3}, {2, 9, 2}, {14, 8, 2}}},
  {id = "large_amethyst_bud", name = "Large Amethyst Bud", height = 5, offset = 3, light = 4, spikes = {{8, 2, 3}, {4, 7, 3}, {12, 6, 3}}},
  {id = "medium_amethyst_bud", name = "Medium Amethyst Bud", height = 4, offset = 3, light = 2, spikes = {{6, 5, 3}, {11, 8, 2}}},
  {id = "small_amethyst_bud", name = "Small Amethyst Bud", height = 3, offset = 4, light = 1, spikes = {{8, 8, 3}}},
}
local PAL = {d = A(0x5a3d8c), m = A(0x7a56b4), l = A(0x9c79d6), h = A(0xc9b0f2)}

-- The picture: crystals standing on the bottom row, each a spike (cx, top row, half width at the bottom), lit from the left.
local function crystal_art(spikes)
  local rows = {}
  for y = 0, 15 do
    local row = {}
    for x = 0, 15 do
      local sym = "."
      for _, s in ipairs(spikes) do
        local cx, top, hw = s[1], s[2], s[3]
        if y >= top then
          local half = (y - top) * hw / (15 - top)
          local dx = x - cx
          if dx >= -half - 0.5 and dx <= half + 0.5 then
            if dx <= -half + 0.5 and dx < 0 then sym = "l" elseif dx == 0 then sym = "h" elseif dx >= half - 0.5 then sym = "d" else sym = "m" end
          end
        end
      end
      row[#row + 1] = sym
    end
    rows[#rows + 1] = table.concat(row)
  end
  return art.paint(rows, PAL)
end

-- D U N S W E boxes (1/16): AmethystClusterBlock's six shapes
local function boxes(h, o)
  return {
    {{o, 16 - h, o, 16 - o, 16, 16 - o}}, {{o, 0, o, 16 - o, h, 16 - o}},
    {{o, o, 16 - h, 16 - o, 16 - o, 16}}, {{o, o, 0, 16 - o, 16 - o, h}},
    {{16 - h, o, o, 16, 16 - o, 16 - o}}, {{0, o, o, h, 16 - o, 16 - o}},
  }
end
-- blockstate rotations for data D U N S W E (blockstates/amethyst_cluster.json)
local ROT = {{x = 180}, {}, {x = 90}, {x = 90, y = 180}, {x = 90, y = 270}, {x = 90, y = 90}}

local def = {
  id = "amethyst_clusters", update = "caves_cliffs_1", java = "1.17", title = "Amethyst clusters", default = true,
  needs = {"amethyst"}, textures = {}, blocks = {}, models = {},
}
local KIND = {}   -- block key -> kind
for _, k in ipairs(KINDS) do
  local key = "backport:" .. k.id
  local cross = [[{"textures": {"cross": "]] .. key .. [["}, "elements": [
    {"from": [0.8, 0, 8], "to": [15.2, 16, 8], "shade": false,
     "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45, "rescale": true},
     "faces": {"north": {"uv": [0, 0, 16, 16], "texture": "#cross"}, "south": {"uv": [0, 0, 16, 16], "texture": "#cross"}}},
    {"from": [8, 0, 0.8], "to": [8, 16, 15.2], "shade": false,
     "rotation": {"origin": [8, 8, 8], "axis": "y", "angle": 45, "rescale": true},
     "faces": {"west": {"uv": [0, 0, 16, 16], "texture": "#cross"}, "east": {"uv": [0, 0, 16, 16], "texture": "#cross"}}}]}]]
  def.textures[#def.textures + 1] = D.tex(key, crystal_art(k.spikes))
  local b = D.block(key, k.name, {hardness = 1500, resistance = 1500, tool = false, material = 0, sound = 5, light = k.light,
    texture = key, tab = "minecraft:decorations"})
  b.placement = 4                                  -- LCE_PLACE_FACING_6: the clicked face
  b.variant_boxes = boxes(k.height, k.offset)      -- one set per facing
  if k.id == "amethyst_cluster" then
    b.drop, b.drop_min, b.drop_max = "backport:amethyst_shard", 4, 4
    b.ore_drops, b.pickaxe_full = true, true       -- Java loot: 4 shards with a pickaxe (+ Fortune, ore_drops), 2 with anything else (native: blocks195)
    b.material = 3                                 -- harvestable by hand like Java (no tool needed); the sound stays amethyst
  else
    b.no_drop = true                               -- buds: loot only with Silk Touch
  end
  def.blocks[#def.blocks + 1] = b
  for data = 0, 5 do
    def.models[#def.models + 1] = {block = key, layer = "cutout", json = cross, variant = data, x = ROT[data + 1].x, y = ROT[data + 1].y}
  end
  KIND[key] = k
end
def.KIND, def.boxes, def.ROT = KIND, boxes, ROT

-- Vanilla 1.95 block ids with no sturdy face to hold a bud (air, liquids, plants, torches, rails, redstone, doors, signs, ...).
local NOT_STURDY = {}
for _, id in ipairs({0, 6, 8, 9, 10, 11, 27, 28, 30, 31, 32, 37, 38, 39, 40, 50, 51, 55, 59, 63, 64, 65, 66, 68, 69, 70, 71, 72, 75, 76,
                     77, 78, 83, 90, 93, 94, 96, 104, 105, 106, 115, 131, 132, 140, 141, 142, 143, 147, 148, 149, 150, 157, 171, 175}) do
  NOT_STURDY[id] = true
end
-- D U N S W E -> the step towards the face it points out of (the block it sits on is the other way)
local STEP = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
function def.support(x, y, z, facing)   -- the cell AmethystClusterBlock.canSurvive looks at: behind the facing
  local s = STEP[facing + 1] or STEP[2]
  return x - s[1], y - s[2], z - s[3]
end
function def.sturdy(id) return id == nil or id < 0 or not NOT_STURDY[id & 0xfff] end   -- an unreadable cell never breaks the block

function def.behaviour(ctx)
  ctx.on("BlockNeighbor", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if not kind then return end
    local sx, sy, sz = def.support(e.x, e.y, e.z, st.data & 7)
    local behind = lce.block_state(e.level, sx, sy, sz)
    -- one of ours behind it: a cluster or bud is not a sturdy face
    local sturdy = behind and not KIND[behind.key] or (not behind and def.sturdy(lce.get_block(e.level, sx, sy, sz)))
    if sturdy then return end
    lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)   -- updateShape -> air: destroyBlock with its drops
    if st.key == "backport:amethyst_cluster" then lce.drop_item(e.level, e.x, e.y, e.z, "backport:amethyst_shard", 2) end   -- no tool: 2
  end)
end

return def
