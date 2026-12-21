-- Java 1.19 Darkness: what a sculk shrieker's shriek gives every player within 40 blocks (13 s, no icon, no particles).
-- Java darkens the lightmap by max(0, cos(tickCount * pi * 0.025)) * 0.45 * gamma (LightTexture.calculateDarknessScale) with gamma
-- fading in over 22 ticks. The SDK turns a black tint (#000000AA, alpha 0x60 = 0.45) into that darkness: it hooks the lightmap upload
-- (modules/events195/lightmap195.cpp) and every lightmap texel loses the scale, as lightmap.fsh does; where another hook owns the lightmap
-- (shader pack builds) the screen is dimmed instead, with the same pulse, through the viewport tint (the mod's global store key lce_visual.viewport_tint_v1, read by the SDK each frame whatever the build flags; the
-- compositor that draws it is the plugin's postfx, built with LCE_EXPERIMENTAL_VIEWPORT_TINT=1, the default of build.sh's release
-- profiles; alpha at most 0x60, and nothing is drawn while no effect is active).
-- Only the console's own (host) player sees it; remote players do not get the dimming. The fade out at the end of the effect is
-- not known (the effect's remaining time is not readable), the dimming just stops.
local KEY = "lce_visual.viewport_tint_v1"
local def = {
  id = "darkness", update = "wild", java = "1.19", title = "Darkness", default = true,
  effects = {{key = "backport:darkness", name = "Darkness", color_rgb = 0x292721, beneficial = false}},
  DURATION_TICKS = 260, FADE_TICKS = 22, MAX_ALPHA = 0x60,
}
-- LightTexture.calculateDarknessScale in 0..0.45, and the viewport alpha for it
function def.scale(ticks, gamma) return math.max(0, math.cos(ticks * math.pi * 0.025) * 0.45 * gamma) end
function def.alpha(ticks, gamma) return math.floor(def.scale(ticks, gamma) / 0.45 * def.MAX_ALPHA + 0.5) end

function def.behaviour(ctx)
  local active, ticks, shown = false, 0, false
  local function set(text)
    if lce.store and lce.store.global_set then lce.store.global_set(KEY, text) end
  end
  ctx.on("ServerTick", function()
    if not ctx.live() then if shown then set("#00000000"); shown = false end return end
    local host
    for _, p in ipairs(lce.player.list() or {}) do
      local st = lce.player.state(p)
      if st and st.is_host then host = p end
    end
    local has = false
    if host then
      local ok, v = pcall(lce.player.has_effect, host, "backport:darkness")
      has = ok and v or false
    end
    if has then
      ticks = ticks + 1
      local gamma = math.min(1, ticks / def.FADE_TICKS)
      local a = def.alpha(ticks, gamma)
      set(("#000000%02X"):format(a)); shown = true
    else
      ticks = 0
      if shown then set("#00000000"); shown = false end
    end
  end)
end
return def
