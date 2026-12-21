-- Plants (cross-shaped or modelled, no collision): Java's BushBlock rules in script, because the block has no plant class behind
-- it: it survives only on dirt, grass, podzol, coarse dirt, mycelium, farmland, moss, rooted dirt, mud (Java's `dirt` tag), and is
-- removed (dropping itself) when the block under it goes.
--   P.behaviour(ctx, spec)
--     spec.plants   = {[key] = {item = key to drop, soil = "dirt" | "farmland" | "dirt_clay"}}
--     spec.saplings = {[key] = {item, next = block key of the next stage, tree = lib/trees spec | fn(level, x, y, z), chance = n,
--                                soil, double = true (the upper half lives one block above)}}
-- A sapling grows as Java's SaplingBlock: a random tick with light 9 or more above it, 1 in `chance` (7): stage 0 -> stage 1 (the
-- key `next`), the last stage -> the tree. Bone meal (dye data 15) makes it a 45 percent try.
local Trees = require("lib.trees")
local P = {}

P.STOCK_SOIL = {[2] = true, [3] = true, [60] = true, [110] = true}   -- grass, dirt (podzol, coarse), farmland, mycelium
P.MOD_SOIL = {"backport:moss_block", "backport:rooted_dirt", "backport:mud", "backport:muddy_mangrove_roots", "backport:pale_moss_block"}

local soil
function P.soil_ids()
  if not soil then
    soil = {}
    for id in pairs(P.STOCK_SOIL) do soil[id] = true end
    for _, k in ipairs(P.MOD_SOIL) do local id = lce.resolve_block(k); if id and id > 0 then soil[id] = true end end
  end
  return soil
end
-- Extra ground per kind, on top of the dirt tag (stock ids / mod keys). "farmland" is the one kind without the dirt tag.
P.KINDS = {
  dirt_clay = {ids = {82}},                                                       -- azalea, propagule: + clay
  nether = {mod = {"backport:crimson_nylium", "backport:warped_nylium", "backport:soul_soil"}},   -- fungi, roots, sprouts
  dry = {ids = {12, 172, 159}},                                                   -- dry grass: + sand, hardened clay, stained clay
  bamboo = {ids = {12, 13}},
  cactus = {ids = {81}, only = true},                                             -- cactus flower: on a cactus only                                                      -- bamboo: + sand, gravel
}
local kinds = {}
local function kind_set(kind)
  if not kinds[kind] then
    local set = {}
    for _, id in ipairs(P.KINDS[kind].ids or {}) do set[id] = true end
    for _, k in ipairs(P.KINDS[kind].mod or {}) do local id = lce.resolve_block(k); if id and id > 0 then set[id] = true end end
    kinds[kind] = set
  end
  return kinds[kind]
end
function P.on_soil(level, x, y, z, kind)
  local v = lce.get_block(level, x, y - 1, z)
  if not v or v < 0 then return true end   -- not loaded: leave it
  local id = v & 0xfff
  if kind == "farmland" then return id == 60 end
  if kind == "solid" then return id ~= 0 and id ~= 8 and id ~= 9 and id ~= 10 and id ~= 11 and id ~= 31 and id ~= 37 and id ~= 38 end   -- twisting vines: any block
  if kind and P.KINDS[kind] then
    if kind_set(kind)[id] then return true end
    if P.KINDS[kind].only then return false end
  end
  return P.soil_ids()[id] == true
end
-- A hanging plant needs a block above it (any block that is not air, a plant or a liquid: 1.95 has no sturdy-face query).
function P.hangs(level, x, y, z)
  local v = lce.get_block(level, x, y + 1, z)
  if not v or v < 0 then return true end
  local id = v & 0xfff
  return id ~= 0 and id ~= 8 and id ~= 9 and id ~= 10 and id ~= 11 and id ~= 31 and id ~= 37 and id ~= 38
end

local function creative(player)
  local ps = player and lce.player and lce.player.state(player)
  return ps and (ps.gamemode == "creative" or ps.gamemode == 1)
end

-- Is the plant `p` (key `key`) at x, y, z held up? A stacking plant (bamboo) also stands on its own kind.
local function held_up(level, x, y, z, p, key)
  if p.hang then return P.hangs(level, x, y, z) end
  if p.below then   -- also stands on one of these blocks (a big dripleaf on its stem)
    local st = lce.block_state(level, x, y - 1, z)
    if st and p.below[st.key] then return true end
  end
  if p.stack then
    local st = lce.block_state(level, x, y - 1, z)
    if st and st.key == key then return true end
  end
  return P.on_soil(level, x, y, z, p.soil)
end

function P.behaviour(ctx, spec)
  local plants, saplings = spec.plants or {}, spec.saplings or {}
  local function key_at(e)
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    return st and st.key
  end
  local function remove(e, key, item)
    lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
    lce.drop_item(e.level, e.x, e.y, e.z, item or key, 1)
  end
  ctx.on("BlockPlace", function(e)   -- the placement cannot be refused, so a plant put on bad ground goes back to the player
    if not ctx.live() then return end
    local key = key_at(e)
    local p = key and (plants[key] or saplings[key])
    if not p or p.upper or held_up(e.level, e.x, e.y, e.z, p, key) then return end
    lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
    if e.player and not creative(e.player) then lce.give_item(e.player, p.item or key, 1) end
  end)
  ctx.on("BlockNeighbor", function(e)
    if not ctx.live() then return end
    local key = key_at(e)
    local p = key and (plants[key] or saplings[key])
    if not p or p.upper then return end
    if p.hang then   -- the block above changed
      if e.face == 1 and not P.hangs(e.level, e.x, e.y, e.z) then remove(e, key, p.item) end
    elseif e.face == 0 and not held_up(e.level, e.x, e.y, e.z, p, key) then remove(e, key, p.item) end   -- the block under it changed
  end)
  local function advance(level, x, y, z, key, s)
    if s.next then
      lce.set_block(level, x, y, z, s.next, 0)
      if s.next_upper then lce.set_block(level, x, y + 1, z, s.next_upper, 0) end
    elseif type(s.tree) == "function" then
      return s.tree(level, x, y, z) ~= false
    elseif Trees.grow(level, x, y, z, s.tree) == false then
      return false
    end
    return true
  end
  local function soil_known_and_valid(level, x, y, z, s)
    -- `on_soil` is intentionally conservative for placement/neighbor callbacks:
    -- an unreadable chunk must not pop a plant. Growth needs a stricter answer,
    -- so defer its tick until the supporting cell can actually be checked.
    local below = lce.get_block(level, x, y - 1, z)
    return below ~= nil and below >= 0 and P.on_soil(level, x, y, z, s.soil)
  end
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local key = key_at(e)
    local s = key and saplings[key]
    if not s then return end
    if not soil_known_and_valid(e.level, e.x, e.y, e.z, s) then return end
    local light_at = lce.world and lce.world.light_at
    if type(light_at) ~= "function" then return end -- unknown light must never count as Java's minimum 9
    local ok, light = pcall(light_at, e.x, e.y + 1, e.z)
    if not ok or type(light) ~= "table" or type(light.combined) ~= "number" or light.combined < 9 then return end
    if math.random(s.chance or 7) ~= 1 then return end
    advance(e.level, e.x, e.y, e.z, key, s)
  end)
  local dye
  ctx.on("BlockUse", function(e)   -- bone meal
    if not ctx.live() or not e.player then return end
    local key = key_at(e)
    local s = key and saplings[key]
    if not s then return end
    if not soil_known_and_valid(e.level, e.x, e.y, e.z, s) then return end
    dye = dye or lce.resolve_item("minecraft:dye")
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id ~= dye or held.aux ~= 15 then return end
    if not creative(e.player) then lce.consume_held_item(e.player, 1) end
    if math.random() < 0.45 then advance(e.level, e.x, e.y, e.z, key, s) end
    return true
  end)
end

-- An item that plants a block (seeds, pods, berries): ItemUseOn on the top of the ground (or the underside of a ceiling with
-- o.hang) puts `o.place` in the cell beside it when that cell is air and the ground is right (o.soil). Used up outside Creative.
--   P.plant_item(ctx, {item = item key, place = block key, soil = kind, hang = bool})
function P.plant_item(ctx, o)
  local id
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() then return end
    local want = o.hang and 0 or 1
    if e.face ~= want then return end
    id = id or lce.resolve_item(o.item)
    if e.item_id ~= id then return end
    local py = o.hang and e.y - 1 or e.y + 1
    if lce.get_block(e.level, e.x, py, e.z) ~= 0 then return end
    if o.hang then
      if not P.hangs(e.level, e.x, py, e.z) then return end
    elseif not P.on_soil(e.level, e.x, py, e.z, o.soil) then return end
    lce.set_block(e.level, e.x, py, e.z, o.place, 0)
    local ps = e.player and lce.player.state(e.player)
    if ps and not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
    return true
  end)
end

return P
