-- Java 1.17: copper ages on random ticks (fresh -> exposed -> weathered -> oxidized) and an axe scrapes one stage
-- off. Java's ChangeOverTimeBlock rule (lib/weathering.lua): 0.0569 per random tick, then a younger copper block within
-- Manhattan 4 stops it and otherwise the odds are f*f (x0.75 when fresh), f = (older+1)/(older+same+1) over the ageing
-- blocks around it. Behaviour only: turning the feature off stops ageing at once.
-- Waxing: copper_waxing.lua. Not done: scrape particles. Lightning takes the oxidation back (lib/weathering.lua).
local shared = require("shared.blocks")
local W = require("lib.weathering")
local AXES = {"minecraft:wooden_axe", "minecraft:stone_axe", "minecraft:iron_axe", "minecraft:golden_axe",
              "minecraft:diamond_axe", "backport:netherite_axe", "backport:copper_axe"}

local def = {
  id = "copper_oxidation", update = "caves_cliffs_1", java = "1.17", title = "Copper oxidation", default = true,
  needs = {"copper"},
}

-- Pure decision for a block with no ageing neighbours (tests): one draw stands for both of Java's rolls.
function def.next_stage(data, roll)
  if W.isolated(data % 4, roll) then return data + 1 end
  return nil
end

function def.scraped(data)
  if data % 4 == 0 then return nil end
  return data - 1
end

function def.behaviour(ctx)
  local axe_ids
  local function is_axe(id)
    if not axe_ids then
      axe_ids = {}
      for _, k in ipairs(AXES) do local n = lce.resolve_item(k); if n and n > 0 then axe_ids[n] = true end end
    end
    return axe_ids[id] == true
  end
  -- LightningBolt.clearCopperOnLightningStrike (lib/weathering.lua): a struck copper block goes back to fresh and the strike
  -- scrapes the copper around it
  W.provider({
    live = ctx.live,
    match = function(st) return shared.palette_cell(st) == "backport:copper" end,
    weathering = function() return true end, waxed = function() return false end,
    previous = function(st) local _, d = shared.palette_cell(st); local p = def.scraped(d); if p then return "backport:copper", p end end,
    first = function(st) local _, d = shared.palette_cell(st); return "backport:copper", d - d % 4 end,
  })
  ctx.on("LightningStrike", W.on_strike(lce))
  ctx.on("BlockTick", function(e)
    if not ctx.live() then return end
    local key, data = shared.palette_cell(lce.block_state(e.level, e.x, e.y, e.z))
    if key ~= "backport:copper" then return end
    if W.changes(e.level, e.x, e.y, e.z, data % 4) then
      lce.set_block(e.level, e.x, e.y, e.z, "backport:copper", data + 1)
    end
  end)
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local key, data = shared.palette_cell(lce.block_state(e.level, e.x, e.y, e.z))
    if key ~= "backport:copper" then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if not held or not is_axe(held.item_id) then return end
    local prev = def.scraped(data)
    if not prev then return end
    local status = lce.set_block(e.level, e.x, e.y, e.z, "backport:copper", prev)
    if status ~= nil and status ~= 0 and status ~= true then return end
    if ps.gamemode ~= "creative" and ps.gamemode ~= 1 then lce.damage_held_item(e.player, 1) end
    return true
  end)
end

def.AXES = AXES
def.shared = shared
return def
