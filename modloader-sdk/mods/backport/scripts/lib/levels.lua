-- Which dimension a level pointer is: events carry a level pointer, only lce.world.state() (inside that level's frame) says the
-- dimension. Features that persist per dimension (lib/block_data.lua) call touch(level) in every callback that has a level; the first
-- time a level is seen the on_new hooks run (restore what was saved for that dimension). A new world makes new pointers.
local M = {dims = {}, hooks = {}}
function M.on_new(fn) M.hooks[#M.hooks + 1] = fn end
function M.touch(level)
  if not level then return nil end
  local d = M.dims[level]
  if d ~= nil then return d end
  local ok, st = pcall(function() return lce.world and lce.world.state and lce.world.state() end)
  d = ok and st and st.dimension or 0
  d = require("lib.block_data").dimnum(d)   -- the game names it ("overworld", "nether", "end"): the number every store key uses
  M.dims[level] = d
  for _, fn in ipairs(M.hooks) do pcall(fn, level, d) end
  return d
end
function M.dim(level) return M.dims[level] end
function M.forget_all() M.dims = {} end
function M.reset() M.dims = {}; M.hooks = {} end
return M
