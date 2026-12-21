#!/usr/bin/env python3
"""The numbers of lib/spear_rules.lua against Java 26.3's own spear components (tools/oracle/SpearRef.java, run on the user's 26.3 jar with Java 25).

    cd modloader-sdk && python3 -I mods/backport/tests/test_spear_oracle.py

Compared for every spear: durability, enchantability, the KineticWeapon (contact cooldown, delay, the dismount / knockback / damage conditions, forward movement,
damage multiplier, use duration), the AttackRange, the swing duration. Skips (exit 0) when the jar or the Java runtime is missing."""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)
SDK = os.path.abspath(os.path.join(MOD, '..', '..'))
M = os.path.expanduser(os.environ.get('MODRINTH', '~/.local/share/ModrinthApp/meta'))
if not os.path.exists(os.path.join(M, 'versions/26.3-0.20.1/26.3-0.20.1.jar')) or not os.path.isdir(os.path.join(M, 'java_versions')):
    print('spear oracle: skipped (no 26.3 jar or Java 25 runtime on this machine)')
    sys.exit(0)
cache = os.environ.get('ORACLE_CACHE', os.path.join(SDK, 'build/oracle'))
os.makedirs(cache, exist_ok=True)
env = dict(os.environ, ORACLE_CLASSES=os.path.join(cache, 'classes'))
java = subprocess.run([os.path.join(MOD, 'tools/oracle/run_oracle.sh'), 'SpearRef'], check=True, capture_output=True, text=True, env=env).stdout
DUMP = '''package.path = "mods/backport/scripts/?.lua;" .. package.path
local R = require("lib.spear_rules")
local function c(x) return string.format("%d,%.4f,%.4f", x[1], x[2], x[3] or 0) end
for _, m in ipairs(R.MATERIALS) do
  local k = R.conditions(m)
  print(table.concat({m.id .. "_spear", m.durability, m.enchant, R.CONTACT_COOLDOWN, m.delay, c(k.dismount), c(k.knockback), c(k.damage),
    string.format("%.4f", R.FORWARD_MOVEMENT), string.format("%.4f", m.mult), R.use_duration(m), R.RANGE.min .. "," .. R.RANGE.max .. "," .. R.RANGE.min_creative .. "," .. R.RANGE.max_creative .. "," .. R.RANGE.margin .. "," .. R.RANGE.mob_factor, m.swing}, "|"))
end'''
dump = os.path.join(cache, 'spear_dump.lua')
open(dump, 'w').write(DUMP)
lua = subprocess.run([os.path.join(SDK, 'build/host/backport/lua54'), dump], check=True, capture_output=True, text=True, cwd=SDK).stdout.split('\n')
want = {l.split('|')[0]: l.split('|') for l in lua if l}
bad, seen = [], 0
for line in java.split('\n'):
    p = line.split('\t')
    if p[0] != 'K':
        continue
    seen += 1
    # K name durability enchant contact delay dismount knockback damage forward mult use P r1..r6 W swing type U ...
    j = [p[1], p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11]]
    w = want.get(p[1])
    if not w:
        bad.append(f'{p[1]}: not in spear_rules.lua')
        continue
    def num(s): return [float(x) for x in s.replace('|', ',').split(',')]
    for i, name in enumerate(('name', 'durability', 'enchantability', 'contact cooldown', 'delay', 'dismount', 'knockback', 'damage', 'forward', 'multiplier', 'use duration')):
        if i and num(j[i]) != num(w[i]):
            bad.append(f'{p[1]} {name}: java {j[i]} ours {w[i]}')
    if num(','.join(p[13:19])) != num(w[11]):
        bad.append(f'{p[1]} attack range: java {p[13:19]} ours {w[11]}')
    if int(p[20]) != int(w[12]):
        bad.append(f'{p[1]} swing: java {p[20]} ours {w[12]}')
if seen != 7:
    bad.append(f'java listed {seen} spears, want 7')
if bad:
    print('\n'.join(bad))
    sys.exit(1)
print(f'spear oracle: {seen} spears match Java 26.3')
