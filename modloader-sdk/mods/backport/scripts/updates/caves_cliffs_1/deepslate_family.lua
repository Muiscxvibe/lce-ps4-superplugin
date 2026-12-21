-- Java 1.17: polished deepslate, deepslate bricks and tiles (with cracked ones by smelting) and chiseled deepslate, all
-- 3.5/6, any pickaxe. Polished = 4 cobbled -> 4, bricks = 4 polished -> 4, tiles = 4 bricks -> 4.
local art = require("art.blocks")
local D = require("lib.blockdef")
local C, P, B, T = "backport:cobbled_deepslate", "backport:polished_deepslate", "backport:deepslate_bricks", "backport:deepslate_tiles"
local RGB = 0x48484e
local function b(k, n) return D.block(k, n, {hardness = 3500}) end
return {
  id = "deepslate_family", update = "caves_cliffs_1", java = "1.17", title = "Deepslate bricks, tiles", default = true,
  needs = {"deepslate"},
  textures = {D.tex(P, art.polished(RGB)), D.tex(B, art.bricks(RGB)), D.tex("backport:cracked_deepslate_bricks", art.bricks(RGB, true)),
              D.tex(T, art.tiles(RGB)), D.tex("backport:cracked_deepslate_tiles", art.tiles(RGB, true)),
              D.tex("backport:chiseled_deepslate", art.chiseled(RGB))},
  blocks = {b(P, "Polished Deepslate"), b(B, "Deepslate Bricks"), b("backport:cracked_deepslate_bricks", "Cracked Deepslate Bricks"),
            b(T, "Deepslate Tiles"), b("backport:cracked_deepslate_tiles", "Cracked Deepslate Tiles"), b("backport:chiseled_deepslate", "Chiseled Deepslate"),
            D.stairs("backport:cobbled_deepslate_stairs", "Cobbled Deepslate Stairs", C, nil, {hardness = 3500, resistance = 6000}),
            D.stairs("backport:polished_deepslate_stairs", "Polished Deepslate Stairs", P, nil, {hardness = 3500, resistance = 6000}),
            D.stairs("backport:deepslate_brick_stairs", "Deepslate Brick Stairs", B, nil, {hardness = 3500, resistance = 6000}),
            D.stairs("backport:deepslate_tile_stairs", "Deepslate Tile Stairs", T, nil, {hardness = 3500, resistance = 6000})},
  recipes = {D.square("backport:polished_deepslate", C, P), D.square("backport:deepslate_bricks", P, B), D.square("backport:deepslate_tiles", B, T),
             D.stairs_recipe("backport:cobbled_deepslate_stairs", C, "backport:cobbled_deepslate_stairs"),
             D.stairs_recipe("backport:polished_deepslate_stairs", P, "backport:polished_deepslate_stairs"),
             D.stairs_recipe("backport:deepslate_brick_stairs", B, "backport:deepslate_brick_stairs"),
             D.stairs_recipe("backport:deepslate_tile_stairs", T, "backport:deepslate_tile_stairs")},
  smelting = {
    {key = "backport:cracked_deepslate_bricks", input = B, result = "backport:cracked_deepslate_bricks", count = 1, xp_milli = 100},
    {key = "backport:cracked_deepslate_tiles", input = T, result = "backport:cracked_deepslate_tiles", count = 1, xp_milli = 100},
  },
}
