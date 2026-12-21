-- Java 1.17 lightning rod, in each oxidation stage, plain and waxed (Java LightningRodBlock / WeatheringLightningRodBlock).
-- Shape: a 4 x 16 x 4 pole (6..10) along its axis; it faces the clicked face like Java (LCE_PLACE_FACING_6: data 0..5 = D U N S W E,
-- the tip points away from the block it sits on).
-- Hardness 3, resistance 6, stone pickaxe, copper sounds; recipe 3 copper ingots in a column.
-- A bolt that strikes it (natively, blocks195 LCE_BLOCK_REDSTONE_ROD: the block powers 15 on every side, and strongly into the
-- block it is attached to, for 8 ticks) also takes back the oxidation around it (lib/weathering.lua).
-- In a thunderstorm Java sends every strike to the nearest rod within 128 blocks that is the top block of its column
-- (ServerLevel.findLightningRod): done natively too, see blocks195.h (the LightningBolt moveTo hook), no Lua needed.
-- Every state is its own block (1.95 has no state properties for mod blocks): stage x waxed x powered; only the unpowered block of
-- each kind has an item and every state drops it. Plain rods age like copper on random ticks (ChangeOverTimeBlock with the neighbour rule: lib/weathering.lua); an axe
-- scrapes a stage off or the wax; honeycomb waxes. The electric sparks of level event 3002 are firework sparks (no electric spark in 1.95). Not yet: water-
-- logging (no state properties), the skeleton-trap check that Java 26 makes at a rod.
local art = require("art.blocks")
local D = require("lib.blockdef")
local W = require("lib.weathering")
local STAGES = {"", "exposed_", "weathered_", "oxidized_"}
local NAMES = {"Lightning Rod", "Exposed Lightning Rod", "Weathered Lightning Rod", "Oxidized Lightning Rod"}
local TINT = {0xc8734f, 0xa58467, 0x6e9b71, 0x55a586}
local ON_TINT = 0xf4e6a8
local ING = "backport:copper_ingot"

local function base_key(stage, waxed) return "backport:" .. (waxed and "waxed_" or "") .. STAGES[stage + 1] .. "lightning_rod" end
local function key_of(stage, waxed, powered) return base_key(stage, waxed) .. (powered and "_on" or "") end
local function tex_of(stage, powered) return "backport:" .. (powered and "" or STAGES[stage + 1]) .. "lightning_rod" .. (powered and "_on" or "") end

local def = {
  id = "lightning_rod", update = "caves_cliffs_1", java = "1.17", title = "Lightning rod", default = true,
  needs = {"copper", "honeycomb"}, uses = {"copper_palette"},
  textures = {D.tex(tex_of(0, true), art.polished(ON_TINT))}, blocks = {}, recipes = {},
}
local KIND = {}   -- block key -> {stage, waxed, powered}
-- RodBlock: Block.box(6, 0, 6, 10, 16, 10) along Y, the same turned for X and Z; one set per facing D U N S W E.
local Y, X, Z = {{6, 0, 6, 10, 16, 10}}, {{0, 6, 6, 16, 10, 10}}, {{6, 6, 0, 10, 10, 16}}
local BOXES = {Y, Y, Z, Z, X, X}
for stage = 0, 3 do
  def.textures[#def.textures + 1] = D.tex(tex_of(stage, false), art.polished(TINT[stage + 1]))
  for _, waxed in ipairs({false, true}) do
    for _, powered in ipairs({false, true}) do
      local key = key_of(stage, waxed, powered)
      local b = D.block(key, (waxed and "Waxed " or "") .. NAMES[stage + 1], {hardness = 3000, resistance = 6000, tier = 2,
        material = 2, sound = 4, texture = tex_of(stage, powered), tab = "minecraft:redstone"})
      b.placement = 4                      -- LCE_PLACE_FACING_6
      b.variant_boxes = BOXES
      b.rod = true                         -- LCE_BLOCK_REDSTONE_ROD
      b.family = base_key(stage, waxed)    -- the unpowered / powered pair
      b.redstone_signal = powered and 15 or 0
      if powered then b.no_item = true; b.drop = base_key(stage, waxed) end
      if not waxed and stage < 3 then b.random_tick = true end
      def.blocks[#def.blocks + 1] = b
      KIND[key] = {stage = stage, waxed = waxed, powered = powered}
    end
  end
  if stage == 0 then   -- Java crafts only the fresh rod (3 copper ingots in a column); the other stages come from oxidation
    def.recipes[#def.recipes + 1] = {key = "backport:lightning_rod", result = base_key(0, false), count = 1, width = 1, height = 3,
      cells = {ING, ING, ING}}
  end
  def.recipes[#def.recipes + 1] = {key = "backport:waxed_" .. STAGES[stage + 1] .. "lightning_rod", result = base_key(stage, true),
    count = 1, shapeless = true, cells = {base_key(stage, false), "backport:honeycomb"}}
end
def.KIND, def.key_of = KIND, key_of
def.BOXES = BOXES

-- The next stage of a plain rod, keeping powered (nil = stays). The odds are lib/weathering.lua's (this pure helper: no ageing neighbours; the real tick counts them).
function def.aged(kind, roll)
  if kind.waxed or not W.isolated(kind.stage, roll) then return nil end
  return key_of(kind.stage + 1, false, kind.powered)
end
-- LightningBolt.clearCopperOnLightningStrike: the keys a struck / walked-over rod becomes
function def.previous(kind)
  if kind.waxed or kind.stage == 0 then return nil end
  return key_of(kind.stage - 1, false, kind.powered)
end
function def.first(kind) return key_of(0, false, kind.powered) end

local AXES = {"minecraft:wooden_axe", "minecraft:stone_axe", "minecraft:iron_axe", "minecraft:golden_axe",
              "minecraft:diamond_axe", "backport:netherite_axe", "backport:copper_axe"}
function def.behaviour(ctx)
  local ids
  local function item_ids()
    if not ids then
      ids = {axe = {}, honeycomb = lce.resolve_item("backport:honeycomb")}
      for _, k in ipairs(AXES) do local n = lce.resolve_item(k); if n and n > 0 then ids.axe[n] = true end end
    end
    return ids
  end
  W.provider({
    live = ctx.live,
    match = function(st) return KIND[st.key] ~= nil end,
    weathering = function(st) return not KIND[st.key].waxed end,
    waxed = function(st) return KIND[st.key].waxed end,
    previous = function(st) local k = def.previous(KIND[st.key]); if k then return k, st.data end end,
    first = function(st) return def.first(KIND[st.key]), st.data end,
  })
  local strike = W.on_strike(lce)
  ctx.on("LightningStrike", function(e)
    local st = e.level and lce.block_state(e.level, e.x, e.y, e.z)
    if st and KIND[st.key] and KIND[st.key].powered then W.spark(lce, e.level, e.x, e.y, e.z, 12) end   -- LightningRodBlock: levelEvent(3002)
    return strike(e)
  end)
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if kind and not kind.waxed and W.changes(e.level, e.x, e.y, e.z, kind.stage) then
      lce.set_block(e.level, e.x, e.y, e.z, key_of(kind.stage + 1, false, kind.powered), st.data)
    end
  end)
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if not kind then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held then return end
    local i = item_ids()
    if held.item_id == i.honeycomb and not kind.waxed then            -- HoneycombItem: wax on
      local status = lce.set_block(e.level, e.x, e.y, e.z, key_of(kind.stage, true, kind.powered), st.data)
      if status ~= nil and status ~= 0 and status ~= true then return end
      if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.consume_held_item(e.player, 1) end
      return true
    elseif i.axe[held.item_id] then                                     -- AxeItem: wax off, else scrape a stage
      local nxt
      if kind.waxed then nxt = key_of(kind.stage, false, kind.powered)
      elseif kind.stage > 0 then nxt = key_of(kind.stage - 1, false, kind.powered) end
      if not nxt then return end
      local status = lce.set_block(e.level, e.x, e.y, e.z, nxt, st.data)
      if status ~= nil and status ~= 0 and status ~= true then return end
      if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.damage_held_item(e.player, 1) end
      return true
    end
  end)
end

return def
