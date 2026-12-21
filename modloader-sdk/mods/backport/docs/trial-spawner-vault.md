# Trial spawner and vault: groundwork notes (not built)

Java 1.21. Both are block entities with state: the trial spawner tracks detected players, spawned mobs and a cooldown;
the vault tracks which players already looted it and shows its loot item.

What exists now that they can use:
- Block families by phase with `redstone_signal` / `comparator_output` (target block, copper bulb, sculk sensor): a spawner's
  states inactive / waiting / active / ejecting / cooldown (ominous or not) are blocks, as the sensor's phases are.
- A tick-owning Lua module with timers that survive nothing (lib/vibrations.lua) and random-tick recovery for a block saved
  mid-phase; the same pattern fits the spawner's cooldown. State that must survive a reload (players that looted a vault, the
  spawner's mob list) needs persistence: `lce.entity_data_set` is per entity, `lce.store` is per world (global scope) and can hold
  a table of "x,y,z" -> data for both.
- `lce.spawn_entity` and `lce.world.nearby` for the spawner's player detection (14 block radius) and mob spawning (the key
  `trial_spawner` loads a spawn-data table per spawner: configurable here as a Lua table, not NBT).
- Items: the trial key, ominous trial key and the vault loot need the loot tables; Lua can draw from a table in the vault's
  `BlockUse`.

Missing: chunk-saved block entity data (a custom spawn-data per block, which vanilla gets from NBT), the spawner's particles and
mob-spawn ring, and the wind charge / breeze mobs it spawns by default. Do the persistence helper first (a `lib/block_data.lua`
over `lce.store`, keyed by level + position), then the vault (simplest), then the spawner.
