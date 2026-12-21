-- Java 1.15: bee nest (0.3) and beehive (0.6), axe, wood. Both face the player when placed (front = north as authored).
-- Beehive = 3 planks, 3 honeycomb, 3 planks.
-- Honey level 0..5 (BeehiveBlock.HONEY_LEVEL) is one block per level of each family: a bee that comes home with nectar
-- raises it by 1 (by 2 one time in 100) when it leaves (BeehiveBlockEntity.releaseOccupant), and level 5 shows the honey
-- front. At level 5, shears give 3 honeycomb (dropped, as Java's dropHoneycomb) and a glass bottle gives a honey bottle;
-- both set the level back to 0 (BeehiveBlock.useItemOn / resetHoneyLevel). Bees live in them (entities195 java:bee).
-- Harvesting a hive that has bees in it angers every bee within 8/6/8 blocks at the player (angerNearbyBees) and the
-- bees inside come out at once (EMERGENCY release): 1.95 has no campfire, so no hive is ever smoked.
-- Silk Touch keeps the bees and the honey level in the item (below; the glue is untested on a console). Not yet: nests on trees.
local art = require("art.blocks")
local D = require("lib.blockdef")
local NEST, HIVE = "backport:bee_nest", "backport:beehive"
local function level_key(family, level) return level == 0 and family or (family .. "_honey_" .. level) end

local function hive(family, name, hard, top, bottom, level)
  local front = level == 5 and (family .. "_front_honey") or (family .. "_front")
  local b = D.block(level_key(family, level), name, {hardness = hard, resistance = hard, tool = "axe", material = 1, sound = 1,
    texture = {up = top, down = bottom, north = front, south = family .. "_side", east = family .. "_side", west = family .. "_side"}})
  b.placement = 1                 -- faces the player (the front is where bees come out)
  b.hive = true
  b.flammability = 20             -- FireBlock: bee nest 30 / 20, beehive 5 / 20
  b.ignite_odds = family == NEST and 30 or 5
  b.hive_level = level
  b.comparator = true             -- BeehiveBlock.hasAnalogOutputSignal
  b.comparator_output = level     -- getAnalogOutputSignal: the honey level 0..5
  if level > 0 then
    b.hive_family = family
    b.no_item = true              -- Java has one item per family; the levels are block states
    b.drop = family
  end
  if family == NEST then D.silk_only(b, NEST) end   -- Java bee_nest loot: only with Silk Touch (the bees stay out of the item)
  return b
end

local blocks = {}
for level = 0, 5 do
  blocks[#blocks + 1] = hive(NEST, "Bee Nest", 300, "backport:bee_nest_top", "backport:bee_nest_bottom", level)
  blocks[#blocks + 1] = hive(HIVE, "Beehive", 600, "backport:beehive_end", "backport:beehive_end", level)
end

local P, H = "minecraft:planks", "backport:honeycomb"
local def = {
  id = "beehive", update = "buzzy_bees", java = "1.15", title = "Bee nest, beehive", default = true,
  needs = {"honeycomb", "honey"},
  textures = {
    D.tex("backport:bee_nest_front", art.tiles(0xc9922e)), D.tex("backport:bee_nest_front_honey", art.tiles(0xe9b23e)),
    D.tex("backport:bee_nest_side", art.plain(0xbe01, 0xd4a03c)),
    D.tex("backport:bee_nest_top", art.chiseled(0xd8a640)), D.tex("backport:bee_nest_bottom", art.plain(0xbe02, 0xb5832c)),
    D.tex("backport:beehive_front", art.bricks(0xb4874c)), D.tex("backport:beehive_front_honey", art.bricks(0xd9a44a)),
    D.tex("backport:beehive_side", art.plain(0xbe03, 0xa77d47)),
    D.tex("backport:beehive_end", art.chiseled(0xb98c50)),
  },
  blocks = blocks,
  recipes = {{key = HIVE, result = HIVE, count = 1, width = 3, height = 3, cells = {P, P, P, H, H, H, P, P, P}}},
}

-- "backport:beehive_honey_5" -> "backport:beehive", 5 (nil for other blocks)
function def.level_of(key)
  if key == NEST or key == HIVE then return key, 0 end
  for _, family in ipairs({NEST, HIVE}) do
    local l = key:match("^" .. family:gsub("%p", "%%%0") .. "_honey_(%d)$")
    if l then return family, tonumber(l) end
  end
  return nil
end
def.level_key = level_key

-- A bee inside a hive sits at the hive's centre, 0.2 up (entities195 bee195.inc enter_hive).
local function is_occupant(b, x, y, z)
  return math.abs(b.x - (x + 0.5)) < 0.01 and math.abs(b.y - (y + 0.2)) < 0.01 and math.abs(b.z - (z + 0.5)) < 0.01
end
-- BeehiveBlock.angerNearbyBees: bees in the hive's box grown by 8, 6, 8 with no target go for the player.
function def.anger_nearby_bees(level, x, y, z, player)
  if not (lce.world and lce.world.nearby and lce.entity and lce.entity.set_target) or not player then return 0 end
  local list = lce.world.nearby(x + 0.5, y + 0.5, z + 0.5, 13, 64) or {}
  local bees, occupied = {}, false
  for _, it in ipairs(list) do
    if it.key == "backport:bee" and math.abs(it.x - (x + 0.5)) <= 8.5 and math.abs(it.y - (y + 0.5)) <= 6.5 and
       math.abs(it.z - (z + 0.5)) <= 8.5 then
      bees[#bees + 1] = it
      if is_occupant(it, x, y, z) then occupied = true end
    end
  end
  if not occupied then return 0 end   -- hiveContainsBees
  local n = 0
  for _, b in ipairs(bees) do
    if not (lce.entity.get_target and lce.entity.get_target(b.entity)) then
      lce.entity.set_target(b.entity, player); n = n + 1
    end
  end
  return n
end
def.is_occupant = is_occupant

-- ---- a hive broken with Silk Touch keeps its bees and honey level in the item (Java copy_components bees + copy_state honey_level) ----
-- The bees live as entities in the hive (is_occupant), so the item carries their number: the tag {BackportHive:{Bees:n, Honey:level}}. Breaking removes
-- the bees inside, the dropped item entity gets the tag a tick later, and placing such an item puts the bees back and sets the level. Java keeps them
-- for a nest and a hive alike. Pure parts (def.carry_tag, def.read_tag) are host-tested; the world calls are the same as the rest of this file.
function def.carry_tag(bees, honey) return ("{BackportHive:{Bees:%ds,Honey:%db}}"):format(bees, honey) end
function def.item_tag_merge(bees, honey) return ("{Item:{tag:{BackportHive:{Bees:%ds,Honey:%db}}}}"):format(bees, honey) end
function def.read_tag(bees, honey)   -- numbers read back from the stack (nil when the item carries nothing)
  if type(bees) ~= "number" or bees < 1 then return nil end
  return math.min(math.floor(bees), 3), math.max(0, math.min(5, math.floor(tonumber(honey) or 0)))   -- BeehiveBlockEntity.MAX_OCCUPANTS = 3
end

function def.behaviour(ctx)
  local keys
  local function hive_key(block)
    if not keys then
      keys = {}
      for _, fam in ipairs({NEST, HIVE}) do for l = 0, 5 do keys[level_key(fam, l)] = true end end
    end
    return type(block) == "string" and keys[block] and block or nil
  end
  ctx.on("BlockBroken", function(e)
    if not ctx.live() or not e.player then return end
    local key = hive_key(e.block)
    if not key then return end
    local held = require("lib.loot").held(e.player)
    if held.silk == 0 or held.creative then return end
    local family, level = def.level_of(key)
    local bees = {}
    if lce.world and lce.world.nearby then
      for _, it in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 2, 16) or {}) do
        if it.key == "backport:bee" and is_occupant(it, e.x, e.y, e.z) and #bees < 3 then bees[#bees + 1] = it end
      end
    end
    if #bees == 0 and level == 0 then return end
    for _, b in ipairs(bees) do lce.entity.despawn(b.entity) end
    local nbees, honey = #bees, level
    lce.schedule(1, function()   -- the item entity of the drop exists by now
      for _, it in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 2, 16) or {}) do
        if it.living == false and not it.player and it.key ~= "backport:bee" then
          local id = lce.nbt and lce.nbt.value(it.entity, "Item/id")
          if id == nil or id == family or id == lce.resolve_item(family) then
            lce.nbt.merge(it.entity, def.item_tag_merge(nbees, honey))
            return
          end
        end
      end
    end)
  end)
  ctx.on("BlockPlace", function(e)
    if not ctx.live() or not e.player or not hive_key(e.block) then return end
    local ps = lce.player.state(e.player)
    if not ps or not lce.nbt then return end
    local target = {player = e.player, slot = ps.selected_slot}
    local bees, honey = def.read_tag(lce.nbt.value(target, "tag/BackportHive/Bees"), lce.nbt.value(target, "tag/BackportHive/Honey"))
    if not bees then return end
    local family = def.level_of(e.block)
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    lce.set_block(e.level, e.x, e.y, e.z, level_key(family, honey), st and st.data or 0)
    for _ = 1, bees do lce.spawn_entity(e.level, "backport:bee", e.x + 0.5, e.y + 0.2, e.z + 0.5) end
    lce.nbt.remove(target, "tag/BackportHive")
  end)
  local ids
  local function item_ids()
    if not ids then
      ids = {shears = lce.resolve_item("minecraft:shears"), bottle = lce.resolve_item("minecraft:glass_bottle")}
    end
    return ids
  end
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st then return end
    local family, level = def.level_of(st.key)
    if not family or level < 5 then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held then return end
    local i = item_ids()
    if held.item_id == i.shears then
      lce.drop_item(e.level, e.x, e.y + 1, e.z, H, 3)            -- dropHoneycomb: 3 honeycomb
      lce.damage_held_item(e.player, 1)
    elseif held.item_id == i.bottle then
      lce.consume_held_item(e.player, 1)
      lce.give_item(e.player, "backport:honey_bottle", 1)
    else
      return
    end
    def.anger_nearby_bees(e.level, e.x, e.y, e.z, e.player)   -- no campfire smoke in 1.95
    lce.set_block(e.level, e.x, e.y, e.z, family, st.data)   -- resetHoneyLevel: level 0, same facing
    return true
  end)
end

return def
