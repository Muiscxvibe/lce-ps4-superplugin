-- Java 26.3 shelf mushroom (hardness 0, no collision): a bracket fungus on a wall, age 0 (small) or 1 (large), facing the way the
-- clicked wall face points. One block per age and facing (8; the item is age 0 facing north, used on a wall it puts the mushroom
-- on the clicked face whatever that is). It grows from age 0 to 1 by random ticks (light-free, 1 in 5), drops 1 item at age 0 and 2
-- at age 1 (loot), and goes when its wall goes. The boxes are Java's two shelves per age, turned for each facing.
-- Not here: Java's bounce when an entity lands on it, bone meal, the rabbit stew recipe.
local D = require("lib.blockdef")
local W = require("art.wood")
local FACING = {"north", "east", "south", "west"}            -- turned 0, 90, 180, 270 degrees clockwise
local FACE_OF = {[2] = 1, [5] = 2, [3] = 3, [4] = 4}         -- clicked face (2 N, 3 S, 4 W, 5 E) -> index in FACING
local BOXES = {   -- north: the wall is at z = 16
  [0] = {{3, 9, 9, 13, 11, 16}, {5, 8, 12, 11, 9, 16}},
  [1] = {{1, 8, 6, 15, 11, 16}, {4, 6, 10, 12, 8, 16}},
}
local function turn(b, k)   -- (x, z) -> (16 - z, x) once per quarter turn
  local x0, z0, x1, z1 = b[1], b[3], b[4], b[6]
  for _ = 1, k do x0, z0, x1, z1 = 16 - z1, x0, 16 - z0, x1 end
  return {x0, b[2], z0, x1, b[5], z1}
end
local function key(age, f) return ("backport:shelf_mushroom_%d_%s"):format(age, FACING[f]) end
local ITEM = key(0, 1)
local def = {id = "shelf_mushroom", update = "wilderness_bound", java = "26.3", title = "Shelf mushroom", default = true,
             textures = {D.tex("backport:shelf_mushroom_stage0", W.flower(0xc8a070, 0xe8d0a0)), D.tex("backport:shelf_mushroom_stage1", W.flower(0xc8a070, 0xe8d0a0))},
             blocks = {}}
local INFO = {}   -- key -> {age, facing}
for age = 0, 1 do
  for f = 1, 4 do
    local k = key(age, f)
    local b = D.block(k, "Shelf Mushroom", {hardness = 0, resistance = 0, tool = false, material = 6, sound = 3, transparent = true,
      texture = "backport:shelf_mushroom_stage" .. age, tab = "minecraft:decorations"})
    b.random_tick = age == 0
    b.boxes = {}
    for _, box in ipairs(BOXES[age]) do b.boxes[#b.boxes + 1] = turn(box, f - 1) end
    b.no_collision, b.harvest_tier = true, 0
    if k ~= ITEM then b.no_item = true; b.drop = ITEM end
    if age == 1 then b.drop_min, b.drop_max = 2, 2 end
    def.blocks[#def.blocks + 1] = b
    INFO[k] = {age = age, facing = f}
  end
end
def.INFO, def.KEY, def.ITEM = INFO, key, ITEM

-- the cell the wall is in, for a block facing f (north: the wall is south of the cell)
local BEHIND = {{0, 0, 1}, {-1, 0, 0}, {0, 0, -1}, {1, 0, 0}}
function def.behaviour(ctx)
  local item
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() then return end
    local f = FACE_OF[e.face]
    if not f then return end
    item = item or lce.resolve_item(ITEM)
    if e.item_id ~= item then return end
    local s = ({{0, 0, -1}, {1, 0, 0}, {0, 0, 1}, {-1, 0, 0}})[f]
    local x, y, z = e.x + s[1], e.y, e.z + s[3]
    if lce.get_block(e.level, x, y, z) ~= 0 then return end
    lce.set_block(e.level, x, y, z, key(0, f), 0)
    local ps = e.player and lce.player.state(e.player)
    if ps and not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
    return true
  end)
  ctx.on("BlockNeighbor", function(e)   -- the wall behind it goes
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local info = st and INFO[st.key]
    if not info then return end
    local b = BEHIND[info.facing]
    local v = lce.get_block(e.level, e.x + b[1], e.y, e.z + b[3])
    if v and v >= 0 and (v & 0xfff) == 0 then
      lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
      lce.drop_item(e.level, e.x, e.y, e.z, ITEM, info.age == 1 and 2 or 1)
    end
  end)
  ctx.on("BlockTick", function(e)   -- age 0 -> 1
    if not ctx.live() or math.random(5) ~= 1 then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local info = st and INFO[st.key]
    if info and info.age == 0 then lce.set_block(e.level, e.x, e.y, e.z, key(1, info.facing), 0) end
  end)
end
return def
