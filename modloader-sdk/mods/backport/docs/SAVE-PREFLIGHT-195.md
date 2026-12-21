# Backport 1.95 save preflight

This is an offline, read-only comparison for the expanded Backport blocks from before `1745f600` and the grouped blocks introduced in `1745f600`. A result is never permission to open the save in a different build. Work from a copied split save and preserve the original package, ledger, mod selection, configuration and save together.

## What identifies a block

- `/data/lce-mods/reservations/sdk-ids-v1.txt` is the durable allocation authority for SDK numeric IDs, including inactive reservations. The loader claims an existing `(kind, key)` at its recorded ID even if the allocation cap has since dropped. A retired block still reserves its BlockItem alias (`B` when `B < 256`, otherwise `B + 768`). Never regenerate a source ledger from package registration order.
- `/data/lce-mods/reservations/worlds/<id>.txt` is the advisory registration snapshot for a world. Use the record from the period when the saved data was written. A newer record can overwrite its old package context. It records the whole accepted plan, not which IDs the world used, and older builds could write the plan even if native publication failed. Matching the ledger and record does not prove publication.
- The copied PS4 split `savedata0/GAMEDATA_XXXXXXXX` regions contain the packed terrain words the scanner counts, including the second storage layer. The backing storage reader strips bit 15 before lookup. Normal bits are `(block_id << 4) | aux`. Old declarations could use 12-bit IDs, so an observed high bit can be either that storage flag or part of a stale declared ID. Separately, retail terrain dispatch at `0x5b513d` redirects IDs above 1024 to `id - 768`. Neither a package declaration nor the lower slot tells us which meaning survived an old load/save round trip.
- Transfer by logical name and data, not by numeric equality. For example, old `backport:glow_lichen_1` means a down-face mask and becomes new `backport:glow_lichen_0` with data `1`. The new `_1` is the 16–31 group. Old `backport:white_candle_4` becomes `backport:white_candle` with data `3`. Black lit candles and cakes use `_b` because black is the seventeenth color. The 359 state rules are tested against the new gameplay Lua.

## Run against copied inputs

From the repository root, use Rust and Python 3.9+ to scan and compare copied data. The tool writes only to standard output. Point the shell output files somewhere outside the save directory.

```sh
rustc -O --edition=2024 -A dead_code tests/chunkstore195/scan_terrain195.rs -o /tmp/scan_terrain195
/tmp/scan_terrain195 /path/to/copied/savedata0 > /tmp/terrain-states.txt
python3 -B modloader-sdk/mods/backport/tools/save_preflight.py \
  --source-record /path/to/original-world.mods --source-ledger /path/to/original-sdk-ids-v1.txt \
  --target-record /path/to/target-world.mods --target-ledger /path/to/target-sdk-ids-v1.txt \
  --terrain-states /tmp/terrain-states.txt > /tmp/backport-preflight.json
```

The preflight refuses invalid checksums, duplicate ownership, BlockItem alias collisions, records inconsistent with a provided ledger, and recognizable swapped package layouts. `remap_required` is a logical candidate and not a rewrite. `unverified_legacy_alias`, `ambiguous_flag_or_id`, `inactive_source_reservation` and `unknown_source_slot` require more evidence rather than a default block. `target_native_blockers` are illegal registrations for the entire target startup, even when the world does not use them. `outside_known_sdk_space` is outside this tool's SDK checks, not a validated stock ID.

This first preflight does not scan inventories, containers or other entity/block-entity NBT, scheduled ticks, separate tall/infinite stores, or legacy chunks stored in a different format. It lists changed non-block declarations because those still need a separate audit. Until those domains are addressed, this report cannot establish that an entire save is compatible.

## Reproduce a package-only fixture

The existing host composite test runs the packages' Lua in a fresh in-memory registration fixture. `--fixture-ledger` emits a **synthetic** ledger. Passing one back in is useful to test reservation pressure and retains no changes. Never install these fixture files or compare their numeric IDs with an actual save. `--fixture` in the Python tool labels the output and rejects a real terrain histogram.

```sh
make -C modloader-sdk SAN= build/host/test_composite195 build/host/backport/lua54
modloader-sdk/build/host/test_composite195 --fixture-worldmods /path/to/old/mod.lcm 4095 > /tmp/expanded.txt
modloader-sdk/build/host/test_composite195 --fixture-ledger /path/to/old/mod.lcm 4095 > /tmp/expanded-ids.txt
modloader-sdk/build/host/test_composite195 --fixture-worldmods /path/to/new/mod.lcm 1024 > /tmp/grouped.txt
python3 -B modloader-sdk/mods/backport/tools/save_preflight.py --fixture \
  --source-record /tmp/expanded.txt --source-ledger /tmp/expanded-ids.txt --target-record /tmp/grouped.txt
modloader-sdk/build/host/test_composite195 --fixture-worldmods /path/to/new/mod.lcm 1024 /tmp/expanded-ids.txt
python3 -B modloader-sdk/mods/backport/tests/test_save_preflight.py \
  --scanner /tmp/scan_terrain195 --lua modloader-sdk/build/host/backport/lua54
```

The exact older public package replayed at 897 blocks and the exact `1745f600` package at 646. The fresh fixture reported 322 declaration remaps, 356 unchanged candidates and 219 unverified legacy aliases. Reusing the expanded fixture ledger with the grouped package failed commit with `block ID range exhausted`. Neither result recovers any actual save's source ledger.
