-- Java parity patches, applied to the feature definitions before anything is registered (main.lua):
--   * blocks that were drawn as plain boxes or the flower cross get Java's own model (lib/java_models.lua, generated from the Java
--     jar by tools/gen_java_models.py: geometry only) with the render layer and item form Java uses;
--   * the pictures those models name that no feature registers yet are registered here (own-drawn placeholder art; private builds
--     replace them with the Java pictures, tools/import_java_art.py);
--   * blocks drawn from a model use `texture` only for their flat item icon and particles: ICONS gives them Java's item picture.
local art = require("lib.art")
local JM = require("lib.java_models")
local P = {}

-- own-drawn placeholder: a two-tone check in a colour taken from the key (never a copy of a Java picture)
local function placeholder(key)
  local h = 7
  for c in key:gmatch(".") do h = (h * 31 + c:byte()) % 0xFFFFFF end
  local function mix(k)
    return art.c((math.floor(((h >> 16) & 255) * k) << 16) | (math.floor(((h >> 8) & 255) * k) << 8) | math.floor((h & 255) * k))
  end
  local rows = {}
  for y = 0, 15 do
    local r = {}
    for x = 0, 15 do r[#r + 1] = ((x // 4 + y // 4) % 2 == 0) and "a" or "b" end
    rows[#rows + 1] = table.concat(r)
  end
  return art.paint(rows, {a = mix(0.9), b = mix(0.6)})
end
P.placeholder = placeholder

-- block key -> def that registers it
local function index(defs)
  local by = {}
  for _, def in ipairs(defs) do
    for _, list in ipairs({def.blocks or {}, def.late_blocks or {}}) do
      for _, b in ipairs(list) do by[b.key] = {def = def, block = b} end
    end
  end
  return by
end

function P.apply(defs)
  local own = index(defs)
  local have = {}
  for _, def in ipairs(defs) do for _, t in ipairs(def.textures or {}) do have[t.key] = true end end
  local first = defs[1]
  -- pictures first (a model may name one)
  local keys = {}
  for k in pairs(JM.TEXTURES) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    if not have[k] then
      first.textures = first.textures or {}
      first.textures[#first.textures + 1] = {key = k, atlas = "terrain", art = placeholder(k)}
      have[k] = true
    end
  end
  local blocks = {}
  for key in pairs(JM) do if type(key) == "string" and key:find("^backport:") then blocks[#blocks + 1] = key end end
  table.sort(blocks)
  for _, key in ipairs(blocks) do
    local o = own[key]
    if o then
      local b, def = o.block, o.def
      def.models = def.models or {}
      local boxes
      for _, m in ipairs(JM[key]) do
        def.models[#def.models + 1] = {block = key, layer = m.layer, json = m.json, variant = m.variant, x = m.x ~= 0 and m.x or nil,
          y = m.y ~= 0 and m.y or nil, item = m.item, tint = m.tint}
        boxes = boxes or m.boxes
      end
      -- a model block needs a multi-box shape; the flower cross becomes the model's own boxes (still no collision)
      if b.cross then b.cross = nil end
      if b.box and not b.boxes then b.boxes, b.box = {b.box}, nil end   -- a model block takes a box list
      if not b.boxes and not b.variant_boxes then b.boxes = boxes end
    end
  end
  -- Java's bamboo fence and gate have their own pictures (the planks picture is only the particle)
  for _, k in ipairs({"backport:bamboo_fence", "backport:bamboo_fence_gate"}) do
    if own[k] then own[k].block.texture = k end
  end
  -- flat inventory / hand icons: a block drawn from a model shows `texture` as its item (the world uses the model's own pictures)
  local modelled = {}
  for _, def in ipairs(defs) do for _, m in ipairs(def.models or {}) do modelled[m.block] = true end end
  for key, icon in pairs(JM.ICONS) do
    local o = own[key]
    if o and modelled[key] then o.block.texture = icon end
  end
  -- blocks whose Java item is the full 3D block model: a flat icon rendered from that model, not the game's cube
  for key, icon in pairs(JM.ICONS3D) do
    local o = own[key]
    if o and modelled[key] then
      o.block.texture = icon
      for _, def in ipairs(defs) do for _, m in ipairs(def.models or {}) do if m.block == key then m.item = nil end end end
    end
  end
end

return P
