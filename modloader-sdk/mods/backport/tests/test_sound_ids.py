"""The mod sound ids must not depend on which console has the private (Mojang) audio: the stock sound packet carries the id. Builds the package
with and without mods/backport/private/sounds and compares the ordered sound keys."""
import json, os, shutil, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SDK = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
SRC = os.path.join(SDK, 'mods', 'backport')

def sounds(src):
    out = tempfile.mkdtemp()
    subprocess.run([sys.executable, os.path.join(SDK, 'tools', 'lce_modpack.py'), 'build', src, out, '--profile', 'retail195'], check=True, capture_output=True)
    d = json.loads(subprocess.run([sys.executable, os.path.join(SDK, 'tools', 'lce_modpack.py'), 'dump', os.path.join(out, 'backport', 'mod.lcm')], check=True, capture_output=True, text=True).stdout)
    shutil.rmtree(out)
    return list(d['sounds'])

tmp = tempfile.mkdtemp()
pub = os.path.join(tmp, 'backport')
shutil.copytree(SRC, pub, ignore=shutil.ignore_patterns('build'))
shutil.rmtree(os.path.join(pub, 'private', 'sounds'), ignore_errors=True)   # only the private AUDIO is absent on a console without it; the private pictures (baby wolf, glow layers) are needed by the model packer
a, b = sounds(SRC), sounds(pub)
shutil.rmtree(tmp)
ok = a == b and len(a) > 100
print(f'sound ids: {len(a)} sounds with private audio, {len(b)} without: {"same order" if a == b else "DIFFERENT"}')
sys.exit(0 if ok else 1)
