-- One wood type of Java Edition as Backport blocks (shared by crimson / warped, cherry, mangrove, bamboo, pale oak).
--   W.add(def, w)   appends the textures, blocks, recipes (and, for a wood that burns, fuels) of one wood to a feature def
--                   and returns {planks, stairs, slab, ..., slabs = {slab keys}, strip = {log -> stripped}}.
-- The set: log / stem (or block of bamboo), stripped, wood / hyphae, stripped wood, planks, stairs, slab, fence, fence
-- gate, trapdoor, button, pressure plate. Java numbers: pillars 2 / 2 (axe), planks, stairs, slab, fence, gate 2 / 3
-- (axe), trapdoor 3 / 3, button and plate 0.5 / 0.5. A wood that burns (everything but crimson and warped) gets Java's
-- FireBlock odds as `flammability` (the burn chance: planks, stairs, slabs, fences, gates 20; logs and wood 5; leaves 60)
-- and Java's furnace fuel times (logs, planks, stairs, fences, gates, trapdoors, plates 300; slabs 150; buttons 100).
-- Doors, signs, hanging signs, boats and shelves are not here (doors need blocks agent B's door shape; the rest need
-- entities / block entities); see TODO(door) below.
--
-- w fields: id, name, log ("stem" | "log" | "block"), wood ("hyphae" | "wood" | nil: no wood block), burns,
--   names = {log, stripped, wood, stripped_wood} (default "<Name> <Log>"...), planks_per_log (4; bamboo 2),
--   art = {log, log_top, stripped, stripped_top, planks, trapdoor} (own art; default from art.blocks and the colours
--   stem / inner / planks), seed = {log, stripped}.
local art = require("art.blocks")
local D = require("lib.blockdef")

local W = {}

local function title(s) return s:sub(1, 1):upper() .. s:sub(2) end

-- Java FireBlock bootstrap burn chances and FuelValues, by part.
W.BURN = {log = 5, planks = 20, leaves = 60}
W.IGNITE = {log = 5, planks = 5, leaves = 30}   -- FireBlock igniteOdds (the first of Java's two numbers)
W.FUEL = {log = 300, planks = 300, stairs = 300, slab = 150, fence = 300, gate = 300, trapdoor = 300, button = 100, plate = 300}

local function fuel(def, key, ticks) def.fuels[#def.fuels + 1] = {item = key, burn_ticks = ticks} end

function W.add(def, w)
  def.textures, def.blocks, def.recipes, def.fuels = def.textures or {}, def.blocks or {}, def.recipes or {}, def.fuels or {}
  local p = "backport:" .. w.id
  local logk = w.log or "stem"
  local stem, stripped = p .. "_" .. logk, "backport:stripped_" .. w.id .. "_" .. logk
  local hyphae = w.wood and (p .. "_" .. w.wood)
  local stripped_h = w.wood and ("backport:stripped_" .. w.id .. "_" .. w.wood)
  local planks = p .. "_planks"
  local names = w.names or {}
  local n_log = names.log or (w.name .. " " .. title(logk))
  local n_stripped = names.stripped or ("Stripped " .. w.name .. " " .. title(logk))
  local n_wood = names.wood or (w.wood and (w.name .. " " .. title(w.wood)))
  local n_stripped_wood = names.stripped_wood or (w.wood and ("Stripped " .. w.name .. " " .. title(w.wood)))
  local seed = w.seed or {0x5e00 + #w.id, 0x5e10 + #w.id}
  local A = w.art or {}
  for _, t in ipairs({
      D.tex(stem, A.log or art.plain(seed[1], w.stem)), D.tex(stem .. "_top", A.log_top or art.chiseled(w.inner)),
      D.tex(stripped, A.stripped or art.plain(seed[2], w.inner)), D.tex(stripped .. "_top", A.stripped_top or art.chiseled(w.inner)),
      D.tex(planks, A.planks or art.bricks(w.planks)), D.tex(p .. "_trapdoor", A.trapdoor or art.tiles(w.planks))}) do
    def.textures[#def.textures + 1] = t
  end

  local burn = w.burns
  local function flam(n) return burn and n or nil end
  local function pillar(key, name, side, top)
    local b = {key = key, name = name, texture = {up = top, down = top, side = side}, hardness_milli = 2000, resistance_milli = 2000,
               material = 1, sound = 1, harvest_tool = "axe", placement = 2, creative_tab = "minecraft:building_blocks",
               flammability = flam(W.BURN.log), ignite_odds = flam(W.IGNITE.log)}
    if burn then fuel(def, key, W.FUEL.log) end
    return b
  end
  local P = {id = w.id, planks = planks, stem = stem, stripped = stripped, hyphae = hyphae, stripped_wood = stripped_h,
             strip = {}, slabs = {}}
  local blocks = {pillar(stem, n_log, stem, stem .. "_top"), pillar(stripped, n_stripped, stripped, stripped .. "_top")}
  if w.wood then
    blocks[3] = pillar(hyphae, n_wood, stem, stem)
    blocks[4] = pillar(stripped_h, n_stripped_wood, stripped, stripped)
  end
  local WOOD = {hardness = 2000, resistance = 3000, tool = "axe", material = 1, sound = 1}
  local function wood(t) for k, v in pairs(WOOD) do if t[k] == nil then t[k] = v end end return t end
  local function add(b, ticks) blocks[#blocks + 1] = b; if burn and ticks then fuel(def, b.key, ticks) end end
  add(D.block(planks, w.name .. " Planks", wood({flammability = flam(W.BURN.planks), ignite_odds = flam(W.IGNITE.planks)})), W.FUEL.planks)
  P.stairs, P.slab = p .. "_stairs", p .. "_slab"
  add(D.stairs(P.stairs, w.name .. " Stairs", planks, nil, wood({flammability = flam(W.BURN.planks), ignite_odds = flam(W.IGNITE.planks)})), W.FUEL.stairs)
  add(D.slab(P.slab, w.name .. " Slab", planks, wood({flammability = flam(W.BURN.planks), ignite_odds = flam(W.IGNITE.planks)})), W.FUEL.slab)
  P.slabs[1] = P.slab
  local fence = D.block(p .. "_fence", w.name .. " Fence", wood({texture = planks, tab = "minecraft:decorations", flammability = flam(W.BURN.planks), ignite_odds = flam(W.IGNITE.planks)}))
  fence.shape = "fence"
  add(fence, W.FUEL.fence)
  local gate = D.block(p .. "_fence_gate", w.name .. " Fence Gate", wood({texture = planks, tab = "minecraft:redstone", flammability = flam(W.BURN.planks), ignite_odds = flam(W.IGNITE.planks)}))
  gate.shape = "fence_gate"
  add(gate, W.FUEL.gate)
  local trap = D.block(p .. "_trapdoor", w.name .. " Trapdoor", wood({hardness = 3000, tab = "minecraft:redstone"}))
  trap.shape = "trapdoor"
  add(trap, W.FUEL.trapdoor)
  local button = D.block(p .. "_button", w.name .. " Button", wood({hardness = 500, resistance = 500, texture = planks, tab = "minecraft:redstone"}))
  button.shape = "button"
  add(button, W.FUEL.button)
  local plate = D.block(p .. "_pressure_plate", w.name .. " Pressure Plate", wood({hardness = 500, resistance = 500, texture = planks, tab = "minecraft:redstone"}))
  plate.shape = "pressure_plate"
  add(plate, W.FUEL.plate)
  -- The door (w.door): the game's DoorBlock / DoorItem through lib/doors.lua, 3 / 3, axe, 6 planks -> 3 doors, fuel 200.
  -- Signs, hanging signs and shelves need a block entity and are not here.
  if w.door then
    local dk = p .. "_door"
    require("lib.doors").add(def, {key = dk, name = w.name .. " Door", rgb = w.planks, wood = true, hardness = 3000, resistance = 3000, planks = planks})
    if burn then fuel(def, dk, 200) end
    P.door = dk
  end
  for _, b in ipairs(blocks) do def.blocks[#def.blocks + 1] = b end

  blocks[1].strip_to = stripped                       -- the game's AxeItem.useOn strips them (axis kept)
  P.strip[stem] = stripped
  if w.wood then blocks[3].strip_to = stripped_h; P.strip[hyphae] = stripped_h end

  local S = "minecraft:stick"
  local per = w.planks_per_log or 4
  local recipes = {
    {key = planks .. "_from_" .. logk, result = planks, count = per, shapeless = true, cells = {stem}},
    {key = planks .. "_from_stripped_" .. logk, result = planks, count = per, shapeless = true, cells = {stripped}},
  }
  if w.wood then
    recipes[#recipes + 1] = {key = planks .. "_from_" .. w.wood, result = planks, count = per, shapeless = true, cells = {hyphae}}
    recipes[#recipes + 1] = {key = planks .. "_from_stripped_" .. w.wood, result = planks, count = per, shapeless = true, cells = {stripped_h}}
    recipes[#recipes + 1] = D.square(hyphae, stem, hyphae, 3)
    recipes[#recipes + 1] = D.square(stripped_h, stripped, stripped_h, 3)
  end
  for _, r in ipairs({
      D.stairs_recipe(P.stairs, planks, P.stairs),
      D.slab_recipe(P.slab, planks, P.slab),
      {key = p .. "_fence", result = p .. "_fence", count = 3, width = 3, height = 2, cells = {planks, S, planks, planks, S, planks}},
      {key = p .. "_fence_gate", result = p .. "_fence_gate", count = 1, width = 3, height = 2, cells = {S, planks, S, S, planks, S}},
      {key = p .. "_trapdoor", result = p .. "_trapdoor", count = 2, width = 3, height = 2,
       cells = {planks, planks, planks, planks, planks, planks}},
      {key = p .. "_button", result = p .. "_button", count = 1, shapeless = true, cells = {planks}},
      {key = p .. "_pressure_plate", result = p .. "_pressure_plate", count = 1, width = 2, height = 1, cells = {planks, planks}},
    }) do recipes[#recipes + 1] = r end
  for _, r in ipairs(recipes) do def.recipes[#def.recipes + 1] = r end
  return P
end

-- Leaves (Java 1.20 cherry, 1.19 mangrove, 1.21.4 pale oak, 26.3 poplar, azalea): 0.2 / 0.2, hoe, FireBlock 30 / 60,
-- see-through. Loot as the jar's tables, all in the game's own drop path: Silk Touch or shears give the leaves, else the sapling by Fortune
-- level (5, 6.25, 8.33, 10 percent); sticks 1-2 (2, 2.22, 2.5, 3.33, 10 percent) with neither. Leaves a
-- player places never decay (Java: persistent); Backport generates no non-persistent leaves.
-- `sapling` is the item key (nil: sticks only, like mangrove leaves). `def.LEAVES` lists the leaf keys for loot.behaviour.
W.SAPLING_CHANCE = {50000, 62500, 83333, 100000}
W.STICK_CHANCE = {20000, 22222, 25000, 33333, 100000}
function W.leaves(def, key, name, rgb, seed, burns, sapling)
  def.textures[#def.textures + 1] = D.tex(key, require("art.wood").leaves(seed, rgb))
  -- Java leaves loot (API 1.39 conditions): pool 1 = alternatives [Silk Touch or shears -> the leaves, else the sapling by Fortune], pool 2 = sticks
  -- when neither Silk Touch nor shears. A natural twin gives the persistent leaves (`key`), the item a player can hold.
  local loot = {{item = key, when = "silk"}, {item = key, when = "shears", alt = true}}
  if sapling then loot[#loot + 1] = {item = sapling, min = 1, max = 1, alt = true, chance_ppm = W.SAPLING_CHANCE} end
  loot[#loot + 1] = {item = "minecraft:stick", min = 1, max = 2, when = {"no_silk", "no_shears"}, chance_ppm = W.STICK_CHANCE}
  local b = D.block(key, name, {hardness = 200, resistance = 200, tool = "hoe", material = 3, sound = 3, transparent = true,
                                flammability = burns and W.BURN.leaves or nil, ignite_odds = burns and W.IGNITE.leaves or nil,
                                tab = "minecraft:decorations", loot = loot})
  def.blocks[#def.blocks + 1] = b
  -- The twin a tree grows with (Java's persistent = false): no item of its own, random-ticks, and decays when no log is within 6 leaves
  -- (lib/leafdecay.lua). A player's leaves (the item) are persistent and never decay.
  local nat = key .. "_natural"
  local nb = D.block(nat, name, {hardness = 200, resistance = 200, tool = "hoe", material = 3, sound = 3, transparent = true,
                                 flammability = burns and W.BURN.leaves or nil, ignite_odds = burns and W.IGNITE.leaves or nil,
                                 tab = "minecraft:decorations", loot = loot, texture = key, drop = key})
  nb.no_item, nb.random_tick = true, true
  def.blocks[#def.blocks + 1] = nb
  def.LEAVES = def.LEAVES or {}
  def.LEAVES[key] = true
  def.LEAVES[nat] = key
  def.NATURAL = def.NATURAL or {}
  def.NATURAL[nat] = {persistent = key, loot = loot}
  return b
end

return W
