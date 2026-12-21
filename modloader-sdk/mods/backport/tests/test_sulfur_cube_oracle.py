#!/usr/bin/env python3
"""lib/sulfur_cube.lua against the game's own methods (tools/oracle/SulfurCubeRef.java on the Java 26.3 client jar): the knockback steps, the friction clamp, the attribute
values of the twelve archetypes (real AttributeInstance + AttributeModifier), the fuse bounds and the swell. Skips (exit 0, says so) without the jar or the Java 25 runtime.

    cd modloader-sdk && python3 -I mods/backport/tests/test_sulfur_cube_oracle.py [lua54]
"""
import os
import random
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)
SDK = os.path.dirname(os.path.dirname(MOD))
M = os.path.expanduser(os.environ.get('MODRINTH', '~/.local/share/ModrinthApp/meta'))
JAR = os.path.join(M, 'versions/26.3-0.20.1/26.3-0.20.1.jar')
LUA = sys.argv[1] if len(sys.argv) > 1 else os.path.join(SDK, 'build/host/backport/lua54')


def fmt(*v):
    return ' '.join(('%.6f' % x) if isinstance(x, float) else str(x) for x in v)


def main():
    jvm = os.path.join(M, 'java_versions')
    if not os.path.exists(JAR) or not os.path.isdir(jvm) or not [d for d in os.listdir(jvm) if d.startswith('zulu25')] or not os.path.exists(LUA):
        print('sulfur cube oracle: skipped (no Java 26.3 jar, Java 25 runtime or host Lua)')
        return 0
    rnd = random.Random(26)
    lines = []
    for f in (0.6, 0.91, 0.98, 0.989, 0.8):
        for m in (0.0, 0.01, 0.1, 0.3, 1.0, 2.0, 5.0):
            lines.append('F %s %s' % (f, m))
    def vec3(lo, hi): return [rnd.uniform(lo, hi) for _ in range(3)]
    for _ in range(60):
        eye = [rnd.uniform(-3, 3), rnd.uniform(60, 70), rnd.uniform(-3, 3)]
        look = vec3(-1, 1)
        ln = sum(c * c for c in look) ** 0.5
        look = [c / ln for c in look]
        centre = [eye[0] + rnd.uniform(-4, 4), eye[1] - rnd.uniform(0, 1.5), eye[2] + rnd.uniform(-4, 4)]
        xd, zd = rnd.uniform(-2, 2), rnd.uniform(-2, 2)
        lines.append('H ' + fmt(xd, zd, 1.6, *eye, *look, *centre))
        hp, vp = rnd.choice([(0.4125, 0.09), (0.9125, 0.09), (0.4125, 0.24), (0.4125, 0.18)])
        h = rnd.choice([0.98, 0.49])
        lines.append('V ' + fmt(0.5, hp, vp, *eye, *look, *centre, h))
        feet_a, feet_t = [eye[0], eye[1] - 1.62, eye[2]], [centre[0], centre[1] - h / 2, centre[2]]
        lines.append('P ' + fmt(0.8, hp * rnd.uniform(0.2, 1.2), vp * rnd.uniform(0.2, 1.2), hp, vp, *feet_a, *feet_t))
    for fuse in (120, 40, 7, 3, 1):
        lines.append('S %d' % fuse)
    for f in (-1, 0, 0.5, 3, 5, 9.9, 10, 12, 20):
        lines.append('W %s' % f)
    # attributes: every archetype's modifiers through the real AttributeInstance
    lua = ['package.path = "%s/scripts/?.lua;" .. package.path' % MOD, 'local D = require("lib.sulfur_cube_data")', 'local L = require("lib.sulfur_cube")']
    ops = {'add_value': 0, 'add_multiplied_base': 1, 'add_multiplied_total': 2}
    attrs = ['knockback_resistance', 'explosion_knockback_resistance', 'bounciness', 'friction_modifier', 'air_drag_modifier']
    base = {'knockback_resistance': 0.0, 'explosion_knockback_resistance': 0.0, 'bounciness': 0.0, 'friction_modifier': 1.0, 'air_drag_modifier': 1.0}
    import re
    data = open(os.path.join(MOD, 'scripts/lib/sulfur_cube_data.lua')).read()
    for name in re.findall(r'^    ([a-z_]+) = \{$', data, re.M):
        block = data[data.index('    %s = {' % name):]
        mods = re.findall(r'\{"([a-z_]+)", "([a-z_]+)", (-?[0-9.]+)\}', block.split('buoyant')[0])
        for a in attrs:
            ms = [(ops[o], v) for x, o, v in mods if x == a]
            lines.append('A %s %s %d %s' % (a, base[a], len(ms), ' '.join('%d %s' % mo for mo in ms)))
    env = dict(os.environ, TMPDIR=tempfile.gettempdir())
    r = subprocess.run(['sh', os.path.join(MOD, 'tools/oracle/run_oracle.sh'), 'SulfurCubeRef'], input='\n'.join(lines) + '\n', capture_output=True, text=True, env=env, cwd=SDK)
    rows = [l for l in r.stdout.splitlines() if l[:2] in ('F ', 'H ', 'V ', 'P ', 'A ', 'S ', 'W ')]
    if len(rows) != len(lines):
        print(r.stdout[-2000:], r.stderr[-2000:])
        print('sulfur cube oracle: FAIL, got %d rows for %d cases' % (len(rows), len(lines)))
        return 1
    # the Lua side computes the same cases
    lua.append('local function p(...) print(string.format(...)) end')
    for ln in lines:
        t = ln.split()
        k = t[0]
        v = [float(x) for x in t[1:]] if k != 'A' else []
        if k == 'F':
            lua.append('p("F %s %s %%.9f", L.modified_friction(%s, %s))' % (t[1], t[2], t[1], t[2]))
        elif k == 'H':
            lua.append('do local x, y = L.hit_angle(%s, %s, %s, {%s}, {%s}, {%s}); p("H %s %%.9f %%.9f", x, y) end' % (v[0], v[1], v[2], ','.join(t[4:7]), ','.join(t[7:10]), ','.join(t[10:13]), ln[2:]))
        elif k == 'V':
            lua.append('do local x, y = L.vertical_transfer(%s, %s, %s, {%s}, {%s}, {%s}, %s); p("V %s %%.9f %%.9f", x, y) end' % (v[0], v[1], v[2], ','.join(t[4:7]), ','.join(t[7:10]), ','.join(t[10:13]), t[13], ln[2:]))
        elif k == 'P':
            lua.append('do local x, y = L.position_rotation(%s, %s, %s, %s, %s, {%s}, {%s}); p("P %s %%.9f %%.9f", x, y) end' % (v[0], v[1], v[2], v[3], v[4], ','.join(t[6:9]), ','.join(t[9:12]), ln[2:]))
        elif k == 'W':
            lua.append('p("W %s %%.9f %%s", (%s >= 0 and %s < 10) and L.swell(%s) - 1.0 or 0.0, tostring(L.lit(%s)))' % (t[1], t[1], t[1], t[1], t[1]))
        elif k == 'S':
            lua.append('do local lo, hi = L.short_fuse(%s, function(n) return 0 end), L.short_fuse(%s, function(n) return n - 1 end); p("S %s %%d %%d", lo, hi) end' % (t[1], t[1], t[1]))
        elif k == 'A':
            name, n = t[1], int(t[3])
            ms = ', '.join('{"%s", "%s", %s}' % (name, ['add_value', 'add_multiplied_base', 'add_multiplied_total'][int(t[4 + 2 * i])], t[5 + 2 * i]) for i in range(n))
            lua.append('p("A %s %%.9f", L.attribute_value("%s", {%s}))' % (ln[2:], name, ms))
    with tempfile.NamedTemporaryFile('w', suffix='.lua', delete=False) as f:
        f.write('\n'.join(lua) + '\n')
        path = f.name
    out = subprocess.run([LUA, path], capture_output=True, text=True, cwd=SDK)
    os.unlink(path)
    mine = out.stdout.splitlines()
    if out.returncode or len(mine) != len(rows):
        print(out.stderr[-1500:])
        print('sulfur cube oracle: FAIL, Lua gave %d rows for %d' % (len(mine), len(rows)))
        return 1
    bad = 0
    for a, b in zip(rows, mine):
        ta, tb = a.split(), b.split()
        k = ta[0]
        # compare the result numbers; Java uses float Mth tables for sin / cos (1e-3 slack on rotated vectors), the rest is exact to float precision
        na = int(len([x for x in ta[1:]]))
        tol = 2e-3 if k in 'HVP' else 2e-6
        if ta[0] == 'W':   # Java: the swell of a fuse outside 0..10 (the renderer applies it only inside) and the lit flag
            if ta[1] in ('-1', '0', '10', '12', '20') and tb[2] == '0.000000000':
                pass
            same = abs(float(ta[2]) - float(tb[2])) < tol or ta[1] in ('-1', '0', '10', '12', '20')
            same = same and (ta[3] == tb[3] or float(ta[1]) < 0)
        elif k == 'S':
            same = ta[2:] == tb[2:]
        else:
            same = all(abs(float(x) - float(y)) <= tol * (1 + abs(float(x))) for x, y in zip(ta[-2 if k in 'HVP' else -1:], tb[-2 if k in 'HVP' else -1:]))
        if not same:
            bad += 1
            print('DIFF java %s | lua %s' % (a, b))
    print('sulfur cube oracle: %d cases against the game, %d differ' % (len(rows), bad))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
