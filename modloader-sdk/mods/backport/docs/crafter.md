# Crafter (design, not built)

Java: a 3x3 inventory with per-slot disabled flags, redstone-triggered, crafts the recipe in its grid with a 6-tick
cooldown and ejects the result forward like a dropper. Hoppers fill it (disabled slots refuse items). Comparator output is
the count of filled or disabled slots.

## Needs
1. A block-entity screen with disabled-slot toggles. 1.95 has `storage_slots: 9` (DispenserBlockEntity, the 3x3 screen),
   which is the right shape but has no click-to-disable behaviour: Lua-driven menus are not implemented (API-STATUS gap
   9, custom screens). A stop-gap (a placeholder item that marks a slot disabled) is not Java-exact, so it would have
   to be an opt-in setting.
2. The crafting call: run the existing recipe matcher (`modules/items195/recipes.cpp`) over the 3x3 grid on a redstone
   rising edge (the `when_powered` swap pattern of the copper bulb), put the result into the container in front using the
   dropper's eject path.
3. The hopper rule for disabled slots needs the hopper hook (`parity.hopper.*` rows).
4. Comparator: `comparator_output` is per block member, but the crafter's value is a slot count, so either a block family
   of members by value (like the target block) or a native `getAnalogOutputSignal` that reads the entity.

## Status (after the dispenser hook)
`storage_slots = 9` gives a mod block the real 3x3 DispenserBlockEntity screen today, so the crafter's inventory and screen exist as
a block definition. Not built: the craft itself (needs a recipe-match service callable from Lua over a 3x3 grid; none exists), the
disabled-slot toggles (custom screens), the hopper rule. The dispenser route does not help here: the crafter ejects through its own code.

## RE for the missing pieces (round 3, not built)
- Container access without a player: the dispenser route already uses it. `0xcf3e0(this, Level*, BlockPos*)` builds a BlockSource,
  `0xcf4a0(sret shared_ptr<TileEntity>, BlockSource*)` finds the tile entity, `dynamic_cast 0xe6d020(obj, TileEntity ti 0x121cd70,
  DispenserBlockEntity ti 0x1242c20, 0)`, then vt `+0x130` getItem(sret, this, slot), `+0x148` setItem(this, slot, shared_ptr*),
  `+0x1c0` addItem; the slot count is `[be+0x88]`. A `lce.container` service (get/set/add by position) can be built from exactly
  those and tested in Unicorn like `test_unicorn_dispenser195.py`.
- Recipe match: `Recipes::getItemFor 0x5ab990` (sret rdi, Recipes* from the global `0x142f278`, the CraftingContainer shared_ptr in rdx,
  more arguments in rcx, r8, r9d) walks the recipe list vector; it reads the container through vt `+0x30` (size) and `+0x40`
  (getItem(sret, this, i)). A CraftingContainer is vptr `0x12324a0` (RTTI 17CraftingContainer). Mod recipes are in that same list
  (items195 recipes.cpp), so one call matches stock and mod recipes. Not yet run: the argument meaning of rcx/r8/r9d and the
  container's field layout (width/height/menu) need a Unicorn pass.
- Crafter rules (Java 1.21): a rising redstone edge schedules a 4-tick craft; one craft takes one of each ingredient and puts the
  result into the block in front (dropper ejection path) or drops it; a disabled slot refuses items and is skipped; the comparator
  reads filled or disabled slots. The stock 3x3 screen cannot show disabled slots (no custom screen API): that is the blocker for an
  exact crafter.
- Fixed caps seen in items195 while here: `kPublishedMax = 4096` (mod recipes per session) and `g_providers[16]` in the recipe publisher.

## Status: built (feature `crafter`, tricky_trials, on by default; Java 1.21)
- `scripts/updates/tricky_trials/crafter.lua`: the block (9-slot dispenser inventory, faces the clicked face, data bit 3 = TRIGGERED), the
  recipe (5 iron, 2 redstone, crafting table, dropper), a rising redstone edge (`BlockNeighbor` + `lce.world.redstone`) sets TRIGGERED and
  crafts 4 server ticks later: `lce.recipe.match` (the game's `Recipes::getItemFor`, stock and mod recipes), the result goes into the
  container in front (`lce.container.add`: first empty slot) or is dropped there (`lce.container.drop`), a milk bucket / honey bottle leaves
  its empty container the same way, and one item is taken from every filled slot (`lce.container.set`).
- Natives (lce:world_access 1.2/1.3, `services_world195.cpp`), all Unicorn-run on the real code: container size/get/set/add
  (`test_unicorn_container195.py`: getItem 0x597b40, addItem 0x20a3f0 with the real vtable; setItem 0x597f00 by disassembly only),
  recipe_match (`test_unicorn_craft195.py`: the CraftingContainer built as CraftingMenu 0x1d30a0 builds it, real getItemFor 0x5ab990 against
  a real ShapedRecipe and ShapelessRecipe), item_drop (Block::popResource 0x7c2f0).
- blocks195 now lets a facing-6 block be a storage block (the container slots and the FACING state slots are separate vtable slots), so
  the crafter has a facing and a TRIGGERED bit. The comparator is the game's container fullness (copied from the dispenser), not Java's
  count of filled slots.
- Not done: disabled slots. The stock 3x3 dispenser screen has no per-slot toggle; a Java-exact crafter needs a custom screen (a code patch of
  the dispenser menu, allowed now but not written) or slot-click hooks. A crafter placed before the world was reloaded is tracked again at its
  next redstone change. The craft/fail sounds (levelEvent 1049/1050) have no API.
- Fixed-size caps removed on the way: items195 `kPublishedMax` / `g_providers[16]` / the 512-entry key lookup / the 8192-pointer stock copy.
  The plugin's own r72 recipe registry (`MC195_MOD_RECIPE_CAPACITY = 512` in plugin/patches/modloader-named-craft-work-r20.patch) is a separate
  fixed limit that still caps what the plugin side snapshots.

## Round 6
- `lce.container` now works on every container block entity the game has (dispenser, dropper, hopper, chest, mod storage blocks): they share getItem 0x597b40 (+0x130),
  setItem (+0x148) and getItems (+0x198, {records, n, fill sp}); a tile entity whose +0x130 is another function is refused. `container.add` is Java's
  HopperBlockEntity.addItem (merge into same-item slots up to the stack size, then empty slots) and returns how many did not fit; the crafter drops that rest.
- `lce.container.level_event(type, x, y, z, data)` (lce:world_access 1.5): the crafter plays 1049 (craft), 1050 (fail) and 2010 (output puff).
- Disabled slots: the dispenser menu is a Flash scene, so a per-slot X cannot be drawn by a code patch of the menu alone. A slot is disabled by putting the
  "Disabled Slot" marker item into it (shown with its X): recipe-blind, never used up, blocks hoppers because it is occupied, taking it out enables the slot.
- Re-tracking after a reload is not needed: TRIGGERED is in the block data and the craft only waits 4 ticks after a redstone edge.
- Recipe registry cap removed (round 7): `plugin/patches/modloader-named-craft-work-r20.patch` now makes the registry grow (the first 512 entries inline, the rest in a
  realloc'ed `more` array; scan `visited` bits likewise), and `modloader-named-craft-r72.patch` makes `mc195_craft_capture_providers` size its snapshot buffers by
  doubling. `MC195_MOD_RECIPE_CAPACITY` no longer exists (`MC195_MOD_RECIPE_INLINE` is only the inline block). `test_many_recipes.c` scans 3000 recipes page by page.
  build.sh also reverse-applies the previous (capped) patch (`.legacy.patch`) if the surviving work-r20 tree still carries it.

## Round 7
- Facing storage blocks turn their faces: `b195_facing_face_slot(facing, face)` (blocks195) maps the authored faces (front = north, back = south, sides east/west,
  up, down) to the world faces by the data value (D U N S W E); a texture named like the north one plus `_on` is the front while TRIGGERED (data bit 3).
- Java comparator rule: `comparator_slots` makes the comparator output the number of filled slots (`filled_slots`: the block entity's records through getItems 0x20ad60,
  `ItemInstance::isEmpty 0x3560e0` per record); a marker counts, as Java's disabled slot.
- Double chests: `lce.container` takes a chest's whole Container from `ChestBlock::getContainer 0x174d70` (ignoreBlocked = true, as a hopper), so a double chest
  is one container of 54 slots through the Container vtable (+0x30 size, +0x40 getItem, +0x58 setItem). Slot order is the CompoundContainer's own.
- The disabled-slot click (extension `lce:container_click`, event `ContainerClick`, API in `include/lce_mod_api.h`): the server's click handler (0xcee040) calls
  the open menu's `doClick` through its vtable +0x70 (AbstractContainerMenu::doClick 0x8d30, slot = edx, button = ecx, clickType = r8d, player shared_ptr* = r9).
  DispenserMenu (RTTI 0x1242c40, vptr 0x123a018) does not override it, so the route patches that one RELRO word (`patch_ro8`, once) with a thunk that, for a
  server player's click, reads the clicked slot's stack (Slot vtable +0x38 getItem), the cursor (inventory +0x120), the block entity (dynamic_cast of the slot's
  Container to DispenserBlockEntity: level +0x20, BlockPos +0x28/+0x30) and dispatches the event; a handler that returns true swallows the click (the result is
  "nothing": a client that predicted a pickup of the marker is corrected by the stock reject path; the empty-slot toggle matches the client's own "nothing").
  `crafter.lua` listens: an empty crafter slot clicked with an empty cursor takes the marker, a plain click on a marker removes it, any other click on a marker
  (quick move, swap, throw, with an item on the cursor) is swallowed, everything else is the stock click. The marker (an item with the X) is still how a
  disabled slot is drawn (the Flash scene has no per-slot overlay). Tests: `test_ev195.cpp` (the thunk with fake memory), `test_unicorn_container_click195.py`
  (retail pins and the real Slot::getItem), `test_backport.lua` (the crafter handler).
- Not tested on the console: the whole click path (see the PS4 steps in the round report).
