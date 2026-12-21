-- Java 1.19: mud (0.5, shovel), packed mud (1/3, mud + wheat), mud bricks (1.5/3, 4 packed mud -> 4).
-- Java's mud collision is 2 px lower: collision_box {0,0,0,16,14,16} under the full-cube outline (lib/sound_types.lua; API 1.32).
local art = require("art.blocks")
local D = require("lib.blockdef")
local M, PM, MB = "backport:mud", "backport:packed_mud", "backport:mud_bricks"
return {
  id = "mud", update = "wild", java = "1.19", title = "Mud", default = true,
  textures = {D.tex(M, art.plain(0x3d01, 0x3c3837)), D.tex(PM, art.plain(0x3d02, 0x8e6b50)), D.tex(MB, art.bricks(0x8a6a50))},
  blocks = {
    D.block(M, "Mud", {hardness = 500, resistance = 500, tool = "shovel", material = 3, sound = 2}),
    D.block(PM, "Packed Mud", {hardness = 1000, resistance = 3000, tool = "shovel", material = 3, sound = 2}),
    D.block(MB, "Mud Bricks", {hardness = 1500, resistance = 3000}),
    D.stairs("backport:mud_brick_stairs", "Mud Brick Stairs", MB, nil, {hardness = 1500, resistance = 3000}),
  },
  recipes = {{key = "backport:packed_mud", result = PM, count = 1, shapeless = true, cells = {M, "minecraft:wheat"}},
             D.square("backport:mud_bricks", PM, MB), D.stairs_recipe("backport:mud_brick_stairs", MB, "backport:mud_brick_stairs")},
}
