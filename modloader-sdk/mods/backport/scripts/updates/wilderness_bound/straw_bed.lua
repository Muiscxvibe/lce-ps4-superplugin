-- Java 26.3 straw bed (hardness 0.2, burn odds 30 / 60; 3 hay blocks in a row -> 4 beds): a two-block bed, 4 sixteenths high
-- (the head 5), that can be slept in once and then goes: a right click at night (13000 to 23000) skips to morning for the whole
-- world without setting a spawn point (Java: single use, no spawn point). Only the head drops the item.
-- Approximations: the item lays the bed along +z from the clicked cell (Java turns it with the player's facing, which a script
-- cannot read), a right click needs no sleeping animation and ignores monsters nearby, and the others in the world are not asked.
local D = require("lib.blockdef")
local W = require("art.wood")
local F = require("lib.facing4")
local FOOT, HEAD, TEX = "backport:straw_bed", "backport:straw_bed_head", "backport:straw_bed_tex"
local def = {id = "straw_bed", update = "wilderness_bound", java = "26.3", title = "Straw bed", default = true, needs = {},
             textures = {D.tex(TEX, W.grass(0xd8c060, 9, 11))}, blocks = {}, recipes = {}}
local function bed(key, height, item)
  local b = D.block(key, "Straw Bed", {hardness = 200, resistance = 200, tool = false, material = 3, sound = 3, texture = TEX,
    flammability = 60, ignite_odds = 30, tab = "minecraft:decorations"})
  b.boxes = {{0, 0, 0, 16, height, 16}}
  b.harvest_tier = 0
  F.mark(b)
  if item then b.drop_base = true end
  if not item then b.no_item = true; b.drop = FOOT end
  return b
end
def.blocks[1] = bed(FOOT, 4, true)
def.blocks[2] = bed(HEAD, 5, false)
def.recipes[1] = {key = FOOT, result = FOOT, count = 4, width = 3, height = 1, cells = {"minecraft:hay_block", "minecraft:hay_block", "minecraft:hay_block"}}

function def.is_night(t) t = t % 24000; return t >= 13000 and t < 23000 end
function def.morning(t) return t - t % 24000 + 24000 end

function def.behaviour(ctx)
  ctx.on("BlockPlace", function(e)   -- the item is the foot: lay the head beside it
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= FOOT then return end
    local f = F.look(e) or 2   -- the head lies ahead of the player (Java: the bed faces the placing direction)
    local hx, hz = e.x + F.DX[f], e.z + F.DZ[f]
    if lce.get_block(e.level, hx, e.y, hz) == 0 then
      lce.set_block(e.level, e.x, e.y, e.z, FOOT, f)
      lce.set_block(e.level, hx, e.y, hz, HEAD, f)
    else
      lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
      if e.player then lce.give_item(e.player, FOOT, 1) end
    end
  end)
  ctx.on("BlockUse", function(e)   -- sleep (once)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or (st.key ~= FOOT and st.key ~= HEAD) then return end
    local w = lce.world and lce.world.state and lce.world.state()
    local t = w and (w.day_time or w.time_of_day)
    if not t or not def.is_night(t) then
      lce.send_chat(e.player, "You can only sleep at night")
      return true
    end
    lce.world.set_time(def.morning(w.day_time or t))
    local f, s = F.data(st), st.key == FOOT and 1 or -1
    local mate = {e.x + s * F.DX[f], e.y, e.z + s * F.DZ[f]}
    lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
    lce.set_block(e.level, mate[1], mate[2], mate[3], "minecraft:air", 0)   -- single use: no item comes back
    return true
  end)
  local by_id
  ctx.on("BlockBroken", function(e)   -- the two halves go together
    if not ctx.live() then return end
    by_id = by_id or {[lce.resolve_block(FOOT)] = FOOT, [lce.resolve_block(HEAD)] = HEAD}
    local k = by_id[e.block_id]
    if not k then return end
    local f, sgn = (e.aux or 0) & 3, k == FOOT and 1 or -1   -- e.aux: the data value it had
    local ox, oz = e.x + sgn * F.DX[f], e.z + sgn * F.DZ[f]
    local other = lce.block_state(e.level, ox, e.y, oz)
    if other and other.key ~= k and (other.key == FOOT or other.key == HEAD) then lce.set_block(e.level, ox, e.y, oz, "minecraft:air", 0) end
  end)
end
return def
