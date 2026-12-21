-- Java 1.17 big and small dripleaf (hardness 0.1 / 0, drop themselves, not flammable). They stand on dirt, grass, podzol, clay, moss,
-- mud and the like (lib/plants.lua).
--  * Big dripleaf: a platform 4 sixteenths thick at 11..15 on a stem. Stepping on it tilts it as Java's BigDripleafBlock: after 10
--    ticks "unstable" (still solid), after 10 more "partial" (a lower platform, 11..13), after 10 more "full" (no collision: things
--    fall through), and 100 ticks later it rights itself. The tilt is four blocks; the timers run on server ticks (they reset on
--    unloading the world). Bone meal on a leaf makes the cell a stem and puts a new leaf above it. The leaf, stem and small dripleaf face the player (Java: the opposite of the placing direction) as data 0..3
--    (lib/facing4.lua). Not here: Java's own sound names (the tilt clicks are the stock trapdoor level events 1007 / 1013). A redstone
--    signal on a tilted leaf rights it at once, as Java.
--  * Small dripleaf: two cross blocks (stem below, leaf above); breaking either takes both.
local D = require("lib.blockdef")
local W = require("art.wood")
local plants = require("lib.plants")
local F = require("lib.facing4")
local BIG, UNSTABLE, PARTIAL, FULL, STEM = "backport:big_dripleaf", "backport:big_dripleaf_unstable", "backport:big_dripleaf_partial",
                                           "backport:big_dripleaf_full", "backport:big_dripleaf_stem"
local SMALL, SMALL_TOP = "backport:small_dripleaf_stem_bottom", "backport:small_dripleaf_stem_top"
local def = {id = "dripleaf", update = "caves_cliffs_1", java = "1.17", title = "Dripleaf", default = true,
             textures = {D.tex("backport:big_dripleaf_top", W.leaves(0x31, 0x4a8a3a)), D.tex("backport:big_dripleaf_side", W.leaves(0x32, 0x3a7a2a)),
                         D.tex(STEM, W.hanging(0x3a7a2a, 1, 16)), D.tex(SMALL, W.sapling(0x4a8a3a)), D.tex(SMALL_TOP, W.sapling(0x5a9a4a))},
             blocks = {}}
local STEMBOX = {5, 0, 5, 11, 11, 11}
local TEX = {up = "backport:big_dripleaf_top", down = "backport:big_dripleaf_side", side = "backport:big_dripleaf_side"}
-- Tilt sounds: the stock level events whose clicks are closest (a wooden trapdoor opening for a tilt down, closing for the reset).
local function sound(down, x, y, z)
  if lce.container and lce.container.level_event then pcall(lce.container.level_event, down and 1007 or 1013, x, y, z, 0) end
end
local TILT = {[BIG] = {UNSTABLE, 10}, [UNSTABLE] = {PARTIAL, 10}, [PARTIAL] = {FULL, 10}, [FULL] = {BIG, 100}}
def.TILT = TILT
for i, key in ipairs({BIG, UNSTABLE, PARTIAL, FULL}) do
  local b = D.block(key, "Big Dripleaf", {hardness = 100, resistance = 100, tool = false, material = 3, sound = 3, transparent = true, waterloggable = true,
                                          texture = TEX, tab = "minecraft:decorations"})
  local top = i == 3 and 13 or 15
  b.boxes = i == 4 and {STEMBOX} or {STEMBOX, {0, 11, 0, 16, top, 16}}
  if i == 4 then b.no_collision = true end
  b.harvest_tier = 0
  F.mark(b)
  if i == 1 then b.drop_base = true end
  if i > 1 then b.no_item = true; b.drop = BIG end
  def.blocks[#def.blocks + 1] = b
end
local stem = D.block(STEM, "Big Dripleaf Stem", {hardness = 100, resistance = 100, tool = false, material = 3, sound = 3, transparent = true, waterloggable = true,
                                                 texture = STEM, tab = "minecraft:decorations"})
stem.boxes = {{5, 0, 5, 11, 16, 11}}
stem.no_collision, stem.no_item, stem.drop, stem.harvest_tier = true, true, BIG, 0
F.mark(stem)
def.blocks[#def.blocks + 1] = stem
def.blocks[#def.blocks + 1] = F.mark(D.plant(SMALL, "Small Dripleaf", SMALL, {}))
def.blocks[#def.blocks + 1] = F.mark(D.plant(SMALL_TOP, "Small Dripleaf", SMALL_TOP, {no_item = true, drop = SMALL}))
def.blocks[#def.blocks].drop_base = nil
def.blocks[#def.blocks - 1].drop_base = true
local ON_STEM = {[STEM] = true}
local PLANTS = {[BIG] = {item = BIG, soil = "dirt_clay", below = ON_STEM}, [UNSTABLE] = {item = BIG, soil = "dirt_clay", below = ON_STEM},
                [PARTIAL] = {item = BIG, soil = "dirt_clay", below = ON_STEM}, [FULL] = {item = BIG, soil = "dirt_clay", below = ON_STEM}, [SMALL] = {item = SMALL, soil = "dirt_clay"}, [SMALL_TOP] = {item = SMALL, upper = true}}
def.PLANTS = PLANTS

function def.behaviour(ctx)
  plants.behaviour(ctx, {plants = PLANTS})
  local pending, tick = {}, 0
  ctx.on("BlockStepOn", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= BIG then return end
    local nxt, face = TILT[BIG], F.data(st)
    lce.set_block(e.level, e.x, e.y, e.z, nxt[1], face)
    pending[e.x .. "," .. e.y .. "," .. e.z] = {level = e.level, x = e.x, y = e.y, z = e.z, key = nxt[1], at = tick + nxt[2], face = face}
  end)
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    tick = tick + 1
    for k, p in pairs(pending) do
      -- Java: a leaf that gets a redstone signal rights itself at once
      local power = lce.world and lce.world.redstone_at and lce.world.redstone_at(p.x, p.y, p.z)
      if type(power) == "number" and power > 0 then
        pending[k] = nil
        local st = lce.block_state(p.level, p.x, p.y, p.z)
        if st and TILT[st.key] and st.key ~= BIG then lce.set_block(p.level, p.x, p.y, p.z, BIG, F.data(st)); sound(false, p.x, p.y, p.z) end
      elseif p.at <= tick then
        pending[k] = nil
        local st = lce.block_state(p.level, p.x, p.y, p.z)
        if st and st.key == p.key then
          local nxt = TILT[p.key]
          lce.set_block(p.level, p.x, p.y, p.z, nxt[1], p.face or 0)
          if nxt[1] == PARTIAL or nxt[1] == FULL then sound(true, p.x, p.y, p.z) elseif nxt[1] == BIG then sound(false, p.x, p.y, p.z) end
          if nxt[1] ~= BIG then pending[k] = {level = p.level, x = p.x, y = p.y, z = p.z, key = nxt[1], at = tick + nxt[2], face = p.face} end
        end
      end
    end
  end)
  ctx.on("BlockPlace", function(e)   -- a small dripleaf is two blocks tall
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st and true then return end
    if st.key == BIG and F.data(st) == 0 then   -- a leaf faces the player
      local look = F.look(e)
      if look and F.opposite(look) ~= 0 then lce.set_block(e.level, e.x, e.y, e.z, BIG, F.opposite(look)) end
      return
    end
    if st.key ~= SMALL then return end
    local look = F.look(e)
    local face = look and F.opposite(look) or 0
    if face ~= 0 then lce.set_block(e.level, e.x, e.y, e.z, SMALL, face) end
    if lce.get_block(e.level, e.x, e.y + 1, e.z) == 0 then lce.set_block(e.level, e.x, e.y + 1, e.z, SMALL_TOP, face)
    else lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0); if e.player then lce.give_item(e.player, SMALL, 1) end end
  end)
  ctx.on("BlockBroken", function(e)
    if not ctx.live() then return end
    local bottom, top = lce.resolve_block(SMALL), lce.resolve_block(SMALL_TOP)
    if e.block_id == bottom then
      local up = lce.block_state(e.level, e.x, e.y + 1, e.z)
      if up and up.key == SMALL_TOP then lce.set_block(e.level, e.x, e.y + 1, e.z, "minecraft:air", 0) end
    elseif e.block_id == top then
      local down = lce.block_state(e.level, e.x, e.y - 1, e.z)
      if down and down.key == SMALL then lce.set_block(e.level, e.x, e.y - 1, e.z, "minecraft:air", 0) end
    end
  end)
  local dye
  ctx.on("BlockUse", function(e)   -- bone meal: the leaf becomes a stem and a leaf grows above it
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= BIG then return end
    dye = dye or lce.resolve_item("minecraft:dye")
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id ~= dye or held.aux ~= 15 then return end
    if not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
    if lce.get_block(e.level, e.x, e.y + 1, e.z) == 0 then
      lce.set_block(e.level, e.x, e.y, e.z, STEM, F.data(st))
      lce.set_block(e.level, e.x, e.y + 1, e.z, BIG, F.data(st))
    end
    return true
  end)
end
D.loot_rules(def, {[SMALL] = {"shears_only", SMALL}, [SMALL_TOP] = {"shears_only", SMALL}})   -- Java small_dripleaf loot: tool/can_shear
return def
