# Horse, donkey, mule and llama equipment from a dispenser (RE leads, not built)

The dispenser equip route (`LCE_DISPENSE_EQUIP_*`, pig saddle built and Unicorn-verified) needs one native per mob family. What is
known from the retail 1.95 code (`legacy-195-analysis.elf`, vptr = the address `rtti_vt.py` prints):

- Slot rules (HorseSaddleSlot vptr `0x1272958`, HorseArmorSlot `0x1272a28`; mayPlace is vptr +0x30): the saddle slot takes the saddle
  item when the slot is empty and the horse's vt `+0x1000` (isSaddleable) is true; the armour slot asks the horse's vt `+0x1070`
  (isArmor(stack)). The horse is `[menu+0x190]` (the menu's horse pointer).
- AbstractHorse (vptr `0x12012a0`) `+0x1000` is `mov al,1` (`0x11f60`: always saddleable; the tamed check is the UI's), Horse
  (`0x1268d78`) `+0x1070` is `0x36b980` (item is one of the four horse armours), `+0x1068` is `mov al,1`. Llama (`0x1278fe8`):
  `+0x1000` is `xor eax,eax` (never saddleable), `+0x1070` is `0x432ef0` (the item is the carpet item).
- Saddle on a horse is slot 0 of the horse's inventory (`HorseChest`, vptr `0x126a178`), armour or carpet slot 1; the entity updates its
  flags from the container when a slot changes (Java `AbstractHorse.containerChanged`).
- Not found yet: the field that holds the HorseChest in the entity, the container's setItem slot, and the tamed/baby tests. The
  HorseChest constructor has no direct vtable reference in the executable's code section, so it is built through a base constructor.
  Next steps: find `AbstractHorse::` functions that read `[this+X]` then call a container virtual with `esi = 0`/`1`, and run them in
  Unicorn with a fake HorseChest the way `test_unicorn_pig_saddle195.py` does for the pig.
- Java rule to apply once the natives exist: the target is the first living, non-baby mob in the block in front that can wear the item in
  that slot (saddle: tamed horse family; body armour: horse armour on a horse, carpet on a llama), its slot empty.

## Round 4
Searched again for the HorseChest holder: the HorseChest vptr (`0x126a178`) is only reached through the relocation slot at `0x126a250`
from `0x269f00` (an entity hurt function, not a constructor), `0x36c0e0`/`0x36c130` and `0x3c8600`/`0x3c8660`. No direct constructor
was found, so the entity field and the container's setItem remain unmapped. Nothing was built for horses.

## Round 5 findings
- `HorseInventoryMenu` (vptr 0x126a2a0) ctor is 0x36c180(this, sp<Inventory>* rsi, sp<Container>* rdx = the horse chest, sp<Inventory>* rcx, sp<AbstractHorse>* r8):
  it stores the container sp at menu+0x178 and the horse sp at menu+0x190, then builds HorseSaddleSlot (slot 0) and HorseArmorSlot (slot 1) on that container.
  Callers: 0xa05fcb (client) and 0xd09c28 inside `ServerPlayer::openHorseInventory` (which receives the container as a `sp<Container>*` argument, so the
  entity passes its own field: the field offset is in the horse's `openInventory`/interact code, one level up, not found yet).
- Equipping needs only: horse->container->setItem(0 or 1, stack) (the container's own listener, `containerChanged`, updates the saddled flag and armour
  through the entity), after the slot rules (vt +0x1000 isSaddleable, +0x1070 isArmor) say yes.

## Round 6: built (feature `dispenser_horse`, opt-in)
The HorseChest holder is found: `shared_ptr<HorseChest>` at AbstractHorse entity +0xbb8 (+0xbc0 control). Horse::addAdditionalSaveData 0x3689a0 reads it with
`mov rsi,[r15+0xbb8]; edx=1; call [vptr+0x40]` (getItem slot 1) and Llama's load 0x431920 writes the carpet with `[vptr+0x58]` (setItem). Every AbstractHorse
vtable shares isTamed +0x420 (0x280d80), isSaddled +0x570 (0x282ab0), isBaby +0x8b0, isSaddleable +0x1000, isArmor +0x1070. The route
(`LCE_DISPENSE_EQUIP_HORSE_SADDLE` / `LCE_DISPENSE_EQUIP_BODY_ARMOR`, ev195 `dispense_equip_horse`) checks the family by those pinned slots, alive, adult, tame
(saddle), the animal's own isSaddleable / isArmor rule, an empty slot, then `setItem(slot, one item)` on its chest so the chest's listener updates the animal.
Unicorn: `test_unicorn_horse195.py` runs the real flag getters and Horse::isArmor. Not run: the chest's own setItem (its listener) and the llama isArmor (carpet
item lookup), which need a world.
