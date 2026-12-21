-- LEGACY shim for tall worlds (Y -64..320) on remote players: the transport now belongs to the core plugin (built-in native mod "lce_tall",
-- channel "lce_tall:world", plugin/tall195_netmod.cpp) and runs without this mod. This file only keeps answering clients of the earlier channel
-- "backport:tall" (HELLO at join, one answer per requested column) and reads frames an older host sends there. It no longer sends requests,
-- tile frames or refreshes (the core transport does, once, on its own channel).
local M = {CH = "backport:tall", SERVE_PER_TICK = 2, TILES_PER_TICK = 32, REQUESTS_PER_TICK = 4, QUEUE = 64}

function M.install(bus)
  if not (lce.tall_net_recv and lce.register_channel and lce.send_payload) then return false end
  pcall(lce.register_channel, M.CH)
  local queue = {}                              -- {player, request} waiting to be answered (host)
  bus:on("PlayerJoin", "tall_net", function(e)
    local hello = e.player and lce.tall_net_hello()
    if hello then pcall(lce.send_payload, e.player, M.CH, hello) end
  end)
  bus:on("CustomPayload", "tall_net", function(e)
    if e.channel ~= M.CH or type(e.data) ~= "string" or (#e.data ~= 10 and #e.data ~= 11) or not e.player then return end
    if #queue < M.QUEUE then queue[#queue + 1] = {e.player, e.data} end
  end)
  bus:on("ServerTick", "tall_net", function()
    for _ = 1, M.SERVE_PER_TICK do
      local job = table.remove(queue, 1)
      if not job then break end
      for _, frame in ipairs(lce.tall_net_serve(job[2])) do pcall(lce.send_payload, job[1], M.CH, frame) end
    end
  end)
  bus:on("ClientPayload", "tall_net", function(e)
    if e.channel == M.CH and type(e.data) == "string" then lce.tall_net_recv(e.data) end
  end)
  return true
end
return M
