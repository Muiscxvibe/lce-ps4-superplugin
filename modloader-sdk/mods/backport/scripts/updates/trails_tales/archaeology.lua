-- Java 1.20 archaeology: suspicious sand and suspicious gravel (BrushableBlock; strength 0.25 as the jar, shovel, sand / gravel sound), the brush
-- (a shovel-kind item with mining speed 1: the SDK gives durability only to tool kinds; durability 64; feather over a copper ingot over a stick) and Java's six archaeology loot tables (read from the 26.3 jar).
--  * One block per kind, the low two data bits = the dusted level (Java's `dusted` state, four pictures).
--  * Brushing (BrushableBlockEntity.brush): a brush stroke is ignored for 10 ticks after the last; after 40 idle ticks the count decays by two every four ticks;
--    a completed excavation damages the brush by 1; the dusted level is 0 for 0 strokes, 1 for 1..2, 2 for 3..5, 3 for 6..9; the 10th stroke turns the
--    block into sand / gravel and drops its loot through the first brushed face until progress fully decays.
--  * Breaking the block destroys its contents. A partial excavation keeps its rolled loot across a reload using the world store.
-- APPROXIMATIONS: the SDK has no "held use" event, so ONE RIGHT CLICK WITH THE BRUSH IS ONE STROKE (Java: one every 10 ticks while the use button
-- is held). Generated trail ruins carry their own table. An unfilled block gets a table at its first stroke (sand: desert_well, gravel:
-- ocean_ruin_cold); Java hand-placed ones have no loot. Other features fill it with `def.fill(level, x, y, z, table)`.
-- Missing features leave their items out of the roll. Suspicious stew uses the registered effect durations instead of random durations.
-- Suspicious sand does not fall. A full or unavailable store retains a roll only in memory.
local art = require("lib.art")
local D = require("lib.blockdef")
local BD = require("lib.block_data")
local Levels = require("lib.levels")
local A = art.c
local BRUSH, SAND, GRAVEL = "backport:brush", "backport:suspicious_sand", "backport:suspicious_gravel"
local ROWS = {
  "..............bb", ".............bbb", "............bbb.", "...........bbb..", "..........sbb...", ".........sss....", "........sss.....", ".......sss......",
  "......sss.......", ".....sss........", "....sss.........", "...cc...........", "..ccc...........", "..ccc...........", "...c............", "................",
}
local PAL = {b = A(0xd9c58a), s = A(0x8a5f34), c = A(0xc87c4a)}
local ruins = require("lib.trail_ruins")
local def = {
  structures = {ruins.template}, worldgen = {ruins.feature},
  id = "archaeology", update = "trails_tales", java = "1.20", title = "Archaeology", default = true,
  textures = {}, items = {}, blocks = {}, recipes = {},
}
def.needs = {"copper", "brush"}   -- the brush item (and its recipe) is armored_paws/brush.lua: one item for archaeology and armadillos
local STEP = {[0] = {0,-1,0}, {0,1,0}, {0,0,-1}, {0,0,1}, {-1,0,0}, {1,0,0}}
local KINDS = {
  {SAND, "Suspicious Sand", 0xdcd0a0, 7, "minecraft:sand", "desert_well"},
  {GRAVEL, "Suspicious Gravel", 0x8a8480, 2, "minecraft:gravel", "ocean_ruin_cold"},
}
for _, k in ipairs(KINDS) do
  local variants = {{}}
  for d = 0, 3 do
    local tex = k[1] .. "_" .. d
    def.textures[#def.textures + 1] = D.tex(tex, require("art.blocks").plain(0x7300 + d + k[4], k[3] - d * 0x080808))
    if d > 0 then variants[#variants + 1] = {name = k[2], texture = tex} end
  end
  local b = D.block(k[1], k[2], {hardness = 250, resistance = 250, tool = "shovel", material = 4, sound = k[4], texture = k[1] .. "_0", tab = "minecraft:building_blocks"})
  b.harvest_tool, b.harvest_tier = nil, 0
  b.no_drop = true
  b.drop_base = true -- dusting progress and loot-table bits are block state, not item variants
  -- Gravel 4..7 and 8..11 retain the common/rare table in the saved block data while dusting changes.
  if k[1] == GRAVEL then
    for i = 4, 11 do variants[i + 1] = {name = k[2], texture = GRAVEL .. "_" .. (i % 4)} end
  end
  b.variants = variants
  def.blocks[#def.blocks + 1] = b
end

-- The well contains one stew entry. Its effect is a second roll, so it does not outweigh the other finds.
local STEWS = {}
for _, effect in ipairs({"night_vision", "jump_boost", "weakness", "blindness", "poison", "saturation"}) do
  STEWS[#STEWS + 1] = "backport:suspicious_stew_" .. effect
end
-- Java's tables: {item or variants, weight, aux?}. Legacy dye and pane colours use opposite numbering.
local TABLES = {
  desert_well = {{"backport:arms_up_pottery_sherd", 2}, {"backport:brewer_pottery_sherd", 2}, {"minecraft:brick", 1}, {"minecraft:emerald", 1}, {"minecraft:stick", 1}, {STEWS, 1}},
  desert_pyramid = {{"backport:archer_pottery_sherd", 1}, {"backport:miner_pottery_sherd", 1}, {"backport:prize_pottery_sherd", 1}, {"backport:skull_pottery_sherd", 1},
                    {"minecraft:diamond", 1}, {"minecraft:tnt", 1}, {"minecraft:gunpowder", 1}, {"minecraft:emerald", 1}},
  ocean_ruin_cold = {{"backport:blade_pottery_sherd", 1}, {"backport:explorer_pottery_sherd", 1}, {"backport:mourner_pottery_sherd", 1}, {"backport:plenty_pottery_sherd", 1},
                     {"minecraft:iron_axe", 1}, {"minecraft:emerald", 2}, {"minecraft:wheat", 2}, {"minecraft:wooden_hoe", 2}, {"minecraft:coal", 2},
                     {"minecraft:gold_nugget", 2}},
  ocean_ruin_warm = {{"backport:angler_pottery_sherd", 1}, {"backport:shelter_pottery_sherd", 1}, {"backport:snort_pottery_sherd", 1}, {"backport:sniffer_egg", 1},
                     {"minecraft:iron_axe", 1}, {"minecraft:emerald", 2}, {"minecraft:wheat", 2}, {"minecraft:wooden_hoe", 2}, {"minecraft:coal", 2},
                     {"minecraft:gold_nugget", 2}},
  trail_ruins_common = {{"minecraft:emerald", 2}, {"minecraft:wheat", 2}, {"minecraft:wooden_hoe", 2}, {"minecraft:clay", 2},
                        {"minecraft:brick", 2}, {"minecraft:dye", 2, 11}, {"minecraft:dye", 2, 4}, {"minecraft:dye", 2, 12},
                        {"minecraft:dye", 2, 15}, {"minecraft:dye", 2, 14}, {"backport:red_candle", 2}, {"backport:green_candle", 2}, {"backport:purple_candle", 2},
                        {"backport:brown_candle", 2}, {"minecraft:stained_glass_pane", 1, 2}, {"minecraft:stained_glass_pane", 1, 6},
                        {"minecraft:stained_glass_pane", 1, 11}, {"minecraft:stained_glass_pane", 1, 3}, {"minecraft:stained_glass_pane", 1, 14},
                        {"minecraft:stained_glass_pane", 1, 4}, {"minecraft:stained_glass_pane", 1, 10},
                        {"backport:spruce_hanging_sign", 1}, {"backport:oak_hanging_sign", 1}, {"minecraft:gold_nugget", 1}, {"minecraft:coal", 1}, {"minecraft:wheat_seeds", 1},
                        {"minecraft:beetroot_seeds", 1}, {"minecraft:deadbush", 1}, {"minecraft:flower_pot", 1}, {"minecraft:string", 1}, {"minecraft:lead", 1}},
  trail_ruins_rare = {{"backport:burn_pottery_sherd", 1}, {"backport:danger_pottery_sherd", 1}, {"backport:friend_pottery_sherd", 1}, {"backport:heart_pottery_sherd", 1},
                      {"backport:heartbreak_pottery_sherd", 1}, {"backport:howl_pottery_sherd", 1}, {"backport:sheaf_pottery_sherd", 1},
                      {"backport:wayfinder_armor_trim_smithing_template", 1}, {"backport:raiser_armor_trim_smithing_template", 1},
                      {"backport:shaper_armor_trim_smithing_template", 1}, {"backport:host_armor_trim_smithing_template", 1}, {"backport:music_disc_relic", 1}},
}
def.TABLES = TABLES
-- one weighted pick (RNG injectable for tests); `have(key)` says whether the item exists
function def.roll(name, rnd, have)
  local pool, total = {}, 0
  for _, e in ipairs(TABLES[name] or {}) do
    if type(e[1]) == "table" then
      local variants = {}
      for _, item in ipairs(e[1]) do
        if not have or have(item) then variants[#variants + 1] = item end
      end
      if #variants > 0 then pool[#pool + 1] = {variants, e[2]}; total = total + e[2] end
    elseif not have or have(e[1], e[3]) then
      pool[#pool + 1] = e; total = total + e[2]
    end
  end
  if total == 0 then return nil end
  rnd = rnd or math.random
  local r = rnd(total)
  for _, e in ipairs(pool) do
    r = r - e[2]
    if r <= 0 then
      if type(e[1]) == "table" then return e[1][rnd(#e[1])] end
      return e[1], e[3]
    end
  end
end
function def.dusted(count)
  if count <= 0 then return 0 elseif count < 3 then return 1 elseif count < 6 then return 2 end
  return 3
end
def.RESET, def.COOLDOWN, def.NEEDED = 40, 10, 10

local state, active = {}, {}
local function key(level, x, y, z) return tostring(level) .. ":" .. x .. "," .. y .. "," .. z end
function def.fill(level, x, y, z, tname)
  local k = key(level, x, y, z)
  active[k], state[k] = nil, {count = 0, table = tname}
end

function def.behaviour(ctx)
  local brush
  local tick = 0
  -- The first stroke unpacks the loot once, including the exact dye/pane colour.
  -- Save only that result. The brush counter and cooldown restart when the world is reopened.
  local function stored() return lce.store and lce.store.get and lce.store.set end
  local function clear(level, x, y, z)
    local k = key(level, x, y, z)
    local s = state[k]
    if s and s.dim and stored() then BD.set(s.dim, x, y, z, "brush_find", nil) end
    active[k], state[k] = nil, nil
  end
  ctx.on("WorldUnload", function()
    state, active, tick = {}, {}, 0
  end)
  local sand_id, gravel_id
  local function forget(e)
    if stored() and e.level and e.block_id and lce.resolve_block then
      sand_id = sand_id or lce.resolve_block(SAND)
      gravel_id = gravel_id or lce.resolve_block(GRAVEL)
      if e.block_id == sand_id or e.block_id == gravel_id then
        local dim = Levels.touch(e.level)
        if BD.get(dim, e.x, e.y, e.z, "brush_find") then BD.set(dim, e.x, e.y, e.z, "brush_find", nil) end
      end
    end
    if next(state) then clear(e.level, e.x, e.y, e.z) end
  end
  ctx.on("BlockBroken", forget)
  ctx.on("BlockPlace", forget)
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    tick = tick + 1
    -- Only the recently brushed cells need scheduled updates. Keep rolled contents when progress reaches zero.
    for k, s in pairs(active) do
      if tick >= s.reset_at then
        local st = lce.block_state(s.level, s.x, s.y, s.z)
        if not st or st.key ~= s.block then
          active[k] = nil
          if st then clear(s.level, s.x, s.y, s.z) else s.count, s.cool_until = 0, nil end
        else
          s.count = math.max(0, s.count - 2)
          s.reset_at = tick + 4
          local d = s.base + def.dusted(s.count)
          if d ~= (st.data or 0) then lce.set_block(s.level, s.x, s.y, s.z, s.block, d) end
          if s.count == 0 then active[k], s.cool_until = nil, nil end
        end
      end
    end
  end)
  local function have(item, aux)
    if aux and not (lce.container and lce.container.drop) then return false end
    return lce.resolve_item and (lce.resolve_item(item) or -1) > 0
  end
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() or not e.player then return end
    brush = brush or lce.resolve_item(BRUSH)
    if not brush or brush <= 0 or e.item_id ~= brush then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind
    if st and st.key == SAND then kind = KINDS[1] elseif st and st.key == GRAVEL then kind = KINDS[2] end
    if not kind then return end
    local dim = stored() and Levels.touch(e.level)
    local k = key(e.level, e.x, e.y, e.z)
    local s = state[k]
    local base = kind[1] == GRAVEL and ((st.data or 0) & 12) or 0
    if not s or (s.block and (s.block ~= kind[1] or s.base ~= base)) then
      local pool = base == 4 and "trail_ruins_common" or base == 8 and "trail_ruins_rare" or kind[6]
      s = {count = 0, table = pool}
      local find = dim and BD.get(dim, e.x, e.y, e.z, "brush_find")
      if type(find) == "table" and find.block == kind[1] and find.base == base then
        s.dim, s.loot, s.aux = dim, find.loot or false, find.aux
      end
      state[k] = s
    end
    s.base = base
    if s.count == 0 then s.exit = STEP[e.face] or STEP[1] end
    s.reset_at = tick + def.RESET
    if s.cool_until and tick < s.cool_until then return true end
    s.cool_until = tick + def.COOLDOWN
    s.level, s.x, s.y, s.z, s.block = e.level, e.x, e.y, e.z, kind[1]
    active[k] = s
    if s.loot == nil then
      s.loot, s.aux = def.roll(s.table, nil, have)
      if not s.loot then s.loot = false end
      if dim then
        s.dim = dim
        BD.set(dim, e.x, e.y, e.z, "brush_find", {block = s.block, base = base, loot = s.loot, aux = s.aux})
      end
    end
    if s.count + 1 >= def.NEEDED then
      if lce.set_block(e.level, e.x, e.y, e.z, kind[5], 0) ~= 0 then return true end
      clear(e.level, e.x, e.y, e.z)
      local d = s.exit or STEP[1]
      local x, y, z = e.x + d[1], math.max(0, math.min(255, e.y + d[2])), e.z + d[3]
      if s.aux and have(s.loot, s.aux) then
        lce.container.drop(x, y, z, lce.resolve_item(s.loot), s.aux, 1)
      elseif s.loot and not s.aux and have(s.loot) then
        lce.drop_item(e.level, x, y, z, s.loot, 1)
      end
      lce.damage_held_item(e.player, 1)
    else
      s.count = s.count + 1
      local d = s.base + def.dusted(s.count)
      if d ~= (st.data or 0) then lce.set_block(e.level, e.x, e.y, e.z, kind[1], d) end
    end
    return true
  end)
end
return def
