-- Java slabs on 1.95 (shared by every Backport slab; the blocks use placement 3 = LCE_PLACE_HALF: data 0 bottom,
-- 1 top, 2 double). SlabBlock.canBeReplaced: clicking the top of a bottom slab or the underside of a top slab with the
-- same slab makes it a double slab (the item is used up outside Creative); a double slab drops two slabs.
local S = {}
local FACE_DOWN, FACE_UP = 0, 1
function S.merged(data, face)   -- the data the clicked slab becomes, or nil
  if data == 0 and face == FACE_UP then return 2 end
  if data == 1 and face == FACE_DOWN then return 2 end
  return nil
end
local function creative(player)
  local ps = lce.player and lce.player.state(player)
  return ps and (ps.gamemode == "creative" or ps.gamemode == 1)
end
function S.behaviour(ctx, keys)
  local is_slab, item_of = {}, {}
  for _, k in ipairs(keys) do is_slab[k] = true end
  local function item_id(key)
    if item_of[key] == nil then item_of[key] = lce.resolve_item(key) or false end
    return item_of[key]
  end
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or not is_slab[st.key] then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or held.item_id ~= item_id(st.key) then return end
    local to = S.merged(st.variant, e.face)
    if not to then return end
    lce.set_block(e.level, e.x, e.y, e.z, st.key, to)
    if not creative(e.player) then lce.consume_held_item(e.player, 1) end
    return true
  end)
  local by_id
  ctx.on("BlockBroken", function(e)   -- the block drops one slab (variant 0); a double slab drops a second
    if not ctx.live() or e.aux ~= 2 then return end
    if not by_id then
      by_id = {}
      for _, k in ipairs(keys) do local id = lce.resolve_block(k); if id and id > 0 then by_id[id] = k end end
    end
    local key = by_id[e.block_id]
    if not key or (e.player and creative(e.player)) then return end
    lce.drop_item(e.level, e.x, e.y, e.z, key, 1)
  end)
end
return S
