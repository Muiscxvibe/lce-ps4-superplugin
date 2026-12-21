-- Java 1.21.4: resin brick wall (1.5 / 6, the game's WallBlock made of resin bricks). Recipe: 6 resin bricks -> 6 walls.
local W = require("lib.walls")
local RB = "backport:resin_bricks"
return {
  id = "resin_wall", update = "garden_awakens", java = "1.21.4", title = "Resin brick wall", default = true,
  needs = {"resin"},
  blocks = {W.wall("backport:resin_brick_wall", "Resin Brick Wall", RB, RB, 1500, 6000)},
  recipes = {W.recipe("backport:resin_brick_wall", RB, "backport:resin_brick_wall")},
}
