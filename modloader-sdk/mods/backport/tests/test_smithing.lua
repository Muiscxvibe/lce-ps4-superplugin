-- Smithing transform copies all base metadata and wear; CraftAssemble leaves ingredient consumption to crafting.
package.path = "mods/backport/scripts/?.lua;" .. package.path

local tag = '{ench:[{id:16s,lvl:3s}],display:{Name:"Named tool",Lore:["kept"]},RepairCost:5,CustomData:{token:"kept too"}}'
local got = {}
lce = {
  player = {SLOT = {CRAFT_GRID = 100, CRAFT_RESULT = 200}},
  nbt = {
    get = function(target, path)
      got.read_slot, got.path = target.slot, path
      return target.slot == 101 and tag or "{}"
    end,
    merge = function(target, snbt)
      got.write_slot, got.tag = target.slot, snbt
    end
  }
}

local h
local ctx = {on = function(name, callback) assert(name == "CraftAssemble"); h = callback end}
require("lib.smithing").install(ctx, { ["backport:upgrade_sword"] = true }, function(id) return id == 276 end)

local base = {item = 276, aux = 12}
local ingredient = {item = 900, aux = 0}
local e = {recipe = "backport:upgrade_sword", grid = {{item = 0}, base, ingredient}}
h(e)
assert(e.out_aux == 12, "base durability damage must carry over")
assert(got.read_slot == 101 and got.path == "", "read the entire base tag")
assert(got.write_slot == 200 and got.tag == tag, "copy complete metadata verbatim to result")
assert(e.grid[2] == base and e.grid[3] == ingredient, "assemble must not consume or replace inputs")

-- A different recipe must not copy metadata or alter its output.
got.read_slot, got.write_slot = nil, nil
local other = {recipe = "other:recipe", out_aux = 7, grid = {base}}
h(other)
assert(other.out_aux == 7 and got.read_slot == nil and got.write_slot == nil)

print("ok")
