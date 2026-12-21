-- Walls (Java WallBlock): the game's WallBlock made of a base block, which gives it hardness, blast resistance, sound and
-- material; it joins every wall, fence gate and solid block. The picture is the wall's own (the base's pictures).
local D = require("lib.blockdef")
local W = {}
-- key, name, base block key, picture key, hardness / resistance in milli units (those of the base: documentation, the game copies them)
function W.wall(key, name, base, texture, hardness, resistance)
  local b = D.block(key, name, {hardness = hardness or 1500, resistance = resistance or 6000, texture = texture, tab = "minecraft:decorations"})
  b.shape, b.base = "wall", base
  return b
end
-- Java: 6 of the block -> 6 walls (two rows of three)
function W.recipe(key, from, to)
  return {key = key, result = to, count = 6, width = 3, height = 2, cells = {from, from, from, from, from, from}}
end
return W
