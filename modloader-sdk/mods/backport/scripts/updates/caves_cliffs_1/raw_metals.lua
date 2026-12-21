-- Java 1.17: raw iron and raw gold (items), their blocks (5 / 6; raw iron needs a stone pickaxe, raw gold an iron one;
-- 9 raw -> 1 block and back) and smelting them (iron ingot 0.7 xp, gold ingot 1.0 xp, 200 ticks as any smelting).
-- In Java the ores drop the raw items: the stock iron and gold ores do here too, through `harvest` rules (lce:harvest_loot 1.4:
-- blocks195 gives those two stock blocks a private vtable that asks the loader's rules first). On a host without them
-- the ores drop themselves as in 1.95. The deepslate ores (deepslate_ores) and the Creative menu give the raw items too.
local A = require("lib.art")
local items = require("art.items")
local art = require("art.blocks")
local D = require("lib.blockdef")
local c = A.c
local PAL = {
  iron = {o = c(0x3a2a22), d = c(0x7a5a45), m = c(0xb08568), l = c(0xd3ad8d), h = c(0xefd2b8)},
  gold = {o = c(0x5a3a08), d = c(0xb07d12), m = c(0xe0a824), l = c(0xf6cd4a), h = c(0xfff0a0)},
}
local RGB = {iron = 0xb08568, gold = 0xe0a824}
local def = {id = "raw_metals", update = "caves_cliffs_1", java = "1.17", title = "Raw iron and gold", default = true,
             textures = {}, items = {}, blocks = {}, recipes = {}, smelting = {}, harvest = {}}
for i, m in ipairs({{"iron", "Iron", 2, "minecraft:iron_ingot", 700}, {"gold", "Gold", 3, "minecraft:gold_ingot", 1000}}) do
  local id, name, tier = m[1], m[2], m[3]
  local item, block = "backport:raw_" .. id, "backport:raw_" .. id .. "_block"
  def.textures[#def.textures + 1] = {key = item, atlas = "items", art = A.paint(items.TEMPLATES.raw, PAL[id])}
  def.textures[#def.textures + 1] = D.tex(block, art.plain(0x7a10 + i, RGB[id]))
  def.items[#def.items + 1] = {key = item, name = "Raw " .. name, texture = item, creative_tab = "minecraft:materials"}
  def.blocks[#def.blocks + 1] = D.block(block, "Block of Raw " .. name, {hardness = 5000, resistance = 6000, tier = tier})
  def.recipes[#def.recipes + 1] = {key = block, result = block, count = 1, width = 3, height = 3,
                                   cells = {item, item, item, item, item, item, item, item, item}}
  def.recipes[#def.recipes + 1] = {key = item .. "_from_block", result = item, count = 9, shapeless = true, cells = {block}}
  -- the stock ore drops the raw item (Java loot table iron_ore / gold_ore: raw metal, Fortune's ore_drops; Silk Touch still gives the ore)
  def.harvest[#def.harvest + 1] = {key = "backport:raw_" .. id .. "_from_ore", block = "minecraft:" .. id .. "_ore", item = item, min = 1, max = 1, bonus = "ore_drops"}
  def.smelting[#def.smelting + 1] = {key = "backport:" .. m[4]:gsub("minecraft:", "") .. "_from_raw", input = item, result = m[4], count = 1, xp_milli = m[5]}
end
return def
