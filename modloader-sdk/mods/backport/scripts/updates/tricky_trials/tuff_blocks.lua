-- Java 1.21 Tricky Trials: polished tuff (4 tuff -> 4), tuff bricks (4 polished -> 4). Chiseled tuff and chiseled tuff bricks are
-- made from two slabs, as in Java (tuff_slabs.lua); the earlier two-block stand-in recipe is gone (the Java oracle checks every recipe).
local shared = require("shared.blocks")
local T = "backport:tuff"
local function cell(name) return {item = T, aux = shared.tuff_data(name)} end
local function square(from, to)
  local c = cell(from)
  return {key = "backport:" .. to, result = T, result_aux = shared.tuff_data(to), count = 4, width = 2, height = 2, cells = {c, c, c, c}}
end
return {
  id = "tuff_blocks", update = "tricky_trials", java = "1.21", title = "Tuff blocks", default = true,
  needs = {"tuff"}, uses = {"tuff_palette"},
  recipes = {
    square("tuff", "polished_tuff"),
    square("polished_tuff", "tuff_bricks"),
  },
}
