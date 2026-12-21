-- Java 26.1 golden dandelion (hardness 0, drops itself, burn odds 60 / 100): the flower only. Its effect on baby mobs (they
-- stop growing up when it is held) needs a stock-mob hook and is not here.
local D = require("lib.blockdef")
local art = require("art.wood")
local plants = require("lib.plants")
local K = "backport:golden_dandelion"
local PLANTS = {[K] = {item = K}}
return {
  id = "golden_dandelion", update = "tiny_takeover", java = "26.1", title = "Golden dandelion", default = true,
  textures = {D.tex(K, art.flower(0xf2c21a, 0xfff08a))},
  blocks = {D.plant(K, "Golden Dandelion", K, {flammability = 100, ignite_odds = 60})},
  PLANTS = PLANTS,
  behaviour = function(ctx) plants.behaviour(ctx, {plants = PLANTS}) end,
}
