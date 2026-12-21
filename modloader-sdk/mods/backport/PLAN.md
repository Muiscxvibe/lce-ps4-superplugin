# Backport plan (branch `backport-main`)

Goal: every Java feature up to the latest release (26.3 on 2026-11-29; 26.4 is not released) on PS4 1.95, with the **same
behaviour** as Java, not just the same names. It is opt-in and off by default. The user's list is
[tracking/USER-CHECKLIST.md](tracking/USER-CHECKLIST.md).

**[TRACKING.tsv](TRACKING.tsv) is the status of every row.** It is generated; never edit it by hand.

| Source | Rows |
|---|---:|
| The user's checklist: 196 checkboxes, 108 bullets, 93 table rows, 8 component entries, 8 phases, 12 requirements | 425 |
| FEATURES.md | 200 |
| Extra rows: 84 wood parts (7 woods x 12 parts) and 9 features neither list has | 93 |

- `python3 -I mods/backport/tracking/build.py` writes it, and `--check` (a step of `make test`) fails if an item has no row,
  the checklist copy changes, or a status has no evidence. Hand-written facts are in `tracking/notes.py`.
- **Status:** not started, researched, built, PC-tested, PS4-tested or blocked. *Built* means the code exists. Mock and
  host tests don't show that it matches Java. *PC-tested* needs real game code or a compared Java run, as the evidence
  says. *PS4-tested* needs a dated PS4 run. A server result never counts until it ran on a real LCE server.
- **1.95 state:** has, missing, differs or unknown. *Missing* comes from the registration data. Nearly every mechanic is
  still *unknown* until its stock code is traced and what it does is written down.
- **Version checks:** `page` means I read the source for this table. `features` relies on FEATURES.md's sources, and `no`
  means only the pasted list says so. Check `no` rows before building them.

## Corrections to the pasted checklist

All of them are in the `checklist_fix` column. The main ones:
- Discs into jukeboxes (1.19.4) and items into decorated pots (1.20.3) are **dropper and hopper** features in the sources,
  not dispenser ones. Those rows stay in section 4, but a dispenser must not do it without a Java source.
- Decorated pots came in 1.20, and their storage in 1.20.3. The creaking heart was experimental in 1.21.2 and released in
  1.21.4.
- Sculk sensors: active for 30 ticks and cooldown 10 since 1.20. The frequency list is the 1.20 one plus 26.2's bounce
  (2). In the pages read, geysers (26.2) and melting ice (26.3) are detectable, but no frequency is given.
- Copper trumpet note blocks are probably 26.1 (so far only a news article says so). Missing from the list: shelf
  comparators, concrete stairs and slabs, and collecting from beehives under a full block.
- 1.20.5's hopper speed-up isn't a behaviour change. The item pickup rule under a full block is.

## Order, and why it differs from the checklist

The checklist's phases stay, with these changes:
1. **Missing-mods message first (Stage 2).** Every block added before it makes the crash below more likely.
2. **Foundations (phase 1) before any content**, because placement, states and saved numbers can't change later.
3. **A Java reference before phase 2.** Each machine is first run in stock LCE (what it does today), then in the target
   Java version. Without that, "parity" can't be tested.
4. **The tick system (section 11) moves up beside phase 2**: pistons, repeaters and observers depend on tick order.
5. **The wax item (honeycomb) comes before copper's waxed forms**, so bees and hives come first.
6. Testing (phase 8) happens in every milestone, not at the end. **Performance changes come last**, so there's a correct
   result to compare them with.

## Switches

- `backport.enabled` (off), then one switch per update, then one per feature. Today they're per console and need a restart.
- `parity.*` (Java behaviour for an existing part), `exploit.*` and `experiment.*` are all off by default. Each one is
  separate and names its Java version. The **Legacy compatibility** setting keeps LCE-only behaviour, such as pistons
  moving some containers. Turning on parity must never change it silently.
- **Terrain and stored data:** chosen only when a *new* world is made. Nothing is ever converted or turned on by itself.
- A per-world record (Stage 2) will show which worlds use a feature. With everything off, nothing is registered, hooked
  or measured.

## Engine facts and limits

| Limit | Value | How it is known |
|---|---|---|
| Block registry slots | 366 (0..365); the state lookup (IdMapper) has 5,856 entries = 366 x 16 | constructor bytes pinned (blocks195 STATUS 12) |
| Block ids known to be free | 19 | free on a console in old runs; every slot is checked again before publishing |
| Block value in a chunk | 16 bits, id x 16 + data: room for ids up to 4095 | read from the real read path; larger ids have **not** been tested anywhere (items, packets, entity data, saves) |
| Mod item ids | 2283..2397 (115). Steel and Lucky have 2268..2282 | item vector capacity measured on a console; the vector is never grown |
| Items in the catalogue | 32 for all mods (64 entries, some used by Steel and Lucky) | FEATURES.md E1 |
| Recipes / smelting / terrain tiles / worldgen | 128 / 64 / about 62 (30 at 64 px) / 32 | Backport README 6 |
| Block entities | a block entity loaded from a save keeps the **stock** table, so a mod's tick can stop after a reload | blocks195 STATUS 4 (read): fix it before any ticking block entity |
| State tables | a published number can never move or be reused | rules below |

Raising the block limit means moving or resizing the registry and IdMapper, and every read of them (RE work, not
started). Raising items to 115 may only need a bigger catalogue, but that hasn't been tested. Measure memory before
promising any number.

**Permanent numbers.** There's one versioned table for native mods, Lua and `mod.json`, and the package keeps its whole
history. A published value never moves or gets reused, and an unknown value is never rewritten to a default. New raw-data
rules apply only to new state blocks. For every state, test placement, pistons, drops, storage, and save and reload on
the real code.

## Stage 2: the missing-mods message

- **The crash.** If a chunk contains a block that isn't registered, the real decoders fault: `0xb84f0` at `0xb854a`, and
  `0x91c50` at `0x91c9d`. These were Unicorn runs of retail code with stand-ins, not on a PS4. Nobody knows what the crash
  does to a save. Steel Ore (261) and Lucky Block (253) come from another provider, which hasn't been traced. The plugin
  doesn't run when the PS4 starts without GoldHEN, so neither this check nor a placeholder can help then.
- **The check** runs before any chunk, player, entity or item is read, before level data is made, and before anything can
  save. It covers every way into a world (local, friend, server, last world, split-screen joins). **All of them must be
  traced first.** If the check fails, the world doesn't open. There's no "open anyway" button.
- **The message:** each missing, turned off, failed or wrong-version mod, with **Apply correct mods** and **Leave**
  (Circle is Leave). Apply uses installed mods, or downloads only from the official signed catalogue. If a restart is
  needed, the check runs again after it.
- **Records:** one file per world, outside the save. Content is added to it before it can enter the world. The world id
  must survive renames, copies, backups and restores, or be detected as changed. A damaged or missing record means
  *unknown*.
- **Worlds without a record** (older worlds, or from another PS4): a numeric id can't prove which mod it was. If a
  bounded, read-only scan of the whole save can't be made safe, the lead picks from the options I send. A plain vanilla
  world must still open.
- **Placeholders are not the fix.** `setBlockEntity` (`0x40c9a0`) drops a saved block entity when the block has none, so a
  plain placeholder could lose a chest's contents.

## Known save risks (not fixed here)

PC tests found serious problems in the stock save, load and chunk code, and a possible biome overwrite. **No damage has
been shown on a PS4 or in a real save, and there's no fix yet.** The Infinite world build also has its own data-loss
bugs. The agents on those are paused, and this branch doesn't use their unfinished work. `LCE_STREAMING_WORLD` stays
off. The build uses the chunk cache and store, whose safety checks aren't finished, so **no build is safe for important
worlds**. PS4 tests use only a new throwaway world, checked by its size and seed on screen. Never use an important world
or the 12c Infinite world (seed -1597996263993726796).

Save-format changes may only be *designed* here. The format, version, rollback, backup and what an older build does with
it go to the lead before any world is written. Any bug that loses saves or items, or copies items, stops that feature
and goes to the lead straight away.

## Tall-world agent (rows marked `tall-world agent`)

It owns extra height (-64 to 320), negative Y, noise caves, new biomes, ore distribution, structures and other terrain.
This branch changes neither the world height nor the chunk format. It will need these from here: permanent state blocks
(deepslate and ores, with random ticks), raised block limits, tags, feature and biome registration, the per-world record,
and the new-world options screen. Both sides need loot, sounds and spawn rules. API needs go to the lead.

## How each row is finished

1. **Source:** read the Java rule, with its release and page. Note where Java changed it.
2. **Stock:** trace the 1.95 code and record what it does (Unicorn or native runs of real code, listing every stand-in).
   Pin every address and struct used. If a pin fails, the feature stays off and logs why. A world whose saved data needs
   that feature then doesn't open.
3. **Reference:** run the same setup in Java (a client already on this PC, used read-only). Compare every tick, including
   the update order. Nothing is copied from its code or assets.
4. **Build:** a complete feature: states, recipes, loot, drops, sounds, particles, creative items, commands, text, and
   advancements where LCE has them. Art and sound are original. Placeholder assets are marked and listed.
5. **Everywhere:** local worlds, all split-screen players, friends, and the server design (SERVER-PORT steps 3 and 4).
6. **Test:** a known-bad control, off = stock, limits and bad input, sanitizers where they apply, mod_gate, the
   anticheat's canonical hash, old packages, and save and reload. Then PS4 steps, with when to stop and how to restore.

If something can't match Java on PS4, the row says why and gives the closest safe version.

## Now

1. Stage 0: three branches in one build, and the full tests. The results go to the lead.
2. Stage 1: this plan and the table.
3. **Stage 2: the missing-mods message**, in its own commits, and whether it fits 46d42f9 as a small public fix.
4. Foundations: the block registry, permanent states, the block-entity reload fix, and tests for each. Then the Java
   redstone reference runs.
