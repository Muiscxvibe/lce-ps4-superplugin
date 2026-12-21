-- Backport: Java Edition features for PS4 LCE 1.95, opt-in (README.md). All content is registered at boot, whatever
-- the settings say. The settings (Mods menu: Backport, then Settings) decide what is available and apply at once.
local C = require("lib.catalog")
local S = require("lib.settings")
local R = require("lib.registry")
local Bus = require("lib.bus")
local shared_blocks = require("shared.blocks")

local SHARED = {copper_palette = shared_blocks.copper_palette, waxed_copper_palette = shared_blocks.waxed_copper_palette, tuff_palette = shared_blocks.tuff_palette}

local defs = {}
for _, path in ipairs(C.FEATURES) do
  defs[#defs + 1] = C.load(path)
end

local function read(key, default, ...) return lce.store.config(key, default, ...) end

if not NO_JAVA_PARITY then require("lib.java_parity").apply(defs) end   -- Java's models for blocks that were drawn as boxes; own-drawn placeholder pictures for the new ones
-- An enchantment cannot be hidden once registered (Creative lists every book), so one registers only at a boot where its feature is on or
-- has been on before (the mark keeps a world's enchanted items valid after the feature is turned off).
local boot_plan = S.resolve(defs, read)
local function enchant_gate(row)
  local mark = "backport.ever.ench." .. row.entry.key
  local on = false
  for _, id in ipairs(row.users) do if boot_plan.is_active[id] then on = true end end
  if on then
    if lce.store.global_get(mark, false) ~= true then lce.store.global_set(mark, true) end
    return true
  end
  return lce.store.global_get(mark, false) == true
end
local report = R.apply(lce, defs, SHARED, lce.log, enchant_gate)
-- lce:block_alias (API 1.59): every Java id that is one data value of a shared copper palette block gets its own key (shared/blocks.lua).
-- A host without the extension keeps the shared keys; every reader of the palette goes through `shared_key or key`.
if lce.register_block_alias then
  local registered = {}
  for _, row in ipairs(report.rows) do if row.kind == "block" then registered[row.entry.key] = true end end
  for _, a in ipairs(shared_blocks.copper_aliases) do
    if registered[a.target] then
      local status = lce.register_block_alias{key = a.key, target = a.target, data = a.data}
      if status ~= 0 and status ~= nil and status ~= true and lce.log then lce.log(("BACKPORT refused block alias %s (status %s)"):format(a.key, tostring(status))) end
    end
  end
end
local can_switch = lce.set_content_enabled ~= nil and lce.on_config_changed ~= nil
local plan

-- Resolve the saved settings and switch the content to match.
local function sync()
  plan = S.resolve(defs, read)
  if lce.set_content_enabled then R.switch(lce, report.rows, plan, lce.log) end
  if BACKPORT then BACKPORT.plan = plan end
  return plan
end
sync()
if can_switch then lce.on_config_changed(sync) end

-- Without change notices (an older plugin) every use resolves the saved settings again.
local function current()
  if not can_switch then plan = S.resolve(defs, read) end
  return plan
end

-- Gameplay runs while its feature is on. Always let unload handlers release cached level
-- references even if the player switched the feature off partway through the world.
local bus = Bus.new(lce.log)
for _, d in ipairs(defs) do
  if d.behaviour then
    local function live(feature) return current().is_active[feature or d.id] == true end
    d.behaviour({
      on = function(event, fn) bus:on(event, d.id, function(e) if event == "WorldUnload" or live() then return fn(e) end end) end,
      live = live,
    })
  end
end
-- Flush every feature's dimension-scoped state before clearing the shared level map.
bus:on("WorldUnload", "levels", require("lib.levels").forget_all)
bus:on("PlayerJoin", "profile", function(e)
  local p = current()
  if e.player and #p.active > 0 then
    lce.send_chat(e.player, ("[Backport] host profile %s: %d features"):format(p.hash, #p.active))
  end
end)
-- Test hook, off unless the config file has "[debug] bee_test = 1": about 5 s into a world, three bees appear beside
-- the host player (lets a console test run without hunting the spawn egg). Not a setting; nothing else reads it.
if lce.config and lce.config("debug.bee_test", 0, 0, 1) == 1 and lce.spawn_entity and lce.current_player_info then
  local ticks, done, hive = 0, false, nil
  bus:on("ServerTick", "bee_test", function(e)
    if done then return end
    ticks = ticks + 1
    if ticks < 100 then return end
    local p = lce.current_player_info()
    if not p then return end
    done = true
    local x, y, z = math.floor(p.x), math.floor(p.y), math.floor(p.z)
    -- a beehive 4 west of the player, front facing south (data 0), and flowers around it
    hive = {level = e and e.level, x = x - 4, y = y + 2, z = z}   -- in the open: the ground there is a block higher
    if lce.world and lce.world.set_weather then   -- a clear morning, so the bees work (rain and night keep them home)
      lce.world.set_weather("clear", 24000); lce.world.set_time(1000)
    end
    hive.rc = lce.set_block(hive.level, hive.x, hive.y, hive.z, "backport:beehive", 0)
    for dx = -2, 2 do for dz = 2, 4 do
      if (dx + dz) % 2 == 0 then lce.set_block(hive.level, x + dx, y, z + dz, dz == 3 and "minecraft:yellow_flower" or "minecraft:red_flower", 0) end
    end end
    for i = 1, 3 do lce.spawn_entity(e and e.level, "backport:bee", x + i, y + 2, z) end
    lce.log(("BACKPORT bee_test: 3 bees at %d %d %d, beehive at %d %d %d"):format(x, y, z, hive.x, hive.y, hive.z))
  end)
  bus:on("ServerTick", "bee_test_hive", function()
    if not hive then return end
    ticks = ticks + 1
    if ticks % 1200 ~= 0 then return end
    local st = lce.block_state(hive.level, hive.x, hive.y, hive.z)
    lce.log(("BACKPORT bee_test: hive block %s data %s (raw %s, set rc %s, level %s)"):format(st and st.key or "?",
      st and tostring(st.data) or "?", tostring(lce.get_block(hive.level, hive.x, hive.y, hive.z)), tostring(hive.rc), tostring(hive.level)))
    lce.log(("BACKPORT bee_test: around the hive S %s W %s N %s E %s"):format(tostring(lce.get_block(hive.level, hive.x, hive.y, hive.z + 1)),
      tostring(lce.get_block(hive.level, hive.x - 1, hive.y, hive.z)), tostring(lce.get_block(hive.level, hive.x, hive.y, hive.z - 1)),
      tostring(lce.get_block(hive.level, hive.x + 1, hive.y, hive.z))))
  end)
end
-- Test hook, off unless the config file has "[debug] redstone_test = 1": a copper bulb 3 above the host player, then a
-- redstone block beside it, taken away (stone) and put back, logging the bulb after each step. Not a setting.
if lce.config and lce.config("debug.redstone_test", 0, 0, 1) == 1 and lce.current_player_info then
  local ticks, steps, at = 0, nil, nil
  bus:on("ServerTick", "redstone_test", function(e)
    ticks = ticks + 1
    if ticks < 100 or ticks % 40 ~= 0 then return end
    local lv = e and e.level
    if not at then
      local p = lce.current_player_info()
      if not p then return end
      at = {x = math.floor(p.x) + 2, y = math.floor(p.y) + 3, z = math.floor(p.z)}
      steps = {
        function() return lce.set_block(lv, at.x, at.y, at.z, "backport:copper_bulb", 0) end,
        function() return lce.set_block(lv, at.x + 1, at.y, at.z, "minecraft:redstone_block", 0) end,
        function() return lce.set_block(lv, at.x + 1, at.y, at.z, "minecraft:stone", 0) end,
        function() return lce.set_block(lv, at.x + 1, at.y, at.z, "minecraft:redstone_block", 0) end,
        function() return lce.set_block(lv, at.x + 1, at.y, at.z, "minecraft:stone", 0) end,
      }
    end
    local st = lce.block_state(lv, at.x, at.y, at.z)
    local best, powered = nil, nil
    if lce.world and lce.world.redstone then best, powered = lce.world.redstone(at.x, at.y, at.z) end
    lce.log(("BACKPORT redstone_test: bulb %s redstone %s %s"):format(st and st.key or "?", tostring(best), tostring(powered)))
    local step = table.remove(steps or {}, 1)
    if step then lce.log(("BACKPORT redstone_test: step rc %s"):format(tostring(step()))) else steps = nil end
  end)
end
-- Debug, off unless "[debug] use_log = 1": every BlockUse / BlockPlace event (block, face, held item), after placement handlers.
if lce.config and lce.config("debug.use_log", 0, 0, 1) == 1 then
  local probe = require("lib.lanterns").light_probe(report.rows)
  -- Stock blocks do not receive the mod-only place/use callbacks. Query the
  -- sender's world directly for those controls and after a lamp is removed.
  lce.register_command{name = "bplight", args = "<at:pos>", permission = "op", fn = function(cmd)
    local p = cmd.values.at
    return probe("sample", {x = math.floor(p.x), y = math.floor(p.y), z = math.floor(p.z)})
  end}
  -- Run after the support handlers so a detached fixture is sampled as air.
  for _, ev in ipairs({"BlockBroken", "BlockNeighbor"}) do
    bus:on(ev, "use_log", function(e) probe(ev, e) end)
  end
  for _, ev in ipairs({"BlockUse", "BlockPlace"}) do
    bus:on(ev, "use_log", function(e)
      local st = e.level and lce.block_state(e.level, e.x, e.y, e.z)
      lce.log(("BACKPORT use_log %s %s %d %d %d face %s held %s"):format(ev, st and st.key or tostring(e.block), e.x, e.y, e.z,
        tostring(e.face), tostring(e.held_item_id)))
      probe(ev, e, st)
    end)
  end
end
-- Debug, off unless "[debug] spectator_test = 1": the first player to join becomes a spectator (console check of the
-- game type's behaviour without the pad chord).
if lce.config and lce.config("debug.spectator_test", 0, 0, 1) == 1 then
  bus:on("PlayerJoin", "spectator_test", function(e)
    if e.player then lce.log("BACKPORT spectator_test: " .. tostring(lce.player.set_gamemode(e.player, "spectator"))) end
  end)
end
require("lib.tall_net").install(bus)   -- remote players of a tall world (the plugin decides whether there is one)
bus:install(lce.subscribe)

-- /backport only reports; every setting is in the Mods menu (README §3).
lce.register_command{name = "backport", usage = "/backport", client = true, fn = function()
  local p = current()
  return ("Backport features: %s, %d active. Change them in the Mods menu: Backport, then Settings."):format(
    p.master and "ON" or "OFF", #p.active)
end}

local counts = report.counts
lce.log(("BACKPORT profile=%s master=%s active=%d items=%d blocks=%d recipes=%d refused=%d left_out=%d live=%s"):format(
  plan.hash, tostring(plan.master), #plan.active, counts.item or 0, counts.block or 0, counts.recipe or 0,
  #report.refused, report.left_out or 0, tostring(can_switch)))

-- For the host tests.
BACKPORT = {plan = plan, report = report, defs = defs, shared = SHARED, bus = bus}
