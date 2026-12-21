-- Java 1.21: tuff, polished tuff and tuff brick walls (1.5 / 6, the game's WallBlock made of the tuff block, any pickaxe).
-- Recipe: 6 of the block (tuff, polished tuff, tuff bricks) -> 6 walls. Registered after the shared tuff palette
-- (late_blocks), because a wall is built from its base block.
local W = require("lib.walls")
local shared = require("shared.blocks")
local T = "backport:tuff"
local function cell(name) return {item = T, aux = shared.tuff_data(name)} end
local function recipe(wall, from)
  local c = cell(from)
  return {key = "backport:" .. wall, result = "backport:" .. wall, count = 6, width = 3, height = 2, cells = {c, c, c, c, c, c}}
end
return {
  id = "tuff_walls", update = "tricky_trials", java = "1.21", title = "Tuff walls", default = true,
  needs = {"tuff", "tuff_blocks"}, uses = {"tuff_palette"},
  late_blocks = {
    W.wall("backport:tuff_wall", "Tuff Wall", T, "backport:tuff"),
    W.wall("backport:polished_tuff_wall", "Polished Tuff Wall", T, "backport:polished_tuff"),
    W.wall("backport:tuff_brick_wall", "Tuff Brick Wall", T, "backport:tuff_bricks"),
  },
  recipes = {recipe("tuff_wall", "tuff"), recipe("polished_tuff_wall", "polished_tuff"), recipe("tuff_brick_wall", "tuff_bricks")},
}
