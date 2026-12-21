-- Java 1.16 respawn anchor (RespawnAnchorBlock; hardness 50, blast resistance 1200 as the jar, diamond pickaxe, light 0 / 3 / 7 / 11 / 15
-- by charge): five blocks, one per charge 0..4 (only the empty one has an item; the others drop it).
--  * Glowstone in hand on an anchor with charge < 4: +1 charge, one glowstone used (not in Creative).
--  * Used otherwise with charge > 0: outside the Nether it explodes (radius 5, fire, block damage; the anchor is removed first).
--  * Used in the Nether with charge > 0: the player's respawn position becomes the anchor (lce.player.set_respawn, stored in the player's save like a bed).
--  * A player who dies with the anchor as respawn position (and the anchor still charged) is taken back to the Nether by the portal route
--    (lce.player.change_dimension) and put on the first safe spot of Java's RESPAWN_OFFSETS around it (DismountHelper's checks as far as block ids allow:
--    two passable cells, nothing harmful in them, solid non-hazard floor); the anchor loses one charge. The anchor is kept per world and player in lce.store
--    (key respawn_anchor) next to the game's own respawn position, so it survives a restart.
--  * Messages and sounds: "Respawn point set" in chat; the nearest 1.95 sounds stand in for Java's charge / set spawn / deplete sounds (random.orb,
--    random.levelup, random.fizz: no new sound files).
-- Not here: Java's second-hand glowstone rule, the exact collision-box test of DismountHelper, the world-spawn fallback when the anchor was destroyed (the
-- player is brought back to the Overworld with a chat line instead), the portal the route may make in the Nether.
local D = require("lib.blockdef")
local art = require("art.blocks")
local KEY = {"backport:respawn_anchor", "backport:respawn_anchor_1", "backport:respawn_anchor_2", "backport:respawn_anchor_3", "backport:respawn_anchor_4"}
local LIGHT = {0, 3, 7, 11, 15}
local def = {id = "respawn_anchor", update = "nether", java = "1.16", title = "Respawn anchor", default = true, needs = {"crying_obsidian"}, textures = {}, blocks = {}}
def.textures[#def.textures + 1] = D.tex("backport:respawn_anchor_bottom", art.plain(0x7201, 0x1b1426))
def.textures[#def.textures + 1] = D.tex("backport:respawn_anchor_top_off", art.chiseled(0x2a1f3a))
def.textures[#def.textures + 1] = D.tex("backport:respawn_anchor_top", art.chiseled(0x5a2a8a))
for i = 0, 4 do
  def.textures[#def.textures + 1] = D.tex("backport:respawn_anchor_side" .. i, art.plain(0x7210 + i, i == 0 and 0x2a1f3a or 0x4a2a7a))
  local b = D.block(KEY[i + 1], "Respawn Anchor", {hardness = 50000, resistance = 1200000, tool = "pickaxe", tier = 4, light = LIGHT[i + 1],
    texture = {up = i == 0 and "backport:respawn_anchor_top_off" or "backport:respawn_anchor_top", down = "backport:respawn_anchor_bottom",
               side = "backport:respawn_anchor_side" .. i}, tab = "minecraft:building_blocks"})
  if i > 0 then b.no_item = true; b.drop = KEY[1] end
  b.comparator, b.comparator_output = true, math.floor(i * 15 / 4)   -- RespawnAnchorBlock.getScaledChargeLevel(state, 15): 0, 3, 7, 11, 15
  def.blocks[#def.blocks + 1] = b
end
local CO, GS = "backport:crying_obsidian", "minecraft:glowstone"
def.recipes = {{key = KEY[1], result = KEY[1], count = 1, width = 3, height = 3, cells = {CO, CO, CO, GS, GS, GS, CO, CO, CO}}}
def.KEY, def.LIGHT = KEY, LIGHT

function def.pos_key(x, y, z) return x .. "," .. y .. "," .. z end
-- Java RespawnAnchorBlock.RESPAWN_OFFSETS: the 8 horizontal neighbours, the same one block down, the same one block up, then straight up.
local HORIZ = {{0, -1}, {-1, 0}, {0, 1}, {1, 0}, {-1, -1}, {1, -1}, {-1, 1}, {1, 1}}
def.RESPAWN_OFFSETS = {}
for _, dy in ipairs({0, -1, 1}) do for _, h in ipairs(HORIZ) do def.RESPAWN_OFFSETS[#def.RESPAWN_OFFSETS + 1] = {h[1], dy, h[2]} end end
def.RESPAWN_OFFSETS[#def.RESPAWN_OFFSETS + 1] = {0, 1, 0}
-- DismountHelper.findSafeDismountLocation, as far as block ids allow: the cell and the one above must hold no collision box and nothing harmful (fire, lava, cactus, magma
-- in the cell; lava, fire, magma or a void as the floor), and the floor must be solid ground. block(dx, dy, dz) -> block id (0 air); returns {dx, dy, dz} or nil.
local PASSABLE = {[0] = true, [6] = true, [30] = true, [31] = true, [32] = true, [37] = true, [38] = true, [39] = true, [40] = true, [50] = true, [55] = true,
                  [59] = true, [63] = true, [66] = true, [68] = true, [69] = true, [70] = true, [72] = true, [75] = true, [76] = true, [77] = true, [78] = true,
                  [106] = true, [175] = true}
local HARMFUL_IN = {[10] = true, [11] = true, [51] = true, [81] = true, [213] = true, [8] = true, [9] = true}
local BAD_FLOOR = {[0] = true, [8] = true, [9] = true, [10] = true, [11] = true, [51] = true, [213] = true, [81] = true}
function def.safe_cell(at, head, floor)
  if not (at and head and floor) then return false end
  at, head, floor = at & 0xfff, head & 0xfff, floor & 0xfff
  return PASSABLE[at] == true and PASSABLE[head] == true and not HARMFUL_IN[at] and not HARMFUL_IN[head] and not BAD_FLOOR[floor] and not PASSABLE[floor]
end
function def.stand_up(block)
  for _, o in ipairs(def.RESPAWN_OFFSETS) do
    if def.safe_cell(block(o[1], o[2], o[3]), block(o[1], o[2] + 1, o[3]), block(o[1], o[2] - 1, o[3])) then return o end
  end
  return nil
end

function def.behaviour(ctx)
  local pending = {}
  local stone
  local function snd(level, x, y, z, name) if lce.play_sound then pcall(lce.play_sound, level, x, y, z, name) end end
  local function charge_of(st)
    for i, k in ipairs(KEY) do if st and st.key == k then return i - 1 end end
  end
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local charge = charge_of(st)
    if not charge then return end
    stone = stone or lce.resolve_item("minecraft:glowstone")
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    if held and held.item_id == stone and charge < 4 then
      lce.set_block(e.level, e.x, e.y, e.z, KEY[charge + 2], 0)
      snd(e.level, e.x + 0.5, e.y + 0.5, e.z + 0.5, "random.orb")   -- RESPAWN_ANCHOR_CHARGE (the nearest 1.95 sound)
      if not (ps.gamemode == "creative" or ps.gamemode == 1) then lce.consume_held_item(e.player, 1) end
      return true
    end
    if charge == 0 then return end
    if ps.dimension ~= "nether" then
      lce.set_block(e.level, e.x, e.y, e.z, "minecraft:air", 0)
      lce.explode(e.level, e.x + 0.5, e.y + 0.5, e.z + 0.5, 5.0, true, true)
      return true
    end
    -- the Nether: it becomes the respawn position, kept in the player's save (lce.store, per world and player) and in the game's own respawn position
    -- (not forced: PlayerList::respawn would otherwise send the player to these coordinates in the Overworld)
    lce.store.player_set(e, "respawn_anchor", {x = e.x, y = e.y, z = e.z})
    lce.player.set_respawn(e.player, e.x, e.y, e.z, false)
    snd(e.level, e.x + 0.5, e.y + 0.5, e.z + 0.5, "random.levelup")   -- RESPAWN_ANCHOR_SET_SPAWN
    lce.send_chat(e.player, "Respawn point set")
    return true
  end)
  -- death: take the player to the Nether when the stored respawn position is the anchor kept for them
  ctx.on("PlayerRespawn", function(e)
    if not ctx.live() or not e.player then return end
    local a = lce.store.player_get(e, "respawn_anchor")
    local r = lce.player.get_respawn(e.player)
    if type(a) == "table" and r and r.x == a.x and r.y == a.y and r.z == a.z then pending[e.name or e.player] = {player = e.player, anchor = a, ev = e} end
  end)
  ctx.on("ServerTick", function()
    if not ctx.live() then return end
    for name, w in pairs(pending) do
      if not w.sent then
        w.sent = true
        if not lce.player.change_dimension(w.player, "nether") then pending[name] = nil end
      end
    end
  end)
  -- arrival in the Nether: the level of this event is the Nether's; check the anchor and its charge, use one, put the player beside it
  ctx.on("PlayerDimensionChange", function(e)
    if not ctx.live() or e.dimension ~= "nether" then return end
    local w = pending[e.name or e.player]
    if not w then return end
    pending[e.name or e.player] = nil
    local a = w.anchor
    local st = lce.block_state(e.level, a.x, a.y, a.z)
    local charge = charge_of(st)
    local spot = charge and charge > 0 and def.stand_up(function(dx, dy, dz) return lce.get_block(e.level, a.x + dx, a.y + dy, a.z + dz) end)
    if spot then
      lce.set_block(e.level, a.x, a.y, a.z, KEY[charge], 0)   -- one charge used
      snd(e.level, a.x + 0.5, a.y + 0.5, a.z + 0.5, "random.fizz")   -- RESPAWN_ANCHOR_DEPLETE
      lce.player.teleport(w.player, a.x + spot[1] + 0.5, a.y + spot[2], a.z + spot[3] + 0.5)
    else
      lce.store.player_set(w.ev, "respawn_anchor", nil)
      lce.player.set_respawn(w.player, nil)
      lce.send_chat(w.player, "Your respawn anchor was missing or had no charge")
      lce.player.change_dimension(w.player, "overworld")
    end
  end)
end
return def
