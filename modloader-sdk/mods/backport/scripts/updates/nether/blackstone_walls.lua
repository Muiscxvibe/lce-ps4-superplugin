-- Java 1.16: blackstone (1.5 / 6), polished blackstone (2 / 6) and polished blackstone brick walls (1.5 / 6): the game's
-- WallBlock made of the block, any pickaxe. Recipe: 6 of the block -> 6 walls.
local W = require("lib.walls")
local BS, P, PB = "backport:blackstone", "backport:polished_blackstone", "backport:polished_blackstone_bricks"
return {
  id = "blackstone_walls", update = "nether", java = "1.16", title = "Blackstone walls", default = true,
  needs = {"blackstone"},
  blocks = {
    W.wall("backport:blackstone_wall", "Blackstone Wall", BS, BS, 1500),
    W.wall("backport:polished_blackstone_wall", "Polished Blackstone Wall", P, P, 2000),
    W.wall("backport:polished_blackstone_brick_wall", "Polished Blackstone Brick Wall", PB, PB, 1500),
  },
  recipes = {
    W.recipe("backport:blackstone_wall", BS, "backport:blackstone_wall"),
    W.recipe("backport:polished_blackstone_wall", P, "backport:polished_blackstone_wall"),
    W.recipe("backport:polished_blackstone_brick_wall", PB, "backport:polished_blackstone_brick_wall"),
  },
}
