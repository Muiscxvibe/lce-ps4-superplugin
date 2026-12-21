-- Java 1.17 powder snow (PowderSnowBlock: strength 0.25, no tool, soft) and the powder snow bucket (max stack 1).
--  * The block has no collision: a thing walks into it and sinks; x / z are slowed to 0.9 (the SDK's speed_factor_milli; Java's makeStuckInBlock
--    is 0.9, 1.5, 0.9).
--  * Freezing (Entity.setTicksFrozen / LivingEntity): inside powder snow an entity's frozen ticks go up by 1 a tick to 140, outside they go
--    down by 2; fully frozen (140) a living entity takes 1 damage every 40 ticks (5 for blazes, magma cubes and striders, the freeze_hurt_extra_types).
--    Immune: a stray, a polar bear, a snow golem, a living thing wearing ANY leather armour piece (the freeze_immune_wearables tag).
--  * Bucket: used on a block face it puts powder snow in the free cell beside it and leaves an empty bucket; an empty bucket used on
--    powder snow takes the block (Java gives the filled bucket). Dispensers do not place it.
-- Dispenser: a dispenser holding the bucket puts powder snow in the free cell in front and keeps an empty bucket (Java DispenseItemBehavior for the
--   powder snow bucket, the same behaviour as every placeable fluid bucket).
-- Collision (API 1.19, plugin/collision_entity_lce.cpp): a player in leather boots stands on the block (feet above the top, not sneaking), anything with fall distance above 2.5
-- meets a 0.9 high box, everything else sinks in. When the plugin hook is refused (pins differ) the block has no collision at all. Not here: mobs that walk on powder
-- snow (rabbit, fox ...), falling block entities are not told apart yet, the falling-collision
-- shape, the frozen overlay and shaking, the powder snow cauldron (the 1.95 cauldron is the stock class), rabbits / foxes / goats walking on it.
-- Stuck multiplier: x / z by speed_factor_milli (0.9), y by reading and writing the motion after each tick inside (lce.entity.get_motion, API lce:entity_control 1.5): an
-- approximation of Java scaling the movement BEFORE the move and then zeroing the motion (the stock cobweb path has fixed constants in Entity::move).
local art = require("lib.art")
local D = require("lib.blockdef")
local A = art.c
local BLOCK, BUCKET = "backport:powder_snow", "backport:powder_snow_bucket"
local ROWS = {
  "....bbbb........", "..bbbbbbbb......", ".bbbbbbbbbbb....", ".bbbbbbbbbbbb...", "bbbbbbbbbbbbb...", "bbwwwwwwwwwbb...", "bwwwwwwwwwwwb...", "bwwwwwwwwwwwb...",
  "bwwwwwwwwwwwb...", "bwwwwwwwwwwwb...", "bwwwwwwwwwwwb...", ".bwwwwwwwwwb....", ".bwwwwwwwwwb....", "..bbbbbbbbb.....", "................", "................",
}
local PAL = {b = A(0x8a8f96), w = A(0xf3f8fb)}
local def = {
  id = "powder_snow", update = "caves_cliffs_1", java = "1.17", title = "Powder snow", default = true,
  textures = {D.tex(BLOCK, require("art.blocks").plain(0x7401, 0xf4f8fa)), {key = BUCKET, atlas = "items", art = art.paint(ROWS, PAL)}},
  items = {{key = BUCKET, name = "Powder Snow Bucket", texture = BUCKET, max_stack = 1, creative_tab = "minecraft:tools"}},
  blocks = {}, recipes = {},
}
local b = D.block(BLOCK, "Powder Snow", {hardness = 250, resistance = 250, tool = false, material = 4, sound = 6, texture = BLOCK, tab = "minecraft:building_blocks"})
b.no_collision = true
b.entity_collision = true   -- API 1.19: Java's PowderSnowBlock.getCollisionShape (leather boots, falling entities) through the plugin's Level::getCubes hook
b.speed_factor_milli = 900
b.no_drop = true
b.no_item = true
b.drop = BUCKET    -- an item-less block may not name itself; never dropped (no_drop)
def.blocks[1] = b
def.FREEZE = {ticks_required = 140, gain = 1, decay = 2, hurt_every = 40, hurt = 1, hurt_extra = 5}
def.IMMUNE = {["minecraft:stray"] = true, ["minecraft:polar_bear"] = true, ["minecraft:snow_golem"] = true}
def.EXTRA = {["minecraft:blaze"] = true, ["minecraft:magma_cube"] = true, ["minecraft:strider"] = true}
local FACE = {[0] = {0, -1, 0}, [1] = {0, 1, 0}, [2] = {0, 0, -1}, [3] = {0, 0, 1}, [4] = {-1, 0, 0}, [5] = {1, 0, 0}}

-- the vertical stuck multiplier of Java's makeStuckInBlock(state, (0.9, 1.5, 0.9)), applied to the motion left after the move (a limit of 3 keeps set_motion's range)
function def.stuck_y(vy) return math.max(-3, math.min(3, vy * 1.5)) end
-- The frozen overlay (Java Gui.renderTextureOverlay(POWDER_SNOW_OUTLINE, percentFrozen): a frost frame, alpha = frozen ticks / 140). The 1.95 HUD path has no GL texture
-- registration for mods, so the frame is drawn with lce.hud rectangles (the plugin's overlay path, clipped to the pane): four strips per layer, the layers nested towards the
-- edge so the frost thickens outwards. Every local player of this console (split-screen included) gets its own frame in its own pane; the HUD is drawn by the console for its own
-- local players, so a client on another console cannot be drawn on from here.
def.FROST = {thickness = {40, 90, 150, 230}, weight = {0.55, 0.35, 0.25, 0.15}, rgb = 0xcfe9ff}
local FROST_ID = 0x5b4e00
-- Java's powder_snow_outline picture (private builds: tools/import_java_art.py -> art.java) drawn over the whole pane at alpha = frozen / ticks required
-- (Gui.renderTextureOverlay(POWDER_SNOW_OUTLINE_LOCATION, getPercentFrozen())) through lce.hud.overlay (lce:hud 1.5) once the plugin's overlay hook is live;
-- without the art, or while the hook is not installed (it refuses on any other game build), the rect frost stays.
def.OUTLINE = {key = "backport:gui_powder_snow_outline", name = "powder_snow_outline"}
function def.outline_alpha_milli(frozen)
  if not frozen or frozen <= 0 then return 0 end
  return math.min(1000, math.max(1, math.floor(frozen * 1000 / def.FREEZE.ticks_required + 0.5)))
end
function def.frost_id(pad, i) return FROST_ID + (pad or 0) * 64 + i end
-- the elements for a frozen fraction 0..1 on a local pad: list of {id, anchor, x, y, w, h, color}; empty at 0
function def.frost_elements(fraction, pad)
  local out = {}
  if fraction <= 0 then return out end
  local steps = math.min(32, math.max(1, math.ceil(fraction * 32)))   -- quantised so the HUD is not rewritten every tick
  local a = steps / 32
  for i, t in ipairs(def.FROST.thickness) do
    local alpha = math.floor(255 * math.min(1, a * def.FROST.weight[i]) + 0.5)
    local color = (def.FROST.rgb << 8) | alpha
    local base = def.frost_id(pad, (i - 1) * 4)
    out[#out + 1] = {id = base,     anchor = "top",    x = 0, y = 0, w = 2048, h = t, color = color}
    out[#out + 1] = {id = base + 1, anchor = "bottom", x = 0, y = 0, w = 2048, h = t, color = color}
    out[#out + 1] = {id = base + 2, anchor = "left",   x = 0, y = 0, w = t, h = 2048, color = color}
    out[#out + 1] = {id = base + 3, anchor = "right",  x = 0, y = 0, w = t, h = 2048, color = color}
  end
  return out
end
-- pure: one tick of an entity's frozen counter
function def.step(frozen, inside)
  local F = def.FREEZE
  if inside then return math.min(F.ticks_required, frozen + F.gain) end
  return math.max(0, frozen - F.decay)
end
function def.damage(frozen, tick, extra)
  local F = def.FREEZE
  if frozen >= F.ticks_required and tick % F.hurt_every == 0 then return extra and F.hurt_extra or F.hurt end
  return 0
end

function def.behaviour(ctx)
  local frozen, last_in, tick = {}, {}, 0
  local frost_steps = {}   -- per local pad: the strength step last drawn
  local outline_milli = {} -- per local pad: the overlay alpha last set
  local outline_state = 0  -- 0 not tried, 1 registered, -1 no art / refused
  local function forget(e)
    if e and e.entity then frozen[e.entity], last_in[e.entity] = nil, nil end
  end
  local function clear_world()
    if lce.hud then
      for pad, steps in pairs(frost_steps) do
        if steps ~= 0 then
          for i = 0, #def.FROST.thickness * 4 - 1 do pcall(lce.hud.remove, def.frost_id(pad, i)) end
        end
      end
      for pad, alpha in pairs(outline_milli) do
        if alpha ~= 0 then pcall(lce.hud.overlay, pad, def.OUTLINE.name, 0) end
      end
    end
    frozen, last_in, frost_steps, outline_milli, tick = {}, {}, {}, {}, 0
  end
  local function outline_ready()
    if not lce.hud or not lce.hud.overlay_ready or not lce.hud.overlay_ready() then return false end
    if outline_state == 0 then
      outline_state = -1
      local ok, art = pcall(require, "art.java")
      local size = ok and type(art) == "table" and type(art.__guisize) == "table" and art.__guisize[def.OUTLINE.key]
      local rgba = ok and type(art) == "table" and art[def.OUTLINE.key]
      if size and type(rgba) == "string" and #rgba == size[1] * size[2] * 4 then
        local r = lce.hud.register_texture(def.OUTLINE.name, size[1], size[2], rgba)
        if r == 0 or r == true then outline_state = 1 end
      end
    end
    return outline_state == 1
  end
  local bucket, empty
  local function leather(p)
    local ps = lce.player.state(p)
    if not ps then return false end
    for i = 0, 3 do
      local s = lce.player.get_slot(p, 36 + i)
      if s and s.item_id and s.item_id > 0 then
        for _, k in ipairs({"minecraft:leather_helmet", "minecraft:leather_chestplate", "minecraft:leather_leggings", "minecraft:leather_boots"}) do
          if lce.resolve_item(k) == s.item_id then return true end
        end
      end
    end
    return false
  end
  ctx.on("BlockEntityInside", function(e)
    if not ctx.live() or not e.entity then return end
    local st = D.contact_state(e)
    if st and st.key == BLOCK then
      last_in[e.entity] = tick
      -- the y part of makeStuckInBlock (0.9, 1.5, 0.9): x / z are slowed by speed_factor_milli; the vertical motion left after the move is scaled by 1.5
      local mx, my, mz = lce.entity.get_motion(e.entity)
      if my then pcall(lce.set_motion, e.entity, mx, def.stuck_y(my), mz) end
    end
  end)
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    tick = tick + 1
    for ent, f in pairs(frozen) do
      local nf = def.step(f, last_in[ent] == tick - 1 or last_in[ent] == tick)
      frozen[ent] = nf > 0 and nf or nil
      if not frozen[ent] then last_in[ent] = nil end
    end
    for ent, t in pairs(last_in) do
      if t == tick - 1 and not frozen[ent] then frozen[ent] = def.step(0, true) end
    end
    -- the frost of every local player of this console (lce.player.state(p).local_pad = the lce:hud pad / split-screen section)
    if lce.hud then
      local seen = {}
      for _, p in ipairs(lce.player.list() or {}) do
        local ps = lce.player.state(p)
        if ps and ps.local_pad then
          local pad = ps.local_pad
          local f = frozen[p] or 0
          if outline_ready() then   -- Java's own picture; the rect frost of this pad comes off
            seen[pad] = true
            local milli = def.outline_alpha_milli(f)
            if milli ~= (outline_milli[pad] or 0) then
              outline_milli[pad] = milli
              pcall(lce.hud.overlay, pad, def.OUTLINE.name, milli / 1000)
            end
            if (frost_steps[pad] or 0) ~= 0 then
              frost_steps[pad] = 0
              for i = 0, #def.FROST.thickness * 4 - 1 do pcall(lce.hud.remove, def.frost_id(pad, i)) end
            end
          else
          local steps = f > 0 and math.min(32, math.max(1, math.ceil(math.min(1, f / def.FREEZE.ticks_required) * 32))) or 0
          seen[pad] = true
          if steps ~= (frost_steps[pad] or 0) then
            frost_steps[pad] = steps
            if steps == 0 then
              for i = 0, #def.FROST.thickness * 4 - 1 do pcall(lce.hud.remove, def.frost_id(pad, i)) end
            else
              for _, el in ipairs(def.frost_elements(steps / 32, pad)) do
                pcall(lce.hud.set, {id = el.id, kind = "rect", anchor = el.anchor, pad = pad, x = el.x, y = el.y, w = el.w, h = el.h, color = el.color})
              end
            end
          end
          end
        end
      end
      for pad, m in pairs(outline_milli) do   -- a local player that left: the picture comes off
        if not seen[pad] and m ~= 0 then
          outline_milli[pad] = 0
          pcall(lce.hud.overlay, pad, def.OUTLINE.name, 0)
        end
      end
      for pad, st in pairs(frost_steps) do   -- a local player that left: take its frame off
        if not seen[pad] and st ~= 0 then
          frost_steps[pad] = 0
          for i = 0, #def.FROST.thickness * 4 - 1 do pcall(lce.hud.remove, def.frost_id(pad, i)) end
        end
      end
    end
    if tick % def.FREEZE.hurt_every ~= 0 then return end
    for ent, f in pairs(frozen) do
      if f >= def.FREEZE.ticks_required then
        local info
        for _, p in ipairs(lce.player.list() or {}) do
          if p == ent then info = {player = true} end
        end
        local immune = false
        if info and leather(ent) then immune = true end
        if not immune then
          local amount = def.damage(f, tick, false)
          if amount > 0 then pcall(lce.damage_entity, ent, amount) end
        end
      end
    end
  end)
  ctx.on("EntityDeath", function(e) if e.entity then frozen[e.entity] = nil; last_in[e.entity] = nil end end)
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", clear_world)
  ctx.on("Dispense", function(e)
    if not ctx.live() then return end
    bucket = bucket or lce.resolve_item(BUCKET)
    empty = empty or lce.resolve_item("minecraft:bucket")
    if e.item ~= bucket or lce.get_block(e.level, e.tx, e.ty, e.tz) ~= 0 then return false end
    lce.set_block(e.level, e.tx, e.ty, e.tz, BLOCK, 0)
    e.out_count = e.count - 1
    if e.out_count == 0 then e.out_item, e.out_aux, e.out_count = empty, 0, 1
    else e.rem_item, e.rem_aux, e.rem_count = empty, 0, 1 end
    return true
  end)
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() or not e.player then return end
    bucket = bucket or lce.resolve_item(BUCKET)
    empty = empty or lce.resolve_item("minecraft:bucket")
    local ps = lce.player.state(e.player)
    local creative = ps and (ps.gamemode == "creative" or ps.gamemode == 1)
    if e.item_id == bucket then
      -- Hand the click to one target only. The event bus runs every listener,
      -- even after a listener has already consumed the item.
      if ctx.live("powder_snow_cauldron") and require("updates.caves_cliffs_1.powder_snow_cauldron").fill(e) then return true end
      local d = FACE[e.face]
      if not d then return end
      local x, y, z = e.x + d[1], e.y + d[2], e.z + d[3]
      if lce.get_block(e.level, x, y, z) ~= 0 then return end
      if lce.set_block(e.level, x, y, z, BLOCK, 0) ~= 0 then return true end
      if not creative then lce.consume_held_item(e.player, 1); lce.give_item(e.player, "minecraft:bucket", 1) end
      return true
    end
  end)
  ctx.on("BlockUse", function(e)   -- an empty bucket takes the block
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= BLOCK then return end
    empty = empty or lce.resolve_item("minecraft:bucket")
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id ~= empty then return end
    if lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0) ~= 0 then return true end
    if not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1); lce.give_item(e.player, BUCKET, 1) end
    return true
  end)
end
return def
