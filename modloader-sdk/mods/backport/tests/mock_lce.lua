-- A recording `lce` for the Backport host tests. Registration calls check the retail 1.95 rules the mod relies on
-- (MODDING.md §3, §4.1) and return false, status on a violation; runtime services act on a tiny fake world.
local M = {}

local SWITCH_KINDS = {item = 1, recipe = 1, smelting = 1, brewing = 1, worldgen = 1}
local STOCK_EFFECTS = {speed = 1, slowness = 1, haste = 1, mining_fatigue = 1, strength = 1, instant_health = 1,
  instant_damage = 1, jump_boost = 1, nausea = 1, regeneration = 1, resistance = 1, fire_resistance = 1,
  water_breathing = 1, invisibility = 1, blindness = 1, night_vision = 1, hunger = 1, weakness = 1, poison = 1,
  wither = 1, health_boost = 1, absorption = 1, saturation = 1, glowing = 1, levitation = 1, luck = 1, unluck = 1}
local STOCK_POTIONS = {water = 1, mundane = 1, thick = 1, awkward = 1}

function M.vanilla_names(path)
  local names = {}
  local f = assert(io.open(path, "r"))
  for name in f:read("a"):gmatch('"name": "([%w_]+)"') do names[name] = true end
  f:close()
  return names
end

function M.new(opts)
  opts = opts or {}
  local L = {reg = {}, logs = {}, subs = {}, commands = {}, keybinds = {}, screens = {}, chats = {},
             world = {}, spawned = {}, nbt = {}, damaged = 0, global = {}, config_file = opts.config or {},
             flushes = 0, refusals = {}, vanilla = opts.vanilla or {}, items = {}, blocks = {}, textures = {},
             effects = {}, potions = {}, phase = "register", random = opts.random}
  for k, v in pairs(opts.global or {}) do L.global[k] = v end
  local lce = {}
  L.lce = lce

  local function rec(kind, d)
    L.reg[kind] = L.reg[kind] or {}
    L.reg[kind][#L.reg[kind] + 1] = d
    return true, 0
  end
  local function refuse(kind, d, why)
    L.refusals[#L.refusals + 1] = ("%s %s: %s"):format(kind, tostring(d and d.key), why)
    return false, -4
  end
  local function is_key(k) return type(k) == "string" and #k < 64 and k:match("^[a-z0-9_]+:[a-z0-9_./#-]+$") ~= nil end
  local function vanilla(k)
    local name = k:match("^minecraft:([%w_]+)$")
    return name ~= nil and L.vanilla[name] == true
  end
  -- Something a recipe or smelting row may name: a registered item, a registered block (its block-item) or vanilla.
  local function known_item(k)
    if type(k) == "table" then k = k.item end
    return type(k) == "string" and (L.items[k] or L.blocks[k] or vanilla(k))
  end
  local function own(k) return type(k) == "string" and k:sub(1, 9) == "backport:" end

  ------------------------------------------------------------ registration
  function lce.register_texture(d)
    if not own(d.key) or (d.atlas ~= "items" and d.atlas ~= "terrain" and d.atlas ~= "armor") then return refuse("texture", d, "key/atlas") end
    local size = d.atlas == "armor" and 8192 or 1024   -- armour layers are 64x32
    local strip = d.atlas == "terrain" and type(d.rgba) == "string" and #d.rgba > 1024 and #d.rgba % 1024 == 0 and #d.rgba <= 64 * 1024   -- an animated strip
    if type(d.rgba) ~= "string" or (#d.rgba ~= size and not strip) then return refuse("texture", d, "rgba size") end
    if strip and (math.type(d.frametime or 1) ~= "integer" or (d.frametime or 1) < 1 or (d.frametime or 1) > 255) then return refuse("texture", d, "frametime") end
    if L.textures[d.key] then return refuse("texture", d, "duplicate") end
    L.textures[d.key] = d.atlas
    return rec("texture", d)
  end
  function lce.register_item(d)
    if not own(d.key) or L.items[d.key] or L.blocks[d.key] then return refuse("item", d, "key") end
    if L.textures[d.texture] ~= "items" then return refuse("item", d, "needs an items-atlas texture") end
    local kind = d.kind or 0
    if (d.food_hunger or d.food_saturation_milli or d.use_ticks) and kind ~= 1 then return refuse("item", d, "food fields on a non-food item") end
    if d.use_ticks and (d.use_ticks < 1 or d.use_ticks > 72000) then return refuse("item", d, "eat duration is 1..72000 ticks") end
    if kind >= 2 and kind <= 10 then
      if (d.max_stack or 1) ~= 1 then return refuse("item", d, "tools and armour stack to 1") end
      if not d.max_damage or d.max_damage <= 0 then return refuse("item", d, "tools need durability") end
      if kind <= 6 and (not d.tier or d.tier < 1 or d.tier > 5) then return refuse("item", d, "tools need tier 1..5") end
    end
    if (d.drink or d.food_remainder or d.food_cures) and kind ~= 1 then return refuse("item", d, "drink / remainder / cures are food-only") end
    for _, t in ipairs({d.armor_texture, d.armor_texture_legs}) do   -- mod worn layers: armour-atlas textures
      if t and not t:find("^minecraft:") and L.textures[t] ~= "armor" then return refuse("item", d, "worn layer needs an armor-atlas texture") end
    end
    if d.food_remainder and not (L.items[d.food_remainder] or vanilla(d.food_remainder)) then
      return refuse("item", d, "remainder item must be declared first")
    end
    if d.food_cures and not (d.food_cures:match("^minecraft:") or (L.effects and L.effects[d.food_cures])) then
      return refuse("item", d, "cured effect unknown")
    end
    if d.repair_item and not (L.items[d.repair_item] or vanilla(d.repair_item)) then
      return refuse("item", d, "repair item must be declared first")
    end
    L.items[d.key] = d
    return rec("item", d)
  end
  function lce.register_block(d)
    if not own(d.key) or L.blocks[d.key] or L.items[d.key] then return refuse("block", d, "key") end
    local faces = type(d.texture) == "table" and d.texture or {all = d.texture}
    for _, t in pairs(faces) do if L.textures[t] ~= "terrain" then return refuse("block", d, "terrain texture " .. tostring(t)) end end
    if d.variants then
      if #d.variants < 2 or #d.variants > 16 then return refuse("block", d, "2..16 variants") end
      if next(d.variants[1]) ~= nil then return refuse("block", d, "variant 0 must be {}") end
      for _, v in ipairs(d.variants) do
        for _, t in pairs(type(v.texture) == "table" and v.texture or {v.texture}) do   -- a key or a per-face table
          if L.textures[t] ~= "terrain" then return refuse("block", d, "variant texture") end
        end
      end
    end
    if d.loot then   -- the loader's loot rules (loader.cpp, API 1.13 / 1.39): conditions and alternatives
      for i, e in ipairs(d.loot) do
        local when = type(e.when) == "table" and e.when or {e.when}
        local silk, shears = false, false
        for _, w in ipairs(when) do
          if w ~= "silk" and w ~= "no_silk" and w ~= "shears" and w ~= "no_shears" then return refuse("block", d, "loot.when " .. tostring(w)) end
          if w == "silk" or w == "no_silk" then if silk then return refuse("block", d, "loot: two silk conditions") end silk = true end
          if w == "shears" or w == "no_shears" then if shears then return refuse("block", d, "loot: two shears conditions") end shears = true end
        end
        if type(e.item) ~= "string" or (e.min or 1) < 1 or (e.max or e.min or 1) < (e.min or 1) or (e.max or e.min or 1) > 64 then return refuse("block", d, "loot entry") end
        if e.alt and i == 1 then return refuse("block", d, "loot: the first entry cannot be an alternative") end
        local cp = e.chance_ppm
        for _, v in ipairs(type(cp) == "table" and cp or {cp or 0}) do if v < 0 or v > 1000000 then return refuse("block", d, "loot chance") end end
      end
    end
    local tier = d.harvest_tier or 0
    if tier > 1 and not ((d.material == 0 or d.material == 2) and (d.harvest_tool == nil or d.harvest_tool == "pickaxe")) then
      return refuse("block", d, "tiers above wood need stone/metal and a pickaxe")
    end
    if (d.material or 0) < 0 or (d.material or 0) > 7 or (d.sound or 0) < 0 or (d.sound or 0) > 7 then return refuse("block", d, "enum") end
    if d.shape ~= nil and d.shape ~= "stairs" and d.shape ~= "fence" and d.shape ~= "fence_gate" and d.shape ~= "trapdoor" and d.shape ~= "button" and d.shape ~= "pressure_plate" and d.shape ~= "wall" and d.shape ~= "door" and d.shape ~= "carpet" and d.shape ~= "bars" and d.shape ~= "torch" and d.shape ~= "sign" and d.shape ~= "wall_sign" then return refuse("block", d, "shape") end
    if (d.shape == "stairs" or d.shape == "wall") and not (d.base and (L.blocks[d.base] or vanilla(d.base))) then return refuse("block", d, "stairs base") end
    if d.harvest_tool then   -- as blocks195: pickaxe on stone/metal, axe on wood, nothing else
      local m = d.material or 0
      if not ((d.harvest_tool == "pickaxe" and (m == 0 or m == 2)) or (d.harvest_tool == "axe" and m == 1)) then
        return refuse("block", d, "harvest tool must follow the material")
      end
    end
    -- as the loader (item_ref_id): an item, a vanilla item, or a mod block with an item (its block item)
    local drop_block = d.drop and L.blocks[d.drop]
    if d.drop and not L.items[d.drop] and not vanilla(d.drop) and not (drop_block and not drop_block.no_item) then
      return refuse("block", d, "drop item")
    end
    for _, f in ipairs({"speed_factor_milli", "jump_factor_milli", "fall_damage_milli"}) do   -- API 1.12 physics, as loader.cpp
      if d[f] ~= nil and (math.type(d[f]) ~= "integer" or d[f] < 0 or d[f] > 10000) then return refuse("block", d, f) end
    end
    if d.box then   -- 1/16 units, min < max on every axis (blocks195 b195_check_desc)
      if #d.box ~= 6 then return refuse("block", d, "box") end
      for i = 1, 3 do if d.box[i] < 0 or d.box[i + 3] > 16 or d.box[i] >= d.box[i + 3] then return refuse("block", d, "box") end end
    end
    L.blocks[d.key] = d
    return rec("block", d)
  end
  -- lce:block_model: the JSON is kept as text; every texture it names must be a registered terrain texture.
  function lce.block_model_json(text)
    if type(text) ~= "string" or not text:find('"elements"', 1, true) then error("block_model_json: not a block model", 2) end
    return {json = text}
  end
  function lce.register_block_model(d)
    local layers = {solid = true, cutout = true, cutout_mipped = true, translucent = true}
    if not L.blocks[d.block] or not own(d.block) then return refuse("model", d, "block") end
    if not layers[d.layer or "cutout"] or type(d.model) ~= "table" then return refuse("model", d, "layer / model") end
    for key in d.model.json:gmatch('"(backport:[%w_]+)"') do
      if L.textures[key] ~= "terrain" then return refuse("model", d, "texture " .. key) end
    end
    L.models = L.models or {}
    L.models[d.block] = d
    return rec("model", d)
  end
  function lce.register_recipe(d)
    if not own(d.key) then return refuse("recipe", d, "key") end
    if not known_item(d.result) then return refuse("recipe", d, "result " .. tostring(d.result)) end
    local n = 0
    for i = 1, 9 do
      local c = d.cells[i]
      if c then
        if not known_item(c) then return refuse("recipe", d, "cell " .. tostring(type(c) == "table" and c.item or c)) end
        n = n + 1
      end
    end
    if d.shapeless then
      if n < 1 or n > 9 or #d.cells ~= n then return refuse("recipe", d, "shapeless has no holes") end
    else
      local w, h = d.width or 0, d.height or 0
      if w < 1 or w > 3 or h < 1 or h > 3 then return refuse("recipe", d, "shape") end
      for i = 1, 9 do   -- cells are a 3-wide grid whatever the width (loader.cpp api_register_recipe)
        local c = i - 1
        if d.cells[i] and (c % 3 >= w or c // 3 >= h) then return refuse("recipe", d, "cell outside the 3-wide grid") end
      end
    end
    if (d.count or 1) < 1 or (d.count or 1) > 64 then return refuse("recipe", d, "count") end
    return rec("recipe", d)
  end
  function lce.register_smelting(d)
    if not own(d.key) or not known_item(d.input) or not known_item(d.result) then return refuse("smelting", d, "refs") end
    for _, s in ipairs(L.reg.smelting or {}) do if s.input == d.input then return refuse("smelting", d, "two recipes for one input") end end
    return rec("smelting", d)
  end
  function lce.register_fuel(d)   -- lce_script.c b_register_fuel: a known item, 1..72000 ticks
    if not known_item(d.item) or type(d.burn_ticks) ~= "number" or d.burn_ticks < 1 or d.burn_ticks > 72000 then return refuse("fuel", d and {key = d.item}, "item or ticks") end
    for _, f in ipairs(L.reg.fuel or {}) do if f.item == d.item then return refuse("fuel", {key = d.item}, "two burn times for one item") end end
    return rec("fuel", d)
  end
  function lce.register_structure(d)   -- lce_script.c b_register_structure + worldgen195: one chunk, indices below the palette
    if not own(d.key) or d.size_x > 16 or d.size_z > 16 or d.size_y > 255 or #d.palette < 1 then return refuse("structure", d, "size") end
    if #d.blocks ~= d.size_x * d.size_y * d.size_z then return refuse("structure", d, "cell count") end
    for _, k in ipairs(d.palette) do if not L.blocks[k] and not k:find("^minecraft:") then return refuse("structure", d, "palette block " .. k) end end
    for _, i in ipairs(d.blocks) do if i < 0 or i >= #d.palette then return refuse("structure", d, "cell outside palette") end end
    L.structures = L.structures or {}
    L.structures[d.key] = d
    return rec("structure", d)
  end
  function lce.register_feature(d)
    if d.kind == 5 then
      if not own(d.key) or not (L.structures and L.structures[d.structure]) or d.per_chunk < 1 or d.per_chunk > 8 then return refuse("worldgen", d, "structure") end
      return rec("worldgen", d)
    end
    if not own(d.key) or (d.kind ~= 1 and d.kind ~= 6 and d.kind ~= 7) then return refuse("worldgen", d, "ore and Java cave features only in this mock") end
    if d.kind == 6 then   -- Java caves: Overworld, no block or counts
      if d.dimension ~= 0 or d.block then return refuse("worldgen", d, "Java caves: Overworld, no block") end
      return rec("worldgen", d)
    end
    if d.kind == 7 then   -- API 1.36 geode: block keys, Overworld
      if d.dimension ~= 0 or not d.geode_blocks or #d.geode_blocks < 6 or d.per_chunk < 1 then return refuse("worldgen", d, "geode") end
      for i = 2, #d.geode_blocks do if not L.blocks[d.geode_blocks[i]] then return refuse("worldgen", d, "geode block " .. d.geode_blocks[i]) end end
      return rec("worldgen", d)
    end
    if not L.blocks[d.block] then return refuse("worldgen", d, "block") end
    if d.size < 2 or d.size > 64 or d.per_chunk < 1 or d.per_chunk > 64 or d.min_y > d.max_y or d.max_y > 255 then
      return refuse("worldgen", d, "ranges")
    end
    if d.dimension == 1 and (d.min_y < 8 or d.max_y > 119) then return refuse("worldgen", d, "Nether veins Y 8..119") end
    return rec("worldgen", d)
  end
  function lce.register_entity(d)   -- as lce_script.c b_register_entity + entities195's base check
    local bases = {["minecraft:chicken"] = true, ["minecraft:slime"] = true, ["minecraft:zombie_horse"] = true, ["minecraft:squid"] = true, ["minecraft:parrot"] = true, ["minecraft:zombie"] = true, ["minecraft:cow"] = true, ["minecraft:polar_bear"] = true, ["minecraft:rabbit"] = true, ["minecraft:cod"] = true, ["minecraft:pig"] = true, ["minecraft:zombie_pigman"] = true, ["minecraft:skeleton"] = true, ["minecraft:horse"] = true}
    if not own(d.key) or (L.entities and L.entities[d.key]) then return refuse("entity", d, "key") end
    if not bases[d.base_mob] then return refuse("entity", d, "base mob") end
    if d.attack_damage_milli and d.base_mob ~= "minecraft:zombie" and d.base_mob ~= "minecraft:zombie_pigman" then return refuse("entity", d, "attack damage needs a Monster base") end
    if d.model and d.model:find(":") then return refuse("entity", d, "model names a packaged model of this mod") end
    local behaviour_base = {["java:sulfur_cube"] = "minecraft:slime", ["java:bee"] = "minecraft:parrot", ["java:parched"] = "minecraft:skeleton", ["java:goat"] = "minecraft:cow",
      ["java:hoglin"] = "minecraft:polar_bear", ["java:fox"] = "minecraft:polar_bear", ["java:frog"] = "minecraft:rabbit", ["java:armadillo"] = "minecraft:pig", ["java:strider"] = "minecraft:pig", ["java:copper_golem"] = "minecraft:pig", ["java:axolotl"] = "minecraft:cod", ["java:glow_squid"] = "minecraft:squid", ["java:zoglin"] = "minecraft:polar_bear", ["java:sniffer"] = "minecraft:polar_bear", ["java:camel"] = "minecraft:horse", ["java:camel_husk"] = "minecraft:horse", ["java:nautilus"] = "minecraft:cod", ["java:allay"] = "minecraft:parrot", ["java:happy_ghast"] = "minecraft:parrot"}   -- entities195 check_entity
    if d.behaviour == "java:strider" and (type(d.steer_item) ~= "string" or not d.steer_item:find(":")) then return refuse("entity", d, "java:strider needs steer_item") end
    if d.behaviour ~= nil and behaviour_base[d.behaviour] ~= d.base_mob then
      return refuse("entity", d, "behaviour " .. tostring(d.behaviour) .. " needs base " .. tostring(behaviour_base[d.behaviour]))
    end
    L.entities = L.entities or {}
    L.entities[d.key] = d
    return rec("entity", d)
  end
  function lce.register_effect(d)
    if not own(d.key) then return refuse("effect", d, "key") end
    -- The loader resolves icon_texture as a mod texture, effects195 wants a stock effect key: nothing passes both.
    if d.icon_texture then return refuse("effect", d, "icon_texture cannot load on retail 1.95") end
    if d.instant then return refuse("effect", d, "instant needs an instant clone") end
    L.effects[d.key] = d
    return rec("effect", d)
  end
  function lce.register_harvest_rule(d)   -- lce:harvest_loot 1.4: a stock block, a stock or own item, an owned key
    if not own(d.key) then return refuse("harvest", d, "key") end
    local blk = type(d.block) == "string" and d.block:match("^minecraft:(.+)$")
    if not blk or not vanilla(d.block) then return refuse("harvest", d, "block must be a stock block") end
    if not known_item(d.item) then return refuse("harvest", d, "item " .. tostring(d.item)) end
    if d.bonus ~= nil and d.bonus ~= "ore_drops" and d.bonus ~= "uniform" then return refuse("harvest", d, "bonus") end
    if (d.min or 1) < 1 or (d.max or d.min or 1) < (d.min or 1) or (d.max or d.min or 1) > 64 then return refuse("harvest", d, "count") end
    return rec("harvest", d)
  end
  function lce.register_enchantment(d)
    if not own(d.key) then return refuse("enchantment", d, "key") end
    if type(d.applies_to) ~= "number" or d.max_level < 1 or d.max_level > 10 then return refuse("enchantment", d, "shape") end
    L.enchantments = L.enchantments or {}
    L.enchantments[d.key] = d
    return rec("enchantment", d)
  end
  function lce.enchantment_info(k) local d = L.enchantments and L.enchantments[k]; return d and {id = 100 + #k, max_level = d.max_level, applies_to = d.applies_to} or nil end
  function lce.register_potion(d)
    if not own(d.key) then return refuse("potion", d, "key") end
    for _, e in ipairs(d.effects or {}) do
      if not L.effects[e.effect] and not STOCK_EFFECTS[e.effect:match("^minecraft:(.+)$") or ""] then return refuse("potion", d, "effect") end
    end
    L.potions[d.key] = d
    return rec("potion", d)
  end
  function lce.register_brewing(d)
    local function potion(k) return L.potions[k] or STOCK_POTIONS[k:match("^minecraft:(.+)$") or ""] end
    if not own(d.key) or not potion(d.input) or not potion(d.output) or not known_item(d.reagent) then return refuse("brewing", d, "refs") end
    return rec("brewing", d)
  end
  function lce.subscribe(event, fn)
    if L.phase ~= "register" then return false, -3 end
    if L.subs[event] then return false, -2 end   -- the mod itself must fan out (one callback per event)
    L.subs[event] = fn
    return true, 0
  end
  -- Content switches: everything is on until it is switched off.
  L.off, L.config_changed = {}, {}
  if not opts.old_host then
    function lce.set_content_enabled(kind, key, on)
      if not SWITCH_KINDS[kind] or not own(key) or type(on) ~= "boolean" then return false, -1 end
      L.off[kind .. " " .. key] = not on or nil
      return true, 0
    end
    function lce.on_config_changed(fn)
      if L.phase ~= "register" then return false, -3 end
      L.config_changed[#L.config_changed + 1] = fn
      return true, 0
    end
  end
  -- What the Mods menu does: save the value, then tell the mod.
  function L.menu_set(key, v)
    L.global["config." .. key] = v
    for _, fn in ipairs(L.config_changed) do fn() end
  end
  function lce.register_command(d) L.commands[d.name] = d; return true, 0 end
  function lce.register_keybind(d) L.keybinds[d.key] = d; return true, 0 end
  function lce.log(s) L.logs[#L.logs + 1] = s end
  function lce.config(key, default)
    local v = L.config_file[key]
    if v == nil then return default end
    return v
  end

  ------------------------------------------------------------ store (global scope only)
  lce.store = {}
  function lce.store.global_get(k, default) local v = L.global[k]; if v == nil then return default end; return v end
  function lce.store.global_set(k, v) L.global[k] = v; return true, 0 end
  L.player_store = {}
  function lce.store.player_set(ev, k, v) L.player_store[(ev.name or ev.player or "?") .. "/" .. k] = v; return true, 0 end
  function lce.store.player_get(ev, k, d) local v = L.player_store[(ev.name or ev.player or "?") .. "/" .. k]; if v == nil then return d end return v end
  function lce.store.global_remove(k) L.global[k] = nil; return true, 0 end
  L.world_store = {}
  function lce.store.get(k, default) local v = L.world_store[k]; if v == nil then return default end; return v end
  function lce.store.set(k, v) L.world_store[k] = v; return true, 0 end
  function lce.store.remove(k) L.world_store[k] = nil; return true, 0 end
  function lce.store.keys() local out = {}; for k in pairs(L.world_store) do out[#out + 1] = k end; table.sort(out); return out end
  function lce.store.config(key, default)
    local v = L.global["config." .. key]
    if v ~= nil and (default == nil or type(v) == type(default)) then return v end
    return lce.config(key, default)
  end
  function lce.store.set_config(key, v) L.global["config." .. key] = v; return true, 0 end
  function lce.store.flush() L.flushes = L.flushes + 1; return true, 0 end

  ------------------------------------------------------------ runtime services on a fake world
  local function wkey(x, y, z) return x .. "," .. y .. "," .. z end
  -- lce:block_alias (API 1.59): member key -> (shared block, data); the loader's registration rules (include/lce_block_alias.h)
  L.aliases, L.alias_at = {}, {}
  function lce.register_block_alias(d)
    if type(d) ~= "table" or not own(d.key) or not own(d.target) then return -4 end
    local data = d.data or 0
    if math.type(data) ~= "integer" or data < 0 or data > 15 then return -4 end
    if L.blocks[d.key] or L.items[d.key] or L.aliases[d.key] then L.refusals[#L.refusals + 1] = "alias " .. d.key .. ": key already used"; return -4 end
    local target = L.blocks[d.target]
    if not target or L.aliases[d.target] then L.refusals[#L.refusals + 1] = "alias " .. d.key .. ": target is not a block of the mod"; return -4 end
    if data >= (target.variants and #target.variants or 1) then L.refusals[#L.refusals + 1] = "alias " .. d.key .. ": data beyond the variants"; return -4 end
    if L.alias_at[d.target .. "|" .. data] then L.refusals[#L.refusals + 1] = "alias " .. d.key .. ": cell taken"; return -4 end
    L.aliases[d.key] = {target = d.target, data = data}
    L.alias_at[d.target .. "|" .. data] = d.key
    L.items[d.key] = true   -- a member key is an item key too
    return 0
  end
  function L.place(x, y, z, key, data)
    local a = L.aliases[key]
    if a then key, data = a.target, a.data end
    L.world[wkey(x, y, z)] = {key = key, data = data or 0}
  end
  function lce.block_state(_, x, y, z)
    local b = L.world[wkey(x, y, z)]
    if not b or not own(b.key) then return nil end
    local member = L.alias_at[b.key .. "|" .. b.data]
    return {key = member or b.key, shared_key = member and b.key or nil, variant = b.data, variant_count = 16, data = b.data}
  end
  function lce.set_block(_, x, y, z, key, data)
    for _, v in ipairs({x, y, z}) do assert(math.type(v) == "integer", "set_block: integer coordinates") end
    if key == "minecraft:air" then L.world[wkey(x, y, z)] = nil else L.place(x, y, z, key, data) end
    return 0
  end
  L.dropped, L.given = {}, {}
  function lce.drop_item(_, x, y, z, key, n) L.dropped[#L.dropped + 1] = {key = key, n = n or 1}; return 0 end
  function lce.give_item(_, key, n) L.given[#L.given + 1] = {key = key, n = n or 1}; return 0 end
  local STOCK_IDS = {["minecraft:air"] = 0, ["minecraft:grass"] = 2, ["minecraft:dirt"] = 3, ["minecraft:farmland"] = 60, ["minecraft:mycelium"] = 110,
                     ["minecraft:stone"] = 1, ["minecraft:soul_sand"] = 88}
  function lce.resolve_block(k)
    if L.aliases[k] then k = L.aliases[k].target end
    if STOCK_IDS[k] then return STOCK_IDS[k] end
    if L.blocks[k] then
      local n = 0
      for _, d in ipairs(L.reg.block or {}) do n = n + 1; if d.key == k then return 300 + n end end
    end
    return -1
  end
  function lce.get_block(_, x, y, z)
    local b = L.world[wkey(x, y, z)]
    if not b then return 0 end
    local id = lce.resolve_block(b.key)
    return id < 0 and 1 or id
  end
  function lce.resolve_item(k)
    local ids = {["minecraft:wooden_axe"] = 271, ["minecraft:stone_axe"] = 275, ["minecraft:iron_axe"] = 258,
      ["minecraft:golden_axe"] = 286, ["minecraft:diamond_axe"] = 279, ["backport:netherite_axe"] = 2290, ["backport:copper_axe"] = 2300}
    if ids[k] then return ids[k] end
    if L.items[k] then
      local n = 0
      for _, d in ipairs(L.reg.item or {}) do n = n + 1; if d.key == k then return 5000 + n end end
    end
    return -1
  end
  function lce.damage_held_item(_, n) L.damaged = L.damaged + n; return 0 end
  function lce.spawn_entity(_, key, x, y, z)
    -- lce_script.c b_spawn_entity: integer block coordinates, y 0..255 (a float raises a Lua error)
    for _, v in ipairs({x, y, z}) do assert(math.type(v) == "integer", "spawn_entity: integer coordinates") end
    assert(y >= 0 and y <= 255, "spawn_entity: y 0..255")
    L.spawned[#L.spawned + 1] = {key = key, x = x, y = y, z = z, id = 1000 + #L.spawned}
    return 0
  end
  function lce.send_chat(p, text) L.chats[#L.chats + 1] = {p, text}; return 0 end
  lce.player = {}
  L.players = {}
  function lce.player.list() local out = {}; for _, p in ipairs(L.players) do out[#out + 1] = p.handle end; return out end
  local function find(h) for _, p in ipairs(L.players) do if p.handle == h or p.name == h then return p end end end
  function lce.player.state(h) local p = find(h); if p and p.state and p.state.dimension == nil then p.state.dimension = "overworld" end return p and p.state end   -- the real API gives the dimension as a name
  L.zoom = {}
  function lce.player.set_zoom(h, f) local p = find(h); if not p then return -10 end if f ~= nil and (type(f) ~= "number" or f > 100) then return -1 end L.zoom[p.handle] = f; return 0 end
  function lce.player.get_abilities(h) local p = find(h); return p and {walk_speed = p.walk_speed or 0.1, fly_speed = 0.05, flying = p.flying or false}, 0 end
  function lce.player.set_abilities(h, a) local p = find(h); if not p then return -3 end if a.walk_speed then p.walk_speed = a.walk_speed end return 0 end
  L.slot_damage = {}
  function lce.player.damage_slot(h, slot, n) local p = find(h); if not p then return false, -3 end L.slot_damage[#L.slot_damage + 1] = {h, slot, n}; return true, 0 end
  function lce.player.get_cursor(h) local p = find(h); if not p then return nil, -3 end return p.cursor or {item_id = 0, count = 0, aux = 0, has_tag = false}, 0 end
  function lce.player.set_cursor(h, item, count, aux)
    local p = find(h); if not p then return false, -3 end
    p.cursor = item and {item_id = lce.resolve_item and lce.resolve_item(item) or 1, key = item, count = count or 1, aux = aux or 0, has_tag = false} or nil; return true, 0
  end
  function lce.player.get_slot(h, slot) local p = find(h); return p and (p.slots[slot] or {item_id = 0, count = 0}) end
  L.gamemodes = {}
  function lce.player.set_gamemode(h, mode)
    local p = find(h); if not p then return -1 end
    p.state.gamemode = mode; L.gamemodes[#L.gamemodes + 1] = {h, mode}; return 0
  end
  L.teleports = {}
  function lce.player.teleport(h, x, y, z) L.teleports[#L.teleports + 1] = {h, x, y, z}; return 0 end
  function lce.player.has_effect(h, name) local p = find(h); return p ~= nil and p.effects[name] == true end
  function lce.player.effect_info(h, name) local p = find(h); local v = p and p.effects[name]; if v then return {amplifier = type(v) == "number" and v or 0, ticks = 1000}, 0 end return nil, -3 end
  function lce.player.remove_effect(h, name) local p = find(h); if p and p.effects[name] then p.effects[name] = nil; return true, 0 end return false, -3 end
  lce.world = {}
  function lce.world.nearby()
    local out = {}
    for _, s in ipairs(L.spawned) do out[#out + 1] = {entity = "ent" .. s.id, entity_id = s.id, key = s.key} end
    return out
  end
  function lce.world.state() return {dimension = L.dimension_name or "overworld", game_time = L.game_time or 0} end   -- the name, as the game gives it
  L.power = {}   -- "x,y,z" -> true: redstone power reaching that cell (lce.world.redstone)
  function lce.world.redstone(x, y, z) local on = L.power[wkey(x, y, z)]; return on and 15 or 0, on and true or false end
  L.sounds, L.container_drops = {}, {}
  function lce.play_sound(_, x, y, z, name) L.sounds[#L.sounds + 1] = name; return 0 end
  lce.container = lce.container or {}
  function lce.container.drop(x, y, z, item, aux, count) L.container_drops[#L.container_drops + 1] = {item = item, aux = aux, count = count}; return 0 end
  function lce.player.set_slot(h, slot, item, count, aux) local p = find(h); if not p then return -1 end p.slots[slot] = {item_id = item, count = count, aux = aux or 0}; return 0 end
  function lce.player.clear_slot(h, slot) local p = find(h); if not p then return -1 end p.slots[slot] = nil; return 0 end
  L.scheduled = {}
  if not lce.schedule then function lce.schedule(delay, fn) L.scheduled[#L.scheduled + 1] = {delay = delay, fn = fn}; return 0 end end
  lce.nbt = {}
  function lce.nbt.merge(target, snbt)
    if type(target) == "table" and target.slot then   -- an item stack of a player: its tag
      local p = find(target.player); local sl = p and p.slots[target.slot]
      if not sl then return -3 end
      sl.tag, sl.has_tag = snbt, true; return 0
    end
    L.nbt[#L.nbt + 1] = {target, snbt}; return 0
  end
  function lce.nbt.get(target, path)
    if type(target) == "table" and target.slot then
      local p = find(target.player); local sl = p and p.slots[target.slot]
      if not sl then return nil, -3 end
      return sl.tag or "{}", 0
    end
    return nil, -3
  end
  function lce.nbt.value() return nil, -3 end
  lce.hud = {}
  function lce.hud.open_screen(d)
    if #d.buttons < 1 or #d.buttons > 6 or #(d.lines or {}) > 8 then return false, -1 end
    L.screens[d.pad] = d
    return true, 0
  end
  L.hud = {}
  function lce.hud.set(d)
    assert(d.kind ~= "scope" or (d.pad and d.value and d.value <= 2), "hud scope: pad and value")
    L.hud[d.id] = d; return true, 0
  end
  function lce.hud.remove(id) local had = L.hud[id] ~= nil; L.hud[id] = nil; return had and 0 or -1 end
  function lce.hud.close_screen(pad) L.screens[pad] = nil; return 0 end
  return L
end

return M
