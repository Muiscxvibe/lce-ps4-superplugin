#!/bin/sh
# Backport checks: Lua unit tests (real Lua 5.4.8, mock lce), FEATURES.md counts, the package build with the
# retail195 profile, and the composite boot through the real loader, Lua VM and retail backend.
#   cd modloader-sdk && make backport-test      (or run this after `make build/host/backport/lua54 build/host/test_composite195`)
set -e
cd "$(dirname "$0")/../../.."
B=build/host
[ -x $B/backport/lua54 ] || make $B/backport/lua54
$B/backport/lua54 mods/backport/tests/test_structure_loot.lua
$B/backport/lua54 mods/backport/tests/test_vault_timing.lua
$B/backport/lua54 mods/backport/tests/test_brushing.lua
$B/backport/lua54 mods/backport/tests/test_flowerbed_bonemeal.lua
$B/backport/lua54 mods/backport/tests/test_pottery.lua
$B/backport/lua54 mods/backport/tests/test_trail_ruins.lua
$B/backport/lua54 mods/backport/tests/test_sniffer_egg.lua
$B/backport/lua54 mods/backport/tests/test_tadpole_age.lua
$B/backport/lua54 mods/backport/tests/test_strider_use.lua
$B/backport/lua54 mods/backport/tests/test_contact_damage.lua
$B/backport/lua54 mods/backport/tests/test_environment_damage_lifecycle.lua
$B/backport/lua54 mods/backport/tests/test_registered_contact.lua
$B/backport/lua54 mods/backport/tests/test_powder_cauldron.lua
$B/backport/lua54 mods/backport/tests/test_light_probe.lua
$B/backport/lua54 mods/backport/tests/test_lava_chicken.lua
$B/backport/lua54 mods/backport/tests/test_spears.lua
$B/backport/lua54 mods/backport/tests/test_sulfur_cube.lua
$B/backport/lua54 mods/backport/tests/test_zombie_horseman.lua
$B/backport/lua54 mods/backport/tests/test_zombified_piglin.lua
$B/backport/lua54 mods/backport/tests/test_farm_variants.lua
python3 -I mods/backport/tests/test_sulfur_cube_oracle.py $B/backport/lua54
python3 -I mods/backport/tests/test_spear_oracle.py
$B/backport/lua54 mods/backport/tests/test_wolf_spawn.lua
$B/backport/lua54 mods/backport/tests/test_frogspawn.lua
$B/backport/lua54 mods/backport/tests/test_backport.lua mods/backport tools/data/vanilla_195.json
$B/backport/lua54 mods/backport/tests/test_mobs.lua mods/backport tools/data/vanilla_195.json
$B/backport/lua54 mods/backport/tests/test_allay_collect.lua mods/backport
$B/backport/lua54 mods/backport/tests/test_piglin.lua mods/backport
$B/backport/lua54 mods/backport/tests/test_smithing.lua
$B/backport/lua54 mods/backport/tests/test_lanterns.lua
$B/backport/lua54 mods/backport/tests/test_copper_bulb.lua
$B/backport/lua54 mods/backport/tests/test_copper_weathering.lua
$B/backport/lua54 mods/backport/tests/test_copper_names.lua mods/backport tools/data/vanilla_195.json
$B/backport/lua54 mods/backport/tests/test_copper_aliases.lua mods/backport tools/data/vanilla_195.json
$B/backport/lua54 mods/backport/tests/test_copper_neighbours.lua mods/backport tools/data/vanilla_195.json
$B/backport/lua54 mods/backport/tests/test_copper_waterlogging.lua
$B/backport/lua54 mods/backport/tests/test_copper_trapdoor.lua
$B/backport/lua54 mods/backport/tests/test_creative_catalog_tabs.lua
$B/backport/lua54 mods/backport/tests/test_no_tester_content.lua
(
    runner="$PWD/$B/backport/lua54"
    cd mods/backport
    "$runner" tests/test_leafdecay.lua
    "$runner" tests/test_sapling_edges.lua
    "$runner" tests/test_sapling_reopen.lua
    "$runner" tests/test_tree_writeback.lua
)
$B/backport/lua54 mods/backport/tests/test_sculk_resonance.lua
$B/backport/lua54 mods/backport/tests/test_pot_storage.lua
$B/backport/lua54 mods/backport/tests/test_candles_water.lua
$B/backport/lua54 mods/backport/tests/test_stonecut_keys.lua
python3 -IB mods/backport/tests/test_art_encoding.py "$B/backport/lua54"
python3 -I mods/backport/tests/test_mob_assets.py
python3 -I mods/backport/tests/test_piglin_look.py
python3 mods/backport/tests/test_sound_ids.py
python3 -I mods/backport/tests/test_features_md.py
python3 -I mods/backport/tracking/map_rows.py --check
python3 -I mods/backport/tracking/build.py --check
python3 -I mods/backport/tools/oracle/run_all.py
python3 -I mods/backport/tools/ensure_java_assets.py
python3 tools/lce_modpack.py check --profile retail195 mods/backport
python3 tools/lce_modpack.py build --profile retail195 mods/backport build/pkg
if [ -x $B/test_composite195 ]; then
  $B/test_composite195 --verdicts build/pkg/backport/mod.lcm
  $B/test_composite195 --backport build/pkg
else
  echo "build/host/test_composite195 missing: run make build/host/test_composite195 for the composite boot"
fi
echo "backport: all checks passed"
