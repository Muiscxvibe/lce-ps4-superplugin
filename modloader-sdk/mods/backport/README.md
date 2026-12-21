# Backport: Java Edition features for PS4 LCE 1.95

Backport adds Java Edition content and mechanics from 1.14 through the latest release (26.3, Wilderness
Bound) to Minecraft PS4 Edition 1.95 (CUSA00265). It is **opt-in**: with the master switch off (the default),
Backport registers no items, blocks, recipes, effects or world generation, and subscribes to no game event.
[FEATURES.md](FEATURES.md) lists every feature and what it waits for.

Package `backport-1` ships 13 features (§7). Everything else needs SDK work that is in progress
(entity models, block models and block entities, worldgen) or engine work.

## 1. Switches

| Level | Setting key | Default | Effect |
|---|---|---|---|
| 0 | Mods menu "Next launch" | off until you enable the mod | Whether the package loads at all. Read §5 before turning a mod off that a world uses. |
| 1 | `backport.enabled` | `false` | Master switch. Off: nothing is registered. |
| 2 | `update.<group>` | `true` | One per Java update or drop (table below). Off: that update's features are off. |
| 3 | `feature.<id>` | per feature (usually `true`) | One per feature file. Approximations that look or behave differently from Java default to `false`. |
| — | `budget.items`, `budget.blocks`, `budget.terrain`, `budget.recipes` | 20, 6, 24, 64 | Backport's share of the shared SDK limits (§6). Features that would go over are skipped, in catalog order, and the settings screen says why. |

A feature is **active** when the master switch, its update and the feature are all on, every feature it needs
is active, and it fits the budget. Content changes (items, blocks, recipes, worldgen, effects) apply at the next
game start, because the SDK registers content only while the game boots. Turning a behaviour off (copper
oxidation, the trial effects) acts at once; turning one on that was off at boot needs a restart, because handlers
are subscribed only at boot, so a feature that is off arms nothing.

Update groups, in catalog order (`scripts/lib/catalog.lua`):

| Group | Java | Name |
|---|---|---|
| `vp_leftovers` | 1.14 | Village & Pillage leftovers (what PS4 1.95 lacks from 1.14) |
| `buzzy_bees` | 1.15 | Buzzy Bees |
| `nether` | 1.16 | Nether Update |
| `caves_cliffs_1` | 1.17 | Caves & Cliffs: Part I |
| `caves_cliffs_2` | 1.18 | Caves & Cliffs: Part II |
| `wild` | 1.19 | The Wild Update |
| `trails_tales` | 1.20 | Trails & Tales |
| `armored_paws` | 1.20.5 | Armored Paws |
| `tricky_trials` | 1.21 | Tricky Trials |
| `bundles_of_bravery` | 1.21.2 | Bundles of Bravery |
| `garden_awakens` | 1.21.4 | The Garden Awakens |
| `spring_to_life` | 1.21.5 | Spring to Life |
| `chase_the_skies` | 1.21.6 | Chase the Skies |
| `copper_age` | 1.21.9 | The Copper Age |
| `mounts_of_mayhem` | 1.21.11 | Mounts of Mayhem |
| `tiny_takeover` | 26.1 | Tiny Takeover |
| `chaos_cubed` | 26.2 | Chaos Cubed |
| `wilderness_bound` | 26.3 | Wilderness Bound |
| `deep_freeze` | 26.4 | Deep Freeze (when released) |

Each feature is one Lua file, `scripts/updates/<group>/<feature>.lua`, so a toggle maps to one file. The file
returns a declarative table (textures, items, blocks, recipes, smelting, worldgen, effects, potions, brewing)
and an optional `behaviour(ctx)` function; `scripts/lib/registry.lua` registers it.

## 2. Where the settings live

Every key is read with `lce.store.config(key, default)`:

1. the value changed in game (`lce.store.set_config`, stored in `/data/lce-mods/backport/data/global.lcs`);
2. otherwise the config file `/data/lce-mods/backport/config` (TOML; `lce_modpack.py build` writes the commented
   default file next to `mod.lcm`);
3. otherwise the default above.

So an FTP-edited config file works, and a choice made in game wins over it. Settings are per console (global
scope), not per world: content registration is console-wide.

## 3. Settings in the Mods menu

Open **Mods**, press Cross on **Backport** and choose **Settings**. Up/Down choose a setting, Cross or Left/Right
change it, L1/R1 jump between groups and Circle goes back. The page is built from `config` in `mod.json` (`label`,
`group`, `content`, `live`, `comment`), so any mod with a `config` gets one.

- The page, Lua and the saved settings share **one value** per setting: the saved value, else the config file, else the
  default. A failed save keeps the old value.
- **The mod being on** and **Backport features being on** are different. Turning the features off keeps the mod, and
  everything worlds already use, loaded. Read §5 before turning the mod itself off.
- Settings marked `content` can only be turned on when the mod loader says the whole mod set would still load. They can
  always be turned off. Until that check is connected, the page refuses to turn them on.
- `/backport` only reports what is on this session and whether a restart is needed. It is the only thing Backport
  registers when its features are off and no world content is being kept. Like any mod with a command, it enables the
  SDK's local chat keyboard (touch pad) in worlds this PS4 hosts.

### Checking a placed lantern

With `use_log = 1` under `[debug]` in the config file, placing or using a Backport lantern or torch writes a
`BACKPORT lantern` line. Use the lantern with an empty hand after lighting settles to compare
the placement reading with a later reading. Each pair gives block light first and sky light
second at the source and its four horizontal neighbours. A lone normal or copper lantern
should give 15 at the source and 14 in adjacent air. A soul lantern should give 10 and 9.
Lanterns stand or hang. Torches mount on a wall or floor. A copper torch should give 14 and 13,
and a soul torch should give 10 and 9. After a player breaks one, the log shows the new block
and the previous source under `removed=`. It also samples support loss when the neighbour
callback observes the removal. The immediate reading may still include light from the old source.
An `err` result means the game could not supply the reading. This reports game light levels,
independent of how a shader displays them. Debug logging defaults to off.

The same debug setting enables the operator command `/bplight x y z`. It reads the
sender’s current world at Y 0–255. Stock blocks do not trigger Backport’s placement
callbacks, so use this command for a normal lantern or redstone control. For example,
run `/bplight -4 64 10` at the same location before placement, after the light settles
and again after removal. Air has zero emission but can still receive nearby light.
A lit redstone torch emits 7, a regular torch 14, and a lit redstone lamp 15.
An unknown source shows `expected=?`. The command never writes to the world.

## 4. Servers

- **Registration is per machine.** The LCE dedicated server runs its own copy of the package with its own config
  file; the server's toggles decide what exists in the server's world. A server admin should put the same
  `config` on the server and publish it to players.
- **mod_gate** hides Backport's items, blocks and recipes on a PS4 joined to a server unless the server declares
  the mod through `LCE|ModIds`. Behaviour handlers never run on a PS4 joined elsewhere: the SDK delivers no server
  events there. So a server without Backport sees a stock client.
- **Profile check.** Each boot computes a profile hash over the active feature ids (shown on the Status page and
  logged as `BACKPORT profile=`). On a world this PS4 hosts, joining players get the host's profile in chat. On the
  LCE server the server copy prints its profile to each joining player the same way (`send_chat` runs on the server
  build). A player whose screen shows a different hash should copy the server's config. Automatic adoption waits for
  server-to-client mod channels (SERVER-PORT.md); the settings page will then offer "Use the server's settings".
- Content is decided on the side that owns the world, as for stock content: the server smelts, crafts, generates
  ores and runs the trial effects in its world.

## 5. Turning content off later: no crash, no data loss

The 1.95 block decoder crashes on a block ID that has no block, and the retail backend has no placeholder items or
blocks yet (gap G7). Backport therefore never stops registering content a world may contain:

- When a content feature becomes active, Backport records `ever.<feature>` in its global store.
- When such a feature is later turned off (or the master switch is), it becomes **dormant**: its items, blocks,
  effects and potions stay registered with the same keys (so the same ledger IDs), but its recipes, smelting,
  brewing, world generation and behaviour are not registered. Worlds keep loading; placed blocks and items stay as
  they were; turning the feature on again restores everything.
- Shared blocks (the copper and tuff palettes) carry every variant whenever the block is registered, so a variant
  whose feature is off still loads and renders.
- Content that was ever active stays registered. There is no way to release it in game, because a world may still
  use it and the game crashes on a block that is not registered.
- **Removing or disabling the whole mod in the Mods menu** has no such protection until G7 exists: a world that
  contains Backport blocks will not load. Turn Backport off with its master switch instead; that keeps the
  dormant content registered.
- Mod data (`lce.store`) lives outside the save, so "Exit without saving" does not roll the `ever.` marks back;
  that is the safe direction.

## 6. Shared limits

All SDK mods together may add 32 items, 19 blocks (each with up to 16 variants), about 62 terrain tiles (30 at 64
px texture packs), 128 recipes, 64 smelting recipes, 32 effects, 64 potions, 64 brewing mixes and 32 worldgen
features per boot. Over a limit, the backend refuses the whole plan and **every** mod drops. The ID ledger also keeps
each key forever. Backport therefore:

- packs similar blocks into one block with variants (12 copper states in one block, 5 tuff blocks in one);
- skips features that would exceed `budget.*`, in catalog order, and names them on the screen and in the log;
- never renames a key.

Engine item E1 in FEATURES.md (catalog capacity) is what lets the backport grow past roughly 30 items.

## 7. Package `backport-1`

| Group | Feature file | Adds |
|---|---|---|
| nether | `netherite_materials` | ancient debris (diamond pickaxe), netherite scrap and ingot, debris → scrap smelting, two Nether ore features (Java sizes 3 and 2) |
| nether | `netherite_block` | block of netherite, 9 ↔ 1 recipes |
| nether | `netherite_tools` | netherite sword, pickaxe, axe, shovel, hoe (2031 uses, speed 9, +1 damage over diamond); shapeless upgrade from the diamond tool |
| caves_cliffs_1 | `copper` | copper ore (Overworld, Y 0–96, veins of 10), raw copper, copper ingot, block of copper and cut copper with their oxidation states, smelting, 9 ↔ 1 |
| caves_cliffs_1 | `copper_oxidation` | random-tick ageing to exposed → weathered → oxidized; right-click with an axe scrapes one stage (behaviour only) |
| caves_cliffs_1 | `tuff` | tuff, generated in blobs below Y 16 |
| tricky_trials | `tuff_blocks` | polished tuff, tuff bricks, chiseled tuff, chiseled tuff bricks |
| tricky_trials | `chiseled_copper` | chiseled copper in all four oxidation states |
| tricky_trials | `trial_potions` | Infested, Oozing and Weaving effects, potions (with splash, lingering and arrow forms) and their brewing |
| copper_age | `copper_nugget` | copper nugget, 9 ↔ 1 ingot, smelting copper tools back to a nugget |
| copper_age | `copper_tools` | copper sword, pickaxe, axe, shovel, hoe (190 uses, speed 5, stone mining level) |
| chase_the_skies | `saddle_recipe` | saddle from 3 leather and 1 iron ingot |
| tiny_takeover | `name_tag_recipe` | name tag from paper and any nugget |

Use with everything on: 15 items, 5 blocks, 36 textures (21 terrain), 33 recipes, 8 smelting, 4 worldgen features,
3 effects, 3 potions, 3 brewing mixes. Every texture is original 16×16 pixel art in `scripts/art/`; no Mojang asset is
in the package.

## 8. Tests

```sh
cd modloader-sdk
make build/host/lua54            # standalone Lua 5.4.8 from modules/script/lua (once)
mods/backport/tests/run.sh       # Lua unit tests + package build + retail verdicts + FEATURES.md counts
```

- `tests/test_backport.lua` (real Lua 5.4.8, mock `lce`): toggle resolution (master off registers nothing,
  update and feature switches, needs, budget, dormant), every feature's registrations against the
  retail rules, the `/backport` report, the event bus.
- `tests/test_features_md.py`: the FEATURES.md counts match its tables, and shipped rows exist.
- The composite test (`tests/test_composite195.cpp`, scenario `backport`) boots the package through the real
  loader, the Lua VM and the retail backend, with the master switch off and with everything on.
