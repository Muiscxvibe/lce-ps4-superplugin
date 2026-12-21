-- Note blocks that played (world_access 1.14 lce.world.note_plays, filled by the NoteBlock triggerEvent wrapper in the plugin and by NoteBlockTile on the
-- dedicated server). The native queue is drained at most once per game tick; recent(now) lists what played in the last 20 ticks as {x, y, z, instrument, note, t}.
local N = {}
local seen, last_drain = {}, -1
function N.recent(now)
  if lce.world and lce.world.note_plays and now ~= last_drain then
    last_drain = now
    for _, p in ipairs(lce.world.note_plays() or {}) do
      p.t = now
      seen[#seen + 1] = p
    end
  end
  local keep = {}
  for _, p in ipairs(seen) do if now - p.t <= 20 then keep[#keep + 1] = p end end
  seen = keep
  return seen
end
function N.reset() seen, last_drain = {}, -1 end
return N
