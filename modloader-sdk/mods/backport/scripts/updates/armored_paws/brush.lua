-- Java 1.20 / 1.20.5: the brush. Feather over copper ingot over stick, 64 durability. Used on an armadillo (not a baby) it brushes off a scute
-- (Armadillo.brushOffScute: the ARMADILLO_BRUSH table is one armadillo_scute), costs 16 durability (hurtAndBreak 16) and plays the brush sound.
-- Suspicious sand and gravel are handled by trails_tales/archaeology.lua. Missing: brush animation and sounds, the Java scute sound.
local art = require("art.items")
local KEY, SCUTE, ARMADILLO = "backport:brush", "backport:armadillo_scute", "backport:armadillo"
local F, I, S = "minecraft:feather", "backport:copper_ingot", "minecraft:stick"
local def = {
  id = "brush", update = "armored_paws", java = "1.20", title = "Brush", default = true,
  needs = {"copper", "armadillo"},
  textures = {{key = KEY, atlas = "items", art = art.brush}},
  -- 1.95 has no durable generic item, so the brush is a shovel with the hand's mining speed (kind 5, wood tier, speed 1.0): it digs nothing faster than a hand
  items = {{key = KEY, name = "Brush", texture = KEY, kind = 5, flat = true, tier = 1, max_stack = 1, max_damage = 64, mining_speed_milli = 1000, enchantability = 1, creative_tab = "minecraft:tools"}},
  recipes = {{key = "backport:brush_recipe", result = KEY, count = 1, width = 1, height = 3, cells = {F, I, S}}},
}
function def.behaviour(ctx)
  local brush
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.attacker then return end
    brush = brush or lce.resolve_item(KEY)
    if brush <= 0 or e.attacker_item_id ~= brush then return end
    local is_armadillo = false
    for _, n in ipairs(lce.world.nearby(e.x + 0.5, e.y + 0.5, e.z + 0.5, 3, 16) or {}) do
      if n.entity == e.entity then is_armadillo = n.key == ARMADILLO end
    end
    if not is_armadillo then return end
    local age = lce.entity and lce.entity.get_age and lce.entity.get_age(e.entity)
    if not age or age < 0 then return end   -- BrushOffScute: babies yield nothing and do not damage the brush
    lce.drop_item(e.level, e.x, e.y + 1, e.z, SCUTE, 1)
    lce.damage_held_item(e.attacker, 16)
    pcall(lce.play_sound, e.level, e.x, e.y, e.z, "minecraft:random.pop")
    return true
  end)
end
return def
