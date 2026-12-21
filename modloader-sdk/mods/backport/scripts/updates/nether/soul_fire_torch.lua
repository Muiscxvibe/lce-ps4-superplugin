-- Java 1.16 soul torch and soul fire.
--  * Soul torch: the game's TorchBlock (LCE_SHAPE_TORCH: floor and wall by the clicked face, support rule, no collision), strength 0,
--    light 10, wood sound. Recipe (Java soul_torch.json): coal or charcoal over a stick over soul sand or soul soil -> 4 torches.
--  * Soul fire (SoulFireBlock; light 10, strength 0, no item, drops nothing): flint and steel on the top of soul sand or soul soil puts
--    it in the cell above (as Java's FlintAndSteelItem does for a cell where soul fire can survive). It lives only on soul sand or soul soil: when
--    the block below is anything else it goes out. It never ages and never spreads (SoulFireBlock has no tick). A living thing in it is set
--    on fire for 8 seconds and hurt 2 damage (Java: SoulFireBlock fireDamage 2, FireBlock.entityInside) about every 10 ticks.
-- Not here: the stock fire shape (the soul fire is a cross-shaped plant block drawn with the first frame of Java's animated picture), the
-- fire sound, soul fire from lightning or from burning a block, Fire Aspect lighting it.
local art = require("lib.art")
local D = require("lib.blockdef")
local A = art.c
local TORCH_ROWS = {
  "................", "................", "................", ".......ff.......", "......fcch......", "......fcch......", ".......hh.......", ".......hh.......",
  ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......", ".......ss.......",
}
local TORCH_PAL = {f = A(0x2ab6c8), c = A(0x7ef0ff), h = A(0x2a8ea0), s = A(0x6b4a2c)}
local FIRE_ROWS = {
  ".......f........", ".......ff.......", "......fcf....f..", "..f...fcff..ff..", "..ff..fccf.fcf..", ".fcf.ffccfffcf..", ".fcff.fcccfccf..", ".fccffffccffcf..",
  "..fcccfcccccf...", "..ffccccccccf...", "...fccccccccf...", "...fcccccccf....", "....fcccccf.....", "....ffcccff.....", ".....ffcff......", "......fff.......",
}
local FIRE_PAL = {f = A(0x1f9bb0), c = A(0x8af4ff)}
local TORCH, FIRE = "backport:soul_torch", "backport:soul_fire"
local def = {
  id = "soul_fire_torch", update = "nether", java = "1.16", title = "Soul torch and fire", default = true,
  textures = {{key = TORCH, atlas = "terrain", art = art.paint(TORCH_ROWS, TORCH_PAL)},
              {key = FIRE, atlas = "terrain", art = art.paint(FIRE_ROWS, FIRE_PAL)}},
  blocks = {}, recipes = {},
}
local t = D.block(TORCH, "Soul Torch", {hardness = 0, resistance = 0, tool = false, material = 7, sound = 1, light = 10, texture = TORCH,
  tab = "minecraft:decorations"})
t.shape = "torch"
def.blocks[1] = t
local f = D.plant(FIRE, "Soul Fire", FIRE, {no_item = true, light = 10})
f.no_drop, f.drop = true, "minecraft:stick"   -- never dropped; an item-less block may not name itself
f.hardness_milli, f.resistance_milli = 0, 0
-- Java draws the floor and the four sides of the fire, each one of its random alternatives per position (blockstates/soul_fire.json): data 0..15 =
-- floor alternative (bit 0) and a seed for the side alternatives (bits 1..3), chosen at random when the fire is lit
f.variants = {{}}
for v = 1, 15 do f.variants[v + 1] = {name = "Soul Fire"} end
def.blocks[2] = f
local S = "minecraft:stick"
for i, base in ipairs({"minecraft:soul_sand", "backport:soul_soil"}) do
  for j, coal in ipairs({0, 1}) do   -- coal, charcoal
    def.recipes[#def.recipes + 1] = {key = TORCH .. "_" .. i .. "_" .. j, result = TORCH, count = 4, width = 1, height = 3,
      cells = {{item = "minecraft:coal", aux = coal}, S, base}}   -- Java soul_torch.json: coal, stick, soul sand / soil from the top
  end
end

function def.behaviour(ctx)
  local steel, sand, soil
  local function base_ok(level, x, y, z)
    sand = sand or lce.resolve_block("minecraft:soul_sand")
    soil = soil or lce.resolve_block("backport:soul_soil")
    local v = lce.get_block(level, x, y - 1, z)
    return v and v >= 0 and ((v & 0xfff) == sand or (v & 0xfff) == soil)
  end
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() or not e.player or e.face ~= 1 then return end
    steel = steel or lce.resolve_item("minecraft:flint_and_steel")
    if e.item_id ~= steel then return end
    if not base_ok(e.level, e.x, e.y + 1, e.z) or lce.get_block(e.level, e.x, e.y + 1, e.z) ~= 0 then return end
    lce.set_block(e.level, e.x, e.y + 1, e.z, FIRE, math.random(0, 15))
    lce.damage_held_item(e.player, 1)
    return true
  end)
  ctx.on("BlockNeighbor", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if st and st.key == FIRE and not base_ok(e.level, e.x, e.y, e.z) then lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0) end
  end)
  local hurt_at = {}
  local function forget(e)
    if e and e.entity then hurt_at[e.entity] = nil end
  end
  ctx.on("EntityDeath", forget)
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function() hurt_at = {} end)
  ctx.on("BlockEntityInside", function(e)
    if not ctx.live() or not e.entity then return end
    local st = D.contact_state(e)
    if not st or st.key ~= FIRE then return end
    local tick = lce.world and lce.world.state and (lce.world.state().game_time or 0) or 0
    if (hurt_at[e.entity] or -100) + 10 > tick then return end
    hurt_at[e.entity] = tick
    pcall(lce.set_fire, e.entity, 160)
    lce.damage_entity(e.entity, 2)
  end)
end
return def
