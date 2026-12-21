-- Registers every feature's content at boot, then switches it on or off as the settings change (README §1, §5).
-- Turning a feature off never unregisters anything. Registration refusals are logged and counted, never raised: one
-- refused declaration must not reject the whole mod at boot.
local art = require("lib.art")

local R = {}

local ITEM_FIELDS = {"key", "name", "texture", "kind", "tier", "max_stack", "max_damage", "creative_tab",
  "mining_speed_milli", "attack_bonus_milli", "enchantability", "repair_item", "armor_points", "armor_texture",
  "food_hunger", "food_saturation_milli", "use_ticks", "always_edible", "food_effects", "throwable", "drink",
  "food_remainder", "food_cures", "mace", "armor_toughness_milli", "armor_texture_legs", "place_block", "sign", "record_sound", "record_name", "record_analog", "handheld", "flat", "craft_hook", "dye_mix", "use_on_prompt", "bow", "boat", "spear"}
local ENTITY_FIELDS = {"key", "name", "base_mob", "model", "category", "spawn_egg", "max_health_milli",
  "attack_damage_milli", "move_speed_milli", "follow_range_milli", "spawn_weight", "min_group", "max_group", "spawn_biomes",
  "goals", "drops", "sound_ambient", "sound_hurt", "sound_death", "behaviour", "no_name_tag", "steer_item"}
local BLOCK_FIELDS = {"key", "name", "texture", "hardness_milli", "resistance_milli", "material", "sound", "light_emission",
  "harvest_tool", "harvest_tier", "drop", "drop_min", "drop_max", "transparent", "blocks_light", "waterloggable", "no_fluid", "no_item", "no_collision", "random_tick",
  "replaceable", "variants", "box", "boxes", "variant_boxes", "rotate_boxes", "storage_slots", "creative_tab",
  "slipperiness_milli", "flammability", "placement", "shape", "base", "speed_factor_milli", "jump_factor_milli",
  "fall_damage_milli", "honey_slide", "no_fall_damage", "full_outline", "piston_sticky", "hive", "hive_level", "hive_family",
  "no_silk_touch", "redstone_signal", "comparator_output", "comparator", "comparator_slots", "comparator_callback", "entity_collision", "target", "rod", "family", "strip_to", "when_powered", "when_unpowered", "ore_drops", "pickaxe_full", "drop_base", "no_drop", "ignite_odds", "drop_aux", "loot", "cross", "invisible", "unbreakable", "board_texture", "face_map"}

local function copy(src, fields)
  local out = {}
  for _, f in ipairs(fields) do out[f] = src[f] end
  return out
end

-- Row kinds that can be switched while playing -> the switch kind of lce.set_content_enabled. An item, block or
-- potion switch only hides its Creative and Mods tab entries: the content itself always stays registered.
R.SWITCH = {item = "item", block = "item", potion = "item", entity = "item", recipe = "recipe", smelting = "smelting",
  brewing = "brewing", worldgen = "worldgen", biome = "biome"}
-- Kinds that act by themselves once registered, so they need a host that can switch them off.
local ACTIVE_KINDS = {recipe = true, smelting = true, brewing = true, worldgen = true, biome = true}

-- The ordered work list, the same whatever the settings say, so ids never depend on a setting:
-- {kind, users, entry} rows, where users are the ids of the features the entry belongs to. Pure.
function R.work(defs, shared)
  local rows, users, order = {}, {}, {}
  local function add(kind, owners, entry) rows[#rows + 1] = {kind = kind, users = owners, entry = entry} end
  local function each(kind, field)
    for _, def in ipairs(defs) do for _, e in ipairs(def[field] or {}) do add(kind, {def.id}, e) end end
  end
  for _, def in ipairs(defs) do
    for _, name in ipairs(def.uses or {}) do
      if not users[name] then users[name] = {}; order[#order + 1] = name end
      users[name][#users[name] + 1] = def.id
    end
  end
  each("texture", "textures")
  for _, name in ipairs(order) do for _, t in ipairs(shared[name].textures) do add("texture", users[name], t) end end
  each("effect", "effects")
  each("enchantment", "enchantments")
  each("item", "items")
  each("block", "blocks")
  for _, name in ipairs(order) do add("block", users[name], shared[name].block) end
  each("block", "late_blocks")   -- blocks made of a shared palette block (walls of tuff): their base must be registered first
  each("model", "models")
  each("structure", "structures")   -- fixed block templates a worldgen feature (kind 5) places; inert without their feature
  each("biome", "biomes")
  each("entity", "entities")
  each("potion", "potions")
  for _, def in ipairs(defs) do
    for _, r in ipairs(def.recipes or {}) do add("recipe", {def.id}, r) end
    for _, s in ipairs(def.smelting or {}) do add("smelting", {def.id}, s) end
    for _, b in ipairs(def.brewing or {}) do add("brewing", {def.id}, b) end
    for _, w in ipairs(def.worldgen or {}) do if w.kind ~= 5 then add("worldgen", {def.id}, w) end end
    for _, h in ipairs(def.harvest or {}) do add("harvest", {def.id}, h) end   -- rules that replace a STOCK block's drops (lce:harvest_loot 1.4; stands down with the rule's item)
  end
  -- The native ore and geode streams include the feature index. Append structures after existing registrations.
  for _, def in ipairs(defs) do
    for _, w in ipairs(def.worldgen or {}) do if w.kind == 5 then add("worldgen", {def.id}, w) end end
  end
  each("fuel", "fuels")   -- furnace burn times of blocks / items: {item = key, burn_ticks = n}; always registered, never switched
  return rows
end

-- Is this row available under the plan? Any of its features is active, and so is the one named by `when`.
function R.available(row, plan)
  if row.entry.when ~= nil and not plan.is_active[row.entry.when] then return false end
  for _, id in ipairs(row.users) do if plan.is_active[id] then return true end end
  return false
end

-- Features write shaped cells as a compact width x height grid, row-major. The SDK reads cells as a 3-wide grid
-- (cell c is column c % 3, row c // 3; loader.cpp api_register_recipe), so a 2x2 recipe uses cells 1, 2, 4, 5.
function R.grid3(cells, width, height)
  local out = {false, false, false, false, false, false, false, false, false}
  for row = 0, height - 1 do
    for col = 0, width - 1 do
      local c = cells[row * width + col + 1]
      if c then out[row * 3 + col + 1] = c end
    end
  end
  local n = 9
  while n > 0 and not out[n] do out[n] = nil; n = n - 1 end
  return out
end

-- Real Java Edition pictures for private builds (tools/import_java_art.py writes art/java.lua; git-ignored). Without
-- that file every texture uses Backport's own drawn art.
local java_ok, java_art = pcall(require, "art.java")
if not java_ok or type(java_art) ~= "table" then java_art = {} end

local function call(lce, kind, e)
  if kind == "texture" then
    local size = e.atlas == "armor" and 8192 or 1024   -- worn armour layers are 64x32
    local real = java_art[e.key]
    local strip = e.atlas == "terrain" and type(real) == "string" and #real > size and #real % size == 0 and java_art.__frametime and java_art.__frametime[e.key]
    if type(real) ~= "string" or (#real ~= size and not strip) then real = nil end
    -- Java animates some pictures (a .png.mcmeta strip): the strip and its ticks per frame are played by the game's own atlas tick
    -- Backport is a private mod: every picture is Java's own (tools/import_java_art.py, enforced by tools/ensure_java_assets.py). Only a picture the scripts compose from other
    -- Java pictures (e.rgba) is built here; a picture with neither is a defect, not something to draw with a stand-in.
    if not real and not e.rgba then error("backport: no Java picture for texture " .. tostring(e.key) .. " (run mods/backport/tools/ensure_java_assets.py)", 0) end
    return lce.register_texture{key = e.key, atlas = e.atlas, rgba = real or e.rgba, frametime = real and strip and java_art.__frametime[e.key] or nil}
  end
  if kind == "effect" then return lce.register_effect(e) end
  if kind == "enchantment" then return lce.register_enchantment(e) end
  if kind == "item" then return lce.register_item(copy(e, ITEM_FIELDS)) end
  if kind == "block" then
    local b = copy(e, BLOCK_FIELDS)
    -- The SDK number is the game's setExplodable argument (stored x3, read back / 5), so Java's modern blast resistance (stone 6) must be given as
    -- 6 x 5 / 3: stone is setExplodable(10) in 1.95. A wall or stairs block takes its base block's numbers from the game (already in the game's unit).
    if b.resistance_milli and b.resistance_milli > 0 and b.shape ~= "wall" and b.shape ~= "stairs" then
      b.resistance_milli = math.min(10000000, math.floor(b.resistance_milli * 5 / 3 + 0.5))   -- blocks195's ceiling (the invisible blocks sit at it)
    end
    local ST = require("lib.sound_types")
    -- API 1.32: Java's sound type and collision box; an older backend without them ignores the fields
    b.sound_type = e.sound_type or ST.for_key(e.key)
    b.collision_box = e.collision_box or ST.collision_for_key(e.key)
    return lce.register_block(b)
  end
  if kind == "potion" then return lce.register_potion(e) end
  if kind == "entity" then return lce.register_entity(copy(e, ENTITY_FIELDS)) end
  if kind == "model" then   -- a Java block model (JSON as in the Java jar) drawn in the named layer
    return lce.register_block_model{block = e.block, layer = e.layer, model = lce.block_model_json(e.json), item = e.item,
      variant = e.variant, x = e.x, y = e.y, tint = e.tint}
  end
  if kind == "recipe" then
    local cells = e.shapeless and e.cells or R.grid3(e.cells, e.width, e.height)
    return lce.register_recipe{key = e.key, result = e.result, result_aux = e.result_aux, count = e.count,
      shapeless = e.shapeless, cells = cells, width = e.width, height = e.height, craft_tab = e.craft_tab,
      stonecutting = e.stonecutting}
  end
  if kind == "smelting" then
    return lce.register_smelting{key = e.key, input = e.input, result = e.result, count = e.count, xp_milli = e.xp_milli}
  end
  if kind == "brewing" then return lce.register_brewing(e) end
  if kind == "harvest" then   -- a host without lce:harvest_loot 1.4 refuses it: the stock drop stays
    if not lce.register_harvest_rule then return false, -4 end
    return lce.register_harvest_rule{key = e.key, block = e.block, item = e.item, tool = e.tool, data = e.data, min = e.min, max = e.max,
      chance_ppm = e.chance_ppm, silk_touch = e.silk_touch, min_fortune = e.min_fortune, bonus = e.bonus, bonus_mult = e.bonus_mult}
  end
  if kind == "fuel" then   -- experimental fuel hosts only; elsewhere the call is refused and logged, nothing else changes
    if not lce.register_fuel then return false, -1 end
    return lce.register_fuel{item = e.item, burn_ticks = e.burn_ticks}
  end
  if kind == "structure" then
    if not lce.register_structure then return false, -4 end
    return lce.register_structure{key = e.key, size_x = e.size_x, size_y = e.size_y, size_z = e.size_z,
      palette = e.palette, palette_data = lce.STRUCTURE_PALETTE_DATA and e.palette_data or nil, blocks = e.blocks}
  end
  if kind == "biome" then
    if not lce.register_biome then return false, -4 end
    return lce.register_biome(e)
  end
  if kind == "worldgen" then
    return lce.register_feature{key = e.key, kind = e.kind, dimension = e.dimension, block = e.block, block2 = e.block2,
      structure = e.structure, size = e.size, per_chunk = e.per_chunk, min_y = e.min_y, max_y = e.max_y,
      rarity = e.rarity, biomes = e.biomes, height = e.height, min_anchor = e.min_anchor, max_anchor = e.max_anchor,
      geode_blocks = e.geode_blocks, plateau = e.plateau, discard = e.discard}
  end
  error("registry: unknown kind " .. tostring(kind))
end

-- Switch every registered row to match the plan. Returns how many switches failed; each one is logged.
function R.switch(lce, rows, plan, log)
  local failed = 0
  for _, row in ipairs(rows) do
    local kind = R.SWITCH[row.kind]
    if row.kind == "recipe" and row.entry.stonecutting then kind = nil end   -- listed by the catalog only, not a grid recipe: nothing to switch
    if row.kind == "block" and row.entry.no_item then kind = nil end   -- no Creative entry to hide (e.g. honey levels)
    if kind then
      local ok, status = lce.set_content_enabled(kind, row.entry.key, R.available(row, plan))
      if not ok then
        failed = failed + 1
        if log then log(("BACKPORT could not switch %s %s (status %s)"):format(row.kind, tostring(row.entry.key), tostring(status))) end
      end
    end
  end
  return failed
end

-- Register every row. Returns {counts = {kind = n}, refused = {{kind, key, status}}, rows = {registered rows}}.
-- A host without switches gets only what worlds can hold: recipes, smelting, brewing and worldgen could not be
-- turned off there, and Backport is opt-in.
-- `gate(row)` (optional) says whether a row that cannot be hidden afterwards (an enchantment: the game lists every registered one in
-- Creative and the anvil) may be registered now; a refused row is counted in report.gated and registered at a later boot.
function R.apply(lce, defs, shared, log, gate)
  local report = {counts = {}, refused = {}, rows = {}}
  local can_switch = lce.set_content_enabled ~= nil
  for _, row in ipairs(R.work(defs, shared)) do
    local ok, status = true, 0
    local wanted = can_switch or not ACTIVE_KINDS[row.kind]
    if wanted and row.kind == "enchantment" and gate and not gate(row) then wanted = false; report.gated = (report.gated or 0) + 1; goto continue end
    if wanted then ok, status = call(lce, row.kind, row.entry) end
    if not wanted then
      report.left_out = (report.left_out or 0) + 1
    elseif ok then
      report.counts[row.kind] = (report.counts[row.kind] or 0) + 1
      report.rows[#report.rows + 1] = row
    else
      report.refused[#report.refused + 1] = {kind = row.kind, key = row.entry.key or row.entry.block, status = status}
      if log then log(("BACKPORT refused %s %s (status %s)"):format(row.kind, tostring(row.entry.key or row.entry.block) .. (row.entry.variant ~= nil and ("#" .. tostring(row.entry.variant)) or ""), tostring(status))) end
    end
    ::continue::
  end
  return report
end

return R
