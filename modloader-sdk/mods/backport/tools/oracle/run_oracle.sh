#!/bin/sh
# Compile and run an oracle class against the user's own 26.3 client jar (read only; nothing is copied into the repository).
#   run_oracle.sh BlockRef [args...]   -> stdout
# The Java 25 runtime and the jar come from the Modrinth launcher copy on this PC; fabric, lwjgl and asm jars are left out
# (they clash on net.minecraft signers).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
M=${MODRINTH:-$HOME/.local/share/ModrinthApp/meta}
JAVA=$(ls -d "$M"/java_versions/zulu25*/bin/java | head -1)
JAR="$M/versions/26.3-0.20.1/26.3-0.20.1.jar"
CP="$JAR"
for j in $(find "$M/libraries" -name '*.jar' | grep -v -E 'fabric|lwjgl|/asm|ow2|sponge|tiny'); do CP="$CP:$j"; done
OUT=${ORACLE_CLASSES:-${TMPDIR:-/tmp}/bp-oracle-classes}
mkdir -p "$OUT"
CLS="$1"; shift
javac -nowarn -d "$OUT" "$HERE/$CLS.java"
exec "$JAVA" -cp "$OUT:$CP" "$CLS" "$@"
