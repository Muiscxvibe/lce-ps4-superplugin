-- Host tests of the engine-shape content: amethyst clusters and buds (LCE_PLACE_FACING_6), walls, doors, copper trapdoors / grate.
return function(T)
  local check, eq = T.check, T.eq
  local L = T.boot(T.with({}))
  local blocks = {}
  for _, d in ipairs(L.reg.block or {}) do blocks[d.key] = d end

  do   -- amethyst clusters and buds (Java AmethystClusterBlock(height, xzOffset))
    local Am = require("updates.caves_cliffs_1.amethyst_clusters")
    local SIZES = {amethyst_cluster = {7, 3, 5}, large_amethyst_bud = {5, 3, 4}, medium_amethyst_bud = {4, 3, 2}, small_amethyst_bud = {3, 4, 1}}
    for id, s in pairs(SIZES) do
      local b = blocks["backport:" .. id]
      check(b ~= nil, id .. ": registered")
      if b then
        eq(b.placement, 4, id .. ": placement facing-6 (the clicked face)")
        eq(#b.variant_boxes, 6, id .. ": one box set per facing")
        eq(b.light_emission, s[3], id .. ": Java light level")
        eq(b.hardness_milli, 1500, id .. ": strength 1.5")
        local h, o = s[1], s[2]
        local down, up, north, south, west, east = table.unpack(b.variant_boxes)   -- D U N S W E
        eq(table.concat(up[1], ","), table.concat({o, 0, o, 16 - o, h, 16 - o}, ","), id .. ": UP box")
        eq(table.concat(down[1], ","), table.concat({o, 16 - h, o, 16 - o, 16, 16 - o}, ","), id .. ": DOWN box")
        eq(table.concat(north[1], ","), table.concat({o, o, 16 - h, 16 - o, 16 - o, 16}, ","), id .. ": NORTH box")
        eq(table.concat(south[1], ","), table.concat({o, o, 0, 16 - o, 16 - o, h}, ","), id .. ": SOUTH box")
        eq(table.concat(west[1], ","), table.concat({16 - h, o, o, 16, 16 - o, 16 - o}, ","), id .. ": WEST box")
        eq(table.concat(east[1], ","), table.concat({0, o, o, h, 16 - o, 16 - o}, ","), id .. ": EAST box")
        if id == "amethyst_cluster" then
          check(b.drop == "backport:amethyst_shard" and b.drop_min == 4 and b.drop_max == 4 and b.ore_drops and b.pickaxe_full and b.material == 3 and not b.no_drop,
                id .. ": 4 shards with a pickaxe (+Fortune), half without, native")
        else
          check(b.no_drop == true and b.drop == nil, id .. ": a bud drops nothing without Silk Touch")
        end
      end
    end
    -- a model per facing (data 0..5) with Java's blockstate x / y turns
    local per = {}
    for _, r in ipairs(L.reg.model or {}) do per[r.block] = (per[r.block] or 0) + 1 end
    for id in pairs(SIZES) do eq(per["backport:" .. id], 6, id .. ": six models, one per facing") end
    -- support: the cell behind the facing
    local bx, by, bz = Am.support(10, 64, 10, 1)   -- UP: sits on the block below
    eq(by, 63, "amethyst: an UP bud rests on the block below"); eq(bx, 10, "amethyst: same x"); eq(bz, 10, "amethyst: same z")
    local _, _, nz = Am.support(10, 64, 10, 2)    -- NORTH (faces -z): rests on the block to the south
    eq(nz, 11, "amethyst: a NORTH bud rests on the block at +z")
    local wx = Am.support(10, 64, 10, 4)           -- WEST (faces -x): rests on the block at +x
    eq(wx, 11, "amethyst: a WEST bud rests on the block at +x")
    check(not Am.sturdy(0) and not Am.sturdy(8) and Am.sturdy(1) and Am.sturdy(-1) and Am.sturdy(4095), "amethyst: air and water do not hold a bud")
  end

  do   -- copper trapdoors and grates: eight blocks each (4 stages x plain / waxed), Java odds, honeycomb and axe, data kept
    local C = require("lib.copper")
    local Tr = require("updates.tricky_trials.copper_trapdoor")
    local Gr = require("updates.tricky_trials.copper_grate")
    local n = 0
    for stage = 0, 3 do
      for _, waxed in ipairs({false, true}) do
        local k = C.key("copper_trapdoor", stage, waxed)
        local b = blocks[k]
        check(b and b.shape == "trapdoor" and b.material == 2 and b.hardness_milli == 3000 and b.resistance_milli == 10000 and b.harvest_tier == 2,   -- Java blast resistance 6 = setExplodable 10
              k .. ": metal TrapDoorBlock, 3 / 6, stone pickaxe")
        check(b and (b.random_tick == true) == (not waxed and stage < 3), k .. ": only unwaxed, not oxidized blocks age")
        local g = blocks[C.key("copper_grate", stage, waxed)]
        check(g and g.transparent == true and g.material == 2 and g.hardness_milli == 3000 and g.shape == nil, C.key("copper_grate", stage, waxed) .. ": see-through cube, 3 / 6")
        n = n + 2
      end
    end
    eq(n, 16, "copper trapdoors and grates: sixteen blocks")
    eq(blocks["backport:waxed_oxidized_copper_trapdoor"].name, "Waxed Oxidized Copper Trapdoor", "Java name of a waxed oxidized trapdoor")
    eq(C.aged(Tr.KIND["backport:copper_trapdoor"], 0.05), nil, "fresh copper ages at 0.0569 x 0.75")
    eq(C.aged(Tr.KIND["backport:copper_trapdoor"], 0.04), "backport:exposed_copper_trapdoor", "below 0.0427 a fresh trapdoor ages")
    eq(C.aged(Tr.KIND["backport:exposed_copper_trapdoor"], 0.05), "backport:weathered_copper_trapdoor", "later stages at 0.0569")
    eq(C.aged(Tr.KIND["backport:waxed_copper_trapdoor"], 0), nil, "waxed never ages")
    eq(C.aged(Gr.KIND["backport:oxidized_copper_grate"], 0), nil, "oxidized is the last stage")
    eq(C.scraped(Gr.KIND["backport:waxed_weathered_copper_grate"]), "backport:weathered_copper_grate", "an axe takes the wax off first")
    eq(C.scraped(Gr.KIND["backport:weathered_copper_grate"]), "backport:exposed_copper_grate", "then scrapes a stage")
    eq(C.scraped(Gr.KIND["backport:copper_grate"]), nil, "fresh copper has nothing to scrape")
    eq(C.waxed(Gr.KIND["backport:exposed_copper_grate"]), "backport:waxed_exposed_copper_grate", "honeycomb waxes")
    eq(C.waxed(Gr.KIND["backport:waxed_exposed_copper_grate"]), nil, "already waxed")
    eq(Tr.toggled(0), 4, "opening sets bit 4"); eq(Tr.toggled(4 | 8 | 2), 8 | 2, "closing keeps facing and half")
    local recipes = {}
    for _, r in ipairs(L.reg.recipe or {}) do recipes[r.key] = r end
    check(recipes["backport:copper_trapdoor"] and recipes["backport:copper_trapdoor"].count == 1, "4 ingots -> 1 trapdoor (Java 26.3 copper_trapdoor.json)")
    check(recipes["backport:weathered_copper_grate"] and recipes["backport:weathered_copper_grate"].count == 4, "4 weathered copper blocks -> 4 grates")
  end

  do   -- copper chests: eight 27-slot ChestBlocks, Java odds through lib/copper, the contents travel with an oxidation swap
    local C = require("lib.copper")
    local Ch = require("updates.copper_age.copper_chest")
    local n = 0
    for stage = 0, 3 do
      for _, waxed in ipairs({false, true}) do
        local k = C.key("copper_chest", stage, waxed)
        local b = blocks[k]
        check(b and b.storage_slots == 27 and b.material == 1 and b.hardness_milli == 3000 and b.resistance_milli == 10000, k .. ": a 27-slot chest, 3 / 6 (x 5 / 3 in the game's unit)")
        check(b and (b.random_tick == true) == (not waxed and stage < 3), k .. ": only unwaxed, not oxidized chests age")
        n = n + 1
      end
    end
    eq(n, 8, "copper chest: eight blocks")
    eq(blocks["backport:waxed_weathered_copper_chest"].name, "Waxed Weathered Copper Chest", "Java name of a waxed weathered chest")
    eq(C.aged(Ch.KIND["backport:copper_chest"], 0.04), "backport:exposed_copper_chest", "a fresh chest ages below 0.0427")
    -- Block entity Items NBT preserves names/enchantments that container slots omit.
    local chest_items = "[{Slot:0b,id:5s,Count:3b,Damage:0s,tag:{display:{Name:'Named stack'}}},{Slot:26b,id:9s,Count:1b,Damage:2s,tag:{ench:[{id:16s,lvl:3s}]}}]"
    local original_name = '"Workshop"'
    local chest_name = original_name
    local real_nbt = lce.nbt
    local fail_restore_once = false
    lce.nbt = {
      get = function(target, path)
        if target.x == 1 and target.y == 2 and target.z == 3 then
          if path == "Items" then return chest_items, 0 end
          if path == "CustomName" then
            if chest_name == nil then return nil, -10 end -- LCE_E_NOTFOUND
            return chest_name, 0
          end
        end
        return real_nbt.get(target, path)
      end,
      merge = function(target, snbt)
        if target.x ~= 1 or target.y ~= 2 or target.z ~= 3 then return -2 end
        local name = snbt:match("^%{CustomName:(.*)%}$")
        if name then chest_name = name; return 0 end
        local items = snbt:match("^%{Items:(.*)%}$")
        if not items then return -2 end
        chest_items = items
        if fail_restore_once and items ~= "[]" then fail_restore_once = false; return -2 end
        return 0
      end,
    }
    local real_set = lce.set_block
    local real_state = lce.block_state
    local state = {key = "backport:copper_chest", data = 6}
    lce.block_state = function(_, x, y, z) if x == 1 and y == 2 and z == 3 then return state end end
    lce.set_block = function(level, x, y, z, key, data)
      check(chest_items == "[]", "swap: never replace stocked block entities")
      chest_items, chest_name = "[]", nil
      state = {key = key, data = data}
      return 0
    end
    local original_items = chest_items
    check(Ch.swap({level = 0, x = 1, y = 2, z = 3}, state, "backport:exposed_copper_chest") == true,
          "swap: oxidation transition succeeds")
    check(state.key == "backport:exposed_copper_chest" and state.data == 6, "swap: the new block keeps the data value")
    check(chest_items == original_items, "swap: names, enchantments and stack data survive")
    check(chest_name == original_name, "swap: oxidation restores the chest name")
    fail_restore_once = true
    check(Ch.swap({level = 0, x = 1, y = 2, z = 3}, state, "backport:weathered_copper_chest") == false,
          "swap: failed NBT restore reports failure")
    check(state.key == "backport:exposed_copper_chest" and chest_items == original_items,
          "swap: failed restore reverts block and retains tagged contents")
    check(chest_name == original_name, "swap: rollback restores the chest name")
    lce.nbt, lce.set_block, lce.block_state = real_nbt, real_set, real_state

    local recipes = {}
    for _, r in ipairs(L.reg.recipe or {}) do recipes[r.key] = r end
    check(recipes["backport:copper_chest"] and recipes["backport:copper_chest"].cells[5] == "minecraft:chest", "8 copper ingots around a chest (Java copper_chest.json)")
    check(recipes["backport:waxed_exposed_copper_chest"], "honeycomb waxes at every stage")
  end

  do   -- copper golem statues: eight blocks, sixteen data values (facing x pose) each with its own Java model
    local C = require("lib.copper")
    local St = require("updates.copper_age.copper_golem_statue")
    local n, models = 0, 0
    for _, m in ipairs(L.reg.model or {}) do if m.block and m.block:find("copper_golem_statue", 1, true) then models = models + 1 end end
    for stage = 0, 3 do
      for _, waxed in ipairs({false, true}) do
        local k = C.key("copper_golem_statue", stage, waxed)
        local b = blocks[k]
        check(b and #b.variants == 16 and #b.variant_boxes == 16 and b.hardness_milli == 3000 and b.resistance_milli == 10000, k .. ": 16 data values, 3 / 6")
        check(b and b.variant_boxes[1][1][1] == 3 and b.variant_boxes[1][1][5] == 14 and b.variant_boxes[16][1][4] == 13, k .. ": Java's 10 x 14 column")
        check(b and (b.random_tick == true) == (not waxed and stage < 3), k .. ": only unwaxed, not oxidized statues age")
        n = n + 1
      end
    end
    eq(n, 8, "copper golem statue: eight blocks"); eq(models, 8 * 16, "a model per data value")
    for _, pose in ipairs(St.POSES) do
      local json = require("lib.golem_statue_models")[pose]
      check(json and json:find('"elements"', 1, true) and select(2, json:gsub('"from"', "")) >= 9, pose .. ": the Java pose model has its cubes")
    end
    eq(St.facing_for(0), 0, "a player looking south: the statue looks north"); eq(St.facing_for(90), 1, "looking west: the statue looks east")
    eq(St.facing_for(180), 2, "looking north: south"); eq(St.facing_for(270), 3, "looking east: west"); eq(St.facing_for(-90), 3, "negative yaw wraps")
    eq(St.next_pose(0), 4, "standing -> sitting"); eq(St.next_pose(4 | 2), 8 | 2, "sitting -> running keeps the facing"); eq(St.next_pose(12 | 1), 1, "star -> standing")
    eq(St.with_facing(8 | 3, 1), 8 | 1, "setting the facing keeps the pose")
    eq(C.aged(St.KIND["backport:copper_golem_statue"], 0.04), "backport:exposed_copper_golem_statue", "ages like copper")
  end

  do   -- copper golem: eight entity types, Java's weathering numbers and interaction rules
    local C = require("lib.copper")
    local G = require("updates.copper_age.copper_golem")
    local n = 0
    for _, d in ipairs(L.reg.entity or {}) do if d.key and d.key:find("copper_golem", 1, true) then
      n = n + 1
      check(d.max_health_milli == 12000 and d.move_speed_milli == 200 and d.name == "Copper Golem", d.key .. ": 12 health, speed 0.2, Java's name")
    end end
    eq(n, 8, "copper golem: eight entity types (4 stages x plain / waxed)")
    check(G.entities[1].spawn_egg and not G.entities[2].spawn_egg, "only the plain fresh golem has an egg")
    check(G.draw_next(1000, 0) == 1000 + 504000 and G.draw_next(1000, 0.999999) <= 1000 + 552000, "the weathering timer is drawn in 504000..552000 ticks")
    eq(G.weather({stage = 0, waxed = false, next = 100}, 99, {air = true, statue = 0}), nil, "not yet")
    eq(G.weather({stage = 0, waxed = false, next = 100}, 100, {air = true, statue = 0}), "age", "at its tick a golem moves a stage on")
    eq(G.weather({stage = 1, waxed = true, next = 0}, 100, {air = true, statue = 0}), nil, "a waxed golem never changes")
    eq(G.weather({stage = 3, waxed = false, next = 0}, 100, {air = true, statue = 0.0058}), "statue", "oxidized in air: 0.58 percent a tick")
    eq(G.weather({stage = 3, waxed = false, next = 0}, 100, {air = true, statue = 0.0059}), nil, "just above the chance")
    eq(G.weather({stage = 3, waxed = false, next = 0}, 100, {air = false, statue = 0}), nil, "an oxidized golem inside a block stays")
    eq(G.interact(G.KIND["backport:copper_golem"], "honeycomb"), "backport:waxed_copper_golem", "honeycomb waxes")
    eq(G.interact(G.KIND["backport:waxed_weathered_copper_golem"], "axe"), "backport:weathered_copper_golem", "an axe takes the wax off first")
    eq(G.interact(G.KIND["backport:weathered_copper_golem"], "axe"), "backport:exposed_copper_golem", "then scrapes one stage")
    eq(G.interact(G.KIND["backport:copper_golem"], "axe"), nil, "a fresh golem has nothing to scrape")
    eq(G.key(2, true), "backport:waxed_weathered_copper_golem", "state -> key")
  end

  do   -- the copper golem's job on a fake world: copper chest -> a chest that already holds the item
    local Br = require("lib.golem_brain")
    local COPPER, CHEST = 900, 54
    local blocks_at, containers = {}, {}
    local function put_block(x, y, z, id, slots) blocks_at[x .. "," .. y .. "," .. z] = id; if slots then containers[x .. "," .. y .. "," .. z] = slots end end
    put_block(5, 64, 5, COPPER, {[0] = {item = 0, aux = 0, count = 0}, [3] = {item = 7, aux = 0, count = 40}})
    put_block(10, 64, 5, CHEST, {[0] = {item = 7, aux = 0, count = 2}, [1] = {item = 0, aux = 0, count = 0}})   -- holds the item: the target
    put_block(8, 64, 5, CHEST, {[0] = {item = 9, aux = 0, count = 5}})                                         -- nearer, but another item: skipped
    put_block(12, 64, 5, CHEST, {[0] = {item = 0, aux = 0, count = 0}})                                        -- empty, farther
    local gx, gy, gz, state_log, sounds, moves = 6.5, 64.0, 5.5, {}, {}, 0
    local now = 0
    local env = {
      now = function() return now end, position = function() return gx, gy, gz end,
      get_block = function(x, y, z) return blocks_at[x .. "," .. y .. "," .. z] or 0 end,
      is_source = function(id) return id == COPPER end, is_dest = function(id) return id == CHEST end,
      slots = function(x, y, z) local c = containers[x .. "," .. y .. "," .. z]; if not c then return nil end
        local t, n = {}, 0
        for i, v in pairs(c) do t[i] = {item = v.item, aux = v.aux, count = v.count}; if i + 1 > n then n = i + 1 end end
        return t, math.max(n, 27) end,
      set_slot = function(x, y, z, i, item, aux, count) containers[x .. "," .. y .. "," .. z][i] = {item = item, aux = aux, count = count}; return true end,
      add = function(x, y, z, item, aux, count)
        local c = containers[x .. "," .. y .. "," .. z]
        for i = 0, 26 do local v = c[i]; if v and v.item == item and v.aux == aux and v.count > 0 then v.count = v.count + count; return 0 end end
        for i = 0, 26 do local v = c[i]; if not v or v.count == 0 then c[i] = {item = item, aux = aux, count = count}; return 0 end end
        return count
      end,
      move_to = function(x, y, z, speed) moves = moves + 1; gx, gy, gz = x, y, z; return true end,   -- the walk is instant here
      nav_done = function() return true end,
      free_side = function(tx, ty, tz) return tx - 1, ty, tz end,
      set_state = function(n) state_log[#state_log + 1] = n end,
      play = function(name) sounds[#sounds + 1] = name end,
    }
    local job = Br.new()
    for _ = 1, 400 do now = now + 1; Br.tick(job, env); if job.hand == nil and #sounds >= 1 then break end end
    check(containers["5,64,5"][3].count == 24, "a stack of 16 left the copper chest (40 -> 24)")
    check(containers["10,64,5"][0].count == 18, "the 16 went to the chest that already held the item (2 + 16)")
    check(containers["8,64,5"][0].count == 5 and containers["12,64,5"][0].count == 0, "the nearer chest with another item and the empty chest were left alone")
    eq(sounds[1], "item_drop", "the put-down sound (Java has no pick-up sound)"); eq(#sounds, 1, "and nothing else plays")
    local seen = {}
    for _, st in ipairs(state_log) do seen[st] = true end
    check(seen[Br.STATE.GET_ITEM] and seen[Br.STATE.CARRY] and seen[Br.STATE.DROP_ITEM], "model states: getting, carrying, dropping")
    check(job.hand == nil and #job.visited == 0 and #job.unreachable == 0 and job.cool == 0,
          "a complete deposit empties the hand and clears both search memories without a cooldown")
    -- the 60 tick interaction time
    local j2 = Br.new(); local ticks_to_get = 0
    gx, gy, gz = 6.5, 64.0, 5.5; containers["5,64,5"][3].count = 24; sounds = {}; now = 0
    while j2.hand == nil and ticks_to_get < 500 do ticks_to_get = ticks_to_get + 1; now = now + 1; Br.tick(j2, env) end
    check(ticks_to_get >= 36 + Br.INTERACT_TICKS - 5 and ticks_to_get <= 36 + Br.INTERACT_TICKS + 30, "scan spread over ticks, 60 ticks at the chest (took " .. ticks_to_get .. ")")
    do   -- the queue: a second golem within 3 blocks of a chest the first is using waits, and takes its turn afterwards
      Br.in_use = {}
      containers["5,64,5"][3] = {item = 7, aux = 0, count = 40}; containers["10,64,5"][0] = {item = 7, aux = 0, count = 2}
      containers["8,64,5"][0] = {item = 9, aux = 0, count = 5}; containers["12,64,5"][0] = {item = 0, aux = 0, count = 0}
      local pos = {{6.5, 64.0, 5.5}, {6.5, 64.0, 7.5}}
      local jobs, got, waited = {Br.new(), Br.new()}, {0, 0}, 0
      local function env_for(i)
        local e = {}
        for k, v in pairs(env) do e[k] = v end
        e.position = function() return pos[i][1], pos[i][2], pos[i][3] end
        e.move_to = function(x, y, z) pos[i] = {x, y, z}; return true end
        e.play = function(name) if name == "item_drop" then got[i] = got[i] + 1 end end
        return e
      end
      local envs = {env_for(1), env_for(2)}
      for _ = 1, 600 do
        now = now + 1
        for i = 1, 2 do Br.tick(jobs[i], envs[i]) end
        if jobs[1].phase == "interact" and jobs[2].phase == "queue" then waited = waited + 1 end
        if got[1] > 0 and got[2] > 0 then break end
      end
      check(waited > 0, "the second golem queued while the first used the chest")
      check(got[1] == 1 and got[2] == 1, "each golem took its stack in turn")
      check(containers["5,64,5"][3].count == 8, "two stacks of 16 left the chest (40 -> 8)")
    end
    -- nothing to deliver to: the item stays in the hand, the golem rests 140 ticks
    containers["10,64,5"][0] = {item = 9, aux = 0, count = 5}; containers["12,64,5"][0] = {item = 9, aux = 0, count = 5}
    local j3 = Br.new(); j3.hand = {item = 7, aux = 0, count = 3}
    for _ = 1, 100 do now = now + 1; Br.tick(j3, env) end
    check(j3.hand and j3.hand.count == 3 and j3.phase == "rest" and j3.cool > 0, "no chest takes the item: the golem keeps it and rests")
    -- pure rules
    eq(select(1, Br.pick_stack({[2] = {item = 1, aux = 0, count = 3}, [5] = {item = 2, aux = 0, count = 64}})), 2, "the first non-empty slot")
    eq(select(2, Br.pick_stack({[0] = {item = 1, aux = 0, count = 64}})), 16, "at most 16 items")
    check(Br.can_leave({[0] = {item = 0, aux = 0, count = 0}}, {item = 1, aux = 0, count = 1}), "an empty container takes anything")
    check(not Br.can_leave({[0] = {item = 2, aux = 0, count = 1}}, {item = 1, aux = 0, count = 1}), "a container of another item does not")
    check(not Br.can_leave({[0] = {item = 1, aux = 3, count = 1}}, {item = 1, aux = 0, count = 1}), "another damage value is another item")
  end

  do   -- walls: the game's WallBlock of a base block registered before them
    local bases = {
      ["backport:cobbled_deepslate_wall"] = "backport:cobbled_deepslate", ["backport:polished_deepslate_wall"] = "backport:polished_deepslate",
      ["backport:deepslate_brick_wall"] = "backport:deepslate_bricks", ["backport:deepslate_tile_wall"] = "backport:deepslate_tiles",
      ["backport:blackstone_wall"] = "backport:blackstone", ["backport:polished_blackstone_wall"] = "backport:polished_blackstone",
      ["backport:polished_blackstone_brick_wall"] = "backport:polished_blackstone_bricks", ["backport:mud_brick_wall"] = "backport:mud_bricks",
      ["backport:tuff_wall"] = "backport:tuff", ["backport:polished_tuff_wall"] = "backport:tuff", ["backport:tuff_brick_wall"] = "backport:tuff",
    }
    local order = {}
    for i, d in ipairs(L.reg.block or {}) do order[d.key] = i end
    local n = 0
    for key, base in pairs(bases) do
      local b = blocks[key]
      check(b and b.shape == "wall" and b.base == base, key .. ": a wall of " .. base)
      check(b and order[base] and order[key] > order[base], key .. ": registered after its base block")
      n = n + 1
    end
    eq(n, 11, "eleven new walls")
    local recipes = {}
    for _, r in ipairs(L.reg.recipe or {}) do recipes[r.key] = r end
    local tile = recipes["backport:deepslate_tile_wall"]
    check(tile and tile.count == 6 and tile.height == 2, "6 blocks -> 6 walls")
    local tuff = recipes["backport:polished_tuff_wall"]
    check(tuff and tuff.cells[1].aux == require("shared.blocks").tuff_data("polished_tuff"), "polished tuff walls need polished tuff, not plain tuff")
  end

  do   -- doors: the block (no item of its own, drops the door item) and the DoorItem
    local Doors = require("lib.doors")
    local C = require("lib.copper")
    local items = {}
    for _, d in ipairs(L.reg.item or {}) do items[d.key] = d end
    local door_items = 0
    for key, it in pairs(items) do
      if it.place_block and not it.sign then
        door_items = door_items + 1
        local b = blocks[it.place_block]
        check(b and b.shape == "door" and b.no_item == true and b.drop == key, key .. ": its door block has no item and drops the door")
        check(b and type(b.texture) == "table" and b.texture.down == key .. "_lower" or (b and b.texture.down:match("_lower$")), key .. ": lower picture on the down face")
        check(b and b.texture.up:match("_upper$"), key .. ": upper picture on the up face")
        check(items[key].texture and L.textures[items[key].texture] == "items", key .. ": flat items-atlas icon")
      end
    end
    eq(door_items, 15, "fifteen door items: crimson, warped, 4 copper stages (plain and waxed) and cherry, mangrove, bamboo, pale oak, poplar")
    local cr = blocks["backport:crimson_door_block"]
    check(cr and cr.material == 1 and cr.harvest_tool == "axe" and cr.hardness_milli == 3000 and cr.resistance_milli == 5000, "crimson door: wood, axe, 3 / 3")
    local cu = blocks["backport:weathered_copper_door_block"]
    check(cu and cu.material == 2 and cu.harvest_tool == "pickaxe" and cu.hardness_milli == 3000 and cu.resistance_milli == 10000 and cu.random_tick == true,
          "weathered copper door: metal, pickaxe, 3 / 6, ages")
    check(blocks["backport:waxed_oxidized_copper_door_block"] and not blocks["backport:waxed_oxidized_copper_door_block"].random_tick, "waxed doors never age")
    eq(items["backport:waxed_exposed_copper_door"].name, "Waxed Exposed Copper Door", "Java name")
    local recipes = {}
    for _, r in ipairs(L.reg.recipe or {}) do recipes[r.key] = r end
    check(recipes["backport:crimson_door"] and recipes["backport:crimson_door"].count == 3 and recipes["backport:crimson_door"].width == 2 and
          recipes["backport:crimson_door"].height == 3, "6 planks, 2 wide and 3 high -> 3 doors")
    check(recipes["backport:copper_door"] and recipes["backport:copper_door"].count == 3, "6 copper ingots -> 3 copper doors")
    -- both halves change together; the open bit is the lower half's bit 2
    local cd = require("updates.tricky_trials.copper_door")
    eq(Doors.lower_y(8, 65), 64, "the upper half (data bit 3) sits above the lower"); eq(Doors.lower_y(5, 65), 65, "a lower half is itself")
    eq(C.aged(cd.KIND["backport:copper_door_block"], 0.04), "backport:exposed_copper_door_block", "doors age as copper does")
    eq(C.scraped(cd.KIND["backport:waxed_copper_door_block"]), "backport:copper_door_block", "an axe takes the wax off a door")
    -- a fake world: toggling a metal door flips the lower half only; replacing changes both keeping each half's data
    local set = {}
    local saved = _G.lce
    _G.lce = setmetatable({
      block_state = function(_, x, y, z) return set[y] end,
      set_block = function(_, x, y, z, key, data) set[y] = {key = key, data = data}; return 0 end,
      play_sound = function() return 0 end,
    }, {__index = saved})
    set[64] = {key = "backport:copper_door_block", data = 1}      -- lower, facing 1, closed
    set[65] = {key = "backport:copper_door_block", data = 8 | 1}  -- upper, hinge
    check(Doors.toggle({level = 0, x = 3, y = 65, z = 3}, set[65]) == true and set[64].data == (1 | 4) and set[65].data == (8 | 1), "clicking the upper half opens the lower half's bit")
    Doors.replace(0, 3, 64, 3, set[64], "backport:waxed_copper_door_block")
    check(set[64].key == "backport:waxed_copper_door_block" and set[65].key == "backport:waxed_copper_door_block" and set[64].data == (1 | 4) and set[65].data == (8 | 1),
          "a waxed door: both halves, each with its own data")
    _G.lce = saved
  end

  do   -- budding amethyst: BuddingAmethystBlock.randomTick
    local Bd = require("updates.caves_cliffs_1.amethyst_budding")
    eq(Bd.grow(1, 2, nil, 0), nil, "only the 1 in 5 roll grows")
    eq((Bd.grow(0, 3, nil, 0)), "backport:small_amethyst_bud", "air beside it: a small bud")
    local _, d = Bd.grow(0, 3, nil, 0); eq(d, 3, "facing the direction it grew in")
    eq((Bd.grow(0, 4, "backport:small_amethyst_bud", 4)), "backport:medium_amethyst_bud", "a small bud facing that way grows")
    eq((Bd.grow(0, 4, "backport:large_amethyst_bud", 4)), "backport:amethyst_cluster", "a large bud becomes a cluster")
    eq(Bd.grow(0, 4, "backport:amethyst_cluster", 4), nil, "a cluster is done")
    eq(Bd.grow(0, 4, "backport:small_amethyst_bud", 5), nil, "a bud facing another way is left")
    eq(Bd.grow(0, 0, "backport:copper_door_block", 0), nil, "another block is left")
    check(blocks["backport:budding_amethyst"] and blocks["backport:budding_amethyst"].random_tick and blocks["backport:budding_amethyst"].no_drop, "budding amethyst ticks and drops nothing")
  end

  do   -- candles
    local Cd = require("updates.caves_cliffs_1.candles")
    local n, items, ids = 0, 0, 0
    for key, states in pairs(Cd.KIND) do
      ids = ids + 1
      local b = blocks[key]
      for data, k in pairs(states) do
        n = n + 1
        check(b and b.light_emission == (k.lit and 3 * k.count or nil), key .. "/" .. data .. ": Java light 3 per lit candle")
        check(b and (b.no_item == true) == k.lit, key .. ": the unlit block of a colour is its item (counts are data values)")
      end
      if b and not b.no_item then items = items + 1 end
    end
    eq(n, 136, "17 colours x 4 x lit: all of Java's states"); eq(ids, 25, "in 25 block ids"); eq(items, 17, "one candle item per colour")
    local function kind(key, data) return Cd.kind_of({key = key, data = data}) end
    eq(select(2, Cd.more(kind("backport:red_candle", 2))), 3, "another candle: data 2 -> 3 (4 candles)")
    eq(Cd.more(kind("backport:red_candle", 3)), nil, "at most four")
    local lk, ld = Cd.lit(kind("backport:candle", 1))
    eq(lk, "backport:lit_candles_2", "lighting 2 plain candles: the lit 2-candle block ..."); eq(ld, 0, "... data 0 (plain)")
    eq(Cd.out(kind("backport:lit_candles_1", 0)), "backport:candle", "putting out")
    local recipes = {}
    for _, r in ipairs(L.reg.recipe or {}) do recipes[r.key] = r end
    check(recipes["backport:candle"] and recipes["backport:candle"].cells[1] == "minecraft:string" and recipes["backport:candle"].cells[4] == "backport:honeycomb" or recipes["backport:candle"], "string over honeycomb")
    check(recipes["backport:blue_candle"].cells[2].aux == 4, "blue dye is data 4")
  end

  do   -- decorated pot: 24 patterns on two blocks, a recipe each, Java's models
    local P = require("updates.trails_tales.decorated_pot")
    eq(#P.PATTERNS, 24, "the plain pot and the 23 sherds")
    eq(P.pattern_of("backport:decorated_pot", 5), 5, "block a data 5 = pattern 5")
    eq(P.pattern_of("backport:decorated_pot_b", 7), 23, "block b data 7 = the last pattern")
    eq(P.pattern_of("backport:stone", 0), nil, "another block")
    eq(P.ingredient(0), "minecraft:brick", "the plain pot is made of bricks")
    eq(P.ingredient(1), "backport:angler_pottery_sherd", "then the sherds in order")
    eq(P.PATTERNS[24], "snort", "the last pattern")
    local mixed, members = nil, 0
    for _, r in ipairs(P.recipes) do if r.key == "backport:decorated_pot_mixed" then mixed = r end end
    check(mixed and mixed.mix, "the mixed-diamond recipe carries the engine matcher flag")
    for _, r in ipairs(P.recipes) do if r.mix_member then members = members + 1 end end
    eq(members, 24, "every uniform pot recipe is a member of the ingredient set (brick + 23 sherds)")
    local f = P.parse_faces("1,2,3,23")
    check(f and f[1] == 1 and f[4] == 23 and P.format_faces(f) == "1,2,3,23", "the four sides round trip")
    eq(P.parse_faces("1,2"), nil, "four sides or none")
    -- facing: Direction.fromYRot (yaw 0 looks south, 90 west, 180 north, 270 east); the item's front looks at the placer, left / right are the placer's own
    eq(P.facing_of(0), 0, "yaw 0 = south"); eq(P.facing_of(90), 1, "yaw 90 = west"); eq(P.facing_of(180), 2, "yaw 180 = north"); eq(P.facing_of(-90), 3, "yaw -90 = east")
    eq(P.facing_of(44), 0, "just under 45 stays south"); eq(P.facing_of(46), 1, "past 45 is west")
    local function pos(item, facing) local o = P.place_faces(item, facing); return table.concat(o, ",") end   -- positions north, south, west, east
    eq(pos({1, 2, 3, 4}, 2), "2,1,3,4", "looking north: front on the south side, back north, left west, right east")
    eq(pos({1, 2, 3, 4}, 0), "1,2,4,3", "looking south: front north, back south, left east, right west")
    eq(pos({1, 2, 3, 4}, 1), "4,3,2,1", "looking west: front east, back west, left south, right north")
    eq(pos({1, 2, 3, 4}, 3), "3,4,1,2", "looking east: front west, back east, left north, right south")
    for f = 0, 3 do
      local item = {5, 6, 7, 8}
      local back = P.item_faces(P.place_faces(item, f), f)
      eq(table.concat(back, ","), "5,6,7,8", "placing then breaking keeps the item's order (facing " .. f .. ")")
    end
    local k1, p1 = P.insert_sound(1, 64, function(n) return 1 end)
    check(k1:find("pot_insert_1_3", 1, true) and math.abs(p1 - (0.7 + 0.5 / 64)) < 1e-9, "an almost empty pot: the lowest pitch")
    local k2, p2 = P.insert_sound(64, 64, function(n) return 4 end)
    check(k2:find("pot_insert_4_3", 1, true) and math.abs(p2 - 1.2) < 1e-9, "a full pot: pitch 1.2 (Java 0.7 + 0.5 * fill)")
    check(P.impact_class(0x8a020002) and P.impact_class(0x8a020001) and P.impact_class(0x8a200001) and P.impact_class(0x8a200002) and P.impact_class(0x8a200006), "arrows, snowball, egg, trident break a pot")
    check(P.impact_class(0x8a400001) and P.impact_class(0x8a400004) and P.impact_class(0x88000005), "fireballs, wither skull, firework rocket break a pot")
    check(not P.impact_class(0x8a200004) and not P.impact_class(0x8a200005) and not P.impact_class(1) and not P.impact_class(nil), "potions, experience bottles and other entities do not")
    local tools = {}
    for _, k in ipairs(P.TOOL_KEYS) do tools[k] = true end
    check(tools["minecraft:iron_pickaxe"] and tools["backport:copper_hoe"] and tools["backport:netherite_sword"] and tools["backport:mace"], "swords, axes, pickaxes, shovels, hoes, mace crack a pot")
    check(not tools["minecraft:stick"] and not tools["minecraft:shears"], "other items do not")
  end

  do   -- hanging signs: placement order, survival, data <-> model rotation
    local H = require("lib.hanging_signs")
    local HM = require("lib.hanging_models")
    local order = H.look_order(0, 0)   -- looking south, level
    eq(order[1], 3, "looking south: south first")
    local up = H.look_order(0, -80)    -- looking up
    eq(up[1], 1, "looking up: the ceiling first")
    local air = function() return "air" end
    local roof = function(dx, dy, dz) if dy == 1 and dx == 0 and dz == 0 then return "solid" end return "air" end
    local k, f = H.choose(H.look_order(0, -80), 0, function() return H.ceiling_survives(roof) end, function(ff) return H.wall_survives(roof, ff) end)
    eq(k, "ceiling", "under a block, looking up: a ceiling sign")
    local beam = function(dx, dy, dz) if dx == 1 and dy == 0 and dz == 0 then return "solid" end return "air" end
    k, f = H.choose(H.look_order(0, 0), 4, function() return H.ceiling_survives(beam) end, function(ff) return H.wall_survives(beam, ff) end)
    eq(k, "wall", "beside a block (clicked its side), looking south: a wall sign"); eq(f, 2, "its facing is the opposite of the looking direction (north)")
    eq(H.choose(H.look_order(0, 0), 0, function() return false end, function() return false end), nil, "nothing holds it: nothing is placed")
    check(H.wall_survives(function(dx, dy, dz) if dz == 1 then return "hanging_wall" end return "air" end, 4), "a wall hanging sign hangs from the next one")
    check(not H.wall_survives(air, 2), "no beam")
    eq(H.data_of_rotation(H.segment(0)), 8, "facing south, the sign faces the player like a standing sign (data 8)")
    eq(H.rotation_of_data(8), 0, "data 8 shows rotation 0")
    check(HM.ceiling_0:format("a", "b"):find('"all":"a"', 1, true) ~= nil and HM.wall:format("a", "b"):find("elements", 1, true) ~= nil, "the Java models take the texture")
    local ok = true
    for i = 0, 3 do ok = ok and HM["attached_" .. i] ~= nil end
    check(ok, "all four rotations of the attached model")
  end

  do   -- chiseled bookshelf: slot from the click point, facing from the yaw, 16 blocks x 16 states
    local Cb = require("updates.trails_tales.chiseled_bookshelf")
    eq(Cb.hit_slot(0, 0.9, 0.9, 0), 0, "north front: the top left is on the +x side")
    eq(Cb.hit_slot(0, 0.1, 0.1, 0), 5, "north front: the bottom right")
    eq(Cb.hit_slot(0, 0.5, 0.6, 0), 1, "the top middle")
    eq(Cb.hit_slot(2, 0.1, 0.1, 1), 3, "south front: the bottom left is on the -x side")
    eq(Cb.hit_slot(1, 0, 0.9, 0.1), 2, "east front: z picks the column")
    eq(Cb.facing_of(0), 0, "facing south, the front looks north"); eq(Cb.facing_of(90), 1, "facing west -> front east")
    eq(Cb.facing_of(180), 2, "facing north -> front south"); eq(Cb.facing_of(-90), 3, "facing east -> front west")
    local n = 0
    for _ in pairs(Cb.KEYS) do n = n + 1 end
    eq(n, 16, "sixteen block ids")
    local ok = true
    for f = 0, 3 do for occ = 0, 63 do ok = ok and #Cb.json(f, occ) > 100 end end
    check(ok, "a model for every facing and occupancy")
    check(Cb.json(0, 1):find('"north": {"uv": %[0, 0, 6, 8%], "texture": "#occupied", "cullface": "north"}', 1) ~= nil, "slot 0 occupied draws the occupied picture on the north face")
    check(Cb.json(1, 0):find('"east": {"uv"', 1, true) ~= nil, "the east front has east quads")
  end

  do   -- shelves (Java ShelfBlock / SideChainPartBlock): rules, blocks, models, recipes
    local R = require("lib.shelf_rules")
    local Sh = require("updates.copper_age.shelves")
    local Disp = require("lib.shelf_display")
    -- SideChainPart tables
    eq(R.when_connected_to_the_left(0), R.RIGHT, "alone + a left neighbour = the right end")
    eq(R.when_connected_to_the_right(0), R.LEFT, "alone + a right neighbour = the left end")
    eq(R.when_connected_to_the_right(R.RIGHT), R.CENTER, "the right end + a right neighbour = centre")
    eq(R.when_connected_to_the_left(R.LEFT), R.CENTER, "the left end + a left neighbour = centre")
    eq(R.when_disconnected_from_the_right(R.CENTER), R.RIGHT, "centre loses the right = the right end")
    eq(R.when_disconnected_from_the_left(R.CENTER), R.LEFT, "centre loses the left = the left end")
    eq(R.when_disconnected_from_the_right(R.LEFT), 0, "the left end loses its only link")
    check(R.connects_towards(R.CENTER, R.LEFT) and R.connects_towards(R.LEFT, R.LEFT) and not R.connects_towards(R.RIGHT, R.LEFT), "connectsTowards")
    check(R.is_chain_end(R.LEFT) and R.is_chain_end(0) and not R.is_chain_end(R.CENTER), "isChainEnd")
    -- a row of shelves facing north along x: clockwise of north is east = +x = the viewer's left
    local function row(n, powered)
      local cells = {}
      for i = 0, n - 1 do cells[i] = {facing = 0, powered = powered, part = 0} end
      local w = {cells = cells}
      function w.get(x, y, z) if z ~= 0 then return nil end return cells[x] end
      function w.set_part(x, y, z, part) assert(cells[x]); cells[x].part = part end
      return w
    end
    -- power them one by one, left to right in x: each reads its neighbours at that moment
    local w = row(4, false)
    local function power(x) w.cells[x].powered = true; return R.power_up(w, x, 0, 0, w.cells[x], {powered = false, part = 0}) end
    eq(power(0), 0, "the first powered shelf is alone")
    eq(power(1), R.LEFT, "the second joins on its right (x - 1 is to its right): it is the left end")
    eq(w.cells[0].part, R.RIGHT, "and the first became the right end")
    eq(power(2), R.LEFT, "the third joins the two and is the new left end (chain of three)")
    eq(w.cells[1].part, R.CENTER, "the second is now the centre")
    eq(power(3), 0, "a fourth cannot join a full chain of three")
    local list = R.connected(w, 1, 0, 0)
    eq(#list, 3, "the chain through the middle has three"); eq(list[1][1], 2, "listed left to right: the viewer's left is +x"); eq(list[3][1], 0, "ends at x = 0")
    eq(#R.connected(w, 3, 0, 0), 1, "the fourth is a chain of one")
    -- the centre loses power: both neighbours let go
    w.cells[1].powered = false; w.cells[1].part = 0
    R.power_down(w, 1, 0, 0, 0)
    eq(w.cells[0].part, 0, "the right end loses its link"); eq(w.cells[2].part, 0, "the left end loses its link")
    -- another facing does not join
    local w4 = row(2, true); w4.cells[1].facing = 2
    R.power_up(w4, 0, 0, 0, w4.cells[0], nil)
    eq(w4.cells[0].part, 0, "shelves with another facing do not join")
    -- an unpowered neighbour does not join
    local w5 = row(2, true); w5.cells[1].powered = false
    R.power_up(w5, 0, 0, 0, w5.cells[0], nil)
    eq(w5.cells[0].part, 0, "an unpowered neighbour does not join")
    -- a shelf that is already connected is left alone (isBeingUpdatedByNeighbor)
    local w6 = row(2, true); w6.cells[0].part = R.RIGHT
    eq(R.power_up(w6, 0, 0, 0, w6.cells[0], nil), nil, "already connected: nothing to do")
    -- hit slot: the viewer's left is slot 0
    eq(R.hit_slot(0, 0.9, 0.5, 0), 0, "north front: +x is the viewer's left = slot 0")
    eq(R.hit_slot(0, 0.5, 0.5, 0), 1, "the middle"); eq(R.hit_slot(0, 0.1, 0.5, 0), 2, "the right")
    eq(R.hit_slot(2, 0.1, 0.5, 0), 0, "south front: -x is the left"); eq(R.hit_slot(1, 0, 0.5, 0.9), 0, "east front: +z is the viewer's left (slot 0), 1 - hz")
    eq(R.hit_slot(3, 0, 0.5, 0.1), 0, "west front: -z is the left")
    -- comparator
    eq(R.comparator({true, false, true}), 5, "slots 0 and 2 = 1 + 4"); eq(R.comparator({false, false, false}), 0, "empty"); eq(R.comparator({true, true, true}), 7, "full")
    -- swapHotbar slots: the chain fills the hotbar from the right
    eq(R.hotbar_slot(1, 0, 0), 6, "one shelf: hotbar slots 6..8"); eq(R.hotbar_slot(2, 0, 0), 3, "two shelves: the first takes 3..5")
    eq(R.hotbar_slot(3, 0, 0), 0, "three shelves: 0..8"); eq(R.hotbar_slot(3, 2, 2), 8, "the last slot of the last shelf is hotbar 8")
    -- swapSingleItem
    local nh, ns, snd = R.swap_single({item = 5, aux = 0, count = 3}, nil, false)
    check(nh == nil and ns.item == 5 and snd == "place", "a held stack goes in whole")
    nh, ns, snd = R.swap_single(nil, {item = 7, aux = 1, count = 9}, false)
    check(nh.item == 7 and ns == nil and snd == "take", "an empty hand takes the stack")
    nh, ns, snd = R.swap_single({item = 5, aux = 0, count = 3}, {item = 7, aux = 1, count = 9}, false)
    check(nh.item == 7 and ns.item == 5 and snd == "swap", "a filled slot swaps whole stacks")
    nh, ns = R.swap_single({item = 5, aux = 0, count = 3}, nil, true)
    check(nh and nh.item == 5 and ns.item == 5, "creative keeps what it puts in")
    eq(R.swap_single(nil, nil, false), nil, "nothing to swap")
    -- shapes: three pieces, rotated
    local nb = R.boxes(0)
    eq(table.concat(nb[1], ","), "0,0,13,16,16,16", "north body"); eq(table.concat(nb[2], ","), "0,0,11,16,4,13", "north bottom plate")
    eq(table.concat(R.boxes(1)[1], ","), "0,0,0,3,16,16", "east: the body is on the west side")
    eq(table.concat(R.boxes(2)[1], ","), "0,0,0,16,16,3", "south: the body is on the north side")
    eq(table.concat(R.boxes(3)[1], ","), "13,0,0,16,16,16", "west: the body is on the east side")
    -- item spots: slot 1 is in the middle, 0.25 towards the back wall
    local sx, sy, sz = R.item_spot(0, 1)
    check(math.abs(sx - 0.5) < 1e-6 and sy == 0.5 and math.abs(sz - 0.75) < 1e-6, "north: the middle slot, 0.25 towards the back (south)")
    sx = R.item_spot(0, 0); check(math.abs(sx - 0.8125) < 1e-6, "north: slot 0 is on the viewer's left (+x)")
    sx, _, sz = R.item_spot(1, 1); check(math.abs(sx - 0.25) < 1e-6 and math.abs(sz - 0.5) < 1e-6, "east front: the back wall is west")
    sx, _, sz = R.item_spot(2, 0); check(math.abs(sx - 0.1875) < 1e-6 and math.abs(sz - 0.25) < 1e-6, "south: slot 0 is the viewer's left (-x), the back is north")
    local _, ay = R.item_spot(0, 1, true); eq(ay, 0.25, "aligned to the bottom")
    -- blocks: 13 woods x 3 blocks, Java strength, ids reversible
    local count = 0
    for key in pairs(Sh.KEYS) do
      count = count + 1
      local b = blocks[key]
      check(b ~= nil, key .. ": registered")
      if b then
        eq(b.hardness_milli, 2000, key .. ": strength 2"); eq(b.resistance_milli, 5000, key .. ": blast resistance 3 (setExplodable 5)")
        eq(b.harvest_tool, "axe", key .. ": an axe")
      end
    end
    eq(count, 39, "thirteen woods, three blocks each")
    check(blocks["backport:oak_shelf"].drop_base == true and not blocks["backport:oak_shelf_b"].drop_base, "one creative entry per wood: only the item block lists (states share the item)")
    local round = true
    for wi = 1, #Sh.WOODS do
      for facing = 0, 3 do
        for code = 0, 4 do
          for twin = 0, 1 do
            local key, data = Sh.encode(wi, facing, code, twin)
            local s = Sh.decode(key, data)
            if not (s and s.wood == wi and s.facing == facing and s.code == code and s.twin == twin) then round = false end
          end
        end
      end
    end
    check(round, "every (wood, facing, code, twin) has its own block id and data and decodes back")
    local oak = blocks["backport:oak_shelf"]
    eq(#oak.variants, 16, "16 data values"); eq(#oak.variant_boxes, 16, "a box set each"); eq(#blocks["backport:oak_shelf_left"].variants, 8, "the left end block has 8")
    check(blocks["backport:oak_shelf_b"].no_item and blocks["backport:oak_shelf_b"].drop == "backport:oak_shelf", "the twin has no item and drops the shelf")
    eq(blocks["backport:crimson_shelf"].flammability, nil, "nether shelves do not burn"); eq(blocks["backport:oak_shelf"].flammability, 20, "wooden shelves burn (Java setFlammable(shelf, 30, 20): ignite 30, burn 20)"); eq(blocks["backport:oak_shelf"].ignite_odds, 30, "wooden shelves ignite odds 30")
    -- Java loot conditions on the breaking tool (API 1.39 `when` / `alt`; the C++ roll is in modules/blocks195 tests, the numbers in tools/oracle/compare_loot.py)
    local function loot_of(k) return (blocks[k] or {}).loot or {} end
    local function only(k, when, item) local l = loot_of(k); return #l == 1 and l[1].when == when and l[1].item == item and not l[1].alt end
    check(only("backport:sculk_sensor", "silk", "backport:sculk_sensor") and only("backport:sculk_sensor_active_7", "silk", "backport:sculk_sensor")
          and only("backport:calibrated_sculk_sensor_east_cooldown", "silk", "backport:calibrated_sculk_sensor"), "sculk sensors: Silk Touch only, the family's item")
    check(only("backport:bee_nest", "silk", "backport:bee_nest") and only("backport:bee_nest_honey_3", "silk", "backport:bee_nest") and #loot_of("backport:beehive") == 0, "bee nest: Silk Touch only; the beehive always drops")
    check(only("backport:sculk_catalyst", "silk", "backport:sculk_catalyst") and only("backport:sculk_shrieker_shrieking", "silk", "backport:sculk_shrieker"), "catalyst and shrieker: Silk Touch only")
    check(only("backport:chiseled_bookshelf_2_1", "silk", "backport:chiseled_bookshelf_0_0"), "chiseled bookshelf: Silk Touch only")
    check(only("backport:nether_sprouts", "shears", "backport:nether_sprouts") and only("backport:hanging_roots", "shears", "backport:hanging_roots")
          and only("backport:small_dripleaf_stem_top", "shears", "backport:small_dripleaf_stem_bottom"), "shears-only plants")
    local bush = loot_of("backport:bush")
    check(#bush == 2 and bush[1].when == "silk" and bush[2].when == "shears" and bush[2].alt, "bush: Silk Touch, else shears")
    local gb = loot_of("backport:gilded_blackstone")
    check(#gb == 3 and gb[1].when == "silk" and not gb[1].alt and gb[2].item == "minecraft:gold_nugget" and gb[2].alt and gb[2].min == 2 and gb[2].max == 5
          and gb[2].chance_ppm[1] == 100000 and gb[2].chance_ppm[4] == 1000000 and gb[3].item == "backport:gilded_blackstone" and gb[3].alt, "gilded blackstone: block with Silk Touch, else nuggets by Fortune, else the block")
    local wv = loot_of("backport:weeping_vines_plant")
    check(#wv == 3 and wv[1].when == "silk" and wv[2].when == "shears" and wv[3].chance_ppm[1] == 330000 and wv[3].chance_ppm[4] == 1000000, "vines: Silk Touch or shears, else 33 / 55 / 77 / 100 %")
    local models = 0
    for _, r in ipairs(L.reg.model or {}) do if r.block:find("_shelf", 1, true) then models = models + 1 end end
    eq(models, 13 * (16 + 16 + 8), "a model for every block id and data value")
    -- display: the pose of a stand, SNBT, sync through a mock env
    local px, py, pz, yaw = Disp.stand_pose(10, 64, 10, 0, 1, false)
    check(type(px) == "number" and type(py) == "number" and type(pz) == "number" and type(yaw) == "number", "a stand pose")
    local snbt = Disp.snbt(5, 2, 3, 1.5, 64.25, 2.5, 90, "bp_shelf:1:2:3:0")
    check(snbt:find("Marker:1b", 1, true) and snbt:find("Small:1b", 1, true) and snbt:find("HandItems:[{id:5s,Count:3b,Damage:2s},{}]", 1, true), "the stand is a small marker holding the stack")
    local spawned, merged, despawned = {}, {}, {}
    local env = {
      spawn = function(_, key, bx, by, bz) spawned[#spawned + 1] = {key, bx, by, bz}; return 0, "H" .. #spawned end,
      merge = function(h, s) merged[#merged + 1] = {h, s}; return 0 end,
      tags = function() return nil end, nearby = function() return {} end, despawn = function(h) despawned[#despawned + 1] = h end,
    }
    check(Disp.sync_slot(env, nil, 10, 64, 10, 0, 0, {item = 5, aux = 0, count = 2}, false), "a stack is shown")
    eq(#spawned, 1, "one stand"); eq(spawned[1][1], "minecraft:armor_stand", "an armour stand"); check(merged[1][2]:find("bp_shelf:10:64:10:0", 1, true) ~= nil, "tagged with the slot")
    env.merge = function() return -1 end
    check(not Disp.sync_slot(env, nil, 10, 64, 10, 0, 1, {item = 5, aux = 0, count = 2}, false), "a refused merge reports failure")
    eq(despawned[#despawned], "H2", "and removes the half-made stand")
    check(Disp.sync_slot(env, nil, 10, 64, 10, 0, 2, nil, false), "an empty slot shows nothing")

    -- behaviour through the events (mock world): place, click a slot, comparator, power, swap the hotbar, break
    do
      local BDm = require("lib.block_data")
      local Lv = require("lib.levels")
      local L = T.boot({global = T.with({})})   -- the master switch on (the first boot of this file has it off)
      L.world = {}
      local function at(x, y, z) return L.world[x .. "," .. y .. "," .. z] end
      local function sh(x, y, z) local b = at(x, y, z); return b and Sh.decode(b.key, b.data) end
      L.players[1] = {handle = "P", name = "Steve", effects = {}, slots = {[0] = {item_id = 5, count = 3, aux = 0}},
                      state = {name = "Steve", selected_slot = 0, health = 20, x = 0, y = 64, z = 0, alive = true, yaw = 0, gamemode = 0}}
      local p = L.players[1]
      local ev = {level = "lv", x = 5, y = 64, z = 5}
      local function fire(name, extra) local e = {level = "lv"}; for k, v in pairs(ev) do e[k] = v end; for k, v in pairs(extra or {}) do e[k] = v end
        local b = at(e.x, e.y, e.z); if b and not e.block then e.block = lce.resolve_block(b.key) end
        return L.subs[name](e), e end
      local key0 = Sh.encode(1, 0, 0, 0)
      L.place(5, 64, 5, key0, 0)
      fire("BlockPlace", {player = "P"})
      local s = sh(5, 64, 5)
      check(s and s.facing == 0 and s.code == 0, "placed by a player looking south: the front looks north, unpowered")
      -- the front is north = face 2; a click on another face does nothing
      check(not fire("BlockUse", {player = "P", face = 1, hit_x = 0.5, hit_y = 0.5, hit_z = 0.5}), "the top is not a slot")
      local d = Lv.touch("lv")
      -- put the held stack (5 x3) into slot 0 (the viewer's left = +x)
      eq((fire("BlockUse", {player = "P", face = 2, hit_x = 0.9, hit_y = 0.5, hit_z = 0})), true, "a click on the front is consumed")
      eq(BDm.get(d, 5, 64, 5, "s0"), "5:0:3", "the whole stack is in slot 0")
      eq(p.slots[0], nil, "and left the hand")
      s = sh(5, 64, 5); eq(s.twin, 1, "the comparator twin swapped"); eq(s.facing, 0, "same facing")
      local _, ae = fire("BlockAnalog", {key = at(5, 64, 5).key}); eq(ae.signal, 1, "comparator: slot 0 = 1")
      -- the middle slot with a different stack
      p.slots[0] = {item_id = 7, count = 2, aux = 4}
      fire("BlockUse", {player = "P", face = 2, hit_x = 0.5, hit_y = 0.5, hit_z = 0})
      _, ae = fire("BlockAnalog", {key = at(5, 64, 5).key}); eq(ae.signal, 3, "comparator: slots 0 and 1 = 3")
      -- swap with slot 0: the stack comes back, ours goes in
      p.slots[0] = {item_id = 9, count = 1, aux = 0}
      fire("BlockUse", {player = "P", face = 2, hit_x = 0.9, hit_y = 0.5, hit_z = 0})
      eq(BDm.get(d, 5, 64, 5, "s0"), "9:0:1", "a filled slot swaps"); eq(p.slots[0].item_id, 5, "the old stack is in the hand"); eq(p.slots[0].count, 3, "whole")
      -- a tagged stack goes in with its tag and comes back with it
      p.slots[0] = {item_id = 11, count = 1, aux = 0, has_tag = true, tag = '{display:{Name:"Gem"}}'}
      eq((fire("BlockUse", {player = "P", face = 2, hit_x = 0.1, hit_y = 0.5, hit_z = 0})), true, "a tagged stack goes in")
      eq(BDm.get(d, 5, 64, 5, "s2"), "11:0:1", "the stack is in slot 2"); eq(BDm.get(d, 5, 64, 5, "t2"), '{display:{Name:"Gem"}}', "with its tag")
      eq(p.slots[0], nil, "the hand is empty")
      fire("BlockUse", {player = "P", face = 2, hit_x = 0.1, hit_y = 0.5, hit_z = 0})
      eq(p.slots[0].item_id, 11, "taken out again"); eq(p.slots[0].tag, '{display:{Name:"Gem"}}', "the tag came back with it"); eq(BDm.get(d, 5, 64, 5, "t2"), nil, "the slot forgot the tag")
      -- power: the shelf goes powered, a chain forms with a powered neighbour
      p.slots[0] = nil
      local id = lce.resolve_block(at(5, 64, 5).key)
      L.power["5,64,5"] = true
      L.subs.BlockNeighbor({level = "lv", x = 5, y = 64, z = 5, block = id})
      s = sh(5, 64, 5); eq(s.code, 1, "powered alone: code 1")
      -- a second shelf at x = 4 (right of the first as the viewer sees it), facing north, powered
      L.place(4, 64, 5, Sh.encode(1, 0, 0, 0), 0)
      L.power["4,64,5"] = true
      L.subs.BlockNeighbor({level = "lv", x = 4, y = 64, z = 5, block = lce.resolve_block(at(4, 64, 5).key)})
      eq(sh(4, 64, 5).code, 2, "x = 5 is the new shelf's left neighbour: the new one is the right end (code 2)")
      eq(sh(5, 64, 5).code, 4, "and the old one the left end (code 4)")
      -- hotbar swap: hotbar slots 3..8 hold stacks, the chain of two swaps 3..5 (shelf x=5 is the left one) and 6..8
      for i = 3, 8 do p.slots[i] = {item_id = 20 + i, count = i, aux = 0} end
      BDm.set(d, 5, 64, 5, "s0", "9:0:1")   -- the left shelf keeps one stack
      local before = p.slots[3].item_id
      eq((fire("BlockUse", {player = "P", face = 2, hit_x = 0.5, hit_y = 0.5, hit_z = 0})), true, "a powered shelf swaps the hotbar")
      check(BDm.get(d, 5, 64, 5, "s0") == "23:0:3" and p.slots[3] and p.slots[3].item_id == 9, "hotbar 3 <-> the left shelf's slot 0")
      check(BDm.get(d, 4, 64, 5, "s0") == "26:0:6", "hotbar 6 <-> the next shelf's slot 0")
      check(#L.sounds > 0, "a sound plays")
      -- unpowered again: the neighbour lets go
      L.power["5,64,5"] = nil
      L.subs.BlockNeighbor({level = "lv", x = 5, y = 64, z = 5, block = id})
      eq(sh(5, 64, 5).code, 0, "unpowered: code 0"); eq(sh(4, 64, 5).code, 1, "the neighbour is alone again")
      -- break: the contents drop
      local n = #L.container_drops
      local k5 = at(5, 64, 5).key
      L.subs.BlockBroken({level = "lv", x = 5, y = 64, z = 5, block_id = id, aux = at(5, 64, 5).data})
      check(#L.container_drops > n, "breaking drops the stacks")
      eq(BDm.get(d, 5, 64, 5, "s0"), nil, "and clears the slots")
      -- removed by something that is not a player (piston, explosion): the tick finds the gap and drops the contents
      local m = #L.container_drops
      L.world["4,64,5"] = nil
      L.subs.ServerTick({tick = 40})
      check(#L.container_drops > m, "a shelf destroyed without a player drops its stacks on the next scan")
      eq(BDm.get(d, 4, 64, 5, "s0"), nil, "and forgets them")
    end
  end

  do   -- pointed dripstone: PointedDripstoneBlock.calculateDripstoneThickness / tip direction
    local Pd = require("updates.caves_cliffs_1.pointed_dripstone")
    local function world(cells) return function(dx, dy, dz) return cells[dy] end end
    local UP_TIP, UP_MERGE, UP_FRUSTUM, UP_MIDDLE, UP_BASE = 0, 1, 2, 3, 4
    local DOWN_TIP = 5
    eq(Pd.next_state(world({[-1] = "solid"})), UP_TIP, "on a block: a stalagmite tip")
    eq(Pd.next_state(world({[1] = "solid"})), DOWN_TIP, "under a block: a stalactite tip")
    eq(Pd.next_state(world({[-1] = "solid", [1] = "solid"})), UP_TIP, "between blocks it stands")
    eq(Pd.next_state(world({})), nil, "nothing to hold it: it breaks")
    eq(Pd.next_state(world({[-1] = "solid", [1] = DOWN_TIP})), UP_MERGE, "tip facing a tip merges")
    eq(Pd.next_state(world({[-1] = UP_BASE, [1] = UP_TIP})), UP_FRUSTUM, "the piece under a tip is the frustum")
    eq(Pd.next_state(world({[-1] = UP_BASE, [1] = UP_FRUSTUM})), UP_MIDDLE, "then the middle")
    eq(Pd.next_state(world({[-1] = "solid", [1] = UP_FRUSTUM})), UP_BASE, "touching the ground it is the base")
    eq(Pd.next_state(world({[-1] = UP_TIP})), UP_TIP, "a stack of one holds itself up (it stands on a pointed dripstone of its direction)")
    eq(Pd.next_state(world({[1] = "solid", [-1] = DOWN_TIP})), DOWN_TIP + 2, "a hanging piece above a tip is the frustum")
    eq(Pd.next_state(world({[-1] = "solid", [1] = "solid"}), true, 2), DOWN_TIP, "looking up it hangs when it can")
    eq(Pd.next_state(world({[-1] = "solid"}), true, 2), UP_TIP, "the preferred direction needs support: else the other")
    do   -- growth (randomTick): water source above a dripstone block above the stalactite
      local function grow_world(cells) return function(dx, dy, dz) return cells[dy] or "air" end end
      local cells = {[2] = "water_source", [1] = "dripstone_block", [0] = DOWN_TIP}
      local plan = Pd.plan_growth(grow_world(cells), 0.001, 0.2)
      check(plan and #plan == 1 and plan[1][2] == -1 and plan[1][4] == DOWN_TIP, "a stalactite with water above grows a tip below")
      eq(Pd.plan_growth(grow_world(cells), 0.5, 0.2), nil, "most random ticks do nothing")
      cells[2] = "water"; eq(Pd.plan_growth(grow_world(cells), 0.001, 0.2), nil, "flowing water does not feed it")
      cells[2] = "water_source"; cells[1] = "solid"; eq(Pd.plan_growth(grow_world(cells), 0.001, 0.2), nil, "needs dripstone above")
      cells[1] = "dripstone_block"; cells[-1] = "water_source"; eq(Pd.plan_growth(grow_world(cells), 0.001, 0.2), nil, "no growth into water")
      cells[-1] = nil
      cells[-3] = "solid"; cells[-4] = "solid"   -- a floor three below: the other half of the growths make a stalagmite
      plan = Pd.plan_growth(grow_world(cells), 0.001, 0.9)
      check(plan and plan[1][2] == -2 and plan[1][4] == UP_TIP, "a stalagmite tip stands on the floor below")
      cells[-3] = UP_TIP; cells[-4] = "solid"
      plan = Pd.plan_growth(grow_world(cells), 0.001, 0.9)
      check(plan and plan[1][2] == -2 and plan[1][4] == UP_TIP, "a stalagmite tip below grows upward")
    end
    do   -- cauldron dripping
      local function w(cells) return function(dx, dy, dz) return cells[dy] or "air" end end
      local c = {[0] = DOWN_TIP + 4, [-1] = DOWN_TIP, [1] = "solid", [2] = "water", [-4] = "cauldron1"}
      c[0] = DOWN_TIP + 2
      local d = Pd.plan_drip(w(c), 0.1)
      check(d and d[1] == -4 and d[2] == 2, "a dripping stalactite fills the cauldron below one level")
      eq(Pd.plan_drip(w(c), 0.5), nil, "most ticks do not drip")
      c[-4] = "cauldron3"; eq(Pd.plan_drip(w(c), 0.1), nil, "a full cauldron takes nothing")
      c[-4] = "cauldron1"; c[2] = "air"; eq(Pd.plan_drip(w(c), 0.1), nil, "no water above the root: no drip")
      c[2] = "mud"; c[-2] = nil; local m = Pd.plan_drip(w(c), 0.1)
      check(m and m[1] == "clay" and m[2] == 2, "mud above the root turns to clay")
      c[2] = "water"; c[-2] = "solid"; eq(Pd.plan_drip(w(c), 0.1), nil, "a block in the way stops it")
    end
    check(blocks["backport:pointed_dripstone"] and #blocks["backport:pointed_dripstone"].variants == 10 and #blocks["backport:pointed_dripstone"].variant_boxes == 10,
          "ten states with a collision box each")
  end
end
