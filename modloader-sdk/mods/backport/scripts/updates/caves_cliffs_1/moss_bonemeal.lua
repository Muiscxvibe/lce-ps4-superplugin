-- Java 1.17 moss bone meal (MossBlock.performBonemeal): on a moss block with air above, bone meal runs the `moss_patch_bonemeal` feature at the cell
-- above (vegetation_patch: xz radius uniform 1..2 + 1 per axis, corners skipped, edge columns with 75 percent, floor surface found within 5 cells,
-- ground = moss_block replacing #moss_replaceable, depth 1; then each surface cell grows `moss_vegetation` with 60 percent: flowering azalea 4,
-- azalea 7, moss carpet 25, short grass 50, tall grass 10). Bone meal is used up outside Creative.
-- Differences (PARITY.md): isFaceSturdy is a list of full solid blocks, the level random is math.random, no bone meal particles.
local def = {id = "moss_bonemeal", update = "caves_cliffs_1", java = "1.17", title = "Moss: bone meal", default = true, needs = {"moss"}}
local MOSS = "backport:moss_block"
local REPLACEABLE = {   -- #minecraft:moss_replaceable: base_stone_overworld, cave_vines, dirt, mud, moss_blocks, grass_blocks
  ["minecraft:stone"] = true, ["minecraft:dirt"] = true, ["minecraft:grass"] = true, ["minecraft:mycelium"] = true, ["minecraft:cave_vines"] = true,
  ["backport:deepslate"] = true, ["backport:tuff"] = true, ["backport:rooted_dirt"] = true, ["backport:mud"] = true, ["backport:moss_block"] = true,
  ["backport:calcite"] = false, ["backport:podzol"] = true,
}
-- Blocks that are not a sturdy top (air, liquids, plants, leaves, slabs, torches ...): everything else counts as a full solid block.
local NOT_STURDY = {[0] = true, [6] = true, [8] = true, [9] = true, [10] = true, [11] = true, [18] = true, [27] = true, [28] = true, [30] = true, [31] = true,
  [32] = true, [37] = true, [38] = true, [39] = true, [40] = true, [50] = true, [51] = true, [55] = true, [59] = true, [63] = true, [64] = true, [65] = true,
  [66] = true, [68] = true, [69] = true, [70] = true, [71] = true, [72] = true, [75] = true, [76] = true, [77] = true, [78] = true, [83] = true, [106] = true,
  [111] = true, [115] = true, [141] = true, [142] = true, [161] = true, [175] = true}
local VEG = {{"backport:flowering_azalea", 4}, {"backport:azalea", 7}, {"backport:moss_carpet", 25}, {"short_grass", 50}, {"tall_grass", 10}}

local function id_at(level, x, y, z)
  local v = lce.get_block(level, x, y, z)
  return v and v >= 0 and (v & 0xfff) or nil
end
local function is_air(level, x, y, z) return id_at(level, x, y, z) == 0 end
local function sturdy(level, x, y, z)
  local id = id_at(level, x, y, z)
  return id ~= nil and not NOT_STURDY[id]
end
local function replaceable(level, x, y, z)
  local st = lce.block_state(level, x, y, z)
  return st and REPLACEABLE[st.key] == true or false
end
local function range(r) return math.random(1, r) end   -- uniform 1..2: r = 2

-- Java VegetationPatchFeature.placeGroundPatch for a floor patch with depth 1: the set of ground cells that got moss.
local function ground_patch(level, ox, oy, oz)
  local xr, zr = math.random(1, 2) + 1, math.random(1, 2) + 1
  local surface = {}
  for dx = -xr, xr do
    local x_edge = dx == -xr or dx == xr
    for dz = -zr, zr do
      local z_edge = dz == -zr or dz == zr
      local edge, corner = x_edge or z_edge, x_edge and z_edge
      if not corner and not (edge and math.random() > 0.75) then
        local x, y, z = ox + dx, oy, oz + dz
        local i = 0
        while is_air(level, x, y, z) and i < 5 do y = y - 1; i = i + 1 end
        i = 0
        while not is_air(level, x, y, z) and i < 5 do y = y + 1; i = i + 1 end
        if is_air(level, x, y, z) and sturdy(level, x, y - 1, z) then
          local st = lce.block_state(level, x, y - 1, z)
          if st and st.key == MOSS or replaceable(level, x, y - 1, z) then   -- placeGround: a moss block stays, a replaceable block becomes moss
            if not (st and st.key == MOSS) then lce.set_block(level, x, y - 1, z, MOSS, 0) end
            surface[#surface + 1] = {x, y - 1, z}
          end
        end
      end
    end
  end
  return surface
end

-- moss_vegetation: simple_block of a weighted choice, placed on the air cell above the ground when it can stay there (all of these stand on moss).
local function vegetation(level, x, y, z)
  local pick, n = nil, math.random(0, 95)
  for _, e in ipairs(VEG) do
    if n < e[2] then pick = e[1]; break end
    n = n - e[2]
  end
  if pick == "short_grass" then lce.set_block(level, x, y, z, "minecraft:tallgrass", 1)
  elseif pick == "tall_grass" then
    if is_air(level, x, y + 1, z) then lce.set_block(level, x, y, z, "minecraft:double_plant", 2); lce.set_block(level, x, y + 1, z, "minecraft:double_plant", 8) end
  else lce.set_block(level, x, y, z, pick, 0) end
end

function def.bonemeal(level, x, y, z)   -- the moss block at x,y,z; returns true when bone meal was used
  if not is_air(level, x, y + 1, z) then return false end
  local surface = ground_patch(level, x, y + 1, z)
  for _, p in ipairs(surface) do
    if math.random() < 0.6 then vegetation(level, p[1], p[2] + 1, p[3]) end
  end
  return true
end

function def.behaviour(ctx)
  local dye
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or st.key ~= MOSS then return end
    dye = dye or lce.resolve_item("minecraft:dye")
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id ~= dye or held.aux ~= 15 then return end
    if not def.bonemeal(e.level, e.x, e.y, e.z) then return end
    if not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
    return true
  end)
end

return def
