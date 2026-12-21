-- Baked sapling growth must read back every write and undo only its own exact states.
package.path = "scripts/?.lua;" .. package.path

local blocks, states, datas, writes = {}, {}, {}, {}
local ids, next_id = { ["minecraft:air"] = 0, ["minecraft:stone"] = 1, ["minecraft:dirt"] = 3 }, 400
local fail_at, mode, calls, fault_pos, stale_raw, stale_state, rollback_refuse
local function p(x, y, z) return x .. "," .. y .. "," .. z end
local function resolve(key)
  if not ids[key] then ids[key], next_id = next_id, next_id + 1 end
  return ids[key]
end
local function put(x, y, z, key, data)
  local k = p(x, y, z)
  data = data or 0
  states[k], datas[k], blocks[k] = key, data, resolve(key) | (data << 12)
end
_G.lce = {
  resolve_block = resolve,
  get_block = function(_, x, y, z)
    local k = p(x, y, z)
    if stale_raw and stale_raw[k] then
      local v = stale_raw[k]
      stale_raw[k] = nil
      return v
    end
    return blocks[k] or 0
  end,
  block_state = function(_, x, y, z)
    local k = p(x, y, z)
    if stale_state and stale_state[k] then
      local v = stale_state[k]
      stale_state[k] = nil
      return v
    end
    local key = states[k]
    return key and {key = key, data = datas[k] or 0} or nil
  end,
  set_block = function(_, x, y, z, key, data)
    calls = calls + 1
    writes[#writes + 1] = {p(x, y, z), key, data or 0}
    if rollback_refuse and key == "backport:cherry_sapling_stage1" then rollback_refuse = false; return 1 end
    if fail_at == calls then
      fail_at, fault_pos = nil, p(x, y, z)
      if mode == "false_after_write" then put(x, y, z, key, data); return 1 end
      if mode == "false_then_rollback_refusal" then put(x, y, z, key, data); rollback_refuse = true; return 1 end
      if mode == "false_wrong_state" then put(x, y, z, "minecraft:stone"); return 1 end
      if mode == "success_without_write" then return 0 end
      if mode == "wrong_state" then put(x, y, z, "minecraft:stone"); return 0 end
      if mode == "stale_block_readback" then
        local old = blocks[fault_pos] or 0
        put(x, y, z, key, data)
        stale_raw[fault_pos] = old
        return 0
      end
      if mode == "stale_state_readback" then
        local old = states[fault_pos]
        put(x, y, z, key, data)
        stale_state[fault_pos] = old and {key = old, data = datas[fault_pos] or 0} or nil
        return 0
      end
    end
    put(x, y, z, key, data)
    return 0
  end,
}

local Trees = require("lib.trees")
local function cherry_sample()
  local d = require("lib.tree_data").cherry
  return Trees.decode(d.samples[1], d.palette)
end
local function reset()
  blocks, states, datas, writes = {}, {}, {}, {}
  calls, fail_at, mode, fault_pos, rollback_refuse = 0, nil, nil, nil, false
  stale_raw, stale_state = {}, {}
  put(15, 64, -16, "minecraft:dirt")
  put(15, 65, -16, "backport:cherry_sapling_stage1")
end
local function baseline(cells)
  local out = {}
  for _, c in ipairs(cells) do
    local k = p(15 + c[1], 65 + c[2], -16 + c[3])
    out[k] = {blocks[k] or 0, states[k]}
  end
  out[p(15, 64, -16)] = {blocks[p(15, 64, -16)], states[p(15, 64, -16)]}
  out[p(15, 65, -16)] = {blocks[p(15, 65, -16)], states[p(15, 65, -16)]}
  return out
end
local function check_baseline(before, except_key, except_state, label)
  for k, v in pairs(before) do
    if k == except_key then
      assert((blocks[k] or 0) == resolve(except_state) and states[k] == except_state, label .. " preserves changed cell " .. k)
    else
      assert((blocks[k] or 0) == v[1] and (states[k] or "minecraft:air") == (v[2] or "minecraft:air"), label .. " restores " .. k)
    end
  end
end
local function grow()
  return Trees.grow_named("level", 15, 65, -16, "cherry", function() return 1 end,
    {{15, -16, "backport:cherry_sapling_stage1"}})
end
local function run_failure(kind)
  reset()
  local before = baseline(cherry_sample())
  mode, fail_at = kind, 2 -- sample one ground write, then its root log
  assert(not grow(), kind .. " causes a failed tree placement")
  assert(fault_pos == p(15, 65, -16), kind .. " reaches the sapling's root write")
  if kind == "wrong_state" or kind == "false_wrong_state" then
    check_baseline(before, fault_pos, "minecraft:stone", kind)
  else
    check_baseline(before, nil, nil, kind)
  end
end

run_failure("false_after_write")
run_failure("false_then_rollback_refusal")
run_failure("success_without_write")
run_failure("stale_block_readback")
run_failure("stale_state_readback")
run_failure("wrong_state")
run_failure("false_wrong_state")

print("tree writeback rollback: passed")
