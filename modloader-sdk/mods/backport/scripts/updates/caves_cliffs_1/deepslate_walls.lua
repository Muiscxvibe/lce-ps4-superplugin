-- Java 1.17: cobbled deepslate, polished deepslate, deepslate brick and deepslate tile walls (the game's WallBlock made of the
-- block: 3.5 / 6, any pickaxe). Recipe: 6 of the block -> 6 walls.
local W = require("lib.walls")
local C, P, B, T = "backport:cobbled_deepslate", "backport:polished_deepslate", "backport:deepslate_bricks", "backport:deepslate_tiles"
return {
  id = "deepslate_walls", update = "caves_cliffs_1", java = "1.17", title = "Deepslate walls", default = true,
  needs = {"deepslate_family"},
  blocks = {
    W.wall("backport:cobbled_deepslate_wall", "Cobbled Deepslate Wall", C, C, 3500),
    W.wall("backport:polished_deepslate_wall", "Polished Deepslate Wall", P, P, 3500),
    W.wall("backport:deepslate_brick_wall", "Deepslate Brick Wall", B, B, 3500),
    W.wall("backport:deepslate_tile_wall", "Deepslate Tile Wall", T, T, 3500),
  },
  recipes = {
    W.recipe("backport:cobbled_deepslate_wall", C, "backport:cobbled_deepslate_wall"),
    W.recipe("backport:polished_deepslate_wall", P, "backport:polished_deepslate_wall"),
    W.recipe("backport:deepslate_brick_wall", B, "backport:deepslate_brick_wall"),
    W.recipe("backport:deepslate_tile_wall", T, "backport:deepslate_tile_wall"),
  },
}
