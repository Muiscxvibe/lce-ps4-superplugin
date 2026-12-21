-- Java 1.21.6: the happy ghast (and its harnesses). Java's model (26.3 HappyGhastModel.createBodyLayer: a 16 cube body and nine tentacles of
-- 4..8 blocks, tools/java_model_geo.py) and Java's tentacle sway (GhastModel.animateTentacles: xRot = 0.2 sin(ageInTicks * 0.3 + i) + 0.4), an own drawn
-- stand-in skin (private builds use Java's happy_ghast.png) and Java's harness model as an overlay layer per colour.
-- "java:happy_ghast" (modules/entities195/happyghast195.inc) is the parrot class (a flying Animal) as a 4 x 4 hovering mob with four seats while it wears a
-- harness, flown by its first rider's look and forward input, drifting about when empty. Attributes: 20 health, flying speed 0.05, movement speed 0.05.
-- The harness (any of 16 colours: the item is `backport:<colour>_harness`) is put on an adult with a right click and cut off with shears (back as an
-- item); the harness colour is the entity's model variant (1..16, 0 none). A right click with an empty hand on a harnessed ghast climbs on.
-- Not exact: the harness overlay is own art (Java's texture in private builds), no goggles, no leashing of other mobs, no home area, no snowball tempt /
-- breeding, no healing, own-drawn sounds are Java's only in private builds, no natural spawn (Java: only from dried ghasts).
local art = require("art.items")
local KEY = "backport:happy_ghast"
local COLORS = {"white", "orange", "magenta", "light_blue", "yellow", "lime", "pink", "gray", "light_gray", "cyan", "purple", "blue", "brown", "green", "red", "black"}
local RGB = {0xf0f0f0, 0xf08c28, 0xc850be, 0x5aaae6, 0xf0d232, 0x82c828, 0xf096be, 0x5a5a60, 0xa0a0a6, 0x1e96a0, 0x823cbe, 0x3246be, 0x785032, 0x507828, 0xbe3232, 0x1e1e22}
local def = {
  id = "happy_ghast", update = "chase_the_skies", java = "1.21.6", title = "Happy ghast", default = true,
  textures = {}, items = {}, recipes = {},
  entities = {
    {key = KEY, name = "Happy Ghast", no_name_tag = true, base_mob = "minecraft:parrot", behaviour = "java:happy_ghast", model = "happy_ghast",
     category = 0, spawn_egg = true, max_health_milli = 20000,
     sound_ambient = "backport:happy_ghast_ambient#entity.ghast.ambient", sound_hurt = "backport:happy_ghast_hurt#entity.ghast.hurt",
     sound_death = "backport:happy_ghast_death#entity.ghast.death"},
  },
}
for i, c in ipairs(COLORS) do
  local key = "backport:" .. c .. "_harness"
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = art.harness(RGB[i])}
  def.items[#def.items + 1] = {key = key, name = "Harness", texture = key, max_stack = 1, creative_tab = "minecraft:tools"}
  if i == 1 then   -- Java: glass, any coloured wool and leather make the harness of the wool's colour; 1.95 recipes cannot read a data value, so the white one only
    def.recipes[#def.recipes + 1] = {key = key .. "_recipe", result = key, count = 1, width = 3, height = 2,   -- Java white_harness.json: 3 leather over glass, wool, glass (6 items; oracle)
      cells = {"minecraft:leather", "minecraft:leather", "minecraft:leather", "minecraft:glass", "minecraft:wool", "minecraft:glass"}}
  end
end
function def.behaviour(ctx)
  local ids, shears
  local function init()
    if ids then return end
    ids = {}
    for i, c in ipairs(COLORS) do local id = lce.resolve_item("backport:" .. c .. "_harness"); if id and id > 0 then ids[id] = i end end
    shears = lce.resolve_item("minecraft:shears")
  end
  local function is_ghast(e)
    for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 6, 16) or {}) do
      if n.entity == e.entity then return n.key == KEY end
    end
    return false
  end
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.attacker then return end
    init()
    if not is_ghast(e) then return end
    local variant = lce.entity.get_variant(e.entity) or 0
    local colour = ids[e.attacker_item_id]
    if colour and variant == 0 and (lce.entity.get_age(e.entity) or 0) >= 0 then   -- put the harness on an adult
      lce.entity.set_variant(e.entity, colour)
      lce.consume_held_item(e.attacker, 1)
      return true
    elseif e.attacker_item_id == shears and variant > 0 then                       -- shears take it off again
      local passengers = lce.entity.passengers(e.entity)
      if passengers and #passengers > 0 then return end
      lce.entity.set_variant(e.entity, 0)
      lce.give_item(e.attacker, "backport:" .. COLORS[variant] .. "_harness", 1)
      return true
    elseif variant > 0 and (e.attacker_item_id or 0) == 0 then                     -- an empty hand climbs on
      lce.entity.mount(e.attacker, e.entity)
      return true
    end
  end)
end
return def
