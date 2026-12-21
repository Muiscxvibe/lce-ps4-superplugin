-- Java 1.16 weeping vines (hang from the block above, grow down) and twisting vines (stand on the block below, grow up): hardness
-- 0, drop themselves, burn odds none. A vine is a tip block plus body blocks; a random tick (1 in 10: Java's growth speed is
-- 10 percent) lets a tip below the 25th block add a body and a new tip beyond it. Using bone meal on a tip grows it once. The Nether
-- generation of these vines and the shears-only rules of the body are not here.
local D = require("lib.blockdef")
local W = require("art.wood")
local plants = require("lib.plants")
local MAX = 25
local def = {id = "nether_vines", update = "nether", java = "1.16", title = "Weeping, twisting vines", default = true, needs = {"nether_plants"},
             textures = {}, blocks = {}}
local PLANTS, SAPLINGS = {}, {}
local DIR = {weeping_vines = -1, twisting_vines = 1}   -- the way each grows
def.DIR = DIR
for _, name in ipairs({"weeping_vines", "twisting_vines"}) do
  local tip, body = "backport:" .. name, "backport:" .. name .. "_plant"
  def.textures[#def.textures + 1] = D.tex(tip, W.hanging(name == "weeping_vines" and 0xb83a3a or 0x1a9a8a, 3, 10))
  def.textures[#def.textures + 1] = D.tex(body, W.hanging(name == "weeping_vines" and 0xa03030 or 0x16807a, 5, 16))
  local vine_loot = {{item = tip, when = "silk"}, {item = tip, when = "shears", alt = true},   -- Java loot: Silk Touch or shears, else 33 / 55 / 77 / 100 % by Fortune
                     {item = tip, alt = true, chance_ppm = {330000, 550000, 770000, 1000000}}}
  def.blocks[#def.blocks + 1] = D.plant(tip, name == "weeping_vines" and "Weeping Vines" or "Twisting Vines", tip, {random_tick = true})
  def.blocks[#def.blocks + 1] = D.plant(body, name == "weeping_vines" and "Weeping Vines" or "Twisting Vines", body, {no_item = true, drop = tip})
  def.blocks[#def.blocks].loot, def.blocks[#def.blocks - 1].loot = vine_loot, vine_loot
  local hang = name == "weeping_vines"
  PLANTS[body] = {item = tip, hang = hang, soil = not hang and "solid" or nil, upper = true}   -- the body is kept by its chain
  local grow = function(level, x, y, z)   -- a tip: add a body block here and a tip beyond
    local dy = DIR[name]
    local len = 1
    while len < MAX do
      local st = lce.block_state(level, x, y - dy * len, z)
      if not st or st.key ~= body then break end
      len = len + 1
    end
    if len >= MAX then return false end
    if lce.get_block(level, x, y + dy, z) ~= 0 then return false end
    lce.set_block(level, x, y, z, body, 0)
    lce.set_block(level, x, y + dy, z, tip, 0)
    return true
  end
  PLANTS[tip] = {item = tip, hang = hang, soil = not hang and "solid" or nil}
  SAPLINGS[tip] = {item = tip, hang = hang, soil = not hang and "solid" or nil, chance = 10, tree = grow}
end
def.PLANTS, def.SAPLINGS = PLANTS, SAPLINGS
function def.behaviour(ctx) plants.behaviour(ctx, {plants = PLANTS, saplings = SAPLINGS}) end
return def
