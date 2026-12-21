# Dispenser behaviour hook (built: extension `lce:dispense`)

`LCE_EV_DISPENSE` (`include/lce_mod_api.h`, `lce_ev_dispense`; Lua event `Dispense`, see MODDING.md) lets a mod handle a
fired dispenser. Retail 1.95 facts, all run against the real code in Unicorn (`modules/events195/tests/test_unicorn_dispenser195.py`):

- `DispenserBlock` vptr `0x1239608`: `+0x4d8` dispenseFrom(block, Level*, BlockPos*) `0x208780`; `+0x4e0` getDispenseMethod(block,
  shared_ptr<ItemInstance>*) `0x208b10` returns the behaviour object. The NoOp instance (global `0x1413f78`) skips the shot.
- dispenseFrom builds a BlockSource (`0xcf3e0`: +8 Level*, +0x10/+0x14/+0x18 x/y/z), asks the block entity for a random slot
  (vt `+0x1b8`; negative: levelEvent 1001), reads the stack (vt `+0x130`), calls behaviour vptr `+0x10`
  dispense(sret, behaviour, source, stack copy) and stores the result with setItem (vt `+0x148`).
- Block entity `addItem` is vt `+0x1c0` (`0x20a3f0`): the whole stack into the first empty slot, slot index or -1.

How it is hooked (data only, no `.text` patch): `lce195_ev_route_dispenser` checks the pinned vptr and slot, makes a private copy of the
primary dispenser vtable (`+0x4e0` replaced) and one private behaviour object (a copy of the Default behaviour vtable with `+0x10`
replaced), and CASes the stock Block's vptr. For a non-NoOp stack the thunk returns our object; its dispense dispatches the event and,
when not handled, calls the stock behaviour's own dispense. A handled shot plays levelEvent 1000 and 2000 (Java's Default tail), then
applies `out_*` (the same item: stack edited in place with setCount `0x3626c0` / setDamage `0x3b86e0`; another item: a fresh stack,
`lce195_new_stack`) and `rem_*` (Java consumeWithRemainder).

Droppers are not touched (their own class). Written behaviours: `dispenser_hive` (shears and glass bottles on a full hive).
Still to write on top of it: saddles, horse armour and carpets onto animals (needs entity equip natives), water bottle collect and
dirt to mud, powder snow, brush, wind charge, chest boats (item must exist).
