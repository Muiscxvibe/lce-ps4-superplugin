-- Java 1.17 light block: an invisible block that gives light 0..15 (one block per level; Java keeps the level as a block state and
-- shows 16 items in the Creative menu), no collision, unbreakable as in Java (hardness -1: API 1.13 flag `unbreakable`; blast resistance 10000, the largest the API
-- takes, where Java's is 3600000.8). The game draws nothing for it (JigsawBlock's render shape -1: API 1.13 flag `invisible`).
-- Not here: Java's particle that marks a light block while the player holds one, waterlogging.
local D = require("lib.blockdef")
local art = require("art.ores")
local def = {id = "light_block", update = "caves_cliffs_1", java = "1.17", title = "Light block", default = true, textures = {}, blocks = {}}
for level = 0, 15 do
  local key = "backport:light_" .. level
  def.textures[#def.textures + 1] = D.tex(key, art.tinted_glass())
  local b = D.block(key, "Light", {hardness = 1000000, resistance = 10000000, tool = false, material = 0, sound = 5, light = level > 0 and level or nil,
                                   texture = key, tab = "minecraft:decorations"})
  b.no_collision, b.invisible, b.unbreakable, b.harvest_tier = true, true, true, 0
  def.blocks[#def.blocks + 1] = b
end

-- Java shows a marker where a light block is only while a player holds a light item. The block draws nothing, so a tinted stock
-- particle (the game's mobspell, registered below) marks each light block within 4 blocks of a player who holds one, twice a second.
local MARK = "backport:light_marker"
def.RADIUS = 4
function def.behaviour(ctx)
  local MP = require("lib.mod_particles")
  local modded = MP.register()   -- Java's block_marker: the light item's picture, 80 ticks, half a block
  if not modded and lce.register_particle then pcall(lce.register_particle, {key = MARK, clone_of = "minecraft:mobspell", tint_rgb = 0xffe060}) end
  local tick, held_ids, block_ids, levels = 0, nil, nil, nil
  ctx.on("ServerTick", function(e)
    if not ctx.live() or not lce.player or not (modded or lce.spawn_registered_particle) then return end
    tick = tick + 1
    if tick % 10 ~= 0 then return end
    if not held_ids then
      held_ids, block_ids, levels = {}, {}, {}
      for level = 0, 15 do
        local k = "backport:light_" .. level
        local it, bl = lce.resolve_item(k), lce.resolve_block(k)
        if it and it > 0 then held_ids[it] = true end
        if bl and bl > 0 then block_ids[bl] = true; levels[bl] = level end
      end
    end
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      local held = ps and lce.player.get_slot(p, ps.selected_slot)
      if held and held_ids[held.item_id] then
        local px, py, pz = math.floor(ps.x), math.floor(ps.y), math.floor(ps.z)
        local R = def.RADIUS
        for x = px - R, px + R do for y = py - R, py + R do for z = pz - R, pz + R do
          local v = lce.get_block(e.level, x, y, z)
          if v and v > 0 and block_ids[v & 0xfff] then
            if modded then MP.spawn(e.level, MP.marker_key(levels[v & 0xfff] or 0), x + 0.5, y + 0.5, z + 0.5, 0, 0, 0, 1, 0)
            else pcall(lce.spawn_registered_particle, e.level, MARK, x + 0.5, y + 0.5, z + 0.5, 1, 0) end
          end
        end end end
      end
    end
  end)
end
return def
