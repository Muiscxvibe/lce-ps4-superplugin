-- A feature of plain cross plants (fungi, roots, bushes, dry grass, flowers): one texture, one block per plant, Java's soil
-- rule (lib/plants.lua) and nothing else. Hardness 0, the block drops itself.
--   local def = CrossSet.new{id, update, java, title, needs}
--   def.add(key, name, art, {soil, hang, light, flammability, ignite_odds, tab})
local D = require("lib.blockdef")
local plants = require("lib.plants")
local C = {}

function C.new(o)
  local def = {id = o.id, update = o.update, java = o.java, title = o.title, default = true, needs = o.needs,
               textures = {}, blocks = {}, PLANTS = {}}
  function def.add(key, name, art, t)
    t = t or {}
    def.textures[#def.textures + 1] = D.tex(key, art)
    def.blocks[#def.blocks + 1] = D.plant(key, name, key, {tab = t.tab, flammability = t.flammability, ignite_odds = t.ignite_odds, light = t.light, random_tick = t.random_tick})
    def.PLANTS[key] = {item = key, soil = t.soil, hang = t.hang}
  end
  function def.behaviour(ctx) plants.behaviour(ctx, {plants = def.PLANTS}) end
  return def
end

return C
