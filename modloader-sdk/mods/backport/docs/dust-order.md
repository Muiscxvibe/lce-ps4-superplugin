# Redstone dust update order (Java HashSet order)

What changed: `plugin/dustorder_lce.cpp` (with `plugin/dustorder195.h`) makes 1.95's redstone dust call `Level::updateNeighborsAt` on the wire and its six
neighbours in the order Java 26.3's `HashSet<BlockPos>` iterates (see PARITY.md, "Dust update order"). It is a `.text` patch of the game's
`RedStoneWireBlock` loop (word at `0x5b1410`, thunk on a page near the image); it installs once, about 20 seconds after boot and only while no world is
running, and logs `DUSTORDER installed: ...` (or `DUSTORDER refused/FAILED: ...`, in which case the game is unchanged) to the remote log.
There is no switch: Java's order is the target.

Host and emulator tests (`plugin/run_dustorder_test.sh`): the sorter against 600 orders made by Java 26.3 itself (`tests/dustorder195/DustOrder.java`, real
`BlockPos` and `HashSet`), all 5040 input orders of the hand-computed origin case, malformed input left alone, and the game's real `0x5b12c0` in Unicorn with the
patch applied (1800 shuffled game orders all end up in Java's order; without the patch the game differs from Java for most).

## PS4 test circuit (a piston race decided only by the dust's update order)

All coordinates are offsets from a lone redstone dust `D` (nothing else touches it except the stones below). Use a flat creative world; y is the dust's y.

```
        x:   D-0  D+1  D+2            (z = D-2 row, z = D-1 row, z = D row; north is -z)
z = D-2:      N    Y    .             N = normal piston at (0,0,-2) facing EAST, Y = cobblestone at (1,0,-2)
z = D-1:      S1   .    X             S1 = stone at (0,0,-1), X = cobblestone at (2,0,-1)
z = D  :      D    S2   E             D = dust, S2 = stone at (1,0,0), E = piston at (2,0,0) facing NORTH
z = D+1:      L (lever on the south face of a stone at (0,0,1))
```

* `N` (normal piston, facing east) at `D+(0,0,-2)`; `Y` cobblestone at `D+(1,0,-2)` (the block `N` pushes).
* `E` (normal piston, facing north) at `D+(2,0,0)`; `X` cobblestone at `D+(2,0,-1)` (the block `E` pushes).
* Stone `S1` at `D+(0,0,-1)` (powered by the dust, powers `N`), stone `S2` at `D+(1,0,0)` (powers `E`).
* The dust at `D`, a stone at `D+(0,0,1)` with a lever on its south face (flipping it powers the dust).
* The whole thing sits on a solid floor; nothing else within two blocks.

`N` is only a neighbour of the set member `D+NORTH` (that is `S1`), `E` only of `D+EAST` (`S2`), so the piston that is notified first, and queues its block event
first, is decided by the order of the dust's update set alone. Both pushes aim at the cell `D+(2,0,-2)`:

* **N first** (Java order puts the north neighbour before the east one): `Y` goes to `(2,0,-2)`; `E` then pushes `X` into it and `Y` goes on. Final: `X` at `D+(2,0,-2)`,
  `Y` at `D+(2,0,-3)`.
* **E first**: `X` goes to `(2,0,-2)`; `N` then pushes `Y` into it and `X` goes on. Final: `Y` at `D+(2,0,-2)`, `X` at `D+(3,0,-2)`.

`python3 tests/dustorder195/predict.py x y z` prints Java 26.3's answer for a dust at `x y z` (and the full update order), `--find` lists positions near the
origin for both outcomes. Near the origin the answer follows the dust's hash bucket `b = ((y + 31z) * 31 + x) & 15`: E first when `b` is 0 or 15, otherwise N first.
Examples (y = 64): dust at `(0, 64, 1)` -> N first; dust at `(0, 64, 0)` -> E first; `(0, 64, 15)` -> E first; `(0, 64, 3)` -> N first.

Steps:
1. Build the circuit with the dust at `(0, 64, 1)`, flip the lever on: `X`/`Y` must end as in the "N first" case. Reset (lever off, put `X`, `Y` back, pistons retract).
2. Move the whole build so the dust is at `(0, 64, 0)` (or `(0, 64, 15)`): it must end as in the "E first" case.
3. Without the patch (older build) the result does not depend on the position in this way (it follows the game's own set order), so a run that matches the table at
   both positions is the proof; a run that gives the same result at both is the unpatched behaviour.
4. For a tick-by-tick comparison with Java: repeat the same two builds in Java 26.3 at the same absolute coordinates, they end identically.

Notes: the lever turns the dust on (power 0 -> 15) and later off (15 -> 0): both changes send the 7 updates; the circuit is decided at the first one, because
the pistons then have extended. To repeat, break and replace `X`, `Y` and the extended pistons (or use sticky pistons and pull the lever back).
Uncertain: whether a lone dust powers the stones next to it on the console exactly like in Java (it does in 1.12 code: a wire with no connections powers every
horizontal side); if `N` and `E` do not extend at all, that is the issue, not the order.
