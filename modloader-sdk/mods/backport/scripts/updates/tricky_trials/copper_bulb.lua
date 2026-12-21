-- Java 1.21 Tricky Trials: copper bulb in each oxidation stage, plain and waxed. CopperBulbBlock.checkAndFlip: when the
-- redstone reaching it turns on (a rising edge) the bulb toggles between lit and unlit; it remembers being powered, so
-- holding the signal does nothing more. Lit gives light 15 / 12 / 8 / 4 (fresh / exposed / weathered / oxidized) and
-- comparators read 15 when lit, 0 when not. Hardness 3, resistance 6, stone pickaxe, copper sounds.
-- Every state is its own block (light is per block in 1.95): lit x powered per stage and wax; only the unlit, unpowered
-- block of each kind has an item (Java has one item per kind) and every state drops it.
-- Plain bulbs age like copper on random ticks (WeatheringCopper: lib/weathering.lua, with the neighbour rule); an axe scrapes a stage off or the wax; honeycomb waxes (and stops ageing). Recipe: 3 copper blocks, a blaze
-- rod and redstone -> 4 bulbs (" C " / "CBC" / " R "), in each stage; a waxed bulb is crafted the same way from the waxed copper block of its stage
-- (Java's waxed_*_copper_bulb recipes) as well as from the bulb and honeycomb.
-- Sounds: Java's block.copper_bulb.turn_on / turn_off (one file, `block/copper_bulb/toggle`; turn_off plays it at pitch 0.75; both attenuate at 6 blocks,
-- through lce.play_sound's options) play on every toggle, i.e. on each rising edge of power (CopperBulbBlock.checkAndFlip), both for the engine's own swap
-- (BlockNeighbor, read just before the swap) and for a bulb placed beside power. Not yet: Java's copper_bulb break / step / place sound type (the game has
-- only its eight stock types, so the bulb uses the metal one). A host without lce:world_access 1.15 plays the click at the normal range and pitch.
local shared = require("shared.blocks")
local art = require("art.blocks")
local D = require("lib.blockdef")
local W = require("lib.weathering")
local STAGES = {"", "exposed_", "weathered_", "oxidized_"}
local NAMES = {"Copper Bulb", "Exposed Copper Bulb", "Weathered Copper Bulb", "Oxidized Copper Bulb"}
local LIGHT = {15, 12, 8, 4}
local TINT = {0xc8734f, 0xa58467, 0x6e9b71, 0x55a586}
local CHANCE = W.CHANCE

local function base_key(stage, waxed) return "backport:" .. (waxed and "waxed_" or "") .. STAGES[stage + 1] .. "copper_bulb" end
local function key_of(stage, waxed, lit, powered)
  return base_key(stage, waxed) .. (lit and "_lit" or "") .. (powered and "_powered" or "")
end
local function tex_of(stage, lit, powered)   -- Java's four pictures per stage (waxed bulbs look the same)
  return "backport:" .. STAGES[stage + 1] .. "copper_bulb" .. (lit and "_lit" or "") .. (powered and "_powered" or "")
end

local def = {
  id = "copper_bulb", update = "tricky_trials", java = "1.21", title = "Copper bulb", default = true,
  needs = {"copper", "honeycomb"}, uses = {"copper_palette", "waxed_copper_palette"},
  textures = {}, blocks = {}, recipes = {},
}
local KIND = {}   -- block key -> {stage, waxed, lit, powered}
for stage = 0, 3 do
  for _, lit in ipairs({false, true}) do
    for _, powered in ipairs({false, true}) do
      local t = tex_of(stage, lit, powered)
      local c = TINT[stage + 1]
      def.textures[#def.textures + 1] = D.tex(t, lit and art.chiseled(c + 0x202010) or art.tiles(c))
    end
  end
  for _, waxed in ipairs({false, true}) do
    for _, lit in ipairs({false, true}) do
      for _, powered in ipairs({false, true}) do
        local key = key_of(stage, waxed, lit, powered)
        local b = D.block(key, (waxed and "Waxed " or "") .. NAMES[stage + 1], {hardness = 3000, resistance = 6000, tier = 2,
          material = 2, sound = 4, light = lit and LIGHT[stage + 1] or nil, texture = tex_of(stage, lit, powered),
          tab = "minecraft:redstone"})
        b.comparator = true                                  -- hasAnalogOutputSignal
        if lit then b.comparator_output = 15 end              -- getAnalogOutputSignal: lit ? 15 : 0
        if lit or powered then b.no_item = true; b.drop = base_key(stage, waxed) end
        if not waxed and stage < 3 then b.random_tick = true end
        def.blocks[#def.blocks + 1] = b
        KIND[key] = {stage = stage, waxed = waxed, lit = lit, powered = powered}
        -- checkAndFlip, done natively on every neighbour update (server): power arriving toggles the light, leaving keeps it
        if not powered then b.when_powered = key_of(stage, waxed, not lit, true) end
        if powered then b.when_unpowered = key_of(stage, waxed, lit, false) end
      end
    end
  end
  local C = {item = "backport:copper", aux = shared.copper_data(0, stage)}
  def.recipes[#def.recipes + 1] = {key = "backport:" .. STAGES[stage + 1] .. "copper_bulb", result = base_key(stage, false), count = 4,
    width = 3, height = 3, cells = {false, C, false, C, "minecraft:blaze_rod", C, false, "minecraft:redstone", false}}
  def.recipes[#def.recipes + 1] = {key = "backport:waxed_" .. STAGES[stage + 1] .. "copper_bulb", result = base_key(stage, true),
    count = 1, shapeless = true, cells = {base_key(stage, false), "backport:honeycomb"}}
  -- Java waxed_<stage>copper_bulb: the same shape from the waxed block of copper of that stage (waxed_copper block, data = the stage)
  local WB = {item = "backport:waxed_copper", aux = shared.copper_data(0, stage)}
  def.recipes[#def.recipes + 1] = {key = "backport:waxed_" .. STAGES[stage + 1] .. "copper_bulb_from_waxed_block", result = base_key(stage, true), count = 4,
    width = 3, height = 3, cells = {false, WB, false, WB, "minecraft:blaze_rod", WB, false, "minecraft:redstone", false}}
end
def.KIND, def.key_of = KIND, key_of
W.register(function(st) local k = KIND[st.key]; if k and not k.waxed then return k.stage end end)   -- waxed bulbs are plain blocks

-- CopperBulbBlock.checkAndFlip: the block a bulb becomes when the redstone reaching it is `powered_now` (nil = no change).
function def.flip(kind, powered_now)
  if powered_now == kind.powered then return nil end
  local lit = kind.lit
  if not kind.powered then lit = not lit end   -- a rising edge toggles the light
  return key_of(kind.stage, kind.waxed, lit, powered_now)
end
-- WeatheringCopper.changeOverTime: the next stage of a plain bulb, keeping lit / powered (nil = stays).
function def.aged(kind, roll)
  if kind.waxed or kind.stage >= 3 then return nil end
  if roll >= CHANCE * (kind.stage == 0 and 0.75 or 1.0) then return nil end
  return key_of(kind.stage + 1, false, kind.lit, kind.powered)
end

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
  W.provider({   -- lightning takes the oxidation back (LightningBolt.clearCopperOnLightningStrike, lib/weathering.lua)
    live = ctx.live,
    match = function(st) return KIND[st.key] ~= nil end,
    weathering = function(st) return not KIND[st.key].waxed end, waxed = function(st) return KIND[st.key].waxed end,
    previous = function(st) local k = KIND[st.key]; if k.stage > 0 and not k.waxed then return key_of(k.stage - 1, false, k.lit, k.powered), 0 end end,
    first = function(st) local k = KIND[st.key]; return key_of(0, false, k.lit, k.powered), 0 end,
  })
  ctx.on("LightningStrike", W.on_strike(lce))
  local DEBUG_LOG = lce.config and lce.config("debug.use_log", 0, 0, 1) == 1
  local function click(level, x, y, z, lit_after)   -- level.playSound(COPPER_BULB_TURN_ON / TURN_OFF, SoundSource.BLOCKS)
    -- turn_off plays Java's one file at pitch 0.75; both have the 6-block attenuation distance (lce:world_access 1.15 options of lce.play_sound)
    if lce.play_sound then pcall(lce.play_sound, level, x, y, z, "backport:copper_bulb_toggle", {range = 6, pitch = lit_after and 1.0 or 0.75}) end
  end
  local function check(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if not kind or not (lce.world and lce.world.redstone) then return end
    local best, powered, status = lce.world.redstone(e.x, e.y, e.z)
    if DEBUG_LOG then
      lce.log(("BACKPORT bulb %d %d %d %s: best %s powered %s status %s"):format(e.x, e.y, e.z, st.key, tostring(best),
        tostring(powered), tostring(status)))
    end
    if powered == nil then return end
    local nxt = def.flip(kind, powered)
    if nxt then
      lce.set_block(e.level, e.x, e.y, e.z, nxt, 0)
      if not kind.powered then click(e.level, e.x, e.y, e.z, KIND[nxt].lit) end   -- only a rising edge toggles (and sounds)
    end
  end
  ctx.on("BlockPlace", check)      -- onPlace
  ctx.on("BlockNeighbor", function(e)   -- the engine's own flip (when_powered) follows this event: make Java's sound for it
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if not kind or kind.powered or not (lce.world and lce.world.redstone) then return end
    local _, powered = lce.world.redstone(e.x, e.y, e.z)
    if powered then click(e.level, e.x, e.y, e.z, not kind.lit) end
  end)
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if kind and not kind.waxed and W.changes(e.level, e.x, e.y, e.z, kind.stage) then
      lce.set_block(e.level, e.x, e.y, e.z, key_of(kind.stage + 1, false, kind.lit, kind.powered), 0)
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
      local status = lce.set_block(e.level, e.x, e.y, e.z, key_of(kind.stage, true, kind.lit, kind.powered), 0)
      if status ~= nil and status ~= 0 and status ~= true then return end
      if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.consume_held_item(e.player, 1) end
      return true
    elseif i.axe[held.item_id] then                                     -- AxeItem: wax off, else scrape a stage
      local nxt
      if kind.waxed then nxt = key_of(kind.stage, false, kind.lit, kind.powered)
      elseif kind.stage > 0 then nxt = key_of(kind.stage - 1, false, kind.lit, kind.powered) end
      if not nxt then return end
      local status = lce.set_block(e.level, e.x, e.y, e.z, nxt, 0)
      if status ~= nil and status ~= 0 and status ~= true then return end
      if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.damage_held_item(e.player, 1) end
      return true
    end
  end)
end

return def
