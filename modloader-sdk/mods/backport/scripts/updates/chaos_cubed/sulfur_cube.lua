-- Java 26.2 sulfur cube (SulfurCube / AbstractCubeMob, 26.3 jar): a bouncy cube mob that swallows a block and then plays like a ball. Java's own model (SulfurCubeModel /
-- SmallSulfurCubeModel boxes, one picture here for the outer and inner halves), pictures and sounds (private builds import them from your own game files: tools/import_java_art.py,
-- tools/import_java_sounds.py) and the twelve archetypes of data/minecraft/sulfur_cube_archetype with their item tags (tools/gen_sulfur_cube.py -> lib/sulfur_cube_data.lua).
-- Rules (lib/sulfur_cube.lua, every number the jar's): adult size 2 (box 0.98, 8 health, speed 0.4), baby size 1 (0.49, 4 health, speed 0.3, grows in 24000 ticks; slime balls speed it up);
-- an adult swallows one block item (hold it out / right click) and the block's archetype sets its attributes (bounciness, friction, air drag, knockback resistance), whether it floats,
-- its knockback, push and hit sounds, a TNT cube explodes after 120 ticks (power 3; flint and steel / fire charge / fire / a redstone signal / an explosion prime it), a magma block cube
-- burns what it touches; shears take the block back; an empty bucket picks the cube up (sulfur cube bucket); a dead adult leaves two babies and its block. A cube holding a block takes
-- no damage from the damage types of tag sulfur_cube_with_block_immune_to and is knocked about by SulfurCube.knockback instead; players push it (playerPush); it moves by the archetype's
-- friction and bounce (LivingEntity.travelInAir + Entity.restituteMovementAfterCollisions applied on top of the game's own physics), a buoyant block floats it at the surface.
-- Base mob: the 1.95 slime class with the native "java:sulfur_cube" behaviour (modules/entities195/sulfurcube195.inc): the stock slime's own hop AI (random direction, jump delay), the exact box
-- (0.49 x size: 0.98 adult, 0.49 baby, server and client), no split into stock slimes, no Peaceful removal, no contact damage, no target; a cube that holds a block has speed 0 and does not hop
-- (SulfurCube.collectEquipmentChanges). Slime size 2 is the adult, 1 the baby (the script writes the size and the health, Java's 4 x size).
-- Not exact: no natural spawn (Java: sulfur caves only, and that biome is not in the game); dropped items are not walked to and picked up (right click or hold the item out); no Java
-- sulfur_cube_goo particles (the slime's); the inner picture does not show WHICH block is inside (one picture), no fuse swell / flash, no yaw snap to 90 degrees while it holds a block, no
-- dispenser equip, no leash, no baby / adult hurt sound difference.
local art = require("art.items")
local L = require("lib.sulfur_cube")
local KEY, BUCKET = "backport:sulfur_cube", "backport:sulfur_cube_bucket"

local def = {
  id = "sulfur_cube", update = "chaos_cubed", java = "26.2", title = "Sulfur cube", default = true,
  textures = {{key = BUCKET, atlas = "items", art = art.sulfur_cube_bucket}},
  items = {{key = BUCKET, name = "Bucket of Sulfur Cube", texture = BUCKET, max_stack = 1, creative_tab = "minecraft:misc"}},
  entities = {
    {key = KEY, name = "Sulfur Cube", no_name_tag = true, base_mob = "minecraft:slime", behaviour = "java:sulfur_cube", model = "sulfur_cube", category = 1, spawn_egg = true,
     max_health_milli = 8000, move_speed_milli = 400, eye_height_milli = 350,
     sound_ambient = "backport:silence#entity.slime.ambient", sound_hurt = "backport:sulfur_cube_hurt#entity.slime.hurt", sound_death = "backport:sulfur_cube_death#entity.slime.death",
     drops = {{item = "minecraft:dirt", min = 0, max = 0, chance_percent = 0}}},   -- Java's loot table has no pool: the block it holds is its drop
  },
}
def.ADULT, def.BABY = L.ADULT_SIZE, L.BABY_SIZE
def.PRIME_FLINT = {"minecraft:flint_and_steel", "minecraft:fireball"}   -- the 1.95 names of Items.FLINT_AND_STEEL / FIRE_CHARGE

-- ---------------------------------------------------------------------------------------------------------------- pure rules
-- SulfurCube.shear / equipItem results as a table: what happens to the item inside
function def.swallow(state, held_key, held_aux)
  if state.baby then return nil end
  local arch = L.archetype_of(held_key, held_aux)
  if not arch then return nil end
  local new = held_key .. "|" .. (held_aux or 0)
  if state.item and state.item == new then return nil end
  return {item = new, archetype = arch, drop = state.item}
end
-- pure: does the nearest item (squared distance) touch the cube's pickup box (Mob.aiStep: the box grown by 1 block horizontally; the cube is 0.98 wide: 1.49 from its centre)
function def.touches(d2) return d2 <= 1.6 * 1.6 + 0.75 end
function def.split_babies(state) return state.baby and 0 or L.split_count(state.fuse and state.fuse >= 0) end

-- ---------------------------------------------------------------------------------------------------------------- the game side
function def.behaviour(ctx)
  local MS = require("lib.model_state")
  MS.setup(ctx)
  local ED = require("lib.entity_data")
  local TG = require("lib.etags")
  local cubes, identified, ids = {}, {}, nil   -- handle -> state; handle -> bool; resolved item ids
  local function resolve()
    if ids then return ids end
    ids = {by_id = {}, shears = lce.resolve_item("minecraft:shears"), bucket = lce.resolve_item("minecraft:bucket"), flint = lce.resolve_item("minecraft:flint_and_steel"),
           fire_charge = lce.resolve_item("minecraft:fireball"), slime_ball = lce.resolve_item("minecraft:slime_ball"), my_bucket = lce.resolve_item(BUCKET)}
    for spec in pairs(L.D.items) do
      local k, aux = spec:match("^(.-)|(%d+)$")
      local id = k and lce.resolve_item(k)
      if id and id > 0 then
        local t = ids.by_id[id] or {}
        t[tonumber(aux)] = {arch = L.D.items[spec], spec = spec}
        ids.by_id[id] = t
      end
    end
    return ids
  end
  local function archetype_of_id(item_id, aux)
    local t = resolve().by_id[item_id]
    local row = t and t[aux or 0]
    return row and row.arch, row and row.spec
  end
  local function is_cube(src, x, y, z)
    local v = identified[src]
    if v ~= nil then return v end
    if lce.world and lce.world.nearby then
      for _, n in ipairs(lce.world.nearby(x, y, z, 24, 32) or {}) do if n.entity == src then v = n.key == KEY end end
    end
    if v ~= nil then identified[src] = v end
    return v
  end
  local function forget(e) if e.entity then cubes[e.entity], identified[e.entity] = nil, nil end end
  ctx.on("EntityDespawn", forget)
  ctx.on("WorldUnload", function() cubes, identified, ids = {}, {}, nil end)
  local function held(p)
    local ps = lce.player.state(p)
    if not ps then return nil end
    local slot = ps.selected_slot
    local s = slot and lce.player.get_slot(p, slot)
    return s, slot, ps
  end
  local function survival(ps) return ps and ps.gamemode ~= 1 end

  -- the state of one cube, loaded from its saved tags the first time it is seen
  local function state_of(e)
    local s = cubes[e.entity]
    if s then return s end
    local age = tonumber(TG.get(e.entity, "sc_age") or "") or 0   -- ticks until adult (negative), 0 = adult: a slime has no age of its own
    local item = TG.get(e.entity, "sc_item")
    local fuse = tonumber(TG.get(e.entity, "sc_fuse") or "")
    s = {tick = 0, baby = age < 0, item = item, archetype = item and L.D.items[item] or nil, fuse = fuse or -1, pickup = tonumber(TG.get(e.entity, "sc_pickup") or "") or 0,
         push_cd = 0, squish = 0.0, target_squish = 0.0, was_ground = false, v = nil, last = nil, age = age, shown_factor = nil, level = e.level}
    s.profile = L.profile(s.archetype)
    cubes[e.entity] = s
    if item and lce.entity.set_attribute then pcall(lce.entity.set_attribute, e.entity, "movement_speed", 0.0) end   -- a loaded cube with a block stands still
    return s
  end
  local function write_size(handle, baby)   -- the engine slime size (Size = size - 1), Java's health 4 x size and speed 0.2 + 0.1 x size
    local size = baby and def.BABY or def.ADULT
    pcall(lce.nbt.merge, handle, "{Size:" .. (size - 1) .. "}")
    if lce.entity.set_attribute then
      pcall(lce.entity.set_attribute, handle, "max_health", L.max_health(size))
      pcall(lce.entity.set_attribute, handle, "movement_speed", L.movement_speed(size))
    end
    pcall(lce.nbt.merge, handle, string.format("{Health:%d.0f}", L.max_health(size)))
  end
  local function make_baby(handle, age)   -- a baby cube: size 1 for `age` ticks (negative)
    write_size(handle, true)
    TG.set(handle, "sc_age", age)
    if cubes[handle] then cubes[handle].baby, cubes[handle].age = true, age end
  end
  def.read_item = function(handle)   -- the stack of a dropped item entity: {archetype, spec, count, delay}
    local function nb(path) local ok, v = pcall(lce.entity_nbt_get, handle, path); return ok and v or nil end
    local id, aux, count = nb("Item/id"), nb("Item/Damage"), nb("Item/Count")
    if type(id) ~= "number" or id <= 0 then return nil end
    local arch, spec = archetype_of_id(id, type(aux) == "number" and aux or 0)
    if not arch then return nil end
    local delay = nb("PickupDelay")
    return {archetype = arch, spec = spec, count = type(count) == "number" and count or 1, delay = type(delay) == "number" and delay or 0}
  end
  local function set_item(e, s, item)
    s.item = item
    s.archetype = item and L.D.items[item] or nil
    s.profile = L.profile(s.archetype)
    TG.set(e.entity, "sc_item", item)
    if lce.entity.set_attribute then pcall(lce.entity.set_attribute, e.entity, "movement_speed", item and 0.0 or L.movement_speed(s.baby and def.BABY or def.ADULT)) end   -- setSpeed(0) with a block
    if lce.entity.set_attribute then
      pcall(lce.entity.set_attribute, e.entity, "knockback_resistance", s.profile.attributes.knockback_resistance)
    end
  end
  local function sound(level, x, y, z, name, variants)
    if lce.play_sound then pcall(lce.play_sound, level, math.floor(x), math.floor(y), math.floor(z), "backport:" .. name .. "_" .. math.random(1, variants or 3)) end
  end
  local function item_key(spec) return (spec:match("^(.-)|")) end
  local function drop_block(level, x, y, z, spec)   -- SulfurCube.shear / dropWhenKilled: the swallowed stack comes out at the cube
    if not spec then return end
    local k, aux = spec:match("^(.-)|(%d+)$")
    aux = tonumber(aux) or 0
    if aux ~= 0 and lce.container and lce.container.drop then pcall(lce.container.drop, math.floor(x), math.floor(y), math.floor(z), lce.resolve_item(k), aux, 1)
    elseif lce.drop_item then pcall(lce.drop_item, level, math.floor(x), math.floor(y), math.floor(z), k, 1) end
  end
  local function prime(e, s, imminent)
    local p = s.profile
    if not p.explosion then return false end
    local f = L.prime({explosion = p.explosion, alive = true, fuse = s.fuse, tnt_explodes = true}, imminent, function(n) return math.random(0, n - 1) end)
    if not f then return false end
    s.fuse = f
    TG.set(e.entity, "sc_fuse", f)
    if lce.play_sound then pcall(lce.play_sound, e.level, math.floor(e.x), math.floor(e.y), math.floor(e.z), "random.fuse") end   -- SoundEvents.TNT_PRIMED: the 1.95 fuse hiss
    return true
  end

  ctx.on("EntityTick", function(e)
    if not ctx.live() or not e.entity or not is_cube(e.entity, e.x, e.y, e.z) then return end
    local s = state_of(e)
    s.level = e.level
    s.tick = s.tick + 1
    local p = s.profile
    -- a baby grows up when its age reaches 0 (AgeableMob.ageBoundaryReached -> setSize(2, true)); the age is saved every 200 ticks
    if s.baby then
      s.age = s.age + 1
      if s.age >= 0 then
        s.baby, s.age = false, 0
        TG.set(e.entity, "sc_age", nil)
        write_size(e.entity, false)
      elseif s.tick % 200 == 0 then TG.set(e.entity, "sc_age", s.age) end
    end
    if s.pickup > 0 then s.pickup = s.pickup - 1 end
    if s.push_cd > 0 then s.push_cd = s.push_cd - 1 end
    -- the fuse (tickFuse): explodes at 0
    if s.fuse > 0 then
      s.fuse = s.fuse - 1
      if s.fuse == 0 then
        pcall(lce.entity.despawn, e.entity)
        if lce.explode and p.explosion then pcall(lce.explode, e.level, e.x, e.y + 0.0625, e.z, p.explosion.power, p.explosion.causes_fire, true) end
        cubes[e.entity] = nil
        return
      end
    end
    -- primeWhenOnPoweredPosition
    if p.explosion and s.fuse < 0 and lce.world and lce.world.redstone then
      local ok, power = pcall(lce.world.redstone, math.floor(e.x), math.floor(e.y), math.floor(e.z))
      if ok and power and power > 0 then prime(e, s, false) end
    end
    -- movement
    local pos = {e.x, e.y, e.z}
    if lce.entity.get_motion and lce.set_motion then
      local mx, my, mz = lce.entity.get_motion(e.entity)
      if mx then
        if s.item then
          if s.v and s.last then
            local dx, dy, dz = pos[1] - s.last[1], pos[2] - s.last[2], pos[3] - s.last[3]
            local c = {x = math.abs(dx - s.v[1]) > 1e-4 and s.v[1] ~= 0, y = math.abs(dy - s.v[2]) > 1e-4 and s.v[2] ~= 0, z = math.abs(dz - s.v[3]) > 1e-4 and s.v[3] ~= 0}
            c.below = c.y and s.v[2] < 0
            local a = p.attributes
            local nx, ny, nz = L.java_motion(s.v, {mx, my, mz}, c, {
              bounciness = a.bounciness, friction_modifier = a.friction_modifier, air_drag_modifier = a.air_drag_modifier, gravity = L.GRAVITY,
              on_ground = s.was_ground, engine_on_ground = c.below or (s.was_ground and not c.y), block_friction = 0.6, block_bounciness = 0.0,
              moved_fraction = (s.v[2] ~= 0) and (dy / s.v[2]) or 0.0})
            s.was_ground = c.below or (s.was_ground and not c.y and math.abs(my) < 0.0785)
            mx, my, mz = nx, ny, nz
            pcall(lce.set_motion, e.entity, mx, my, mz)
          end
          s.v = {mx, my, mz}
          -- a buoyant block floats the cube at the surface (travelInFluid)
          if p.buoyant and lce.get_block then
            local b = lce.get_block(e.level, math.floor(e.x), math.floor(e.y + 0.1), math.floor(e.z))
            local id = b and (b & 0xfff) or 0
            if id == 8 or id == 9 or id == 10 or id == 11 then
              local dy = L.fluid_float(s.tick, 1.0, L.fluid_jump_threshold(s.baby and L.height(1) or L.height(2)))
              if dy > 0 then s.v[2] = s.v[2] + dy; pcall(lce.set_motion, e.entity, s.v[1], s.v[2], s.v[3]) end
            end
          end
        end
      end
    end
    -- SulfurCubeSearchForItemsGoal / Mob pickup: an adult without a block (and not for 100 ticks after a shear) goes for a swallowable item within 8 blocks and takes one that touches it
    if not s.item and not s.baby and s.pickup <= 0 and s.tick % 5 == 0 and lce.world and lce.world.nearby and lce.entity_nbt_get then
      local best, bd
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, L.SEARCH_RADIUS, 24) or {}) do
        if not n.living and not n.player and n.entity ~= e.entity and (n.key == "minecraft:item" or n.key == "item" or n.key == "Item") then
          local c = def.read_item(n.entity)
          if c and c.archetype and c.delay <= 0 then
            local d = (n.x - e.x) ^ 2 + (n.y - e.y) ^ 2 + (n.z - e.z) ^ 2
            if not bd or d < bd then best, bd = {n = n, c = c}, d end
          end
        end
      end
      local aggressive = best and not def.touches(bd) and 1 or 0   -- searching: the move control's jump delay is a third (native getJumpDelay reads model state 1)
      if s.agg ~= aggressive and lce.entity.set_state then s.agg = aggressive; pcall(lce.entity.set_state, e.entity, aggressive) end
      if best then
        if def.touches(bd) then
          local c = best.c
          if c.count > 1 then pcall(lce.nbt.merge, best.n.entity, string.format("{Item:{Count:%db}}", c.count - 1)) else pcall(lce.entity.despawn, best.n.entity) end
          set_item(e, s, c.spec)
          sound(e.level, e.x, e.y, e.z, "sulfur_cube_absorb", 2)
        elseif lce.entity.move_to then pcall(lce.entity.move_to, e.entity, best.n.x, best.n.y, best.n.z, 1.0) end
      end
    end
    -- squish for the model (AbstractCubeMob.tick)
    if not s.item then
      local on_ground = s.last ~= nil and math.abs(pos[2] - s.last[2]) < 1e-3
      s.squish, s.target_squish = L.squish_tick(s.squish, s.target_squish, on_ground, s.was_ground_squish or false)
      s.was_ground_squish = on_ground
      local ss = s.squish / ((s.baby and def.BABY or def.ADULT) * 0.5 + 1.0)
      local f = math.floor(math.max(0, math.min(1, ss + 0.5)) * 255 + 0.5)
      if f ~= s.shown_factor then s.shown_factor = f; MS.factor(e.entity, 0, f / 255) end
    elseif s.shown_factor ~= 128 then
      s.shown_factor = 128; MS.factor(e.entity, 0, 0.5)   -- no squish with a block inside (ss = 0)
    end
    s.last = pos
    -- hot block: contact damage to what it touches (applyContactDamage; the engine's own hurt delay keeps it to once in 10 ticks)
    if p.contact_damage and s.tick % 10 == 0 and lce.world and lce.world.nearby and lce.damage_entity then
      for _, n in ipairs(lce.world.nearby(e.x, e.y, e.z, 1.2, 8) or {}) do
        if n.entity ~= e.entity and n.living and n.key ~= KEY then pcall(lce.damage_entity, n.entity, p.contact_damage.amount) end
      end
    end
    -- a player pushes it (playerTouch -> playerPush)
    if s.item and lce.player and lce.player.list then
      for _, pl in ipairs(lce.player.list() or {}) do
        local ps = lce.player.state(pl)
        if ps and ps.alive ~= false and ps.gamemode ~= 3 then
          local dx, dz = e.x - ps.x, e.z - ps.z
          if dx * dx + dz * dz < L.PUSH_DISTANCE * L.PUSH_DISTANCE then
            local size = s.baby and def.BABY or def.ADULT
            local pushed = L.player_push({dx = dx, dz = dz, pusher_y = ps.y, pusher_height = 1.8, cube_y = e.y, cube_height = L.height(size), riding = ps.riding,
              speed = s.last_player_speed and math.sqrt((ps.x - s.last_player_speed[1]) ^ 2 + (ps.z - s.last_player_speed[2]) ^ 2) or 0.0, on_ground = s.was_ground,
              knockback_resistance = p.attributes.knockback_resistance, threshold = p.sound.push_threshold, cooldown = p.sound.push_cooldown, cooldown_left = s.push_cd})
            s.last_player_speed = {ps.x, ps.z}
            if pushed then
              s.v = s.v or {0, 0, 0}
              s.v = {s.v[1] + pushed[1], s.v[2] + pushed[2], s.v[3] + pushed[3]}
              pcall(lce.set_motion, e.entity, s.v[1], s.v[2], s.v[3])
              if pushed[4] then
                s.push_cd = pushed[5]
                sound(e.level, e.x, e.y, e.z, "sulfur_cube_" .. s.archetype .. "_push")
              end
              if p.contact_damage and lce.damage_entity then pcall(lce.damage_entity, pl, p.contact_damage.amount) end
            end
          end
        end
      end
    end
  end)

  -- hurt: a cube with a block is immune to most damage types and is knocked about instead; fire / explosions prime TNT
  ctx.on("EntityDamage", function(e)
    if not ctx.live() or not e.entity or not is_cube(e.entity, e.x, e.y, e.z) then return end
    local s = cubes[e.entity]
    if not s or not s.item then return end
    local p = s.profile
    if p.explosion and s.fuse < 0 then
      local why = L.prime_trigger(e.fire, e.projectile and e.fire, e.explosion)
      if why then prime({entity = e.entity, level = e.level, x = e.x, y = e.y, z = e.z}, s, why == "explosion") end
    end
    local immune = e.explosion or e.projectile or e.attacker ~= nil or (not e.fire and not e.magic and not e.bypass_armor)
    if immune then
      if e.attacker and lce.player and lce.player.state then
        local ps = lce.player.state(e.attacker)
        if ps and ps.yaw then
          local yaw, pitch = math.rad(ps.yaw), math.rad(ps.pitch or 0)
          local look = {-math.sin(yaw) * math.cos(pitch), -math.sin(pitch), math.cos(yaw) * math.cos(pitch)}
          local size = s.baby and def.BABY or def.ADULT
          local h = L.height(size)
          local dx, dy, dz = L.knockback({xd = e.x + 0.5 - ps.x, zd = e.z + 0.5 - ps.z, attacker_eye = {ps.x, ps.y + 1.62, ps.z}, attacker_look = look, attacker_pos = {ps.x, ps.y, ps.z},
            target_center = {e.x + 0.5, e.y + h / 2, e.z + 0.5}, target_pos = {e.x + 0.5, e.y, e.z + 0.5}, height = h, horizontal_power = p.knockback[1], vertical_power = p.knockback[2],
            damage = (e.amount_milli or e.damage or 1000) / 1000.0, from_effect = false, power = 0, knockback_resistance = p.attributes.knockback_resistance})
          local mx, my, mz = lce.entity.get_motion(e.entity)
          if mx then pcall(lce.set_motion, e.entity, mx + dx, my + dy, mz + dz) end
          sound(e.level, e.x, e.y, e.z, "sulfur_cube_" .. s.archetype .. "_hit")
        end
      end
      return true
    end
  end)

  ctx.on("EntityDeath", function(e)
    if not e.entity then return end
    local s = cubes[e.entity]
    if s then
      drop_block(e.level, e.x, e.y, e.z, s.item)
      if not s.baby and lce.spawn_entity then
        for _, off in ipairs(L.split_offsets(L.width(def.ADULT), def.split_babies(s))) do
          local st, baby = lce.spawn_entity(e.level, KEY, math.floor(e.x + off[1]), math.floor(e.y + 0.5), math.floor(e.z + off[2]))
          if st == 0 and baby then make_baby(baby, L.BABY_AGE) end
        end
      end
    end
    cubes[e.entity], identified[e.entity] = nil, nil
  end)

  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or e.type ~= "slime" or not is_cube(e.entity, e.x, e.y, e.z) then return end
    if ED.get(e.entity, "sc_init") then state_of(e); return end   -- a loaded cube keeps its saved size and health
    ED.set(e.entity, "sc_init", true)
    write_size(e.entity, false)   -- a fresh spawn is an adult (SulfurCube.setSpawnSize); a baby is made by the caller right after
    state_of(e)
  end)

  -- right click
  ctx.on("EntityInteract", function(e)
    if not ctx.live() or not e.entity or not e.attacker or not is_cube(e.entity, e.x, e.y, e.z) then return end
    local s = state_of({entity = e.entity, level = e.level, x = e.x, y = e.y, z = e.z})
    local stack, slot, ps = held(e.attacker)
    local creative = not survival(ps)
    local id = stack and stack.item_id or 0
    local r = resolve()
    local at = {level = e.level, x = e.x + 0.5, y = e.y + 0.5, z = e.z + 0.5}
    if s.baby then   -- slime balls speed a baby up (SulfurCube.mobInteract: ageUp(getSpeedUpSecondsWhenFeeding(-age)))
      if id == r.slime_ball and id > 0 then
        local age = s.age
        if age < 0 then
          if not creative and lce.consume_held_item then lce.consume_held_item(e.attacker, 1) end
          s.age = L.age_up(age, L.ageup_seconds_when_feeding(-age)); TG.set(e.entity, "sc_age", s.age)
          sound(e.level, e.x, e.y, e.z, "small_sulfur_cube_eat", 2)
        end
      end
      return true
    end
    if s.fuse >= 0 then return true end
    -- flint and steel / fire charge on a cube that holds TNT
    if s.profile.explosion and (id == r.flint or id == r.fire_charge) and id > 0 then
      if prime({entity = e.entity, level = e.level, x = e.x, y = e.y, z = e.z}, s, false) then
        if id == r.flint then if not creative and lce.damage_held_item then lce.damage_held_item(e.attacker, 1) end
        elseif not creative and lce.consume_held_item then lce.consume_held_item(e.attacker, 1) end
      end
      return true
    end
    -- shears: the block comes out
    if id == r.shears and id > 0 and s.item then
      drop_block(e.level, e.x, e.y + 0.5, e.z, s.item)
      set_item(e, s, nil)
      s.pickup = L.PICKUP_TIMER
      TG.set(e.entity, "sc_pickup", s.pickup)
      if lce.damage_held_item and not creative then lce.damage_held_item(e.attacker, 1) end
      sound(e.level, e.x, e.y, e.z, "sulfur_cube_eject", 2)
      return true
    end
    -- swallow a block (equipItem)
    local arch, spec = nil, nil
    if id > 0 then arch, spec = archetype_of_id(id, stack.aux or 0) end
    if arch then
      local res = def.swallow(s, item_key(spec), tonumber(spec:match("|(%d+)$")))
      if res then
        if res.drop then drop_block(e.level, e.x, e.y + 0.5, e.z, res.drop) end
        set_item(e, s, res.item)
        if not creative and lce.consume_held_item then lce.consume_held_item(e.attacker, 1) end
        sound(e.level, e.x, e.y, e.z, "sulfur_cube_absorb", 2)
      end
      return true
    end
    -- an empty bucket picks the cube up
    if id == r.bucket and id > 0 then
      local data = string.format("{SulfurCube:{item:\"%s\",baby:%d}}", s.item or "", s.baby and 1 or 0)
      if stack.count == 1 and lce.player.set_slot(e.attacker, slot, BUCKET, 1, 0) == 0 then
        pcall(lce.nbt.merge, {player = e.attacker, slot = slot}, data)
      elseif lce.give_item then
        if lce.consume_held_item and not creative then lce.consume_held_item(e.attacker, 1) end
        lce.give_item(e.attacker, BUCKET, 1)
      end
      sound(e.level, e.x, e.y, e.z, "sulfur_cube_bucket_fill")
      pcall(lce.entity.despawn, e.entity)
      return true
    end
    return true
  end)

  -- an emptied bucket: the cube comes back with what it held
  ctx.on("ItemUseOn", function(e)
    if not ctx.live() then return end
    local r = resolve()
    if not r.my_bucket or e.item_id ~= r.my_bucket or not e.face or e.face < 0 or e.face > 5 then return end
    local STEP = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}
    local st = STEP[e.face + 1]
    local x, y, z = e.x + st[1], e.y + st[2], e.z + st[3]
    local _, slot, ps = held(e.player)
    local tag = slot and lce.nbt and lce.nbt.get and select(2, pcall(lce.nbt.get, {player = e.player, slot = slot}, "SulfurCube")) or nil
    local status, handle = lce.spawn_entity(e.level, KEY, x, y, z)
    if status == 0 and handle then
      local item = type(tag) == "string" and tag:match('item:"([^"]*)"') or nil
      local baby = type(tag) == "string" and tag:match("baby:(%d)") == "1"
      if baby then make_baby(handle, L.BABY_AGE) end
      if item and item ~= "" then
        TG.set(handle, "sc_item", item)
      end
      sound(e.level, x, y, z, "sulfur_cube_bucket_empty")
    end
    if survival(ps) then lce.player.set_slot(e.player, slot, "minecraft:bucket", 1, 0) end
    return true
  end)
end
return def
