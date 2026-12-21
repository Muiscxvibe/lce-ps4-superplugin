-- Java 1.16: crying obsidian (hardness 50, blast resistance 1200, diamond pickaxe, light 10).
local art = require("art.blocks")
local D = require("lib.blockdef")
return {
  id = "crying_obsidian", update = "nether", java = "1.16", title = "Crying obsidian", default = true,
  textures = {D.tex("backport:crying_obsidian", art.plain(0xc0b5, 0x24103e))},
  blocks = {D.block("backport:crying_obsidian", "Crying Obsidian", {hardness = 50000, resistance = 1200000, tier = 4, light = 10})},
}
