-- Java 1.17 powder snow cauldron (LayeredCauldronBlock with the powder snow interaction map): a cauldron holding powder snow, 1..3 levels (the bucket gives 3).
-- The 1.95 cauldron is a stock class whose data value is its water level (0..3) and cannot carry a second fluid, so this is a separate mod block drawn
-- as a cauldron (own geometry, Java's cauldron pictures in private builds), one block with data 0 / 1 / 2 = level 1 / 2 / 3. Content height (6 + 3 * level) / 16.
--  * A powder snow bucket on a stock or snow cauldron (unless underwater): it becomes a full (level 3) powder snow cauldron and the player keeps an empty bucket.
--  * An empty bucket on a FULL powder snow cauldron: back to the empty stock cauldron, the player gets a powder snow bucket (lower levels cannot be bucketed).
--  * Breaking it drops the cauldron item (the snow is lost). Hardness 2 / blast resistance 2 as the stock cauldron, any pickaxe.
--  * Snowfall (LayeredCauldronBlock.handlePrecipitation, snow type): while it snows on an open cauldron one level is added with chance 0.1 per random tick (Java: the
--    same 0.1 test per precipitation tick of the column). Snow = rain or thunder in a cold biome (frozen ocean / river, ice plains, ice mountains, cold beach, cold taiga,
--    ice spikes) with no block above. An EMPTY stock cauldron cannot be filled by snow (it receives no ticks): only an existing powder snow cauldron grows.
--  * A burning thing inside it is put out (InsideBlockEffectType.EXTINGUISH; Java's LayeredCauldronBlock.entityInside has no freezing: only the powder snow BLOCK freezes).
--  * Comparator (BlockAnalog): the level, 1..3.
-- Not done: lowering a level with a burning entity, banners or armour cleaning (not part of the powder snow map).
local art = require("lib.art")
local D = require("lib.blockdef")
local A = art.c
local KEY, BUCKET, SNOW = "backport:powder_snow_cauldron", "backport:powder_snow_bucket", "backport:powder_snow"
local def = {
  id = "powder_snow_cauldron", update = "caves_cliffs_1", java = "1.17", title = "Powder snow cauldron", default = true, needs = {"powder_snow"},
  textures = {}, blocks = {}, models = {},
}
local function plain(seed, rgb) return require("art.blocks").plain(seed, rgb) end
for i, e in ipairs({{"side", 0x4a4a4e}, {"inner", 0x2e2e32}, {"top", 0x55555a}, {"bottom", 0x35353a}}) do
  def.textures[#def.textures + 1] = D.tex("backport:powder_snow_cauldron_" .. e[1], plain(0x7600 + i, e[2]))
end
local variants, vboxes = {{}}, {}
for level = 1, 3 do
  if level > 1 then variants[#variants + 1] = {name = "Powder Snow Cauldron", texture = "backport:powder_snow_cauldron_side"} end
  -- collision / outline: the four walls and the floor (the legs are only drawn)
  vboxes[level] = {{0, 3, 0, 16, 16, 2}, {0, 3, 14, 16, 16, 16}, {0, 3, 2, 2, 16, 14}, {14, 3, 2, 16, 16, 14}, {2, 3, 2, 14, 4, 14}}
end
local b = D.block(KEY, "Cauldron", {hardness = 2000, resistance = 2000, tier = 1, texture = "backport:powder_snow_cauldron_side", tab = "minecraft:decorations"})
b.variants, b.variant_boxes, b.no_item, b.drop = variants, vboxes, true, "minecraft:cauldron"
b.random_tick, b.comparator_callback = true, true
def.blocks[1] = b
-- the model: walls (open top), floor, four legs, and the content plane at (6 + 3 * level) / 16
-- Java 26.3 block/template_cauldron_level1..3 (the cauldron with its content plane at 9 / 12 / 15), elements verbatim; the content picture is the powder snow
local JAVA_ELEMENTS = {
  {
    {from = {0, 3, 0}, to = {2, 16, 16}, faces = {down = {texture = "#inside"}, east = {texture = "#side"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}, west = {texture = "#side", cullface = "west"}}},
    {from = {2, 3, 2}, to = {14, 4, 14}, faces = {down = {texture = "#inside"}, up = {texture = "#inside"}}},
    {from = {14, 3, 0}, to = {16, 16, 16}, faces = {down = {texture = "#inside"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}, west = {texture = "#side"}}},
    {from = {2, 3, 0}, to = {14, 16, 2}, faces = {down = {texture = "#inside"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, up = {texture = "#top", cullface = "up"}}},
    {from = {2, 3, 14}, to = {14, 16, 16}, faces = {down = {texture = "#inside"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}}},
    {from = {0, 0, 0}, to = {4, 3, 2}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {0, 0, 2}, to = {2, 3, 4}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, south = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {12, 0, 0}, to = {16, 3, 2}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {14, 0, 2}, to = {16, 3, 4}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, south = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {0, 0, 14}, to = {4, 3, 16}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, west = {texture = "#side", cullface = "west"}}},
    {from = {0, 0, 12}, to = {2, 3, 14}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {12, 0, 14}, to = {16, 3, 16}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, west = {texture = "#side"}}},
    {from = {14, 0, 12}, to = {16, 3, 14}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {2, 4, 2}, to = {14, 9, 14}, faces = {up = {texture = "#content", tintindex = 0}}},
  },
  {
    {from = {0, 3, 0}, to = {2, 16, 16}, faces = {down = {texture = "#inside"}, east = {texture = "#side"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}, west = {texture = "#side", cullface = "west"}}},
    {from = {2, 3, 2}, to = {14, 4, 14}, faces = {down = {texture = "#inside"}, up = {texture = "#inside"}}},
    {from = {14, 3, 0}, to = {16, 16, 16}, faces = {down = {texture = "#inside"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}, west = {texture = "#side"}}},
    {from = {2, 3, 0}, to = {14, 16, 2}, faces = {down = {texture = "#inside"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, up = {texture = "#top", cullface = "up"}}},
    {from = {2, 3, 14}, to = {14, 16, 16}, faces = {down = {texture = "#inside"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}}},
    {from = {0, 0, 0}, to = {4, 3, 2}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {0, 0, 2}, to = {2, 3, 4}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, south = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {12, 0, 0}, to = {16, 3, 2}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {14, 0, 2}, to = {16, 3, 4}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, south = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {0, 0, 14}, to = {4, 3, 16}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, west = {texture = "#side", cullface = "west"}}},
    {from = {0, 0, 12}, to = {2, 3, 14}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {12, 0, 14}, to = {16, 3, 16}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, west = {texture = "#side"}}},
    {from = {14, 0, 12}, to = {16, 3, 14}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {2, 4, 2}, to = {14, 12, 14}, faces = {up = {texture = "#content", tintindex = 0}}},
  },
  {
    {from = {0, 3, 0}, to = {2, 16, 16}, faces = {down = {texture = "#inside"}, east = {texture = "#side"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}, west = {texture = "#side", cullface = "west"}}},
    {from = {2, 3, 2}, to = {14, 4, 14}, faces = {down = {texture = "#inside"}, up = {texture = "#inside"}}},
    {from = {14, 3, 0}, to = {16, 16, 16}, faces = {down = {texture = "#inside"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}, west = {texture = "#side"}}},
    {from = {2, 3, 0}, to = {14, 16, 2}, faces = {down = {texture = "#inside"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, up = {texture = "#top", cullface = "up"}}},
    {from = {2, 3, 14}, to = {14, 16, 16}, faces = {down = {texture = "#inside"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, up = {texture = "#top", cullface = "up"}}},
    {from = {0, 0, 0}, to = {4, 3, 2}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {0, 0, 2}, to = {2, 3, 4}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, south = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {12, 0, 0}, to = {16, 3, 2}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side", cullface = "north"}, south = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {14, 0, 2}, to = {16, 3, 4}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, south = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {0, 0, 14}, to = {4, 3, 16}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, west = {texture = "#side", cullface = "west"}}},
    {from = {0, 0, 12}, to = {2, 3, 14}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side"}, north = {texture = "#side"}, west = {texture = "#side", cullface = "west"}}},
    {from = {12, 0, 14}, to = {16, 3, 16}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side"}, south = {texture = "#side", cullface = "south"}, west = {texture = "#side"}}},
    {from = {14, 0, 12}, to = {16, 3, 14}, faces = {down = {texture = "#bottom", cullface = "down"}, east = {texture = "#side", cullface = "east"}, north = {texture = "#side"}, west = {texture = "#side"}}},
    {from = {2, 4, 2}, to = {14, 15, 14}, faces = {up = {texture = "#content", tintindex = 0}}},
  },
}
local function model(level)
  local els = JAVA_ELEMENTS[level]
  return {ambientocclusion = false, textures = {particle = "backport:powder_snow_cauldron_side", side = "backport:powder_snow_cauldron_side",
          inside = "backport:powder_snow_cauldron_inner", top = "backport:powder_snow_cauldron_top", bottom = "backport:powder_snow_cauldron_bottom", content = SNOW},
          elements = els}
end
def.model = model
-- a minimal JSON writer for the model tables above (arrays of numbers, objects of strings)
local function enc(v)
  local t = type(v)
  if t == "number" then return (("%g"):format(v)) end
  if t == "string" then return '"' .. v:gsub('"', '\\"') .. '"' end
  if t == "boolean" then return tostring(v) end
  local out = {}
  if #v > 0 then
    for _, x in ipairs(v) do out[#out + 1] = enc(x) end
    return "[" .. table.concat(out, ", ") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do out[#out + 1] = enc(k) .. ": " .. enc(v[k]) end
  return "{" .. table.concat(out, ", ") .. "}"
end
for level = 1, 3 do
  def.models[#def.models + 1] = {block = KEY, layer = "cutout", json = enc(model(level)), variant = level - 1}
end

-- pure: the interactions, on plain values. `cell` = {kind = "cauldron" (stock, data 0..3) | "snow_cauldron" (level 1..3) | other}
function def.bucket_on(cell, held)
  if held == "powder_snow_bucket" and (cell.kind == "cauldron" or cell.kind == "snow_cauldron") then return {place = KEY, data = 2, give = "minecraft:bucket"} end
  if held == "bucket" and cell.kind == "snow_cauldron" and cell.level == 3 then return {place = "minecraft:cauldron", data = 0, give = BUCKET} end
  return nil
end
function def.content_height(level) return 6 + 3 * level end
-- cold biomes where it snows instead of raining (temperature < 0.15 in 1.95: frozen ocean 10, frozen river 11, ice plains 12, ice mountains 13, cold beach 26, cold taiga 30 / 31,
-- ice plains spikes 140, cold taiga M 158)
def.COLD = {[10] = true, [11] = true, [12] = true, [13] = true, [26] = true, [30] = true, [31] = true, [140] = true, [158] = true}
function def.snows(weather, biome, open_sky) return weather ~= "clear" and def.COLD[biome] == true and open_sky == true end
function def.next_level(level, roll) if level < 3 and roll < 0.1 then return level + 1 end return level end

local function apply(e, result)
  if lce.set_block(e.level, e.x, e.y, e.z, result.place, result.data) ~= 0 then return true end
  local ps = lce.player.state(e.player)
  if ps and ps.gamemode ~= "creative" and ps.gamemode ~= 1 then
    lce.consume_held_item(e.player, 1)
    lce.give_item(e.player, result.give, 1)
  end
  if lce.play_sound then pcall(lce.play_sound, e.level, e.x + 0.5, e.y + 0.5, e.z + 0.5, "liquid.water") end
  return true
end
-- CauldronInteractions.fillPowderSnowInteraction consumes the click without
-- spending the bucket when water occupies the cell above the cauldron.
function def.fill(e)
  local v = lce.get_block(e.level, e.x, e.y, e.z)
  if not v or v <= 0 then return end
  local kind = "cauldron"
  if (v & 0xfff) ~= 118 then
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= KEY then return end
    kind = "snow_cauldron"
  end
  if e.y < 255 then
    local above = lce.get_block(e.level, e.x, e.y + 1, e.z)
    local fluid = lce.world and lce.world.get_fluid and lce.world.get_fluid(e.x, e.y + 1, e.z)
    local function water(id) return id and ((id & 0xfff) == 8 or (id & 0xfff) == 9) end
    if water(above) or water(fluid) then return true end
  end
  return apply(e, def.bucket_on({kind = kind}, "powder_snow_bucket"))
end

function def.behaviour(ctx)
  local empty
  ctx.on("BlockAnalog", function(e)   -- the comparator reads the level (Java LayeredCauldronBlock.getAnalogOutputSignal)
    if not ctx.live() or e.key ~= KEY then return end
    e.signal = (e.data or 0) + 1
  end)
  ctx.on("BlockTick", function(e)   -- snowfall
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= KEY then return end
    local level = (st.variant or st.data or 0) + 1
    if level >= 3 then return end
    local w = lce.world and lce.world.state and lce.world.state()
    local biome = lce.world and lce.world.biome and lce.world.biome(e.x, e.z)
    local open = true
    for dy = 1, 255 - e.y do
      local v = lce.get_block(e.level, e.x, e.y + dy, e.z)
      if v and v > 0 and (v & 0xfff) ~= 0 then open = false break end
    end
    if def.snows(w and w.weather or "clear", biome, open) then
      local nl = def.next_level(level, math.random())
      if nl ~= level then lce.set_block(e.level, e.x, e.y, e.z, KEY, nl - 1) end
    end
  end)
  ctx.on("BlockEntityInside", function(e)   -- EXTINGUISH
    if not ctx.live() or not e.entity then return end
    local st = D.contact_state(e)
    if st and st.key == KEY then pcall(lce.set_fire, e.entity, 0) end
  end)
  ctx.on("BlockUse", function(e)   -- an empty bucket on a full powder snow cauldron
    if not ctx.live() or not e.player then return end
    empty = empty or lce.resolve_item("minecraft:bucket")
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= KEY then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id ~= empty then return end
    local result = def.bucket_on({kind = "snow_cauldron", level = (st.variant or st.data or 0) + 1}, "bucket")
    if result then return apply(e, result) end
  end)
end
return def
