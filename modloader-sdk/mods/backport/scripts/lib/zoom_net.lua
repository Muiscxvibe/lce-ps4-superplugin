-- The spyglass zoom for every console in the world. The host console zooms its own local players directly (lce.player.set_zoom, lce:player_zoom 1.0). A player on another console
-- (a dedicated server, or someone else's world) is zoomed by that console itself: the server sends (entity id, factor) with lce.send_payload and each client's mod
-- calls lce.player.set_zoom_id (1.1), which acts only if that entity is one of its own local players and answers with the pad to draw the scope on.
-- Pure parts (encode / decode) are host-tested; the world calls are the same as the rest of the mod.
local M = {CH = "backport:zoom", SCOPE_ID = 0x5b4f00}

function M.encode(id, factor) return string.pack("<i4B", id, math.max(0, math.min(255, math.floor(factor + 0.5)))) end
function M.decode(data)
  if type(data) ~= "string" or #data < 5 then return nil end
  local id, f = string.unpack("<i4B", data)
  if id < 0 or f > 100 then return nil end
  return id, f
end
function M.scope(pad) return {id = M.SCOPE_ID + pad, kind = "scope", anchor = "top_left", pad = pad, rgb = 0x000000, value = 1.0} end

-- server and client: a client receives the payloads
function M.setup(ctx)
  if lce.register_channel then pcall(lce.register_channel, M.CH) end
  local pads = {}   -- entity id -> the pad its scope is on (this console)
  ctx.on("ClientPayload", function(e)
    if e.channel ~= M.CH then return end
    local id, f = M.decode(e.data)
    if not id or not lce.player or not lce.player.set_zoom_id then return end
    local st, pad = lce.player.set_zoom_id(id, f > 1 and f or nil)
    if st ~= 0 or not pad then return end
    if f > 1 then
      pads[id] = pad
      if lce.hud then pcall(lce.hud.set, M.scope(pad)) end
    else
      pads[id] = nil
      if lce.hud then pcall(lce.hud.remove, M.SCOPE_ID + pad) end
    end
  end)
end

-- server: tell the other consoles (and the host's own player is zoomed by the caller). factor nil/1 ends it.
function M.send(player, factor)
  if not lce.entity_id or not lce.send_payload then return false end
  local id = lce.entity_id(player)
  if not id then return false end
  return pcall(lce.send_payload, nil, M.CH, M.encode(id, factor and factor > 1 and factor or 0))
end
return M
