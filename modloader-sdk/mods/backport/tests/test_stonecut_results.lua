-- Generated stonecut rows must survive the helper's conversion without duplicate or lost result mappings.
-- The inventory API caps set_slot at 64 and give at 2304; current stonecutter outputs fit one stack.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local S = require("lib.stonecut")
local DATA = require("lib.stonecut_data")
local seen_key, seen_pair = {}, {}
local total = 0
local function parts(spec)
  local key, aux = spec:match("^(.-)|(%d+)$")
  return key or spec, tonumber(aux)
end

for owner, source in pairs(DATA) do
  local rows = S.recipes(owner)
  assert(#rows == #source, owner .. ": a generated recipe was lost")
  for i, r in ipairs(rows) do
    local src = source[i]
    assert(r.key and not seen_key[r.key], "duplicate recipe key: " .. tostring(r.key))
    seen_key[r.key] = true
    assert(r.stonecutting and r.shapeless and r.width == 1 and r.height == 1 and #r.cells == 1,
      r.key .. ": stonecut recipe must be one shapeless input")
    local src_input, src_in_aux = parts(src[1])
    local src_result, src_out_aux = parts(src[2])
    assert(r.cells[1].item == src_input and r.result == src_result, r.key .. ": input or result changed")
    assert(r.cells[1].aux == (src_in_aux or -1), r.key .. ": input data value changed")
    local out_aux = src_out_aux or 0
    assert(r.result_aux == out_aux and r.count == src[3], r.key .. ": result data value or count changed")
    assert(r.count >= 1 and r.count <= 64, r.key .. ": output cannot fit the inventory's one-stack set_slot limit")

    local pair = table.concat({src[1], src[2]}, "=>")
    assert(not seen_pair[pair], "duplicate input/result mapping: " .. pair)
    seen_pair[pair] = true
    total = total + 1
  end
end

-- Applying a feature must append every generated row exactly once and keep the ordinary rows intact.
local def = {id = "stonecutting", recipes = {{key = "backport:ordinary"}}}
S.apply(def)
assert(def.stonecutting_count == #DATA.stonecutting)
assert(#def.recipes == #DATA.stonecutting + 1 and def.recipes[1].key == "backport:ordinary")

print(("stonecut results: %d rows; unique mappings and complete result counts"):format(total))
