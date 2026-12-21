# Piston event types (Java 26.3 `checkIfExtend` / `triggerEvent`)

`plugin/pistonevent_lce.cpp` (with `plugin/pistonevent195.h`) brings 1.95's piston events to Java 26.3's. It is a set of byte-verified `.text` patches
and two vtable words, installed once, about 20 s after boot and only while no world runs. Log line: `PISTONEVENT installed: ...` (or `refused` /
`FAILED`, in which case the game is unchanged). No switch: Java's behaviour is the target.

## What Java does

`PistonBaseBlock.checkIfExtend` (26.3, confirmed with javap): a piston that must retract looks at the cell two in front of it. If that is a
`moving_piston` with the same facing whose block entity is extending, and `getProgress(0) < 0.5`, or `getLastTicked() == level.getGameTime()`, or
`level.isHandlingTick()`, it sends block event type **2** instead of 1. `triggerEvent` treats types 1 and 2 alike for the signal re-check
(`getNeighborSignal` true re-extends) and for the retraction, but a sticky piston pulls the block back only for **type 1**
(`type == 1 && !air && isPushable(...) && (push reaction PUSH_PULL || piston || sticky piston)`); every other outcome ends in
`level.removeBlock(pos.relative(direction), false)` (the head goes). `isHandlingTick` is true for the whole of `ServerLevel.tick` up to and including
`runBlockEvents`; `lastTicked` is stamped by `PistonMovingBlockEntity.tick` with the game time.

## 1.95 and what the patch changes

| Part | 1.95 (RE) | Patch |
|---|---|---|
| checkIfExtend `0x535230` | always sends type 1 (`mov ecx, 1` at `0x535431`), 1.12 shape | the 5 bytes become `call` to a thunk that returns Java's type from `lce_piston_retract_type` (head cell = moving piston `0x1410de8`, entity vptr `0x12a2aa8`, direction `+0x48`, extending `+0x50`, progressO `+0x64` = Java `getProgress(0)`) |
| lastTicked | the moving piston entity has no such field (all 0x68 bytes used) | the entity's tick (vtable `0x12a2aa8 + 0x40`, `0x53bf20`) is wrapped: it stamps the entity with `[[level+0x218]+0x68]` (LevelData game time) in a growable table kept by the plugin (server levels only); only the current game time matters, so the table drops older entries when it fills |
| isHandlingTick | no such flag | `ServerLevel::tick` (`0xcf51b0`, the function that runs the pending ticks, random ticks and `runTileEvents` at `0xcf564d`): the first 8 bytes become `jmp` to a thunk that records the level in a cell, the `dec dword [r12+0x568]` at its single exit (`0xcf56fb`) becomes a `jmp` to a thunk that clears it |
| triggerEvent `0x535c10` | recognises only type 1 (`cmp r14d, 1` at `0x535c9d` / `0x535e37`) | the PistonBaseBlock vtable word `+0x398` points to `lce_piston_trigger`, which passes type 2 on as 1 (every 1.95 check then behaves as Java's 1-or-2) and keeps the real type |
| sticky pull gate | after the moving-piston check (flag1, `finalTick`: same as Java) and the air / `isPushable 0x537990` / push reaction (`vt +0xd8` == normal, or the piston / sticky piston global) tests, `moveBlocks 0x5368c0` pulls, for any type | the `call 0x537990` at `0x53663e` goes to `lce_piston_is_pushable`: any type but 1 answers "not pushable", and every not-pulled outcome that reaches the call removes the head at once (`removeBlock`, level vtable `+0x188`, as the non-sticky code does) |
| TileEventPacket | `runTileEvents 0xcf5ac0` builds the packet from the event's b0 (`0xbca00` at `0xcf5c33`) | the call gets a thunk that turns a 2 into 1, so a client that does not know type 2 still retracts |

The rest of the retract path (the moving piston entity creation, `updateNeighborsAt`, the structure resolver for slime and honey in `moveBlocks`)
was read and is Java's. The one remaining difference: when the cell two in front is air (or the sticky piston has nothing to pull), 1.95 skips straight
to the sound and the head goes with its own neighbour update a moment later; Java removes it at once. That branch never reaches the patched call.

## Tests

`plugin/run_pistonevent_test.sh` (Unicorn, real 1.95 code): the 5 pristine windows and two vtable words match the image; the real `checkIfExtend`
with the patched site, over 160 combinations of head cell moving or not, extending, direction, progress, ticked this tick, handling tick, equals an
independent Python implementation of Java's rule; a control with the stock bytes always sends 1; the tick wrapper stamps server entities only (3000
entities, no cap); `lce_piston_trigger` passes 2 as 1 and keeps the real type; the patched `isPushable` call site in the real instructions around
`0x53663e` reaches the wrapper with the stock arguments; the `ServerLevel::tick` entry and exit thunks leave exactly the displaced prologue and the
`dec` behind and set / clear the level; the b0 thunk turns 2 into 1 only.

## PS4 circuit: a one-redstone-tick pulse on a sticky piston with a block to pull

Flat creative world, any y. North is -z. `P` is the sticky piston, facing up.

```
y+2        B                  B = cobblestone: the block a sticky piston pulls back
y+1        .                  the head cell (empty)
y          P  S  D            P = sticky piston facing up, S = stone, D = redstone dust on the ground, in a row along +x
y-1        stone floor
```

Pulse generator (a one-redstone-tick pulse = two game ticks, the classic torch pulse limiter) feeding `D`: lever `L` -> dust `D0`; `D0` also powers a
block `T1` that carries a redstone torch `T` (the torch inverts `L` with a one-redstone-tick delay) whose output is joined into the dust line `D`: while
the lever is on and the torch has not switched yet `D` is powered, one redstone tick later the torch cuts `D` off. Any known 1-tick pulse limiter works;
what matters is a pulse that is gone again while the piston head is still moving.

1. **Slow control**: replace the pulse generator by a plain lever on `D`. Lever on: `P` extends, the head sits at `y+1`, `B` stays at `y+2`. Lever off: `P`
   retracts and pulls `B` down to `y+1` (event type 1, Java and the patch alike).
2. **Short pulse** (the test): reset (`B` at `y+2`, `P` retracted), flip `L` once. The piston begins to extend and is told to retract while its head is still a
   moving block (`progress(0) < 0.5`, or ticked this game tick, or inside the level tick). Java 26.3 sends type 2: `P` retracts, **`B` is not pulled** (it
   stays at `y+2`), no item is dropped, the head is gone at once.
3. Repeat the short pulse without `B`: nothing to pull, the head goes (both versions).
4. Repeat 2 with a slime block as `B` and with a honey block (mod): the whole sticky group stays in step 2 and is pulled in step 1.
5. Repeat 2 and 1 with a non-sticky piston: no pull in either, the head goes.
6. Watch a second player's view (another console or a split-screen player): the piston animation retracts on both; the packet carries type 1 on the wire, so
   a client without the patch still retracts.

Without the `PISTONEVENT installed` log line step 2 shows the stock 1.95 result (what 1.95 does with the sticky pull on a short pulse).
