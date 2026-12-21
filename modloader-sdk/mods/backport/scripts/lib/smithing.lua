-- Java's SmithingTransformRecipe applies the base stack's original component patch to the recipe result.
-- 1.95's smithing table has no screen, so the upgrade is a crafting recipe (base + ingot); copy the
-- complete base tag and wear in CraftAssemble so custom metadata is preserved too. Input consumption
-- stays with the normal crafting flow.
local M = {}

-- recipes: set of recipe keys; base_ids(cell_item_id) -> true when that grid cell is the base piece (diamond gear)
function M.install(ctx, recipes, base_ids)
  local SLOT = lce.player and lce.player.SLOT
  ctx.on("CraftAssemble", function(e)
    if not recipes[e.recipe] or not SLOT or not SLOT.CRAFT_RESULT then return end
    for i, cell in ipairs(e.grid or {}) do
      if cell.item and cell.item ~= 0 and base_ids(cell.item) then
        e.out_aux = cell.aux or 0 -- LCE stores durability damage in aux.
        local ok, tag = pcall(lce.nbt.get, {slot = SLOT.CRAFT_GRID + i - 1}, "")
        if ok and type(tag) == "string" and tag ~= "" and tag ~= "{}" then
          pcall(lce.nbt.merge, {slot = SLOT.CRAFT_RESULT}, tag)
        end
        return
      end
    end
  end)
end
return M
