-- Small helpers for plain Backport blocks: one texture key per block (or up/down/side), Java hardness and blast
-- resistance in milli units, pickaxe tier (1 any pickaxe, 2 stone, 3 iron, 4 diamond) or another tool.
local M = {}
-- BlockEntityInside identifies the original block, but the cell may already have
-- changed. Never apply a replacement block's effect to the previous contact.
function M.contact_state(e)
  if not e.level or not e.block_id or e.block_id <= 0 then return nil end
  local st = lce.block_state(e.level, e.x, e.y, e.z)
  if st and st.id == e.block_id then return st end
end

function M.block(key, name, t)
  t = t or {}
  local tex = t.texture or key
  return {key = key, name = name, texture = tex,
          hardness_milli = t.hardness or 1500, resistance_milli = t.resistance or 6000,
          material = t.material or 0, sound = t.sound or 0, light_emission = t.light,
          -- 1.95 takes the right tool from the material (shovel: dirt/sand); only pickaxe (stone/metal) and axe (wood)
          -- can be named, and hoes are not mining tools there.
          harvest_tool = t.tool == nil and "pickaxe" or ((t.tool == "pickaxe" or t.tool == "axe") and t.tool or nil),
          harvest_tier = t.tier or (t.tool == nil and 1 or 0),
          drop = t.drop, drop_min = t.drop_min, drop_max = t.drop_max, flammability = t.flammability, ignite_odds = t.ignite_odds,
          transparent = t.transparent, blocks_light = t.blocks_light, waterloggable = t.waterloggable, no_fluid = t.no_fluid,
          loot = t.loot, no_drop = t.no_drop, drop_aux = t.drop_aux, cross = t.cross,
          creative_tab = t.tab or "minecraft:building_blocks"}
end
function M.tex(key, art) return {key = key, atlas = "terrain", art = art} end
-- Stairs of a block (the game's StairBlock: the base's look, hardness and sound). The base must come earlier.
-- `t` (optional) overrides the stone defaults the same way M.block's does: hardness, resistance, tool, material, sound,
-- flammability (the game takes the real values from the base block; they are the declared ones).
function M.stairs(key, name, base, texture, t)
  local b = {key = key, name = name, texture = texture or base, shape = "stairs", base = base,
             hardness_milli = 1500, resistance_milli = 6000, material = 0, sound = 0,
             harvest_tool = "pickaxe", harvest_tier = 1, creative_tab = "minecraft:building_blocks"}
  if t then
    b.hardness_milli, b.resistance_milli = t.hardness or b.hardness_milli, t.resistance or b.resistance_milli
    b.material, b.sound, b.flammability = t.material or b.material, t.sound or b.sound, t.flammability
    b.ignite_odds = t.ignite_odds
    if t.tool == "axe" then b.harvest_tool, b.harvest_tier = "axe", 0 end
    b.harvest_tier = t.tier or b.harvest_tier
    b.random_tick = t.random_tick
  end
  return b
end
-- A block only a stair block is made of (the game's StairBlock takes the DEFAULT state of its base block, which a variant
-- palette block cannot give): same look and numbers as the stone it stands for, no item, never placed by hand.
function M.stair_base(key, texture, t)
  local b = M.block(key, key, {hardness = t.hardness, resistance = t.resistance, tool = t.tool, material = t.material,
                               sound = t.sound, tier = t.tier, texture = texture})
  b.no_item = true
  b.drop = "minecraft:cobblestone"   -- an item-less block may not drop itself (never reached: nobody can place it)
  return b
end
-- A slab (the game's half-slab by placement 3 = LCE_PLACE_HALF: variant 0 bottom, 1 top, 2 double). The key must be in
-- its feature's SLABS list so lib/slabs.lua merges and drops it. `t` is M.block's table (texture, hardness, ...).
function M.slab(key, name, texture, t)
  t = t or {}
  local b = M.block(key, name, {hardness = t.hardness, resistance = t.resistance, tool = t.tool, material = t.material, sound = t.sound,
                                texture = texture, flammability = t.flammability, ignite_odds = t.ignite_odds, tier = t.tier})
  b.random_tick = t.random_tick
  b.placement = 3
  b.variants = {{}, {name = name}, {name = name}}
  b.variant_boxes = {{{0, 0, 0, 16, 8, 16}}, {{0, 8, 0, 16, 16, 16}}, {{0, 0, 0, 16, 16, 16}}}
  return b
end
-- A plant (API 1.13 `cross`: the game's FlowerBlock render shape, no collision, instant break, grass sound). Soil rules and
-- sapling growth are lib/plants.lua. `t`: texture, tab, flammability, ignite_odds, random_tick, no_item, drop.
function M.plant(key, name, texture, t)
  t = t or {}
  local b = M.block(key, name, {hardness = 0, resistance = 0, tool = false, material = 6, sound = 3, texture = texture,
                                tab = t.tab, flammability = t.flammability, ignite_odds = t.ignite_odds, drop = t.drop, light = t.light})
  b.no_collision, b.cross, b.random_tick, b.no_item = true, true, t.random_tick, t.no_item
  b.harvest_tier = 0
  return b
end
-- 3 of a block in a row -> 6 slabs (Java)
function M.slab_recipe(key, from, to)
  return {key = key, result = to, count = 6, width = 3, height = 1, cells = {from, from, from}}
end
-- 6 of a block -> 4 stairs (Java)
function M.stairs_recipe(key, from, to)
  return {key = key, result = to, count = 4, width = 3, height = 3, cells = {from, false, false, from, from, false, from, from, from}}
end
-- 2x2 of one item -> 4 of another (Java's polished/bricks/tiles recipes)
function M.square(key, from, to, count)
  return {key = key, result = to, count = count or 4, width = 2, height = 2, cells = {from, from, from, from}}
end
-- Java loot conditions on the breaking tool (API 1.39 `loot` entries `when` / `alt`; the tool is read where the block breaks, in local worlds and
-- on servers). `item` is the family's item (a state block without an item of its own names its family's).
-- silk_only: Java's `tool/can_silk_touch` pool (sculk sensor, catalyst, shrieker, bee nest ...): nothing without Silk Touch.
function M.silk_only(b, item)
  b.loot, b.no_drop = {{item = item, when = "silk"}}, nil
  return b
end
-- shears_only: `tool/can_shear` alone (nether sprouts, hanging roots, small dripleaf).
function M.shears_only(b, item)
  b.loot, b.no_drop = {{item = item, when = "shears"}}, nil
  return b
end
-- shears_or_silk: any_of(can_shear, can_silk_touch) (bush, dry grass, pale hanging moss): the plant itself with either, else nothing.
function M.shears_or_silk(b, item)
  b.loot, b.no_drop = {{item = item, when = "silk"}, {item = item, when = "shears", alt = true}}, nil
  return b
end
-- Apply the three helpers above to blocks a feature already built: rules = {[block key] = {"silk_only" | "shears_only" | "shears_or_silk", item key}}.
-- A rule that names no block of the feature is an error (a renamed block must not lose its rule silently).
function M.loot_rules(def, rules)
  local seen = {}
  for _, b in ipairs(def.blocks or {}) do
    local r = rules[b.key]
    if r then M[r[1]](b, r[2] or b.key); seen[b.key] = true end
  end
  for k in pairs(rules) do if not seen[k] then error("loot_rules: no block " .. k) end end
end
return M
