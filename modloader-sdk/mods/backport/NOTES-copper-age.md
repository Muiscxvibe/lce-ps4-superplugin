# Copper Age: what still needs SDK / engine work (branch backport/copper-age)

Everything else in the copper bulb, torch, lantern, bars and chain rows is done and oracle-checked (see PARITY.md "Copper"). Open items, with exactly what they need:

## 1. Copper horse armour (Java 1.21.9; items/copper_horse_armor.json, equipment/copper.json layer `horse_body`, texture `entity/equipment/horse_body/copper.png`)
Java facts (from the 26.3 jar and the oracle): stack 1, armour 4, toughness 0, no durability, not enchantable; found in the same chests as the other horse armours;
no crafting recipe. Not registered, because an item that cannot be worn would be a stand-in.
Needed, in order:
1. **An item class that the horse's armour rules accept.** `Horse::isArmor` (vptr +0x1070, `0x36b980`) tests for the four stock horse armour ids, and `HorseArmorSlot::mayPlace`
   (vptr 0x1272a28, +0x30) asks it. A new API flag (for example `LCE_ITEM_FLAG_HORSE_ARMOR` with `armor_points`) must extend that test to the mod item ids; the dispenser
   route (`dispenser_horse.lua`, `ids.armor`) and `right-click a horse with it` then work through the same rule (see docs/horse-equip.md rounds 5 and 6).
2. **The armour value.** Stock Horse reads its protection from a per-armour-type table (not mapped yet in docs/horse-equip.md); the table must take a mod type with protection 4
   (the engine's own getDamageAfterArmorAbsorb then absorbs, as the wolf armour does through the armor attribute).
3. **The armour layer.** The horse renderer picks the layer texture from the armour type read out of the horse's chest slot 1. It needs a lookup that returns a mod texture
   (Java's `copper.png`, 64x32 like the stock layers) for the mod item, the same way `items195` API 1.12 lands a render index on a mod name wstring for the humanoid armour layers.
Until the hooks exist nothing here can be approximated; when they do, the item is one `register_item` + the texture import line in tools/import_java_art.py (`item/copper_horse_armor`).

## 2. Copper torch flame (`particle/copper_fire_flame.png`, particles/copper_fire_flame.json)
The torch is the game's own TorchBlock (LCE_SHAPE_TORCH), whose animateTick spawns the stock flame and smoke. Java spawns `COPPER_FIRE_FLAME` (a FlameParticle with the
green-blue picture) at the same spot. Needed: (a) a `flame` preset in `modules/particles195` (FlameParticle: lifetime, size and motion as Java's, `copper_fire_flame.png`
as the picture; the existing presets are `electric_spark`, `falling_spore_blossom`, `spore_blossom_air`, `block_marker`), (b) a hook on the mod torch block's animateTick
(a per-block `LCE_BLOCK_FLAG`, or a client-side random-display-tick event) that spawns it instead of the stock flame. Server-side Lua cannot stand in: random ticks are far rarer than animateTick.

## 3. Sounds
- Copper block sound types (bulb, bars, chain, lantern, torch break / step / place / hit / fall): the game has eight stock types; `lib/sound_types.lua` maps to the nearest stock event
  at a pitch. Needs custom block sound banks (lce_block_desc.sound_type pointing at mod sounds).
- DONE: lce.play_sound options `{range =, pitch =, volume =}` (lce:world_access 1.15 `play_sound_ex`, API 1.63) give the bulb Java's 6-block attenuation and 0.75 turn_off pitch.
- The toggle sound is made from `BlockNeighbor`, which must run before the engine's own swap (`b195_power_swap_dispatch` calls the original neighborChanged first, then swaps).
  If the event order is the other way on the console, the sound is silent (no false clicks), not wrong: check on a console.
