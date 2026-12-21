-- Java 1.19 PotionItem.useOn: a water bottle used on the side or top of dirt, coarse dirt or rooted dirt (BlockTags.CONVERTABLE_TO_MUD; grass and podzol
-- are not in it) turns the block into mud, splashes, and leaves a glass bottle (createFilledResult: in Creative nothing is used up). Needs the mud block and
-- the stock-item ItemUseOn route (API 1.32, E12): the stock potion item fires ItemUseOn like a mod item.
local def = {id = "hand_mud", update = "wild", java = "1.19", title = "Water bottle mud", default = true, needs = {"mud"}}
local MUD = "backport:mud"

-- e = the ItemUseOn event, env = {potion id, bottle id, state, set_block, held(player) -> {item_id, aux}, creative(player), consume, give, play}
function def.use(e, env)
  if e.item_id ~= env.potion or e.face == 0 or e.face == -1 then return false end   -- face 0 = down: Java refuses clickedFace DOWN
  local held = env.held(e.player)
  if not held or held.item_id ~= env.potion or held.aux ~= 0 then return false end   -- water bottle = the potion item, aux 0
  local st = env.state(e.level, e.x, e.y, e.z)
  local ok = st and ((st.key == "minecraft:dirt" and (st.data == 0 or st.data == 1)) or st.key == "backport:rooted_dirt")
  if not ok then return false end
  env.set_block(e.level, e.x, e.y, e.z, MUD, 0)
  env.play(e.level, e.x, e.y, e.z, "minecraft:random.splash")
  if not env.creative(e.player) then
    env.consume(e.player, 1)
    env.give(e.player, "minecraft:glass_bottle", 1)
  end
  return true
end

function def.behaviour(ctx)
  local env
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() or not e.player then return end
    env = env or {potion = lce.resolve_item("minecraft:potion"), state = lce.block_state, set_block = lce.set_block, consume = lce.consume_held_item,
      give = lce.give_item, play = lce.play_sound,
      held = function(p) local ps = lce.player.state(p); return ps and lce.player.get_slot(p, ps.selected_slot) end,
      creative = function(p) local ps = lce.player.state(p); return ps and (ps.gamemode == "creative" or ps.gamemode == 1) end}
    return def.use(e, env)
  end)
end

return def
