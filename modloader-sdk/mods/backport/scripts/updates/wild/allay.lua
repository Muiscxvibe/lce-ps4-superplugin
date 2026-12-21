-- Java 1.19: allay. Java's model (26.3 AllayModel.createBodyLayer) with its flying animation compiled from AllayModel.setupAnim (tools/gen_pose_clips.py:
-- wings flap, body leans with the speed, arms hang up while it holds an item) and, in private builds, Java's allay.png; own drawn art otherwise.
-- "java:allay" (modules/entities195/allay195.inc) is the parrot class (a flying Animal) as a 0.35 x 0.6 hovering mob drifting about (20 health, flying speed 0.1);
-- this script gives the orders: a right click with an item on an allay with an empty hand makes it take one (it holds it in its hand) and like that player; it
-- then follows the liked player (Java: FOLLOW_OWNER at 1.15, closer than 6 blocks stops), and an empty-handed right click on a holding allay takes the item back.
-- Item collecting (Java AllayAi): a holding allay flies (speed 1.75) to the nearest dropped item of the same item and aux within 32 blocks (16 vertically; found with
-- lce.world.nearby + lce.world.item_info, world_access 1.12), picks the whole stack up (item_take) into its inventory - kept as the count of its hand (1 + collected,
-- up to 64), so it is saved with the world - and, when nothing wanted is left, flies (2.25) to the liked player and throws the collected items (60 ticks pickup cooldown).
-- Duplication: an allay dancing next to a playing jukebox (within 3.46 blocks, found by looking at the blocks) takes an amethyst shard and makes a second allay (6000
-- ticks cooldown for both). Note blocks (AllayAi.hearNoteblock): a stock note block playing within 16 blocks (world_access 1.14 note_plays, fed by the plugin's
-- NoteBlock triggerEvent wrapper and the server's NoteBlockTile) makes an allay that likes a player go to the block and dance; it then drops its items there
-- (600 tick LIKED_NOTEBLOCK cooldown). The liked player (by name) and the pickup / duplication cooldowns (remaining ticks) are saved in the entity's Tags
-- (lib/etags.lua). Dancing is Java's dance head sway (model state 2). Not exact: no spin animation, a dance does not need the disc's
-- start to have been heard within 16 blocks, the thrown items drop at the liked player's block (the 1.95 drop service has no velocity), stack size cap 64 for the inventory, no spawn in pillager outpost cages or
-- woodland mansions (no such structure content), only the stock items listed in def.key_of (COMMON) can be taken back, the hover bob of the root is not played, the arm /
-- wing flap ignores the walk position, own-drawn sounds are Java's only in private builds.
local MS = require("lib.model_state")
local ET = require("lib.etags")
local NP = require("lib.noteplays")
local KEY = "backport:allay"
local def = {
  id = "allay", update = "wild", java = "1.19", title = "Allay", default = true,
  entities = {
    {key = KEY, name = "Allay", no_name_tag = true, base_mob = "minecraft:parrot", behaviour = "java:allay", model = "allay",
     category = 0, spawn_egg = true, max_health_milli = 20000,
     sound_ambient = "backport:allay_ambient#entity.parrot.ambient", sound_hurt = "backport:allay_hurt#entity.parrot.hurt",
     sound_death = "backport:allay_death#entity.parrot.death"},
  },
}
def.FOLLOW_STOP, def.FOLLOW_START, def.SPEED = 6, 8, 1.15
def.ITEM_SPEED, def.GIVE_SPEED, def.GIVE_RANGE, def.ITEM_RANGE, def.ITEM_RANGE_Y = 1.75, 2.25, 3.0, 32, 16   -- AllayAi: GoToWantedItem 1.75 / 32, GoAndGiveItemsToTarget 2.25
def.PICKUP_COOLDOWN, def.DUP_COOLDOWN, def.DANCE_RANGE, def.MAX_STACK = 60, 6000, 3.46, 64
def.NOTE_COOLDOWN = 600   -- AllayAi.LIKED_NOTEBLOCK_COOLDOWN_TICKS
def.JUKEBOX_ID, def.AMETHYST = 84, "backport:amethyst_shard"
-- item id -> key for the take-back (the interact event only carries the id): the stock items a player is likely to hand over, and every Backport item
local COMMON = {"minecraft:diamond", "minecraft:emerald", "minecraft:iron_ingot", "minecraft:gold_ingot", "minecraft:coal", "minecraft:redstone", "minecraft:dye",
  "minecraft:apple", "minecraft:bread", "minecraft:carrot", "minecraft:potato", "minecraft:wheat", "minecraft:wheat_seeds", "minecraft:stick", "minecraft:string",
  "minecraft:feather", "minecraft:bone", "minecraft:arrow", "minecraft:slime_ball", "minecraft:snowball", "minecraft:clay_ball", "minecraft:flint",
  "minecraft:gunpowder", "minecraft:glowstone_dust", "minecraft:blaze_rod", "minecraft:ender_pearl", "minecraft:quartz", "minecraft:paper", "minecraft:book",
  "minecraft:leather", "minecraft:brick", "minecraft:sugar", "minecraft:egg", "minecraft:fish", "minecraft:porkchop", "minecraft:beef", "minecraft:chicken",
  "minecraft:rotten_flesh", "minecraft:spider_eye", "minecraft:gold_nugget", "minecraft:iron_sword", "minecraft:iron_pickaxe", "minecraft:iron_axe",
  "minecraft:diamond_sword", "minecraft:diamond_pickaxe", "minecraft:cobblestone", "minecraft:dirt", "minecraft:log", "minecraft:planks", "minecraft:stone",
  "minecraft:sand", "minecraft:gravel", "minecraft:glass", "minecraft:wool", "minecraft:torch", "minecraft:iron_block", "minecraft:gold_block",
  "minecraft:diamond_block", "minecraft:emerald_block", "minecraft:redstone_block", "minecraft:bucket", "minecraft:water_bucket", "minecraft:name_tag",
  "minecraft:saddle", "minecraft:nether_wart", "minecraft:blaze_powder", "minecraft:magma_cream", "minecraft:ghast_tear", "minecraft:prismarine_shard",
  "backport:amethyst_shard", "backport:copper_ingot", "backport:raw_copper", "backport:raw_iron", "backport:raw_gold", "backport:honeycomb",
  "backport:glow_ink_sac", "backport:armadillo_scute", "backport:netherite_ingot", "backport:netherite_scrap", "backport:breeze_rod"}
local by_id
function def.key_of(id)
  if not by_id then
    by_id = {}
    for _, k in ipairs(COMMON) do local i = lce.resolve_item(k); if i and i > 0 and not by_id[i] then by_id[i] = k end end
  end
  return by_id[id]
end
function def.behaviour(ctx)
  MS.setup(ctx)
  local liked = {}   -- allay -> player name (the one it was given the item by)
  local held = {}    -- allay -> true while its hand has an item
  local cool = {}    -- allay -> game time its item pickup cooldown ends
  local dup_cool = {} -- allay -> game time its duplication cooldown ends
  local dancing = {} -- allay -> game time of the last sight of a playing jukebox next to it
  local loaded = {}  -- allay -> its saved state was read
  local noted = {}   -- allay -> {x, y, z, until}: the liked note block and when its 600 tick cooldown ends
  local dance_on = {} -- allay -> true while model state 2 is shown
  local function now() local w = lce.world and lce.world.state and lce.world.state(); return w and w.game_time or 0 end
  local function set_liked(h, p)
    liked[h] = p
    local ps = p and lce.player.state and lce.player.state(p)
    ET.set(h, "bp_liked", ps and ps.name or nil)
  end
  local function set_cool(h, which, tbl, until_t)
    tbl[h] = until_t
    local left = until_t - now()
    ET.set(h, which, left > 0 and math.floor(left) or nil)
  end
  local function expire(h, field, timers, t)
    if timers[h] and timers[h] <= t then
      timers[h] = nil
      ET.set(h, field, nil)
    end
  end
  local function load_state(h)   -- read back what a previous session saved (once per entity)
    if loaded[h] then return end
    loaded[h] = true
    local name = ET.get(h, "bp_liked")
    if name and lce.player.list then
      for _, p in ipairs(lce.player.list() or {}) do
        local ps = lce.player.state(p)
        if ps and ps.name == name then liked[h] = p; break end
      end
    end
    local pc, dc = tonumber(ET.get(h, "bp_pcool") or ""), tonumber(ET.get(h, "bp_dcool") or "")
    if pc then cool[h] = now() + pc end
    if dc then dup_cool[h] = now() + dc end
  end
  local function dance_check(e)   -- Allay.tick: dancing while a playing jukebox is within 3.46 blocks
    local r = def.DANCE_RANGE
    local bx, by, bz = math.floor(e.x), math.floor(e.y), math.floor(e.z)
    for dx = -4, 4 do for dy = -4, 4 do for dz = -4, 4 do
      local cx, cy, cz = bx + dx + 0.5, by + dy + 0.5, bz + dz + 0.5
      if (cx - e.x) ^ 2 + (cy - e.y) ^ 2 + (cz - e.z) ^ 2 < r * r and by + dy >= 0 and by + dy <= 255 then
        local st = lce.world.get_block(bx + dx, by + dy, bz + dz)
        if st and st % 4096 == def.JUKEBOX_ID and st // 4096 ~= 0 then return true end
      end
    end end end
    return false
  end
  local function is_allay(e)
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 3, 16) or {}) do
        if n.entity == e.entity then return n.key == KEY end
      end
    end
    return false
  end
  local function survival(player)
    local ps = player and lce.player.state(player)
    return not (ps and (ps.gamemode == "creative" or ps.gamemode == 1))
  end
  local function forget(e)
    local h = e.entity
    if not h then return end
    noted[h], dance_on[h], loaded[h], liked[h], held[h], cool[h], dup_cool[h], dancing[h] = nil,nil,nil,nil,nil,nil,nil,nil
  end
  ctx.on("EntityDeath", forget)
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function()
    noted, dance_on, loaded, liked, held, cool, dup_cool, dancing = {},{},{},{},{},{},{},{}
  end)
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.attacker or not is_allay(e) then return end
    load_state(e.entity)
    local cur = lce.entity.get_held_item(e.entity)
    local has = cur and cur.item and cur.item > 0 and (cur.count or 1) > 0
    local mine = e.attacker_item_id or 0
    if mine > 0 and mine == lce.resolve_item(def.AMETHYST) and dancing[e.entity] and now() - dancing[e.entity] < 40 and (dup_cool[e.entity] or 0) <= now() then
      -- Allay.mobInteract: a dancing allay with no duplication cooldown takes an amethyst shard and splits in two
      if not lce.spawn_entity or not e.level then return true end
      local status, child = lce.spawn_entity(e.level, KEY, math.floor(e.x), math.floor(e.y), math.floor(e.z))
      if status ~= 0 then return true end
      local until_t = now() + def.DUP_COOLDOWN
      set_cool(e.entity, "bp_dcool", dup_cool, until_t)
      if child and child ~= e.entity then
        loaded[child] = true  -- its deadline starts now, even if its first tick is delayed
        set_cool(child, "bp_dcool", dup_cool, until_t)
        if lce.nbt and lce.nbt.merge then lce.nbt.merge(child, "{PersistenceRequired:1b}") end
      end
      if survival(e.attacker) then lce.consume_held_item(e.attacker, 1) end
      return true
    end
    if not has and mine > 0 then   -- Allay.mobInteract: an empty-handed allay takes one of the item
      if lce.entity.set_held_item(e.entity, mine, 0, 1) ~= 0 then return end
      if survival(e.attacker) then lce.consume_held_item(e.attacker, 1) end
      held[e.entity] = true
      MS.factor(e.entity, 0, 1.0)   -- the arms hold the item up (query.factor0 = holdingAnimationProgress)
      set_liked(e.entity, e.attacker)
      MS.set(e.entity, 0)
      return true
    elseif has and mine == 0 then  -- an empty hand takes the item back and the allay stops liking the player
      local key = def.key_of(cur.item)
      if not key then return end   -- an item with no known key stays in its hand
      lce.give_item(e.attacker, key, 1, cur.aux or 0)
      if (cur.count or 1) > 1 and lce.container and lce.container.drop then   -- the collected items fall out
        lce.container.drop(math.floor(e.x), math.floor(e.y), math.floor(e.z), cur.item, cur.aux or 0, cur.count - 1)
      end
      lce.entity.set_held_item(e.entity, 0, 0, 0)
      held[e.entity] = nil; set_liked(e.entity, nil)
      MS.factor(e.entity, 0, 0.0)
      MS.set(e.entity, 0)
      return true
    end
  end)
  local function same_aux(a, b) return (a or 0) == (b or 0) end
  local function wanted_item(e, cur)   -- the nearest dropped item of the held kind that still fits (NearestItemSensor 32 / 16)
    if not (lce.world and lce.world.nearby and lce.world.item_info) then return nil end
    local room = def.MAX_STACK - (cur.count or 1)
    if room <= 0 then return nil end
    for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, def.ITEM_RANGE, 64) or {}) do
      if not n.living and not n.player and math.abs(n.y - e.y) <= def.ITEM_RANGE_Y then
        local id, aux, count = lce.world.item_info(n.entity)
        if id == cur.item and same_aux(aux, cur.aux) and count and count <= room then return n, count end
      end
    end
    return nil
  end
  local function likes(e)   -- the liked player (saved by name); an item-holding allay with none saved takes the nearest player
    load_state(e.entity)
    local p = liked[e.entity]
    if p then return p end
    local best, bd = nil, 64
    for _, h in ipairs(lce.player.list and lce.player.list() or {}) do
      local ps = lce.player.state(h)
      if ps and ps.x then
        local d = (ps.x - e.x) ^ 2 + (ps.y - e.y) ^ 2 + (ps.z - e.z) ^ 2
        if d < bd then best, bd = h, d end
      end
    end
    if best then set_liked(e.entity, best) end
    return best
  end
  ctx.on("EntityTick", function(e)   -- collect, deliver, follow the liked player while holding an item; dance next to a jukebox (every 10 ticks)
    if not ctx.live() or not e.entity then return end
    -- The live EntityTick event has no tick field. Use the level clock so each
    -- mod mob doesn't trigger a jukebox scan every tick.
    local tick = e.tick or now()
    if tick % 10 ~= 0 or not is_allay(e) then return end
    local cur = lce.entity.get_held_item(e.entity)
    local has = cur and cur.item and cur.item > 0 and (cur.count or 1) > 0
    if tick % 20 == 0 and lce.world and lce.world.get_block then
      if dance_check(e) then dancing[e.entity] = now() end
    end
    local want_dance = dancing[e.entity] and now() - dancing[e.entity] < 40
    if want_dance ~= (dance_on[e.entity] or false) then   -- Java's dance sway (model state 2)
      dance_on[e.entity] = want_dance or nil
      MS.set(e.entity, want_dance and 2 or 0)
    end
    load_state(e.entity)
    local t = now()
    expire(e.entity, "bp_dcool", dup_cool, t)
    expire(e.entity, "bp_pcool", cool, t)
    if tick % 100 == 0 and dup_cool[e.entity] then
      ET.set(e.entity, "bp_dcool", dup_cool[e.entity] - t)
    end
    if liked[e.entity] then   -- AllayAi.hearNoteblock: a note heard within 16 blocks is liked while the 600 tick cooldown is over
      local t0 = now()
      local nb = noted[e.entity]
      if not nb or nb.till <= t0 then
        for _, n in ipairs(NP.recent(t0)) do
          if (n.x + 0.5 - e.x) ^ 2 + (n.y + 0.5 - e.y) ^ 2 + (n.z + 0.5 - e.z) ^ 2 <= 256 then
            noted[e.entity] = {x = n.x, y = n.y, z = n.z, till = t0 + def.NOTE_COOLDOWN}
            break
          end
        end
      end
    end
    if not has then held[e.entity] = nil; return end
    if not held[e.entity] then held[e.entity] = true; MS.factor(e.entity, 0, 1.0) end
    if (cool[e.entity] or 0) <= t then
      local it = wanted_item(e, cur)
      if it then   -- GoToWantedItem at 1.75; the stack is taken from within the box inflated by (1, 0.5, 1)
        if math.abs(it.x - e.x) <= 1.2 and math.abs(it.z - e.z) <= 1.2 and math.abs(it.y - e.y) <= 1.0 then
          local id, aux, count = lce.world.item_take(it.entity)
          if id and count then lce.entity.set_held_item(e.entity, cur.item, cur.aux or 0, (cur.count or 1) + count) end
        else
          MS.set(e.entity, 1)
          lce.entity.move_to(e.entity, it.x, it.y, it.z, def.ITEM_SPEED)
        end
        return
      end
    end
    local p = likes(e)
    local info = p and lce.player.state and lce.player.state(p)
    if not info or not info.x then return end
    local nb = noted[e.entity]
    if nb and nb.till > t then info = {x = nb.x + 0.5, y = nb.y, z = nb.z + 0.5} end   -- the items go to the liked note block
    local d = math.sqrt((info.x - e.x) ^ 2 + (info.y - e.y) ^ 2 + (info.z - e.z) ^ 2)
    if (cur.count or 1) > 1 then   -- GoAndGiveItemsToTarget: fly to the player at 2.25 and throw the collected items
      if d <= def.GIVE_RANGE then
        if lce.container and lce.container.drop then
          lce.container.drop(math.floor(info.x), math.floor(info.y), math.floor(info.z), cur.item, cur.aux or 0, cur.count - 1)   -- Java throws them to the player
          lce.entity.set_held_item(e.entity, cur.item, cur.aux or 0, 1)
          set_cool(e.entity, "bp_pcool", cool, t + def.PICKUP_COOLDOWN)
        end
      else
        MS.set(e.entity, 1)
        lce.entity.move_to(e.entity, info.x, info.y + 1.0, info.z, def.GIVE_SPEED)
      end
      return
    end
    if d > def.FOLLOW_START then
      MS.set(e.entity, 1)
      lce.entity.move_to(e.entity, info.x, info.y + 1.0, info.z, def.SPEED)
    elseif d < def.FOLLOW_STOP then
      MS.set(e.entity, 0)
    end
  end)
end
return def
