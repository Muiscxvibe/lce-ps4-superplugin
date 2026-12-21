-- Java 1.21 Tricky Trials: chiseled copper in each oxidation stage (it ages and scrapes like other copper).
-- Java makes it only from two cut copper slabs; that recipe belongs to caves_cliffs_1/cut_copper_steps (the slabs), so this feature has no recipe of
-- its own (an earlier two-cut-block recipe, which Java lacks, was removed).
local shared = require("shared.blocks")
local C = "backport:copper"
local def = {
  id = "chiseled_copper", update = "tricky_trials", java = "1.21", title = "Chiseled copper", default = true,
  needs = {"copper"}, uses = {"copper_palette"}, recipes = {},
}
return def
