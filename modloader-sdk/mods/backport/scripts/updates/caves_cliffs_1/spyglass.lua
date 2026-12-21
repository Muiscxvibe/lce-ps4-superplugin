-- Java 1.17: the spyglass. Recipe (Java): amethyst shard over two copper ingots. In Java it is held: right click and hold looks through it (field of view x 0.1,
-- the hand hidden, the scope picture over the screen), letting go ends it. Here it is a hold too: the item is a hold_use item (API 1.39: the stock bow's draw with no arrow
-- needed, lce:bow), ItemUse fires when the player starts holding the button and ItemRelease when they let go, which ends the look and shoots nothing. The pose is the bow's
-- draw. Putting the item away (another slot, dying, leaving) also ends it, as a use that ends without a release does.
-- The zoom is the plugin's own (lce:player_zoom, plugin/zoom_lce.cpp: the eased view angle, the look speed scaled to it, the far terrain refined, no bobbing) at the
-- spyglass's factor 10, and the scope is a lce:hud 1.10 "scope" element drawn by the console in that player's own pane (the circle is as tall as the pane, a one
-- pixel cross through the middle, black outside). Split-screen players each zoom their own pane. A player on another console (a dedicated server, or a world someone else hosts)
-- is zoomed by their own console: the server's mod sends the entity id and factor over the "backport:zoom" channel and that console's mod applies it (lib/zoom_net.lua).
local items = require("art.items")
local KEY, S, C = "backport:spyglass", "backport:amethyst_shard", "backport:copper_ingot"
local def = {
  id = "spyglass", update = "caves_cliffs_1", java = "1.17", title = "Spyglass", default = true, needs = {"copper", "amethyst"},
  textures = {{key = KEY, atlas = "items", art = items.spyglass}},
  items = {{key = KEY, name = "Spyglass", texture = KEY, max_stack = 1, creative_tab = "minecraft:tools", bow = true}},
  recipes = {{key = KEY, result = KEY, count = 1, width = 1, height = 3, cells = {S, C, C}}},
}
def.FACTOR = 10        -- Java: the spyglass's field of view multiplier is 0.1 (SpyglassItem, FOV_MODIFIER 0.1)
def.SCOPE_ID = 0x5b4f00
-- Java's overlay (Gui.renderSpyglassOverlay): the scope picture scaled to the pane's height, black around it.
function def.scope_element(pad) return require("lib.zoom_net").scope(pad) end

function def.behaviour(ctx)
  local ZN = require("lib.zoom_net")
  ZN.setup(ctx)
  local item_id
  local looking = {}   -- player handle -> local pad
  local function stop(p, pad)
    looking[p] = nil
    if lce.player.set_zoom and pad ~= false then pcall(lce.player.set_zoom, p, nil) end
    if lce.hud and pad then pcall(lce.hud.remove, def.SCOPE_ID + pad) end
    if pad == false then ZN.send(p, nil) end   -- a player of another console: tell that console
  end
  ctx.on("ItemUse", function(e)
    if not ctx.live() or not e.player then return end
    item_id = item_id or lce.resolve_item(KEY)
    if not item_id or e.item_id ~= item_id then return end
    local ps = lce.player.state(e.player)
    if not ps then return end
    if looking[e.player] ~= nil then return end   -- already looking: only letting go (ItemRelease) or putting it away ends the look, as in Java
    local pad = ps.local_pad
    if pad and pad >= 0 and lce.player.set_zoom then   -- a local player of this console
      local ok, st = pcall(lce.player.set_zoom, e.player, def.FACTOR)
      if not ok or st ~= 0 then return end
      looking[e.player] = pad
      if lce.hud then pcall(lce.hud.set, def.scope_element(pad)) end
    else   -- a player of another console: that console zooms itself (the entity id and factor go to every client; the right one answers)
      if not ZN.send(e.player, def.FACTOR) then return end
      looking[e.player] = false
    end
  end)
  ctx.on("ItemRelease", function(e)   -- the button was let go: the look ends, nothing is shot
    if not ctx.live() or not e.player then return end
    item_id = item_id or lce.resolve_item(KEY)
    if not item_id or e.item_id ~= item_id then return end
    if looking[e.player] ~= nil then stop(e.player, looking[e.player]) end
    return true
  end)
  ctx.on("ServerTick", function()
    if not ctx.live() or next(looking) == nil then return end
    for p, pad in pairs(looking) do
      local ps = lce.player.state(p)
      local held = ps and ps.alive ~= false and lce.player.get_slot(p, ps.selected_slot)
      if not (held and held.item_id == item_id) then stop(p, pad) end
    end
  end)
  ctx.on("PlayerLeave", function(e) if e.player and looking[e.player] ~= nil then stop(e.player, looking[e.player]) end end)
end

return def
