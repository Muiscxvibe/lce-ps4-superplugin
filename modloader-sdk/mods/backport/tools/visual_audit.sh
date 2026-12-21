#!/bin/sh
# Regenerates Java's model geometry for the boxes-turned-models, then runs the visual audit and writes docs/visual-audit.md.
#   cd modloader-sdk && sh mods/backport/tools/visual_audit.sh <path to the Java 26.3 client jar>
set -e
JAR="$1"
T=mods/backport/tools
TMP="${TMPDIR:-/tmp}/backport-audit.$$"
mkdir -p "$TMP"
make build/host/backport/lua54 >/dev/null
python3 -I $T/import_java_art.py "$JAR" >/dev/null
NO_JAVA_PARITY=1 build/host/backport/lua54 $T/dump_registry.lua mods/backport tools/data/vanilla_195.json >"$TMP/base.json" 2>/dev/null
python3 -I $T/gen_java_models.py "$TMP/base.json" "$JAR"
python3 -I $T/import_java_art.py "$JAR" >/dev/null
build/host/backport/lua54 $T/dump_registry.lua mods/backport tools/data/vanilla_195.json >"$TMP/reg.json"
python3 -I $T/visual_audit.py "$TMP/reg.json" "$JAR" --md mods/backport/docs/visual-audit.md --list || STATUS=$?
rm -rf "$TMP"
exit ${STATUS:-0}
