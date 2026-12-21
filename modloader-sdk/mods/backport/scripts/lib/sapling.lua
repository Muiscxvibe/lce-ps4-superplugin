-- A sapling feature (cherry, pale oak, poplar, mangrove propagule): the sapling item / block and its stage-1 twin (Java's STAGE
-- property, as two blocks because a cross plant has no data values), growing as lib/plants.lua says. Hardness 0, burn odds none.
--   S.def{id, update, java, title, needs, wood, name, rgb, tree, [suffix = "sapling"], [soil], [tex]}
-- The grown tree is Trees.grow_named(level, x, y, z, o.tree) when `tree` is a name, or a lib/trees spec.
local D = require("lib.blockdef")
local plants = require("lib.plants")
local Trees = require("lib.trees")
local art = require("art.wood")
local S = {}

function S.def(o)
  local sfx = o.suffix or "sapling"
  local k0, k1 = "backport:" .. o.wood .. "_" .. sfx, "backport:" .. o.wood .. "_" .. sfx .. "_stage1"
  local def = {id = o.id, update = o.update, java = o.java, title = o.title, default = true, needs = o.needs,
               textures = {D.tex(k0, art.sapling(o.rgb))}, blocks = {}}
  def.blocks[1] = D.plant(k0, o.name, k0, {random_tick = true})
  def.blocks[2] = D.plant(k1, o.name, k0, {random_tick = true, no_item = true, drop = k0})
  -- MangrovePropaguleBlock is Java's one waterloggable sapling. Keep the
  -- source water in the retail fluid layer through both growth stages.
  if o.waterloggable then def.blocks[1].waterloggable, def.blocks[2].waterloggable = true, true end
  local tree = o.tree
  if o.mega then   -- Java's mega trees (pale oak): only four saplings in a 2x2 grow, from the north-west one
    local name = o.tree
    tree = function(level, x, y, z)
      for _, off in ipairs({{0, 0}, {-1, 0}, {0, -1}, {-1, -1}}) do
        local cx, cz = x + off[1], z + off[2]
        local cells = {{cx, cz}, {cx + 1, cz}, {cx, cz + 1}, {cx + 1, cz + 1}}
        local all = true
        for _, c in ipairs(cells) do
          local st = lce.block_state(level, c[1], y, c[2])
          if not st or (st.key ~= k0 and st.key ~= k1) then all = false; break end
          local soil = lce.get_block(level, c[1], y - 1, c[2])
          if not soil or soil < 0 or not plants.on_soil(level, c[1], y, c[2], o.soil) then all = false; break end
          c[3] = st.key
        end
        if all then
          return Trees.grow_named(level, cx, y, cz, name, nil, cells)
        end
      end
      return false   -- a lone sapling does not grow (Java)
    end
  elseif type(tree) == "string" then
    local name = tree
    tree = function(level, x, y, z)
      -- The sampled trunk may replace its origin. Carry the exact stage-1 sapling
      -- state through preflight so an intervening player block is never mistaken
      -- for the sapling that triggered this growth.
      return Trees.grow_named(level, x, y, z, name, nil, {{x, z, k1}})
    end
  end
  def.SAPLINGS = {[k0] = {item = k0, next = k1, soil = o.soil}, [k1] = {item = k0, tree = tree, soil = o.soil}}
  function def.behaviour(ctx) plants.behaviour(ctx, {saplings = def.SAPLINGS}) end
  return def
end

return S
