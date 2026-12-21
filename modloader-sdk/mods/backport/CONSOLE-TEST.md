# Backport console test (package `backport-1`)

**Do not run this plan as it is.** It describes `backport-1`, which failed on the PS4 on 2026-11-29: its 15 items took the
total to 42 (limit 32), all 22 mods in that backend were dropped, and the game crashed when a world loaded. Its settings
have since moved to **Mods > Backport > Settings**. A new plan comes with the first build that has the limits, the
settings page and the world check together.

Staging folder: `out/console-staging/backport-1/` (`mods/backport/` + `SHA256SUMS`). Plugin: any build with
`lce:hud`, commands v2, keybinds, `lce.store` and game events, for example `out/console-staging/modsdk-next-16/super195.prx`
of the `modsdk-next` worktree (sha256 `f7aa4403…a9ff`). Backport needs no plugin change.

Use the throwaway Screenshare test world. Quit to the main menu before closing the game.

## A. Install, master switch off (default)

1. FTP `mods/backport/mod.lcm`, `mod.json` and `config` to `/data/lce-mods/backport/`. Enable "Backport" in the
   Mods menu (or create an empty `/data/lce-mods/backport/enabled`). Restart the game.
2. Log, expected:
   - `LCE_SDK mod=backport v=1.0.0 state=3 status=0 items=0 blocks=0 recipes=0 smelts=0`
   - `LCE_SDK script: BACKPORT profile=811c9dc5 master=false active=0 dormant=0 items=0 blocks=0 terrain=0 recipes=0 refused=0`
   - no `lce-mods: dropped` line for any mod.
3. Load the test world. The Mods Creative tab and the Mods crafting tab show nothing from Backport.
4. Hold **touch pad + R1** for about 0.6 s: the "Backport - Java features" screen opens (Master switch: OFF,
   "This boot: 0 active, 0 dormant, 0 skipped"). Circle closes it. Also try `/backport` from the touch-pad chat.

## B. Turn it on in game

1. In the screen: **Turn Backport ON**. The main page now says "Restart the game to apply your changes."
2. Updates → Nether Update: the page lists the three Nether features as `off this boot`. Back, Close.
3. Quit to the menu, close the game, start it again.
4. Log, expected: `BACKPORT profile=ac47ada7 master=true active=13 dormant=0 items=15 blocks=5 terrain=21 recipes=33 refused=0`,
   and the loader's `published …` line. If the log says `more than 32 SDK items`, `more than 19` blocks or
   `backend prepare refused`, other installed mods use the shared slots: lower `budget.items` / `budget.blocks` in
   the config (or disable item mods) and restart. That condition drops every mod, not only Backport.

## C. Content (Creative, then Survival)

| Check | Expected |
|---|---|
| Mods Creative tab | Netherite Scrap, Netherite Ingot, 5 netherite tools, Raw Copper, Copper Ingot, Copper Nugget, 5 copper tools; block items Ancient Debris, Block of Netherite, Copper Ore, Block of Copper, Tuff (variants show only data value 0) |
| Place each block | Textures: ancient debris (ringed top, layered sides), dark netherite block, stone with copper spots, copper, tuff |
| Mods crafting tab | netherite ingot (4 scrap + 4 gold), netherite block ↔ ingots, 5 netherite upgrades (diamond tool + ingot), copper block ↔ ingots, cut copper, chiseled copper, polished tuff, tuff bricks, chiseled tuff (two stacked), copper tools, copper nugget ↔ ingot, saddle (3 leather + iron ingot), name tag (paper + iron/gold/copper nugget) |
| Furnace | raw copper → copper ingot; copper ore → copper ingot; ancient debris → netherite scrap; a copper tool → copper nugget |
| Mining (Survival) | ancient debris and the block of netherite drop only with a diamond (or netherite) pickaxe; copper ore needs stone or better and drops 2–5 raw copper; tuff needs any pickaxe |
| Netherite pickaxe | 2031 uses, mines faster than diamond |
| Brewing stand | awkward potion + stone → Potion of Infestation; + slime block → Potion of Oozing; + cobweb → Potion of Weaving; gunpowder makes the splash forms, dragon's breath the lingering forms (check the stand accepts stone, slime block and cobweb in its ingredient slot) |

## D. Behaviour

1. **Oxidation:** place about 30 blocks of copper and wait about 10 minutes: some turn Exposed (brown-pink), later
   Weathered (green). Right-click an exposed block with any axe: it goes back one stage and the axe loses 1 use.
   Settings → Updates → Caves & Cliffs I → `[on] Copper oxidation` off: ageing stops without a restart.
2. **Infested:** drink a Potion of Infestation in Survival, then take damage (fall, a mob): about 1 hit in 10 spawns
   1–2 silverfish. Splash one on a zombie and hit it: same.
3. **Oozing:** splash a zombie with Oozing and kill it: two medium slimes appear.
4. **Weaving:** splash a mob with Weaving and kill it: 2–3 cobwebs appear around it. Die with Weaving yourself: the
   same, if the log shows `PlayerDeath` was accepted (a `BACKPORT subscribe PlayerDeath refused` line means the
   build has no game events; then only mobs weave).
5. **World generation (new chunks only):** copper ore veins in the Overworld between Y 0 and 96; tuff blobs below Y
   16; ancient debris in the Nether, mostly at Y 8–24.
6. Joining players (a split-screen guest is enough) get the chat line `[Backport] host profile ac47ada7: 13 features`.

## E. Turning it off keeps worlds safe

1. Settings: **Turn Backport OFF**, quit to the menu, restart.
2. Log: `BACKPORT profile=811c9dc5 master=false active=0 dormant=10 items=15 blocks=5 …`.
3. Load the test world: every Backport block placed in C/D is still there with its texture; no Backport recipes;
   copper no longer ages.
4. Do **not** use "Release dormant content" on this console unless the test world no longer contains Backport blocks.

## Not covered here

The LCE dedicated server (LceModHost is staged, not deployed); the debug-menu row (needs a plugin build).
