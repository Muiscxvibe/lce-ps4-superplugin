-- Backport's compiled feature catalog: valid owner tabs and unique resource/item-alias keys.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local C = require("lib.catalog")
local R = require("lib.registry")
local shared_blocks = require("shared.blocks")
local shared = {
  copper_palette = shared_blocks.copper_palette,
  waxed_copper_palette = shared_blocks.waxed_copper_palette,
  tuff_palette = shared_blocks.tuff_palette,
}
-- Validate D.block's caller options before D.block normalizes them. Otherwise an
-- ignored key such as `creative_tab` quietly becomes the helper's default tab.
local blockdef = require("lib.blockdef")
local block_options = {
  texture = true, hardness = true, resistance = true, material = true, sound = true, light = true,
  tool = true, tier = true, drop = true, drop_min = true, drop_max = true, flammability = true,
  ignite_odds = true, transparent = true, blocks_light = true, waterloggable = true, no_fluid = true,
  loot = true, no_drop = true, drop_aux = true, cross = true, tab = true,
}
package.loaded["lib.blockdef"] = setmetatable({block = function(key, name, options)
  for field in pairs(options or {}) do
    assert(block_options[field], ("D.block(%s) ignores caller field %s"):format(tostring(key), tostring(field)))
  end
  return blockdef.block(key, name, options)
end}, {__index = blockdef})
local defs = {}
for _, path in ipairs(C.FEATURES) do defs[#defs + 1] = C.load(path) end
local allowed_tabs = {
  ["minecraft:tools"] = true, ["minecraft:combat"] = true, ["minecraft:weapons"] = true,
  ["minecraft:materials"] = true, ["minecraft:food"] = true, ["minecraft:armour"] = true,
  ["minecraft:armor"] = true, ["minecraft:redstone"] = true, ["minecraft:mechanisms"] = true,
  ["minecraft:transportation"] = true, ["minecraft:transport"] = true,
  ["minecraft:building_blocks"] = true, ["minecraft:structures"] = true,
  ["minecraft:decorations"] = true, ["minecraft:brewing"] = true, ["minecraft:misc"] = true,
}
-- Item rows bypass D.block and are passed directly to registry.lua's item schema.
local item_fields = {}
for _, field in ipairs({"key", "name", "texture", "kind", "tier", "max_stack", "max_damage", "creative_tab",
  "mining_speed_milli", "attack_bonus_milli", "enchantability", "repair_item", "armor_points", "armor_texture",
  "food_hunger", "food_saturation_milli", "use_ticks", "always_edible", "food_effects", "throwable", "drink",
  "food_remainder", "food_cures", "mace", "armor_toughness_milli", "armor_texture_legs", "place_block", "sign",
  "record_sound", "record_name", "record_analog", "handheld", "flat", "craft_hook", "dye_mix", "use_on_prompt",
  "bow", "boat", "spear"}) do item_fields[field] = true end
local rows = R.work(defs, shared)
local owners, dupes, aliases, display_names, block_entries, searchable_variants = {}, {}, {}, {}, {}, 0
-- The only deliberately unlisted items: one hidden stew stack per non-default
-- effect, the 31 non-rest compass needles, and the Breeze's private projectile.
local hidden_allowed, hidden_seen = {}, {}
for _, effect in ipairs({"night_vision", "fire_resistance", "blindness", "weakness", "regeneration", "jump_boost", "poison", "wither"}) do
  hidden_allowed["backport:suspicious_stew_" .. effect] = true
end
for frame = 1, 31 do hidden_allowed["backport:recovery_compass_f" .. ("%02d"):format(frame)] = true end
hidden_allowed["backport:breeze_charge"] = true
for _, row in ipairs(rows) do
  local kind, entry = row.kind, row.entry
  if kind == "item" or kind == "block" then
    local key = entry.key
    local tab = entry.creative_tab
    assert(tab == nil or allowed_tabs[tab], (kind .. " " .. tostring(key) .. " declares invalid owner tab " .. tostring(tab)))
    if kind == "item" or (kind == "block" and not entry.no_item) then
      assert(type(entry.name) == "string" and entry.name ~= "", kind .. " " .. tostring(key) .. " has no Creative display name")
    end
    if kind == "item" then
      for field in pairs(entry) do
        assert(item_fields[field], ("item %s has unregistered field %s"):format(tostring(key), tostring(field)))
      end
      if not tab then
        assert(hidden_allowed[key], ("player item %s has no Creative tab"):format(tostring(key)))
        hidden_seen[key] = true
      end
    end
    local is_alias = kind == "block" and not entry.no_item
    if kind == "block" then block_entries[key] = entry end
    if is_alias then assert(tab, ("block item alias %s has no Creative tab"):format(tostring(key))) end
    if kind == "item" or is_alias then
      if owners[key] then dupes[#dupes + 1] = key .. " (" .. owners[key] .. " and " .. kind .. ")"
      else owners[key] = kind .. ":" .. tostring(row.users[1]) end
      display_names[key] = entry.name
      if is_alias then aliases[key] = {tab = tab, owner = row.users[1], name = entry.name} end
      if is_alias then
        -- blocks195 emits each authored variant as an item row (unless half/drop-base).
        -- Its name virtual uses the variant label when present, otherwise the block name.
        local emits_variants = type(entry.variants) == "table" and entry.placement ~= 3 and not entry.drop_base
        if emits_variants then
          for index, variant in ipairs(entry.variants) do
            local name = index == 1 and entry.name or (variant.name or entry.name)
            assert(type(name) == "string" and name ~= "", ("%s aux %d has no searchable display name"):format(key, index - 1))
            searchable_variants = searchable_variants + 1
          end
        else
          searchable_variants = searchable_variants + 1
        end
      end
    end
  end
end
assert(#dupes == 0, "duplicate registered item/alias keys: " .. table.concat(dupes, ", "))
for key in pairs(hidden_allowed) do assert(hidden_seen[key], ("expected hidden-only item %s was not catalogued"):format(key)) end

-- These are blocks with item aliases, and belong in the stock decorations tab rather than a hidden/no-item entry.
for _, key in ipairs({"backport:iron_chain", "backport:soul_lantern"}) do
  assert(aliases[key] and aliases[key].tab == "minecraft:decorations", key .. " must expose its alias in decorations")
end
assert(aliases["backport:soul_lantern"].owner == "chain_soul_lantern", "Soul Lantern alias belongs to its feature")
-- Java's copper lantern family has four oxidation stages and four waxed states.
-- Every block is a player-facing item alias in the decorations tab.
local copper_lanterns = {
  "backport:copper_lantern", "backport:exposed_copper_lantern",
  "backport:weathered_copper_lantern", "backport:oxidized_copper_lantern",
  "backport:waxed_copper_lantern", "backport:waxed_exposed_copper_lantern",
  "backport:waxed_weathered_copper_lantern", "backport:waxed_oxidized_copper_lantern",
}
for _, key in ipairs(copper_lanterns) do
  assert(aliases[key] and aliases[key].tab == "minecraft:decorations", key .. " must expose its alias in decorations")
end
for _, key in ipairs({"backport:sniffer_egg", "backport:dried_ghast"}) do
  assert(aliases[key] and aliases[key].tab == "minecraft:decorations", key .. " must expose its alias in decorations")
end
for key, alias in pairs(aliases) do
  if key:find("lantern", 1, true) then
    assert(alias.tab == "minecraft:decorations", key .. " must be in decorations")
  end
end
-- retail195's production item-name virtual uses the registered display name (backend195.cpp;
-- block aliases use blocks195's name virtual). Keep those exact names stable for Creative lookup.
local expected_names = {
  ["backport:iron_chain"] = "Iron Chain",
  ["backport:soul_lantern"] = "Soul Lantern",
  ["backport:copper_lantern"] = "Copper Lantern",
  ["backport:exposed_copper_lantern"] = "Exposed Copper Lantern",
  ["backport:weathered_copper_lantern"] = "Weathered Copper Lantern",
  ["backport:oxidized_copper_lantern"] = "Oxidized Copper Lantern",
  ["backport:waxed_copper_lantern"] = "Waxed Copper Lantern",
  ["backport:waxed_exposed_copper_lantern"] = "Waxed Exposed Copper Lantern",
  ["backport:waxed_weathered_copper_lantern"] = "Waxed Weathered Copper Lantern",
  ["backport:waxed_oxidized_copper_lantern"] = "Waxed Oxidized Copper Lantern",
  ["backport:sniffer_egg"] = "Sniffer Egg",
  ["backport:dried_ghast"] = "Dried Ghast",
}
for key, name in pairs(expected_names) do
  assert(display_names[key] == name, ("Creative lookup name for %s: expected %q, got %q"):format(key, name, tostring(display_names[key])))
end
local armor_trims
for _, def in ipairs(defs) do if def.id == "armor_trims" then armor_trims = def end end
assert(armor_trims, "armor trim templates must be in the loaded feature catalog")
for _, pattern in ipairs(armor_trims.PATTERNS) do
  local key = armor_trims.template_key(pattern)
  local name = pattern[1]:sub(1, 1):upper() .. pattern[1]:sub(2) .. " Armor Trim"
  assert(display_names[key] == name, ("Creative lookup name for %s: expected %q, got %q"):format(key, name, tostring(display_names[key])))
end
-- R3 search is per-pad in the retail Creative glue. Replay the same catalog
-- names for P1/P2 and check full and partial user queries against real names.
-- The plugin host harness separately covers keyboard ownership, accept/cancel,
-- and result picking; this guards Backport's side of that integration.
local function matching_names(query)
  local found = {}
  query = query:lower()
  for key, name in pairs(display_names) do
    if name:lower():find(query, 1, true) then found[key] = name end
  end
  return found
end
for _, pad in ipairs({0, 1}) do
  for _, query in ipairs({"Soul Lantern", "lantern", "Copper Lantern", "lantern", "Sniffer Egg", "sniffer", "Dried Ghast", "ghast", "Sentry Armor Trim", "armor trim"}) do
    local hits = matching_names(query)
    assert(next(hits), ("pad %d Creative query %q has no catalog result"):format(pad + 1, query))
  end
end
-- State-machine data must not be exposed as extra Creative stacks. These source
-- definitions use aux bits for progress, occupancy, pose, or facing; the SDK
-- still uses their per-state models in-world, but emits only the base item.
for _, key in ipairs({
  "backport:suspicious_sand", "backport:suspicious_gravel",
  "backport:chiseled_bookshelf_0_0", "backport:copper_golem_statue",
  "backport:waxed_copper_golem_statue", "backport:exposed_copper_golem_statue",
  "backport:vault_inactive",
}) do
  local b = assert(block_entries[key], "expected stateful item block " .. key)
  assert(b.drop_base, key .. " exposes block-state aux values as Creative item variants")
end
-- Decorated Pot uses real pattern aux values, so its registered variant item
-- textures must follow those values instead of repeating the base pot icon.
for _, expected_variants in ipairs({{"backport:decorated_pot", 16}, {"backport:decorated_pot_b", 8}}) do
  local key, count = expected_variants[1], expected_variants[2]
  local b = assert(block_entries[key], "expected decorated pot family " .. key)
  assert(#b.variants == count, key .. " must expose all its real pattern values")
  for v = 2, #b.variants do
    assert(b.variants[v].texture, ("%s aux %d has no distinct item texture"):format(key, v - 1))
  end
end
print(("creative catalog names: %d feature defs, %d aliases, %d searchable variants, no invalid tabs or duplicate item keys"):format(#defs, (function() local n = 0; for _ in pairs(aliases) do n = n + 1 end; return n end)(), searchable_variants))
