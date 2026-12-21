-- Java's flower beds (pink petals, wildflowers, leaf litter): 1 to 4 pieces in one block, a few sixteenths high, no collision, on dirt-like
-- ground. One block per piece count (the item is the 1-piece block; the others have no item and drop that many), a fixed arrangement
-- of the pieces, turned to face the player (Java: the opposite of the placing direction) as data 0..3 (lib/facing4.lua). Using the item on a bed adds a piece (up to 4).
--   local def = Bed.def{id, update, java, title, key, name, art = fn(n), height, flammability, ignite_odds}
local D = require("lib.blockdef")
local plants = require("lib.plants")
local F = require("lib.facing4")
local B = {}
local QUAD = {{0, 0, 8, 8}, {8, 0, 16, 8}, {8, 8, 16, 16}, {0, 8, 8, 16}}

function B.def(o)
  local keys = {o.key, o.key .. "_2", o.key .. "_3", o.key .. "_4"}
  local def = {id = o.id, update = o.update, java = o.java, title = o.title, default = true, needs = o.needs, textures = {}, blocks = {}}
  local PLANTS = {}
  for n, key in ipairs(keys) do
    def.textures[#def.textures + 1] = D.tex(key, o.art(n))
    local b = D.block(key, o.name, {hardness = 0, resistance = 0, tool = false, material = 6, sound = 3, transparent = true,
      flammability = o.flammability, ignite_odds = o.ignite_odds, tab = "minecraft:decorations"})
    b.no_collision = true
    b.boxes = {}
    for i = 1, n do local q = QUAD[i]; b.boxes[i] = {q[1], 0, q[2], q[3], o.height or 3, q[4]} end
    b.harvest_tier = 0
    F.mark(b)
    if n == 1 then b.drop_base = true end   -- always the facing-0 item, whichever way it was turned
    if n > 1 then b.no_item = true; b.drop = keys[1]; b.drop_min, b.drop_max = n, n end
    def.blocks[#def.blocks + 1] = b
    PLANTS[key] = {item = keys[1]}
  end
  def.PLANTS, def.KEYS = PLANTS, keys
  function def.behaviour(ctx)
    plants.behaviour(ctx, {plants = PLANTS})
    local item, dye
    ctx.on("BlockPlace", function(e)   -- the item places facing 0: turn the bed to the player
      if not ctx.live() then return end
      local st = lce.block_state(e.level, e.x, e.y, e.z)
      if not st or st.key ~= keys[1] or F.data(st) ~= 0 then return end
      local look = F.look(e)
      if look and F.opposite(look) ~= 0 then lce.set_block(e.level, e.x, e.y, e.z, keys[1], F.opposite(look)) end
    end)
    ctx.on("BlockUse", function(e)
      if not ctx.live() or not e.player then return end
      local st = lce.block_state(e.level, e.x, e.y, e.z)
      local n
      for i, k in ipairs(keys) do if st and st.key == k then n = i end end
      if not n or n >= 4 then return end
      item = item or lce.resolve_item(keys[1])
      local ps = lce.player.state(e.player)
      local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
      if not held or held.item_id ~= item then return end
      lce.set_block(e.level, e.x, e.y, e.z, keys[n + 1], F.data(st))
      if not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
      return true
    end)
    ctx.on("BlockUse", function(e)
      if not ctx.live() or not e.player then return end
      local st = lce.block_state(e.level, e.x, e.y, e.z)
      local n
      for i, k in ipairs(keys) do if st and st.key == k then n = i end end
      if not n then return end
      dye = dye or lce.resolve_item("minecraft:dye")
      local ps = lce.player.state(e.player)
      local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
      if not held or held.item_id ~= dye or held.aux ~= 15 then return end
      if n < 4 then
        lce.set_block(e.level, e.x, e.y, e.z, keys[n + 1], F.data(st))
      else
        lce.drop_item(e.level, e.x, e.y, e.z, keys[1], 1)
      end
      if not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
      return true
    end)
  end
  return def
end

return B
