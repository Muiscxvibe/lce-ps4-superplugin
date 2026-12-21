-- Entity model parameters for every console in the world: the pose state (lce:entity_model states, clips "stateN"), the pulse event
-- (query.pulse / the PULSE_EVENT emissive alpha: the warden tendril shake) and the aux value (the warden heartbeat speed-up 0..30).
-- Server side: M.set / M.pulse / M.aux apply on the host and broadcast (entity id, kind, value) over the "backport:model_state" channel; the
-- client side (M.setup) applies what arrives. Repeats are harmless (the client ignores a state it already shows).
local M = {CH = "backport:model_state", STATE = 0, PULSE = 1, AUX = 2, FACTOR0 = 3, SKIN = 7}

function M.encode(id, kind, value) return string.pack("<i4BB", id, kind, value) end
function M.decode(data)
  if type(data) ~= "string" or #data < 6 then return nil end
  local id, kind, value = string.unpack("<i4BB", data)
  if id < 0 or kind > 7 or (kind == 0 and value > 15) or (kind == 2 and value > 30) or (kind == 7 and value > 9) then return nil end
  return id, kind, value
end

function M.setup(ctx)
  if lce.register_channel then pcall(lce.register_channel, M.CH) end
  if ctx and ctx.on then
    ctx.on("ClientPayload", function(e)
      if e.channel ~= M.CH then return end
      local id, kind, value = M.decode(e.data)
      if id and lce.entity_model_param_id then lce.entity_model_param_id(id, kind, value) end
    end)
  end
end

local function send(entity, kind, value)
  if not entity or not lce.entity_id then return end
  local id = lce.entity_id(entity)
  if not id then return end
  if lce.entity_model_param_id then pcall(lce.entity_model_param_id, id, kind, value) end
  if lce.send_payload then pcall(lce.send_payload, nil, M.CH, M.encode(id, kind, value)) end
end
function M.set(entity, state) send(entity, M.STATE, state) end
function M.pulse(entity) send(entity, M.PULSE, 0) end
function M.aux(entity, value) send(entity, M.AUX, value) end
-- the skin 0..9 of a stock wolf (the wolf variants); the draw hook of each console keeps it for 3 s, so it is re-sent every second
function M.skin(entity, n) send(entity, M.SKIN, n) end
-- blend factor 0..3 of the entity model (0..1, sent as 0..255; clips read query.factor0..3)
function M.factor(entity, index, value01)
  local v = math.floor(math.max(0, math.min(1, value01)) * 255 + 0.5)
  send(entity, 3 + index, v)
end
-- the same again for a late joiner (the client ignores what it already has)
function M.resend(entity, state, aux)
  if state and state ~= 0 then send(entity, M.STATE, state) end
  if aux and aux ~= 0 then send(entity, M.AUX, aux) end
end
return M
