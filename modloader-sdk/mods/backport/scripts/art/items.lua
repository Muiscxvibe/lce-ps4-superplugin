-- Original 16x16 item art for Backport (no Mojang asset). Templates use shade symbols:
-- o outline, d dark, m mid, l light, h highlight, s/S tool handle dark/light.
local A = require("lib.art")
local c = A.c

local T = {}

T.ingot = {
  "................", "................", "................", "................", "................",
  "......oooooooo..",
  ".....ohhhhhhllo.",
  "....ohllllllmmo.",
  "...ohllllllmmdo.",
  "..ohllllllmmddo.",
  ".ommmmmmmmmddo..",
  ".oddddddddddo...",
  "..oooooooooo....",
  "................", "................", "................",
}

T.scrap = {
  "................", "................", "................", "................",
  "......ooo.......",
  "....oohllo......",
  "...ohllmmloo....",
  "..ohlmmmmmlho...",
  "..olmmddmmmmo...",
  ".ohmmdmmmmmdo...",
  ".olmmmmmddmdo...",
  ".odmmmddmmddo...",
  "..oddddmdddo....",
  "...ooooooooo....",
  "................", "................",
}

T.raw = {
  "................", "................", "................", "................",
  ".....oooo.......",
  "....ohhllo.oo...",
  "...ohllmmlohlo..",
  "..ohllmmmmlmmo..",
  "..olmmmdmmmmdo..",
  "..olmmdddmmmdo..",
  ".ohmmmmdmmmdo...",
  ".olmmmmmmddo....",
  ".odddmmdddo.....",
  "..oooodddo......",
  "......ooo.......",
  "................",
}

T.nugget = {
  "................", "................", "................", "................", "................",
  "......oo........",
  ".....ohlo.......",
  "....ohllmo......",
  "....olmmdo..oo..",
  ".....oddo..ohlo.",
  "......oo...omdo.",
  "............oo..",
  "..oo............",
  ".ohlo...........",
  ".omdo...........",
  "..oo............",
}

T.sword = {
  "............ooo.",
  "...........ohlo.",
  "..........ohlmo.",
  ".........ohlmo..",
  "........ohlmo...",
  ".......ohlmo....",
  "......ohlmo.....",
  "..oo.ohlmo......",
  "..odoohlmo......",
  "...odhlmo.......",
  "....odmo........",
  "...oSoodo.......",
  "..oSso.oo.......",
  ".oSso...........",
  "osso............",
  "ooo.............",
}

T.pickaxe = {
  "................",
  "...oooooo.......",
  "..ohhhllmoo.....",
  "...ooolllmmo....",
  "......oollmdo...",
  "........oSlmdo..",
  ".......oSsolmdo.",
  "......oSso.olmo.",
  ".....oSso...omdo",
  "....oSso....omdo",
  "...oSso......odo",
  "..oSso.......oo.",
  ".oSso...........",
  "oSso............",
  "oso.............",
  "oo..............",
}

T.axe = {
  "................",
  "........oooo....",
  ".......ohhllo...",
  "......ohllmmdo..",
  "......ollmmddo..",
  ".......oommdSo..",
  ".........oSsoo..",
  "........oSso....",
  ".......oSso.....",
  "......oSso......",
  ".....oSso.......",
  "....oSso........",
  "...oSso.........",
  "..oSso..........",
  ".oSso...........",
  ".oo.............",
}

T.shovel = {
  "..........oooo..",
  ".........ohhllo.",
  "........ohllmmdo",
  "........ollmmddo",
  "........olmmddo.",
  ".........odddo..",
  "........oSooo...",
  ".......oSso.....",
  "......oSso......",
  ".....oSso.......",
  "....oSso........",
  "...oSso.........",
  "..oSso..........",
  ".oSso...........",
  "oSso............",
  "ooo.............",
}

T.hoe = {
  "................",
  ".....oooooooo...",
  "....ohhhhllmdo..",
  "....olmdooooSo..",
  ".....ooo..oSso..",
  ".........oSso...",
  "........oSso....",
  ".......oSso.....",
  "......oSso......",
  ".....oSso.......",
  "....oSso........",
  "...oSso.........",
  "..oSso..........",
  ".oSso...........",
  "oSso............",
  "ooo.............",
}

T.disc = {
  "................",
  ".....oooooo.....",
  "...ooddddddoo...",
  "..oddhhhdddddo..",
  "..odhlddddddddo.",
  ".odhlddddddddddo",
  ".odhdddllllddddo",
  ".oddddlmmmmldddo",
  ".oddddlmoomldddo",
  ".oddddlmmmmldddo",
  ".odddddllllddddo",
  ".oddddddddddddo.",
  "..odddddddddddo.",
  "..ooddddddddoo..",
  "...ooooooooo....",
  "................",
}

local HANDLE = {s = c(0x4f3820), S = c(0x8a6538)}

-- Material palettes: outline and four shades.
T.NETHERITE = {o = c(0x161316), d = c(0x2c272c), m = c(0x433c43), l = c(0x5f565f), h = c(0x847a84)}
T.COPPER = {o = c(0x3d1f10), d = c(0x8a4426), m = c(0xbf6a3d), l = c(0xe0905f), h = c(0xf6bf98)}

local function tool(shape, mat) return A.paint(T[shape], A.palette(mat, HANDLE)) end

local I = {}
I.netherite_scrap = A.paint(T.scrap, A.palette(T.NETHERITE, {h = c(0x8c6f6a), l = c(0x6b4f4b)}))
I.netherite_ingot = A.paint(T.ingot, T.NETHERITE)
I.raw_copper = A.paint(T.raw, A.palette(T.COPPER, {d = c(0x7a3c22), h = c(0xf0a774)}))
I.copper_ingot = A.paint(T.ingot, T.COPPER)
I.copper_nugget = A.paint(T.nugget, T.COPPER)
-- music discs: a dark disc, the label colour is the disc's own
local function disc(label) return A.paint(T.disc, {o = c(0x0d0d0d), d = c(0x1f1f24), h = c(0x4a4a52), l = c(label), m = c(label), }) end
I.music_disc_pigstep = disc(0xe08a9a); I.music_disc_otherside = disc(0x3c9a8f); I.music_disc_5 = disc(0x6a6a6a)
I.music_disc_relic = disc(0xb89a6a); I.music_disc_creator = disc(0xd9a441); I.music_disc_creator_music_box = disc(0xe0c070)
I.music_disc_precipice = disc(0x5a7fb0); I.music_disc_tears = disc(0x7fb4d6); I.music_disc_lava_chicken = disc(0xd9552a); I.music_disc_bounce = disc(0x9ad65a)
for _, shape in ipairs({"sword", "pickaxe", "axe", "shovel", "hoe"}) do
  I["netherite_" .. shape] = tool(shape, T.NETHERITE)
  I["copper_" .. shape] = tool(shape, T.COPPER)
end

local AMETHYST = {o = c(0x2e1d4a), d = c(0x5a3d8c), m = c(0x7a56b4), l = c(0x9c79d6), h = c(0xd9c6f7)}
I.amethyst_shard = A.paint({
  "................", "................", "..........oo....", ".........ohlo...",
  "........ohllo...", ".......ohlmlo...", "......ohlmmo....", ".....ohlmmdo....",
  "....ohlmmdo.....", "...ohlmmdo......", "...olmmdo.......", "..olmmdo........",
  "..odddo.........", "...ooo..........", "................", "................",
}, AMETHYST)

local HONEY = {o = c(0x6b3f0e), d = c(0xb86f14), m = c(0xe59a2c), l = c(0xf6c04a), h = c(0xfde38a)}
I.honeycomb = A.paint({
  "................", "................", "....oooooooo....", "...ohhllllmmo...",
  "..ohlllmmmmmdo..", "..olommmomdmdo..", "..olmmmmmmmmdo..", "..olmoddmmmodo..",
  "..olmmmmmmmmdo..", "..olmmmommdmdo..", "..ommmmmmmmddo..", "...odddddddddo..",
  "....oooooooooo..", "................", "................", "................",
}, HONEY)

local BOTTLE = {o = c(0x3a2a14), d = c(0xc2770f), m = c(0xeea225), l = c(0xf8c95a), h = c(0xe8f2f6)}
I.honey_bottle = A.paint({
  "................", "......oooo......", "......ohho......", ".......oo.......",
  "......o..o......", ".....ohhhho.....", "....ohllllmo....", "....ohlllmmo....",
  "...ohllmmmmdo...", "...olllmmmmdo...", "...olmmmmmddo...", "...ommmmmdddo...",
  "....ommdddddo...", ".....oooooo.....", "................", "................",
}, BOTTLE)

-- Goat horn: own drawn stand-in (private builds use Java's goat_horn.png): a curved tan horn with a dark mouthpiece.
local HORN = {o = c(0x3a2d1a), d = c(0x8a7550), m = c(0xb9a273), l = c(0xd9c9a0), h = c(0xf1e7c8)}
I.goat_horn = A.paint({
  "................", "................", "...........oo...", "..........ohho..",
  ".........ohllmo.", "........ohllmdo.", ".......ohllmdo..", "......ohllmmdo..",
  ".....ohllmmdo...", "....ohlmmddo....", "...ohmmmddo.....", "..ohmmmddo......",
  "..odmmddo.......", "...oddoo........", "....oo..........", "................",
}, HORN)

-- Spyglass (1.17): own drawn stand-in (private builds use Java's spyglass.png): a copper telescope on the diagonal with a glass lens.
local SPY = {o = c(0x3a2a22), d = c(0x8a5a3c), m = c(0xc07a52), l = c(0xe0a07a), h = c(0xf6d2b4), g = c(0x8fd0e8)}
I.spyglass = A.paint({
  "............oooo", "...........ogggo", "..........ohgggo", ".........ohlmddo",
  "........ohlmdo..", ".......ohmmdo...", "......ohmmdo....", ".....ohmmdo.....",
  "....ohmddo......", "...ohmddo.......", "..ohmddo........", "..odmddo........",
  "...odmdo........", "....odo.........", ".....o..........", "................",
}, SPY)

-- Boats and chest boats (own drawn stand-ins; private builds use Java's boat / chest_boat icons): a hull seen from the side in the wood's colour, with a small chest for the chest boat.
I.boat = A.paint({
  "................", "................", "................", "................",
  "................", "................", ".om..........om.", ".om..........om.",
  ".oddddddddddddo.", ".ohhhhhhhhhhhho.", "..ollllllllllo..", "...ommmmmmmmo...",
  "....oddddddo....", ".....oooooo.....", "................", "................",
}, {o = c(0x3a2a18), d = c(0x7a5b32), m = c(0xa07c47), l = c(0xb8955c), h = c(0xd0b078)})
I.chest_boat = A.paint({
  "................", "................", "................", "................",
  ".....kkkkkk.....", ".....kcccck.....", ".om..keggek..om.", ".om..kkkkkk..om.",
  ".oddddddddddddo.", ".ohhhhhhhhhhhho.", "..ollllllllllo..", "...ommmmmmmmo...",
  "....oddddddo....", ".....oooooo.....", "................", "................",
}, {o = c(0x3a2a18), d = c(0x7a5b32), m = c(0xa07c47), l = c(0xb8955c), h = c(0xd0b078), k = c(0x4a3010), c = c(0xb8863b), e = c(0x8a5f24), g = c(0xe0d070)})

-- Smithing template (Java armor trim smithing template): a sand-coloured card with a pattern emblem; the emblem colour tells the patterns apart.
I.smithing_template = A.paint({
  "................", "..oooooooooooo..", "..olllllllllllo.", "..olhhhhhhhhllo.",
  "..olhmmmmmmhllo.", "..olhmeeeemhllo.", "..olhmeeeemhllo.", "..olhmeeeemhllo.",
  "..olhmeeeemhllo.", "..olhmmmmmmhllo.", "..olhhhhhhhhllo.", "..olllllllllllo.",
  "...oddddddddddo.", "....oooooooooo..", "................", "................",
}, {o = c(0x3a2a22), l = c(0x8a7c68), h = c(0xb8a98c), m = c(0x6d6556), d = c(0x5a4e40), e = c(0xffffff)})

-- Warped fungus on a stick: a fishing rod with the warped fungus on its end.
I.warped_fungus_on_a_stick = A.paint({
  "................", "...........ooo..", "..........oggto.", ".........ogttto.",
  "........ottttho.", ".......ooooooo..", "......oh.o......", ".....oh..o......",
  "....oh..........", "...oh...........", "..oh............", ".oh.............",
  "oh..............", "................", "................", "................",
}, {o = c(0x2a1a10), h = c(0x8a6a3a), g = c(0x2fb59d), t = c(0x1a7f78)})

-- Glow ink sac: own drawn stand-in (private builds use Java's glow_ink_sac.png): a teal sac with bright glowing flecks.
local GINK = {o = c(0x0e3a3a), d = c(0x1a6e6a), m = c(0x2aa89c), l = c(0x6ee0cc), h = c(0xc8fff0)}
I.glow_ink_sac = A.paint({
  "................", "................", ".......oo.......", "......ohho......",
  ".....ohllmo.....", "....ohlhlmdo....", "...ohlllmmmdo...", "...ohlmhmmmdo...",
  "...ohmmmmmddo...", "...odmmhmmddo...", "....oddmmddo....", ".....oodddoo....",
  ".......oo.......", "................", "................", "................",
}, GINK)

-- Armadillo scute: own drawn stand-in (private builds use Java's armadillo_scute.png).
local SCUTE = {o = c(0x3a2a22), d = c(0x7a5c4c), m = c(0xa07c68), l = c(0xc29e88), h = c(0xe0c4b0)}
I.armadillo_scute = A.paint({
  "................", "................", "................", ".......oooo.....",
  "......ohllmo....", ".....ohllmmdo...", "....ohllmmdo....", "....ohlmmddo....",
  ".....ohmmddo....", "......oddddo....", ".......oooo.....", "................",
  "................", "................", "................", "................",
}, SCUTE)

-- Axolotl buckets (Java axolotl_bucket): an iron bucket of water with the axolotl in it; one icon per skin (lucy, wild, gold, cyan, blue).
local BUCKET_ROWS = {
  "................", "................", "................", "................",
  "....oooooooo....", "...ohhhhhhhhlo..", "...owwwwwwwwdo..", "...owppwwppwdo..",
  "...owpqppqpwdo..", "...owwppppwwdo..", "....owwqqwwdo...", "....ohlllmmdo...",
  ".....olmmmdo....", ".....oddddoo....", "......oooo......", "................",
}
local function bucket(p, q)
  return A.paint(BUCKET_ROWS, {o = c(0x2c2c2c), h = c(0xd8d8d8), l = c(0xb4b4b4), m = c(0x8c8c8c), d = c(0x5e5e5e), w = c(0x3f76e4), p = p, q = q})
end
I.axolotl_bucket = {
  bucket(c(0xf3b6c8), c(0xc77f99)),   -- lucy
  bucket(c(0xb08968), c(0x7a5c43)),   -- wild
  bucket(c(0xf6d96b), c(0xc9a93a)),   -- gold
  bucket(c(0x7fd0e8), c(0x4a9fb8)),   -- cyan
  bucket(c(0x5a6fe0), c(0x3345a8)),   -- blue
}

-- Tadpole bucket (Java tadpole_bucket): the same bucket of water with a small dark tadpole.
I.tadpole_bucket = bucket(c(0x2f2418), c(0x1a120c))

-- Blue and brown eggs (Java blue_egg / brown_egg): the egg shape in the shell colour (own drawn stand-ins; private builds use Java's pictures).
local EGG_ROWS = {
  "................", "................", "................", ".....oooooo.....", "....ohhhhhho....", "...ohhhhhhhhlo..", "...ohhhhhhhhlo..", "..ohhhhhhhhhhlo.",
  "..ohhhhhhhhhhlo.", "..ohhhhhhhhhhlo.", "..oshhhhhhhhmlo.", "...osmmmmmmmdo..", "....osmmmmddo...", ".....oooooooo...", "................", "................",
}
local function egg(h, l, m, d) return A.paint(EGG_ROWS, {o = c(0x2c2c2c), h = h, l = l, m = m, d = d, s = m}) end
I.blue_egg = egg(c(0x9ec4e8), c(0xc8def2), c(0x6f9ccc), c(0x4a78a8))
I.brown_egg = egg(c(0xb88a60), c(0xd2ab86), c(0x8c6240), c(0x684828))

-- Sulfur cube bucket (Java sulfur_cube_bucket): the same bucket holding a yellow cube (own drawn stand-in; private builds use Java's picture).
I.sulfur_cube_bucket = A.paint({
  "................", "................", "................", "................",
  "....oooooooo....", "...ohhhhhhhhlo..", "...owyyyyyydo...", "...oyYYYYYYyo...",
  "...oyYZZZZYyo...", "...oyYYYYYYyo...", "....oyyyyyyo....", "....ohlllmmdo...",
  ".....olmmmdo....", ".....oddddoo....", "......oooo......", "................",
}, {o = c(0x2c2c2c), h = c(0xd8d8d8), l = c(0xb4b4b4), m = c(0x8c8c8c), d = c(0x5e5e5e), w = c(0x3f76e4), y = c(0xe0c82a), Y = c(0xb0aa28), Z = c(0x8c8c20)})

-- Brush (Java brush: wooden handle, copper ferrule, bristles): own drawn stand-in.
local BRUSH = {o = c(0x2b2118), s = c(0x6b4a2a), S = c(0x8f6a3d), f = c(0xb8683f), F = c(0xd98a5a), b = c(0xd9c27a), B = c(0xefe0a0)}
I.brush = A.paint({
  "................", "............oo..", "...........obbo.", "..........obBbo.", ".........obBbo..",
  "........ofFbo...", ".......ofFfo....", "......osSso.....", ".....osSso......", "....osSso.......",
  "...osSso........", "..osSso.........", "..oSso..........", "...oo...........", "................", "................",
}, BRUSH)

-- Happy ghast harness (Java harness items): a leather strap pattern around a stripe of the dye colour.
local HARNESS_ROWS = {
  "................", "................", "..oooooooooooo..", ".ohhhhhhhhhhhho.", ".occcccccccccco.", ".oc..........co.",
  ".oc.dddddddd.co.", ".oc.dllllllld.co", ".oc.dddddddd.co.", ".oc..........co.", ".occcccccccccco.", ".ohhhhhhhhhhhho.",
  "..oooooooooooo..", "................", "................", "................",
}
function I.harness(rgb)
  return A.paint(HARNESS_ROWS, {o = c(0x3a2a1a), h = c(0x8a5a32), c = c(rgb), d = c(0x5a3a22), l = c(0xb98a5a)})
end

I.TEMPLATES = T
return I
