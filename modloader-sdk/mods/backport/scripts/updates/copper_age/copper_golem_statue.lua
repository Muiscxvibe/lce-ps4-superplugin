-- Java 1.21.9 copper golem statue: eight blocks (four oxidation stages, plain and waxed; Java names, hardness 3, blast resistance 6) drawn from Java's own
-- CopperGolemModel in its four poses (standing, sitting, running, star: lib/golem_statue_models.lua, made by tools/gen_golem_statue_models.py from the
-- geometry dump tools/data/golem_layers_26_3.txt) and shaped like Java's column (10 wide, 14 tall).
-- Data value = facing (bits 0-1: the way the statue looks, 0 north, 1 east, 2 south, 3 west) + pose * 4. A statue looks at the player who sets it down; a click
-- with an empty hand turns it to the next pose (Java CopperGolemStatueBlock.updatePose); honeycomb waxes, an axe scrapes (lib/copper.lua); the contents of
-- the block are only its data, so oxidising keeps facing and pose. The golem's own turning into a statue and back is copper_golem.lua.
-- The face pictures are the golem skin's own face rectangles (64 x 64 skin, packed into seven 16 x 16 terrain tiles per stage: tools/gen_golem_statue_models.py),
-- each cube drawn with its entity uvs; rotated cubes are exact except a second tilt under 5 degrees. Not Java: the statue has no block entity (no custom name or
-- golem NBT kept), no waterlogging.
local C = require("lib.copper")
local D = require("lib.blockdef")
local A = require("lib.art")
local BD = require("lib.block_data")
local Levels = require("lib.levels")
local MODELS = require("lib.golem_statue_models")
local TILES = require("lib.golem_statue_tiles")
local function tile_key(stage, t) return ("backport:%scopper_golem_statue_t%d"):format(C.STAGES[stage + 1], t) end
local BASE = "copper_golem_statue"
local POSES = {"standing", "sitting", "running", "star"}   -- Java's CopperGolemStatueBlock.Pose order = the data bits 2-3
local def = {
  id = "copper_golem_statue", update = "copper_age", java = "1.21.9", title = "Copper golem statue", default = true,
  needs = {"copper", "honeycomb"}, textures = {}, blocks = {}, models = {}, recipes = {},
}
local KIND = C.kinds({BASE})
local NAME_FIELD = "copper_golem_statue_name"
local ITEM_NAME = "BackportStatueName"
local ITEM_POSE = "BackportStatuePose"
local POSE_TAG = {standing = 0, sitting = 1, running = 2, star = 3}
def.POSES = POSES
local function tile(stage)   -- face pictures in the layout of the golem texture, 1/4 scale: head, body, limbs in copper shades
  return A.paint(C.grid(function(x, y)
    if x == 15 or y == 15 then return "d" end
    if y < 3 and x >= 2 and x <= 6 then return "l" end          -- the head's top and bottom
    if y >= 3 and y < 4 and x >= 3 and x <= 4 then return "d" end -- the face slit
    if (x + y) % 6 == 0 then return "h" end
    if (x * 3 + y) % 5 == 0 then return "l" end
    return "m"
  end), C.shade(stage))
end
for stage = 0, 3 do
  def.textures[#def.textures + 1] = D.tex("backport:" .. C.STAGES[stage + 1] .. BASE, tile(stage))   -- the item / particle picture
  local names = {}
  for t = 0, MODELS.tiles - 1 do   -- the skin tiles of the models (the 64 x 64 skin's face rectangles packed into 16 x 16 tiles)
    def.textures[#def.textures + 1] = {key = tile_key(stage, t), atlas = "terrain", rgba = TILES[stage][t]}
    names[#names + 1] = '"t' .. t .. '":"' .. tile_key(stage, t) .. '"'
  end
  local texmap = table.concat(names, ",")
  for _, waxed in ipairs({false, true}) do
    local key = C.key(BASE, stage, waxed)
    local b = D.block(key, C.name("Copper Golem Statue", stage, waxed), {hardness = 3000, resistance = 6000, tier = 2, material = 2, sound = 4,
      texture = C.texture(BASE, stage), tab = "minecraft:decorations"})
    b.variants, b.variant_boxes = {}, {}
    b.drop_base = true -- facing and statue pose are block state, not distinct Creative items
    for v = 1, 16 do
      b.variants[v] = v == 1 and {} or {name = C.name("Copper Golem Statue", stage, waxed)}
      b.variant_boxes[v] = {{3, 0, 3, 13, 14, 13}}
      local pose, facing = (v - 1) >> 2, (v - 1) & 3
      def.models[#def.models + 1] = {block = key, layer = "cutout", variant = v - 1, y = facing * 90,
        json = '{"textures":{' .. texmap .. '},' .. MODELS[POSES[pose + 1]]:sub(2)}
    end
    if not waxed and stage < 3 then b.random_tick = true end
    def.blocks[#def.blocks + 1] = b
  end
  def.recipes[#def.recipes + 1] = {key = C.key(BASE, stage, true), result = C.key(BASE, stage, true), count = 1, shapeless = true,
    cells = {C.key(BASE, stage, false), "backport:honeycomb"}}
end
def.KIND = KIND

-- Facing of a statue set down by a player looking along `yaw` (Entity yRot: 0 south, 90 west, 180 north, 270 east): the statue looks back at the
-- player (Java getHorizontalDirection().getOpposite()). Data facing: 0 north, 1 east, 2 south, 3 west.
function def.facing_for(yaw) return math.floor((yaw or 0) / 90 + 0.5) % 4 end
function def.next_pose(data) return (data & 3) | ((((data >> 2) & 3) + 1) & 3) << 2 end
function def.with_facing(data, f) return (data & 12) | (f & 3) end

local function quote_snbt(s)
  return '"' .. tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r") .. '"'
end

local function statue_name(level, x, y, z)
  if not lce.store then return nil end
  return BD.get(Levels.touch(level), x, y, z, NAME_FIELD)
end
local function set_statue_name(level, x, y, z, name)
  if not lce.store then return name == nil end
  return BD.set(Levels.touch(level), x, y, z, NAME_FIELD, name)
end

local function read_item_value(player, slot, path)
  if not lce.nbt or not lce.nbt.value then return nil end
  local ok, value = pcall(lce.nbt.value, {player = player, slot = slot}, path)
  return ok and value or nil
end

function def.behaviour(ctx)
  -- Statues implement their own WeatheringCopperGolemStatueBlock.useItemOn.
  -- Do not install C.behaviour here: its generic copper axe handler would
  -- scrape aged statues before this block-specific interaction can PASS.
  local W = require("lib.weathering")
  W.register(function(st)
    if not ctx.live() then return nil end
    local kind = st and KIND[st.key]
    if kind and not kind.waxed then return kind.stage end
  end)
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if kind and not kind.waxed and W.changes(e.level, e.x, e.y, e.z, kind.stage) then
      lce.set_block(e.level, e.x, e.y, e.z, C.key(BASE, kind.stage + 1, false), st.data)
    end
  end)
  local ids
  local function item_ids()
    if not ids then
      ids = {honeycomb = lce.resolve_item("backport:honeycomb"), axe = {}}
      for _, k in ipairs(C.AXES) do local n = lce.resolve_item(k); if n and n > 0 then ids.axe[n] = true end end
    end
    return ids
  end
  -- WeatheringCopperGolemStatueBlock.useItemOn: an axe on a fresh unwaxed statue turns it back into a golem; an axe or honeycomb that lib/copper.lua did not use
  -- passes; anything else (an empty hand too) turns the statue to the next pose.
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = st and KIND[st.key]
    if not kind then return end
    local ps = e.player and lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    local id = held and held.item_id or 0
    local i = item_ids()
    if id ~= 0 and i.axe[id] then
      if kind.stage == 0 and not kind.waxed then
        local ok, G = pcall(require, "updates.copper_age.copper_golem")
        if not ok then return false end
        -- Remove the statue first. If that write is refused, no replacement
        -- entity is created beside a still-present statue. Restore the exact
        -- block state if spawning fails.
        local removed, status = pcall(lce.set_block, e.level, e.x, e.y, e.z, "minecraft:air", 0)
        if not removed or (status ~= 0 and status ~= true) then return false end
        local dim = Levels.touch(e.level)
        local name = statue_name(e.level, e.x, e.y, e.z)
        local spawned, handle = G.spawn_at(e.level, 0, e.x, e.y, e.z, false)
        if spawned then
          if type(name) == "string" and handle then
            local name_saved = false
            if lce.nbt and lce.nbt.merge then
              local status = lce.nbt.merge({entity = handle}, "{CustomName:" .. quote_snbt(name) .. "}")
              name_saved = status == 0
            end
            if not name_saved then
              local ok, status = false, nil
              if lce.entity and lce.entity.despawn then ok, status = pcall(lce.entity.despawn, handle) end
              if ok and (status == 0 or status == true) then
                pcall(lce.set_block, e.level, e.x, e.y, e.z, st.key, st.data or 0)
                return false
              end
            end
          end
          set_statue_name(e.level, e.x, e.y, e.z, nil)
          if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.damage_held_item(e.player, 1) end
          return true
        end
        pcall(lce.set_block, e.level, e.x, e.y, e.z, st.key, st.data or 0)
      end
      return false
    end
    if id ~= 0 and id == i.honeycomb then return false end
    lce.set_block(e.level, e.x, e.y, e.z, st.key, def.next_pose(st.data or 0))
    return true
  end)
  ctx.on("BlockPlace", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not (st and KIND[st.key]) then return end
    local ps = lce.player.state(e.player)
    if not ps then return end
    local pose = tonumber(read_item_value(e.player, ps.selected_slot, "tag/" .. ITEM_POSE))
    if not pose then pose = POSE_TAG[read_item_value(e.player, ps.selected_slot, "tag/BlockStateTag/pose")] end
    if pose and (pose < 0 or pose > 3) then pose = nil end
    local data = def.with_facing(st.data or 0, def.facing_for(ps.yaw))
    if pose then data = (data & 3) | (pose << 2) end
    if data ~= (st.data or 0) then lce.set_block(e.level, e.x, e.y, e.z, st.key, data) end
    local name = read_item_value(e.player, ps.selected_slot, "tag/display/Name")
    if type(name) ~= "string" then name = read_item_value(e.player, ps.selected_slot, "tag/" .. ITEM_NAME) end
    if type(name) == "string" then set_statue_name(e.level, e.x, e.y, e.z, name)
    else set_statue_name(e.level, e.x, e.y, e.z, nil) end
  end)

  -- A block item is created by the native drop path before BlockBroken runs.
  -- Carry the block entity's custom name and pose on that dropped stack using
  -- item NBT, then read them back in BlockPlace above. Clone-pick has no SDK
  -- event, so that Java path remains unsupported.
  local statue_items
  local pending_drops, flush_pending = {}, false
  local function flush_statue_drops()
    flush_pending = false
    local batch = pending_drops
    pending_drops = {}
    local candidates, seen = {}, {}
    for _, drop in ipairs(batch) do
      for _, it in ipairs(lce.world.nearby(drop.x + 0.5, drop.y + 0.5, drop.z + 0.5, 2, 64) or {}) do
        if it.living == false and not it.player and not seen[it.entity] then
          local item = lce.nbt.value({entity = it.entity}, "Item/id")
          if item then
            seen[it.entity] = true
            candidates[#candidates + 1] = {entity = it.entity, item = item, x = it.x, y = it.y, z = it.z}
          end
        end
      end
    end
    local edges = {}
    for di, drop in ipairs(batch) do
      for ci, item in ipairs(candidates) do
        if item.item == drop.item then
          local dx, dy, dz = item.x - (drop.x + 0.5), item.y - (drop.y + 0.5), item.z - (drop.z + 0.5)
          local distance = dx * dx + dy * dy + dz * dz
          if distance <= 4 then edges[#edges + 1] = {drop = di, candidate = ci, distance = distance} end
        end
      end
    end
    table.sort(edges, function(a, b)
      if a.distance ~= b.distance then return a.distance < b.distance end
      if a.drop ~= b.drop then return a.drop < b.drop end
      return a.candidate < b.candidate
    end)
    local assigned_drops, assigned_items = {}, {}
    for _, edge in ipairs(edges) do
      if not assigned_drops[edge.drop] and not assigned_items[edge.candidate] then
        assigned_drops[edge.drop], assigned_items[edge.candidate] = true, true
        local drop, item = batch[edge.drop], candidates[edge.candidate]
        local fields = {ITEM_POSE .. ":" .. drop.pose .. "b", "BlockStateTag:{pose:" .. quote_snbt(POSES[drop.pose + 1]) .. "}"}
        if type(drop.name) == "string" then
          fields[#fields + 1] = ITEM_NAME .. ":" .. quote_snbt(drop.name)
          fields[#fields + 1] = "display:{Name:" .. quote_snbt(drop.name) .. "}"
        end
        pcall(lce.nbt.merge, {entity = item.entity}, "{Item:{tag:{" .. table.concat(fields, ",") .. "}}}")
      end
    end
  end
  ctx.on("BlockBroken", function(e)
    if not ctx.live() or not e.level or not e.block_id or not lce.schedule or not lce.world or not lce.world.nearby or not lce.nbt then return end
    if not statue_items then
      statue_items = {}
      for key in pairs(KIND) do
        local id = lce.resolve_block(key)
        local item = lce.resolve_item(key)
        if id and id > 0 and item and item > 0 then statue_items[id] = {key = key, item = item} end
      end
    end
    local meta = statue_items[e.block_id]
    if not meta then return end
    local pose = ((e.aux or 0) >> 2) & 3
    local name = statue_name(e.level, e.x, e.y, e.z)
    set_statue_name(e.level, e.x, e.y, e.z, nil)
    pending_drops[#pending_drops + 1] = {level = e.level, x = e.x, y = e.y, z = e.z, item = meta.item, pose = pose, name = name}
    if not flush_pending then
      flush_pending = true
      lce.schedule(1, flush_statue_drops)
    end
  end)
end

return def
