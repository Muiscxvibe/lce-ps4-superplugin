-- Java 1.20.5: wolf armor. Crafted from 7 armadillo scutes (S . S / S S S / S . S); durability 64 (a damage bar), armor 11 (WolfArmor: the body slot adds the armor
-- attribute, so the engine's own getDamageAfterArmorAbsorb does the absorbing); every hit that is not armour-bypassing costs max(1, damage / 4) durability
-- (LivingEntity.hurtArmor); the armour cracks as it wears (Crackiness.WOLF_ARMOR: low under 95 % left, medium under 50 %, high under 25 %) and breaks at 0 (the
-- break sound and a burst of particles). Right-click a tamed adult wolf with the item to put it on; an armadillo scute repairs 16 (a quarter of the durability);
-- shears take it off and give it back with its wear and colour. Dyeing is Java's ArmorDyeRecipe: the armour plus 1..8 dyes in the grid (LCE_ITEM_FLAG_DYE_MIX matches
-- the grid, the CraftAssemble event writes the result: display.color = the averaged colour of the dyes and of the armour's own colour, DyeableLeatherItem.dyeArmor, and
-- the wear carries over). The colour is the item's NBT (display:{color:n}); the wear is its damage value. The state on a wolf lives in its scoreboard Tags
-- ("backport:wa=<durability>,<rgb or ->"), so it is saved with the wolf, and the wolf renderer's layer (models195: the stock WolfCollarLayer render patched to draw the
-- armour, its dyed overlay and the crackiness through the entity model "backport:wolf_armor" textures; lce.entity.set_wolf_armor) is refreshed once a second for the
-- wolves near players. Not Java: the layer is the wolf's own model without Java's 0.2 inflation (it sits flush on the fur like the collar); the item icon is not tinted;
-- the break particles are the critical-hit sparkle (item-break particles need the item id in the packet).
local A = require("lib.art")
local c = A.c
local ITEM, SCUTE, KEY, DYE = "backport:wolf_armor", "backport:armadillo_scute", "minecraft:wolf", "minecraft:dye"
local S = SCUTE
-- the vanilla dye aux (1.8 numbering: 0 ink sac ... 15 bone meal): DyeColor texture-diffuse RGB
local DYES = {0x1d1d21, 0xb02e26, 0x5e7c16, 0x835432, 0x3c44aa, 0x8932b8, 0x169c9c, 0x9d9d97,
              0x474f52, 0xf38baa, 0x80c71f, 0xfed83d, 0x3ab3da, 0xc74ebd, 0xf9801d, 0xf9fffe}
local ROWS = {
  "................", "................", "...oo......oo...", "..ohho....ohho..", "..ohmmoooommho..", "..ohlmmmmmmlho..",
  "...ohlmmmmlho...", "...ohmmddmmho...", "...odmmddmmdo...", "...oddmmmmddo...", "....odddddo.....", ".....oooooo.....",
  "................", "................", "................", "................",
}
local def = {
  id = "wolf_armor", update = "armored_paws", java = "1.20.5", title = "Wolf Armor", default = true, needs = {"armadillo"},
  textures = {{key = ITEM, atlas = "items", art = A.paint(ROWS, {o = c(0x3a2a22), d = c(0x7a5c4c), m = c(0xa07c68), l = c(0xc29e88), h = c(0xe0c4b0)})}},
  items = {{key = ITEM, name = "Wolf Armor", texture = ITEM, max_stack = 1, max_damage = 64, craft_hook = true, dye_mix = true, creative_tab = "minecraft:combat"}},
  recipes = {
    {key = ITEM, result = ITEM, count = 1, width = 3, height = 3, cells = {S, false, false, S, S, S, S, false, S}},   -- Java 26.3 wolf_armor.json: X__ / XXX / X_X (6 scutes; read from the jar)
    {key = "backport:wolf_armor_dye", result = ITEM, count = 1, shapeless = true, cells = {ITEM, DYE}},   -- any dye; the grid match is the engine's (DYE_MIX): 1 armour + 1..8 dyes
  },
}
def.MAX_DURABILITY, def.ARMOR, def.REPAIR, def.SYNC_TICKS = 64, 11, 16, 20
def.DYES = DYES
-- Java DyeableLeatherItem.dyeArmor: the average of the armour's own colour and the dyes' colours, scaled so that its brightest channel is the average of their brightest
-- channels. rgbs: list of 0xRRGGBB (the armour's colour first when it has one).
function def.mix(rgbs)
  local r, g, b, mx, n = 0, 0, 0, 0, 0
  for _, v in ipairs(rgbs) do
    local rr, gg, bb = (v >> 16) & 255, (v >> 8) & 255, v & 255
    r, g, b = r + rr, g + gg, b + bb
    mx = mx + math.max(rr, gg, bb)
    n = n + 1
  end
  if n == 0 then return nil end
  local ar, ag, ab = r // n, g // n, b // n
  local amx = mx / n
  local top = math.max(ar, ag, ab)
  local f = top > 0 and amx / top or 1
  local function ch(x) return math.min(255, math.floor(x * f)) end
  return (ch(ar) << 16) | (ch(ag) << 8) | ch(ab)
end

local PREFIX = "backport:wa="
-- tag text -> durability, rgb (nil when the wolf wears nothing / is undyed)
function def.parse(text)
  if type(text) ~= "string" then return nil end
  for t in text:gmatch('"(.-)"') do
    local d, col = t:match("^" .. PREFIX:gsub("%p", "%%%0") .. "(%d+),([%d%-]+)$")
    if d then return tonumber(d), col ~= "-" and tonumber(col) or nil end
  end
  return nil
end
function def.encode(dur, rgb) return PREFIX .. dur .. "," .. (rgb or "-") end
-- Crackiness.WOLF_ARMOR by the fraction of durability left: 0 none, 1 low, 2 medium, 3 high
function def.crack(dur)
  local f = dur / def.MAX_DURABILITY
  if f < 0.25 then return 3 elseif f < 0.5 then return 2 elseif f < 0.95 then return 1 end
  return 0
end
-- LivingEntity.hurtArmor: a quarter of the damage, at least 1
function def.wear(amount) return math.max(1, math.floor(amount / 4)) end

function def.behaviour(ctx)
  local item_id, scute_id, shears_id, dye_id
  local function resolve()
    if item_id then return true end
    local u = lce.resolve_item(ITEM)
    if not u or u <= 0 then return false end
    item_id = u
    scute_id = lce.resolve_item(SCUTE); shears_id = lce.resolve_item("minecraft:shears"); dye_id = lce.resolve_item(DYE)
    return true
  end
  local function state(wolf)
    local ok, text = pcall(lce.nbt.get, wolf, "Tags")
    if not ok then return nil end
    return def.parse(text)
  end
  local function store(wolf, dur, rgb)
    local ok, text = pcall(lce.nbt.get, wolf, "Tags")
    local parts = {}
    if ok and type(text) == "string" then
      for t in text:gmatch('"(.-)"') do if t:sub(1, #PREFIX) ~= PREFIX then parts[#parts + 1] = '"' .. t .. '"' end end
    end
    if dur then parts[#parts + 1] = '"' .. def.encode(dur, rgb) .. '"' end
    return pcall(lce.nbt.merge, wolf, "{Tags:[" .. table.concat(parts, ",") .. "]}")
  end
  -- the renderer's copy of the state (the layer lapses after ~3 s: refreshed every second)
  local function show(wolf, dur, rgb)
    if lce.entity and lce.entity.set_wolf_armor then
      pcall(lce.entity.set_wolf_armor, wolf, dur ~= nil, rgb, dur and def.crack(dur) or 0)
    end
  end
  local function is_wolf(e)
    for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 3, 16) or {}) do
      if n.entity == e.entity then return n.key == KEY end
    end
    return false
  end
  local SLOT = lce.player.SLOT
  -- the item's colour (display:{color:n}), nil when undyed
  local function item_color(target)
    local ok, v = pcall(lce.nbt.value, target, "display/color")
    return ok and type(v) == "number" and v or nil
  end
  -- Java ArmorDyeRecipe: the crafting hook. The grid matched in the engine (one armour, 1..8 dyes); the result gets the mixed colour and keeps the armour's wear.
  ctx.on("CraftAssemble", function(e)
    if e.recipe ~= "backport:wolf_armor_dye" or not resolve() then return end
    local rgbs, armor_cell, wear = {}, nil, 0
    for i, cell in ipairs(e.grid) do
      if cell.item == item_id then armor_cell = i - 1; wear = cell.aux
      elseif cell.item == dye_id and cell.item ~= 0 then rgbs[#rgbs + 1] = DYES[(cell.aux % 16) + 1] end
    end
    if armor_cell == nil or #rgbs == 0 then return end
    local own = item_color({slot = SLOT.CRAFT_GRID + armor_cell})
    if own then table.insert(rgbs, 1, own) end
    local mixed = def.mix(rgbs)
    if mixed then pcall(lce.nbt.merge, {slot = SLOT.CRAFT_RESULT}, "{display:{color:" .. mixed .. "}}") end
    e.out_aux = wear
  end)
  -- a stack in the player's inventory carrying this wear and colour (shears hand the armour back)
  local function give_armor(player, wear, rgb)
    local before = {}
    for slot = 0, 35 do
      local st = lce.player.get_slot(player, slot)
      if st and st.item_id == item_id then before[slot] = true end
    end
    lce.give_item(player, ITEM, 1, wear)
    if not rgb then return end
    for slot = 0, 35 do
      local st = lce.player.get_slot(player, slot)
      if st and st.item_id == item_id and not before[slot] and st.aux == wear then
        pcall(lce.nbt.merge, {player = player, slot = slot}, "{display:{color:" .. rgb .. "}}")
        return
      end
    end
  end
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.attacker or not resolve() then return end
    local held = e.attacker_item_id
    if not held or held <= 0 or not (held == item_id or held == scute_id or held == shears_id) then return end
    if not is_wolf(e) then return end
    local dur, rgb = state(e.entity)
    local ps = lce.player.state(e.attacker)
    if held == item_id and not dur then
      local okO, owner = pcall(lce.nbt.value, e.entity, "Owner")
      local okA, age = pcall(lce.nbt.value, e.entity, "Age")
      if not okO or type(owner) ~= "string" or owner == "" or (okA and type(age) == "number" and age < 0) then return end   -- tamed adults only
      local slot = ps and lce.player.get_slot(e.attacker, ps.selected_slot)
      local left = def.MAX_DURABILITY - (slot and slot.aux or 0)
      local colour = ps and item_color({player = e.attacker, slot = ps.selected_slot})
      if left <= 0 or lce.consume_held_item(e.attacker, 1) ~= 0 then return end
      store(e.entity, left, colour)
      pcall(lce.entity.set_attribute, e.entity, "armor", def.ARMOR)
      show(e.entity, left, colour)
      pcall(lce.play_sound, e.level, e.x, e.y, e.z, "minecraft:mob.horse.armor")
      return true
    end
    if not dur then return end
    if held == scute_id and dur < def.MAX_DURABILITY then
      if lce.consume_held_item(e.attacker, 1) ~= 0 then return end
      local now = math.min(def.MAX_DURABILITY, dur + def.REPAIR)
      store(e.entity, now, rgb); show(e.entity, now, rgb)
      pcall(lce.play_sound, e.level, e.x, e.y, e.z, "minecraft:random.pop")
      return true
    elseif held == shears_id then   -- Java: the armour comes off and keeps its wear and colour
      store(e.entity, nil)
      pcall(lce.entity.set_attribute, e.entity, "armor", 0)
      show(e.entity, nil)
      give_armor(e.attacker, def.MAX_DURABILITY - dur, rgb)
      pcall(lce.damage_held_item, e.attacker, 1)
      return true
    end
  end)
  -- the hit: keep the armor attribute (the stock absorb reads it) and wear the armour down
  ctx.on("EntityDamage", function(e)
    if not ctx.live() or not e.entity or e.bypass_armor then return end
    local dur, rgb = state(e.entity)
    if not dur then return end
    pcall(lce.entity.set_attribute, e.entity, "armor", def.ARMOR)
    local left = dur - def.wear((e.amount_milli or 0) / 1000)
    if left <= 0 then
      store(e.entity, nil)
      pcall(lce.entity.set_attribute, e.entity, "armor", 0)
      show(e.entity, nil)
      pcall(lce.play_sound, e.level, e.x, e.y, e.z, "minecraft:random.break")
      pcall(lce.spawn_particles, e.level, 18, e.x + 0.5, e.y + 1.0, e.z + 0.5, 16, 0.3, 0.3, 0.3, 0.3)   -- crit sparkle
    else
      store(e.entity, left, rgb); show(e.entity, left, rgb)
    end
  end)
  -- keep every armoured wolf near a player drawn (and its armor attribute set after a reload)
  local tick = 0
  ctx.on("ServerTick", function()
    tick = tick + 1
    if tick % def.SYNC_TICKS ~= 0 or not ctx.live() then return end
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps then
        for _, n in ipairs(lce.world.nearby(ps.x, ps.y, ps.z, 48, 64) or {}) do
          if n.key == KEY and n.entity then
            local dur, rgb = state(n.entity)
            if dur then
              show(n.entity, dur, rgb)
              if tick % (def.SYNC_TICKS * 10) == 0 then pcall(lce.entity.set_attribute, n.entity, "armor", def.ARMOR) end
            end
          end
        end
      end
    end
  end)
end
return def
