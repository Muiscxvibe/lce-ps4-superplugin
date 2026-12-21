-- Java 1.8 Spectator mode, and Java's game mode switcher (F3+F4, GameModeSwitcherScreen).
-- 1.95 has the game type (GameType SPECTATOR, id 3; its menus only offer the other three) and its abilities (flying,
-- invulnerable), HUD hiding, block rules, targeting and pickup rules; events195 adds Java's noPhysics (no collision).
-- Switcher, as in Java: hold the Touchpad and press D-pad Down. The first press opens the overlay on the previous game mode
-- (Creative / Survival / Adventure / Spectator order; with no previous mode Survival, or Creative when you are in Survival
-- already); every further Down press moves to the next mode, wrapping; letting go of the Touchpad applies the highlighted
-- mode. Each local player (split screen) has their own overlay. Works from any mode (a world this console hosts).
-- Spectator teleport: Java's spectator menu picks a player to teleport to; the stand-in is Touchpad + D-pad Right / Left:
-- the next / previous other player in the same dimension.
local def = {id = "spectator", update = "vp_leftovers", java = "1.8", title = "Spectator mode", default = true}

local ORDER = {"creative", "survival", "adventure", "spectator"}   -- GameModeSwitcherScreen.GameModeIcon order
local LABEL = {creative = "Creative Mode", survival = "Survival Mode", adventure = "Adventure Mode", spectator = "Spectator Mode"}
def.ORDER, def.LABEL = ORDER, LABEL

-- GameModeIcon.getNext
function def.next_mode(mode)
  for i, m in ipairs(ORDER) do if m == mode then return ORDER[i % #ORDER + 1] end end
  return ORDER[1]
end
-- GameModeSwitcherScreen.getDefaultSelected: the previous game mode, else Survival unless in Survival (then Creative)
function def.default_selected(previous, current)
  if previous then return previous end
  return current == "creative" and "survival" or "creative"
end
-- Next other player after `me` in list order (dir +1) or before it (dir -1); nil when nobody else is there.
function def.next_player(names, me, dir)
  local n, at = #names, nil
  for i, v in ipairs(names) do if v == me then at = i end end
  if not at or n < 2 then return nil end
  return names[((at - 1 + dir) % n) + 1]
end

local HUD_BASE = 0x5b4d00   -- hud element ids: base + 16 * pad + row
local function draw(pad, selected)
  local bit = pad
  lce.hud.set{id = HUD_BASE + 16 * pad, kind = "text", anchor = "center", pad = bit, x = -42, y = -36, text = "Game mode",
              color = 0xffffffff, bg = 0x000000c0}
  for i, m in ipairs(ORDER) do
    local on = m == selected
    lce.hud.set{id = HUD_BASE + 16 * pad + i, kind = "text", anchor = "center", pad = bit, x = -42, y = -36 + 12 * i,
                text = (on and "> " or "  ") .. LABEL[m], color = on and 0xffff55ff or 0xaaaaaaff, bg = on and 0x404040e0 or 0x000000a0}
  end
end
local function undraw(pad)
  for i = 0, #ORDER do lce.hud.remove(HUD_BASE + 16 * pad + i) end
end

function def.behaviour(ctx)
  local open, previous = {}, {}   -- per local player (pad): the highlighted mode while the Touchpad is held; the last mode left
  lce.register_keybind{key = "backport:spectator", name = "Game mode switcher", buttons = {"touchpad", "down"}, consume = true,
    fn = function(e)
      if not e.pressed or not e.player or not ctx.live() then return end
      local pad = e.pad or 0
      local ps = lce.player.state(e.player)
      if not ps then return end
      local cur = open[pad]
      if cur then open[pad] = def.next_mode(cur)                       -- F4 again: the next mode
      else open[pad] = def.default_selected(previous[pad], ps.gamemode) end   -- F3+F4: open on the default
      draw(pad, open[pad])
    end}
  -- the Touchpad alone is only watched for its release (the game still sees it, as before)
  lce.register_keybind{key = "backport:spectator_apply", name = "Game mode switcher: apply", buttons = {"touchpad"}, consume = false,
    fn = function(e)
      local pad = e.pad or 0
      if e.pressed or not open[pad] then return end
      local sel = open[pad]
      open[pad] = nil
      undraw(pad)
      if not e.player or not ctx.live() then return end
      local ps = lce.player.state(e.player)
      if ps and sel ~= ps.gamemode then
        previous[pad] = ps.gamemode
        lce.player.set_gamemode(e.player, sel)
      end
    end}
  local function hop(dir)
    return function(e)
      if not e.pressed or not e.player or not ctx.live() then return end
      local ps = lce.player.state(e.player)
      if not ps or ps.gamemode ~= "spectator" then return end
      local target = def.next_player(lce.player.list() or {}, e.player, dir)
      local ts = target and lce.player.state(target)
      if ts and ts.alive ~= false and ts.dimension == ps.dimension then
        lce.player.teleport(e.player, ts.x, ts.y, ts.z)
      end
    end
  end
  lce.register_keybind{key = "backport:spectator_next", name = "Spectator: next player", buttons = {"touchpad", "right"},
    consume = true, fn = hop(1)}
  lce.register_keybind{key = "backport:spectator_prev", name = "Spectator: previous player", buttons = {"touchpad", "left"},
    consume = true, fn = hop(-1)}
end

return def
