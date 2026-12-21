-- Java 1.19: mud brick wall (1.5 / 3, the game's WallBlock made of mud bricks). Recipe: 6 mud bricks -> 6 walls.
local W = require("lib.walls")
local MB = "backport:mud_bricks"
return {
  id = "mud_brick_wall", update = "wild", java = "1.19", title = "Mud brick wall", default = true,
  needs = {"mud"},
  blocks = {W.wall("backport:mud_brick_wall", "Mud Brick Wall", MB, MB, 1500, 3000)},
  recipes = {W.recipe("backport:mud_brick_wall", MB, "backport:mud_brick_wall")},
}
