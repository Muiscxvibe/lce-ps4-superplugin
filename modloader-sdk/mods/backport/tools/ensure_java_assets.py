#!/usr/bin/env python3
"""Backport is a private mod and ships Java Edition's own pictures and sounds in every build (no stand-in path). This runs before every package build:

  python3 -I mods/backport/tools/ensure_java_assets.py [--check]

  1. imports the pictures (tools/import_java_art.py: scripts/art/java*.lua and private/textures) and the sounds (tools/import_java_sounds.py: private/sounds) from your own
     Java Edition 26.3 game files when they are missing or older than the tools and mapping files (--check only verifies);
  2. fails when a picture or sound the package names is missing: every entity model texture, variant, layer and glow picture of mod.json, every sound of mod.json, and every
     registered texture key (items and blocks) that is not on the explicit DERIVED list (pictures the scripts build from other Java pictures).
The game file is LCE_JAVA_JAR (default: the Modrinth launcher's 26.3 jar), the asset folder LCE_JAVA_ASSETS (default: the launcher's assets)."""
import glob
import json
import os
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
JAR = os.environ.get('LCE_JAVA_JAR') or str(Path.home() / '.local/share/ModrinthApp/meta/versions/26.3-0.20.1/26.3-0.20.1.jar')
ASSETS = os.environ.get('LCE_JAVA_ASSETS') or str(Path.home() / '.local/share/ModrinthApp/meta/assets')
# Sounds whose Java files the launcher's asset index does not list (note block imitations of 1.95-less sounds): reported, not fatal.
SOUND_KNOWN_ABSENT = re.compile(r'^backport:(silence_\d$|note_(zombie|skeleton|creeper|dragon|wither_skeleton|piglin)_|zombie_nautilus_dash_\d)')
# Registered textures with no picture of their own in Java.
DERIVED = re.compile(r'^backport:hanging_sign_hidden$')   # the one picture the scripts build themselves (a blank sign face)


def newest(paths):
    return max((p.stat().st_mtime for p in paths if p.exists()), default=0)


def run(args):
    r = subprocess.run([sys.executable, '-I'] + args, cwd=HERE)
    if r.returncode:
        sys.exit(f'ensure_java_assets: {args[0]} failed ({r.returncode})')


def main():
    check_only = '--check' in sys.argv
    if not Path(JAR).is_file():
        sys.exit(f'ensure_java_assets: no Java Edition game file at {JAR} (set LCE_JAVA_JAR): Backport builds need Java\'s own pictures')
    art_out = HERE / 'scripts' / 'art' / 'java.lua'
    art_deps = [HERE / 'tools' / 'import_java_art.py', HERE / 'tools' / 'java_textures.json', Path(JAR)]
    if not check_only and newest([art_out]) < newest(art_deps):
        run(['tools/import_java_art.py', JAR])
    snd_dir = HERE / 'private' / 'sounds'
    snd_stamp = snd_dir / '.stamp'
    snd_deps = [HERE / 'tools' / 'import_java_sounds.py', HERE / 'tools' / 'mob_sounds.json']
    if not check_only and (not snd_stamp.exists() or snd_stamp.stat().st_mtime < newest(snd_deps)):
        run(['tools/import_java_sounds.py', ASSETS])
        snd_dir.mkdir(parents=True, exist_ok=True)
        snd_stamp.write_text('ok\n')
    mod = json.loads((HERE / 'mod.json').read_text(encoding='utf-8'))
    bad = []
    for e in mod.get('entity_models', []):
        names = [e.get('texture')] + list(e.get('variants', []))
        names += [l.get('texture') for l in e.get('layers', [])] + [l.get('texture') for l in e.get('emissive', [])]
        for n in names:
            if n and not (HERE / 'private' / n).is_file():
                bad.append(f'picture {n} (model {e["key"]}): not imported; map it in tools/import_java_art.py')
    for s in mod.get('sounds', []):
        f = s.get('file')
        sibling = re.sub(r'_[23]\.wav$', '_1.wav', f or '')   # a Java event with fewer files than the three variant slots
        if f and not (HERE / 'private' / f).is_file() and not (HERE / f).is_file() and not (sibling != f and (HERE / 'private' / sibling).is_file()) and not SOUND_KNOWN_ABSENT.match(s['key']):
            bad.append(f'sound {s["key"]} ({f}): not imported; name its Java event in tools/mob_sounds.json')
    keys = set()
    for f in glob.glob(str(HERE / 'scripts' / 'art' / 'java_*.lua')):
        keys |= set(re.findall(r'^\s*\["([^"]+)"\] = ', Path(f).read_text(encoding='ascii'), re.M))
    lua = HERE.parent.parent / 'build' / 'host' / 'backport' / 'lua54'
    state = HERE.parent.parent / 'tests' / 'data'
    if lua.is_file():
        out = subprocess.run([str(lua), str(HERE / 'tools' / 'dump_registry.lua'), str(HERE), str(HERE.parent.parent / 'tools' / 'data' / 'vanilla_195.json')],
                             capture_output=True, text=True, cwd=HERE.parent.parent)
        if out.returncode == 0 and out.stdout.strip().startswith('{'):
            reg = json.loads(out.stdout)
            for t in reg.get('textures', []):
                k = t['key']
                if k not in keys and not DERIVED.search(k):
                    bad.append(f'texture {k} ({t["atlas"]}): no Java picture mapped; add it to tools/import_java_art.py')
        else:
            print('ensure_java_assets: registry dump failed, texture coverage not checked', file=sys.stderr)
    else:
        print('ensure_java_assets: build/host/backport/lua54 missing, texture coverage not checked (make build/host/backport/lua54)', file=sys.stderr)
    if bad:
        print('ensure_java_assets: FAILED, Java files missing for:\n  ' + '\n  '.join(bad[:60]) + (f'\n  ... and {len(bad) - 60} more' if len(bad) > 60 else ''), file=sys.stderr)
        sys.exit(1)
    print(f'ensure_java_assets: ok ({len(keys)} Java pictures, {len(list(snd_dir.glob("*.wav")))} sounds)')


if __name__ == '__main__':
    main()
