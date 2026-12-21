-- Java 1.21.11 / 26.3 Mounts of Mayhem: the seven spears (wooden, stone, copper, iron, golden, diamond, netherite), KineticWeapon (the charge: hold use, the weapon hits what it runs into),
-- the husk's iron spear and SpearUseGoal's charge on a camel husk. Numbers are the game's own (lib/spear_rules.lua; tools/oracle/SpearRef.java prints them from the 26.3 registry and
-- tests/test_spear_oracle.py compares), recipes from data/minecraft/recipe/*_spear.json (`  X` / ` # ` / `#  `: material top right, stick below, stick bottom left; netherite is the smithing
-- upgrade of a diamond spear, here the shapeless craft of lib/smithing.lua like the other netherite tools).
-- 1.95 side: sword-kind items with the `spear` flag (API 1.50): the trident's spear use animation and 72000 tick hold, nothing thrown on release; attack damage is Java's 1 + material bonus
-- (sword items add 4 to their tier, so attack_bonus_milli = (bonus - 3) * 1000). The use state is read from the game (lce.entity.using_item, lce:entity_control 1.13).
-- Charge (KineticWeapon.damageEntities, every server tick for every player or tracked mob that is using a spear): after the material's delay, the weapon hits every living entity along the look
-- ray (AttackRange 2..4.5 blocks, 2..6.5 in creative, margin 0.125, lengthened by the forward speed) at most once per 10 ticks; dismounts / knocks back / damages by the attacker's speed along the look
-- direction and its speed relative to the target (Condition.test; mobs use factor 0.2), damage = the attacker's base attack + floor(relative speed * multiplier). The husk on a camel husk (camel_husk.lua
-- gives it the iron spear, Husk.finalizeSpawn) runs SpearUseGoal: charge at 4 x the camel husk's pace, 6..7 block reposition / 9..11 cooldown flight (lib/spear_rules.lua goal_tick).
-- Not exact: see PARITY.md "Spears" (the jab attack and Lunge, the 32 x 32 in-hand picture and Java's arm animation, sounds, on-foot sprint while charging needs the LocalPlayer patch, entity boxes
-- from a size table, blocks in the ray are every non-air non-fluid block).
local R = require("lib.spear_rules")
local A = require("lib.art")
local c = A.c
local S = "minecraft:stick"

-- a spear drawn on the 16 x 16 grid: the shaft runs from the bottom left to the top right, the head is a leaf of the material at the tip
local function template()
  local g = {}
  for y = 1, 16 do g[y] = {} for x = 1, 16 do g[y][x] = "." end end
  for i = 0, 9 do g[16 - i][1 + i] = (i % 2 == 0) and "S" or "s" end   -- the shaft: bottom left up to (10, 7)
  local function put(list, sym) for _, p in ipairs(list) do g[p[2]][p[1]] = sym end end
  put({{10, 6}, {11, 5}, {12, 4}, {13, 3}, {14, 2}, {11, 7}, {12, 6}, {13, 5}, {14, 4}, {15, 3}, {16, 2}, {15, 1}, {16, 1}}, "o")   -- outline of the leaf head
  put({{11, 6}, {12, 5}, {13, 4}, {14, 3}}, "m")
  put({{12, 6}, {13, 5}, {14, 4}, {15, 2}}, "l")
  put({{15, 2}, {13, 6}}, "h")
  local rows = {}
  for y = 1, 16 do rows[y] = table.concat(g[y]) end
  return rows
end
local TEMPLATE = template()
local HANDLE = {s = c(0x4f3820), S = c(0x8a6538)}
local TIP = {
  wooden = {o = c(0x3b2a14), d = c(0x7a5a2e), m = c(0x9c7a41), l = c(0xb8955a), h = c(0xc9a96e)},
  stone = {o = c(0x2a2a2a), d = c(0x6a6a6a), m = c(0x8a8a8a), l = c(0xa6a6a6), h = c(0xc2c2c2)},
  copper = {o = c(0x3d1f10), d = c(0x8a4426), m = c(0xbf6a3d), l = c(0xe0905f), h = c(0xf6bf98)},
  iron = {o = c(0x2c2c2c), d = c(0x9c9c9c), m = c(0xc4c4c4), l = c(0xe3e3e3), h = c(0xffffff)},
  golden = {o = c(0x5a4410), d = c(0xc9a227), m = c(0xe8c43c), l = c(0xf6df6a), h = c(0xfff3a8)},
  diamond = {o = c(0x0f3f3a), d = c(0x2ba392), m = c(0x4cd2c0), l = c(0x8ff0e3), h = c(0xd4fff8)},
  netherite = {o = c(0x161316), d = c(0x2c272c), m = c(0x433c43), l = c(0x5f565f), h = c(0x847a84)},
}

local def = {
  id = "spears", update = "mounts_of_mayhem", java = "1.21.11", title = "Spears", default = true, needs = {"camel_husk", "copper", "netherite_materials"},
  textures = {}, items = {}, recipes = {}, smelting = {},
}
local TOOL_MATERIALS = {wooden = "minecraft:planks", stone = "minecraft:cobblestone", copper = "backport:copper_ingot", iron = "minecraft:iron_ingot",
                        golden = "minecraft:gold_ingot", diamond = "minecraft:diamond"}
for _, m in ipairs(R.MATERIALS) do
  local key = "backport:" .. m.id .. "_spear"
  def.textures[#def.textures + 1] = {key = key, atlas = "items", art = A.paint(TEMPLATE, A.palette(TIP[m.id], HANDLE))}
  def.items[#def.items + 1] = {key = key, name = m.name .. " Spear", texture = key, kind = 2, tier = ({wooden = 1, stone = 2, copper = 2, iron = 3, golden = 5, diamond = 4, netherite = 4})[m.id],
    max_stack = 1, max_damage = m.durability, attack_bonus_milli = (m.bonus - 3) * 1000, enchantability = m.enchant, repair_item = m.repair, spear = true,
    craft_hook = m.id == "netherite" or nil, creative_tab = "minecraft:combat"}
  if TOOL_MATERIALS[m.id] then
    local X = TOOL_MATERIALS[m.id]
    def.recipes[#def.recipes + 1] = {key = key .. "_recipe", result = key, count = 1, width = 3, height = 3, cells = {false, false, X, false, S, false, S, false, false}}
  else
    def.recipes[#def.recipes + 1] = {key = "backport:upgrade_spear", result = key, count = 1, shapeless = true, cells = {"backport:diamond_spear", "backport:netherite_ingot"}}
  end
end
def.smelting[1] = {key = "backport:copper_nugget_from_spear", input = "backport:copper_spear", result = "backport:copper_nugget", count = 1, xp_milli = 100, when = "copper_nugget"}
def.GOAL_ITEM = "backport:iron_spear"
def.ENTITY_SIZE = {   -- width, height of the boxes the charge tests (Java EntityDimensions of the stock 1.95 mobs); anything else 0.6 x 1.8
  ["minecraft:player"] = {0.6, 1.8}, ["minecraft:zombie"] = {0.6, 1.95}, ["minecraft:husk"] = {0.6, 1.95}, ["minecraft:skeleton"] = {0.6, 1.99}, ["minecraft:creeper"] = {0.6, 1.7},
  ["minecraft:spider"] = {1.4, 0.9}, ["minecraft:cave_spider"] = {0.7, 0.5}, ["minecraft:enderman"] = {0.6, 2.9}, ["minecraft:pig"] = {0.9, 0.9}, ["minecraft:cow"] = {0.9, 1.4},
  ["minecraft:sheep"] = {0.9, 1.3}, ["minecraft:chicken"] = {0.4, 0.7}, ["minecraft:horse"] = {1.4, 1.6}, ["minecraft:wolf"] = {0.6, 0.85}, ["minecraft:villager"] = {0.6, 1.95},
  ["minecraft:slime"] = {2.04, 2.04}, ["minecraft:iron_golem"] = {1.4, 2.7}, ["minecraft:witch"] = {0.6, 1.95}, ["minecraft:blaze"] = {0.6, 1.8}, ["backport:camel_husk"] = {1.7, 2.375},
  ["backport:parched"] = {0.6, 1.99}, ["backport:camel"] = {1.7, 2.375},
}
def.EYE = {player = 1.62, mob = 1.62}
def.HUSK_ATTACK = 3.0   -- the zombie family's ATTACK_DAMAGE base value (SharedMonsterAttributes: a husk's own, not its spear's)

function def.behaviour(ctx)
  def.running = true
  local ids, by_item = nil, {}
  local tick = 0
  local last_pos = {}    -- entity handle -> {x, y, z} of the previous tick (Entity.computeSpeed)
  local stabbed = {}     -- attacker -> target -> tick (LivingEntity.recentKineticEnemies)
  local goals = {}       -- husk handle -> SpearUseGoal state
  local function resolve()
    if ids then return end
    ids = {}
    for _, m in ipairs(R.MATERIALS) do
      local id = lce.resolve_item and lce.resolve_item("backport:" .. m.id .. "_spear")
      if id and id > 0 then by_item[id] = m; ids[m.id] = id end
    end
  end
  -- the netherite upgrade keeps enchantments, name and wear like the other netherite tools (lib/smithing.lua)
  require("lib.smithing").install(ctx, {["backport:upgrade_spear"] = true}, function(id) resolve(); return id == ids.diamond end)
  local function speed_of(h, x, y, z)   -- blocks per second from the position delta
    local p = last_pos[h]
    last_pos[h] = {x, y, z}
    if not p then return {0, 0, 0} end
    return {(x - p[1]) * 20, (y - p[2]) * 20, (z - p[3]) * 20}
  end
  local function motion_of(h, x, y, z)   -- a target's blocks per second: the game's motion (a mob moves by its delta each tick)
    local ok, m = pcall(lce.entity.get_motion, h)
    if ok and type(m) == "table" then return {(m[1] or m.x or 0) * 20, (m[2] or m.y or 0) * 20, (m[3] or m.z or 0) * 20} end
    return {0, 0, 0}
  end
  local level_now   -- the level of the tick being run (ServerTick carries it)
  local function play(key, x, y, z)   -- Java's own sound files (item.spear.* / item.spear_wood.*): spear_<role>[_wood][_n]
    if lce.play_sound and level_now then pcall(lce.play_sound, level_now, x, y, z, "backport:" .. key) end
  end
  local function wood(m) return m.id == "wooden" and "_wood" or "" end
  local using_before = {}   -- player -> true while it used a spear on the previous tick (Item.use makes the use sound once, at the start)
  local function size_of(key) local s = def.ENTITY_SIZE[key] or {0.6, 1.8}; return s[1], s[2] end
  local blocked   -- block test along the ray: first non-air, non-fluid block between a and b -> true
  blocked = function(a, b)
    if not (lce.world and lce.world.get_block) then return false end
    local steps = math.max(1, math.floor(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2) * 4))
    for i = 0, steps do
      local t = i / steps
      local x, y, z = math.floor(a[1] + (b[1] - a[1]) * t), math.floor(a[2] + (b[2] - a[2]) * t), math.floor(a[3] + (b[3] - a[3]) * t)
      local ok, st = pcall(lce.world.get_block, x, y, z)
      local id = ok and type(st) == "number" and (st & 0xfff) or 0
      if id ~= 0 and id ~= 8 and id ~= 9 and id ~= 10 and id ~= 11 and id ~= 31 and id ~= 32 and id ~= 37 and id ~= 38 and id ~= 39 and id ~= 40 then return true end
    end
    return false
  end
  -- KineticWeapon.damageEntities for one user. u = {handle, x, y, z (feet), eye, look = {x,y,z}, creative, base_damage, is_player, slot, vehicle_root}
  local function charge(u, m, use_ticks, motion)
    if use_ticks < m.delay then return end
    local near = lce.world.nearby(u.x, u.y, u.z, R.RANGE.max_creative + 8, 64) or {}
    local a, b = R.segment({u.x, u.eye, u.z}, u.look, u.creative, motion and {motion[1] / 20, motion[2] / 20, motion[3] / 20})
    local boxes, cand = {}, {}
    for _, n in ipairs(near) do
      if n.entity ~= u.handle and n.living and (n.health or 1) > 0 and n.entity ~= u.vehicle then
        local w, h = size_of(n.key)
        cand[#cand + 1] = n
        boxes[#boxes + 1] = R.box_of(n.x, n.y, n.z, w, h)
      end
    end
    local stab = stabbed[u.handle] or {}
    stabbed[u.handle] = stab
    local hurt_any = false
    for _, hit in ipairs(R.hits(boxes, a, b, R.RANGE.margin)) do
      local n = cand[hit.index]
      if not blocked({u.x, u.eye, u.z}, hit.point) then
        if not (stab[n.entity] and tick - stab[n.entity] < R.CONTACT_COOLDOWN) then
          stab[n.entity] = tick
          local tm = motion_of(n.entity, n.x, n.y, n.z)
          local r = R.stab(m, use_ticks, u.look, motion, tm, u.is_player, u.base_damage)
          if r then
            local done = false
            if r.hurt and lce.damage_entity then done = pcall(lce.damage_entity, n.entity, math.floor(r.damage * 1000), u.handle) end
            if r.knockback and lce.entity and lce.set_motion then   -- causeExtraKnockback(target, 0.4, ...): the target is pushed along the attacker's facing, the attacker keeps 0.6 of its horizontal speed
              local mv = motion_of(n.entity, n.x, n.y, n.z)
              local lx, lz = u.look[1], u.look[3]
              local len = math.sqrt(lx * lx + lz * lz)
              if len > 1e-6 then pcall(lce.set_motion, n.entity, mv[1] / 40 + lx / len * 0.4, math.min(0.4, mv[2] / 40 + 0.4), mv[3] / 40 + lz / len * 0.4) end
            end
            if r.dismount and lce.entity and lce.entity.get_vehicle and lce.entity.get_vehicle(n.entity) then pcall(lce.entity.dismount, n.entity); done = true end
            if done then play("spear_hit" .. wood(m) .. "_" .. math.random(1, 3), u.x, u.eye, u.z) end   -- KineticWeapon hitSound (the stab's feedback, once per 10 ticks per target)
            hurt_any = hurt_any or done
            if done and u.is_player and lce.player and lce.player.damage_slot then pcall(lce.player.damage_slot, u.handle, u.slot, 1) end   -- hurtEnemy: 1 durability per stabbed target
          end
        end
      end
    end
    return hurt_any
  end
  ctx.on("ServerTick", function(ev)
    if not ctx.live() then return end
    level_now = ev and ev.level or level_now
    resolve()
    if next(by_item) == nil or not (lce.entity and lce.entity.using_item and lce.world and lce.world.nearby) then return end
    tick = tick + 1
    for _, p in ipairs(lce.player.list() or {}) do
      local ps = lce.player.state(p)
      if ps and ps.alive ~= false and ps.gamemode ~= "spectator" then
        local motion = speed_of(p, ps.x, ps.y, ps.z)
        local use = lce.entity.using_item(p)
        local m = use and by_item[use.item]
        if m and not using_before[p] then play("spear_use" .. wood(m), ps.x, ps.y + 1.0, ps.z) end   -- KineticWeapon sound: Item.use, when the use starts
        using_before[p] = m and true or nil
        if m then
          local look = R.look(ps.yaw or 0, ps.pitch or 0)
          local vehicle = ps.riding and lce.entity.vehicle and lce.entity.vehicle(p) or nil
          charge({handle = p, x = ps.x, y = ps.y, z = ps.z, eye = ps.y + (ps.sneaking and 1.27 or def.EYE.player), look = look, creative = ps.gamemode == "creative",
                  base_damage = R.PLAYER_BASE_DAMAGE, is_player = true, slot = ps.selected_slot, vehicle = vehicle}, m, R.USE_DURATION - use.remaining, motion)
        end
      end
    end
  end)
  -- SpearUseGoal for the husk on a camel husk: registered by camel_husk.lua through def.adopt(husk)
  def.adopt = function(husk, x, y, z) goals[husk] = {state = nil, x = x, y = y, z = z}; return true end
  def.forget = function(husk) goals[husk] = nil; last_pos[husk] = nil; stabbed[husk] = nil end
  ctx.on("EntityDeath", function(e) if e.entity then def.forget(e.entity) end end)
  ctx.on("EntityDespawn", function(e) if e.entity then def.forget(e.entity) end end)
  ctx.on("ServerTick", function(ev)
    level_now = ev and ev.level or level_now
    if not ctx.live() or next(goals) == nil or not by_item then return end
    for husk, g in pairs(goals) do
      local ok, target = pcall(lce.entity.get_target, husk)
      local held = lce.entity.get_held_item and lce.entity.get_held_item(husk)
      local m = held and by_item[held.item]
      if not (ok and target and m and lce.entity.vehicle) then
        if g.state then pcall(lce.entity.stop_using, husk); g.state = nil end
      else
        local vehicle = lce.entity.vehicle(husk)
        local hx, hy, hz = g.x, g.y, g.z
        local tpos
        for _, n in ipairs(lce.world.nearby(hx, hy, hz, 48, 64) or {}) do
          if n.entity == husk then hx, hy, hz = n.x, n.y, n.z end
          if n.entity == target then tpos = n end
        end
        if tpos then
          g.x, g.y, g.z = hx, hy, hz
          g.state = g.state or R.new_state()
          local dsq = (tpos.x - hx) ^ 2 + (tpos.y - hy) ^ 2 + (tpos.z - hz) ^ 2
          local orders = R.goal_tick(g.state, {dist_sq = dsq, passenger = vehicle ~= nil, charge_modifier = vehicle and 4.0 or 1.0, use_duration = R.use_duration(m),
            nav_done = (function() local d = select(1, lce.entity.nav_done(vehicle or husk)); return d == nil or d == true or d == 1 end)(),
            away = function(lo, hi)   -- LandRandomPos.getPosAway: a point lo..hi blocks away from the target, on the near side of the mob
              local dx, dz = hx - tpos.x, hz - tpos.z
              local len = math.sqrt(dx * dx + dz * dz); if len < 1e-6 then dx, dz, len = 1, 0, 1 end
              local d = math.min(hi, math.max(lo, 1)) + len
              return {tpos.x + dx / len * d, hy, tpos.z + dz / len * d}
            end})
          for _, o in ipairs(orders) do
            if o[1] == "move_target" then pcall(lce.entity.move_to, vehicle or husk, tpos.x, tpos.y, tpos.z, o[2])
            elseif o[1] == "move_to" then pcall(lce.entity.move_to, vehicle or husk, o[2], o[3], o[4], o[5])
            elseif o[1] == "start_using" then pcall(lce.entity.start_using, husk, 0)
            elseif o[1] == "stop_using" then pcall(lce.entity.stop_using, husk) end
          end
          if g.state.done then g.state = nil end
          -- the husk's charge (KineticWeapon.damageEntities) while it uses the spear
          local use = lce.entity.using_item(husk)
          if use and by_item[use.item] then
            local root = vehicle or husk
            local mo = speed_of(root, hx, hy, hz)
            local dx, dy, dz = tpos.x - hx, (tpos.y + 0.9) - (hy + 1.74), tpos.z - hz
            local len = math.sqrt(dx * dx + dy * dy + dz * dz)
            if len > 1e-6 then
              charge({handle = husk, x = hx, y = hy, z = hz, eye = hy + 1.74, look = {dx / len, dy / len, dz / len}, creative = false, base_damage = def.HUSK_ATTACK,
                      is_player = false, vehicle = vehicle}, by_item[use.item], R.USE_DURATION - use.remaining, mo)
            end
          end
        end
      end
    end
  end)
end
return def
