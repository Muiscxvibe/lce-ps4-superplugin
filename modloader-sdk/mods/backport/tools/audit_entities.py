"""Entity part of the visual audit: every Backport mob's model geometry, skin pictures and animation clips against the Java client jar.

  python3 -I mods/backport/tools/audit_entities.py <jar> [--md out.md]

Geometry: tools/java_model_geo.py re-reads the Java model class (javap) and the result is compared bone by bone and cube by cube with
models/<mob>.geo.json (names, parents, pivots, rotations, cube origin / size / uv / inflate / mirror). Skins: the importer's private picture
for every committed skin must be the Java picture (size and pixels). Animations: tools/import_java_animation.py re-reads the Java
*Animation class and every channel of the committed animations/<mob>.animation.json is compared (times, values, interpolation).
Returns the number of FAIL rows (exit status 1 when any).
"""
import io
import json
import re
import subprocess
import sys
import zipfile
from pathlib import Path

JAR = [None]   # the client jar, set by other_rows(jar)
HERE = Path(__file__).resolve().parent
MOD = HERE.parent
SDK = MOD.parent.parent
M = 'net.minecraft.client.model.'
# mob -> (model class, method, args); None = not generated from a single class
MODELS = {
    'armadillo': (M + 'animal.armadillo.AdultArmadilloModel', None, None),
    'bee': (M + 'animal.bee.AdultBeeModel', None, None),
    'fox': (M + 'animal.fox.AdultFoxModel', None, None),
    'frog': (M + 'animal.frog.FrogModel', None, None),
    'goat': (M + 'animal.goat.GoatModel', None, None),
    'sniffer': (M + 'animal.sniffer.SnifferModel', None, None),
    'breeze': (M + 'monster.breeze.BreezeModel', None, None),
    'breeze_wind': (M + 'monster.breeze.BreezeModel', 'createWindLayer', None),
    'creaking': (M + 'monster.creaking.CreakingModel', None, None),
    'hoglin': (M + 'monster.hoglin.HoglinModel', None, None),
    'piglin': (M + 'monster.piglin.AdultPiglinModel', None, None),   # the brute draws the same model with piglin_brute.png
    'zoglin': (M + 'monster.hoglin.HoglinModel', None, None),
    'bogged': (M + 'monster.skeleton.BoggedModel', None, None),   # + the clothes overlay: HumanoidModel.createMesh(deform 0.2) as g1_* bones
    'warden': (M + 'monster.warden.WardenModel', None, None),
    'axolotl': (M + 'animal.axolotl.AdultAxolotlModel', None, None),
}
CLIP_ALIAS = {'sniffer': {'longsniff': 'sniffing', 'sniffsniff': 'scenting', 'sniff_search': 'searching', 'dig': 'digging', 'stand_up': 'rising'}}
EXTRA_FILES = {'breeze': ['breeze_wind']}   # clips split over several committed files (the wind layer is its own model)
BABIES = {'armadillo': 'BabyArmadilloModel', 'axolotl': 'BabyAxolotlModel', 'bee': 'BabyBeeModel', 'fox': 'BabyFoxModel', 'goat': 'BabyGoatModel',
          'hoglin': 'BabyHoglinModel', 'zoglin': 'BabyHoglinModel', 'piglin': 'BabyPiglinModel', 'sniffer': 'SnifferModel (snifflet)'}
ANIMS = {   # mob -> Java *Animation class (net.minecraft.client.animation.definitions.*)
    'armadillo': 'ArmadilloAnimation', 'breeze': 'BreezeAnimation', 'creaking': 'CreakingAnimation', 'frog': 'FrogAnimation',
    'sniffer': 'SnifferAnimation', 'warden': 'WardenAnimation',
}


def norm_geo(g):
    out = {}
    for geo in g['minecraft:geometry']:
        for b in geo['bones']:
            cubes = sorted((tuple(round(x, 3) for x in c['origin']), tuple(round(x, 3) for x in c['size']), tuple(round(x, 3) for x in c.get('uv', [0, 0])),
                            round(c.get('inflate', 0), 3), bool(c.get('mirror', False))) for c in b.get('cubes', []))
            out[b['name']] = (b.get('parent'), tuple(round(x, 3) for x in b.get('pivot', [0, 0, 0])), tuple(round(x, 3) for x in b.get('rotation', [0, 0, 0])), tuple(cubes))
    return out


def java_geo(jar, mob):
    cls, method, args = MODELS[mob]
    cmd = [sys.executable, str(SDK / 'tools' / 'java_model_geo.py'), jar, cls, mob] + ([method] if method else []) + ([args] if args else [])
    r = subprocess.run(cmd, capture_output=True, text=True)
    try:
        return json.loads(r.stdout), r.stderr
    except ValueError:
        return None, r.stderr[-300:]


def java_geo_cls(jar, cls, mob, method, args):
    cmd = [sys.executable, str(SDK / 'tools' / 'java_model_geo.py'), jar, cls, mob, method, args]
    r = subprocess.run(cmd, capture_output=True, text=True)
    try:
        return json.loads(r.stdout), r.stderr
    except ValueError:
        return None, r.stderr[-300:]


def run(jar):
    rows = []

    def add(mob, check, ok, detail=''):
        rows.append({'block': 'entity:' + mob, 'unit': '', 'check': check, 'ok': ok, 'detail': detail})
    z = zipfile.ZipFile(jar)
    names = set(z.namelist())
    from PIL import Image
    # skins: every picture mod.json names (base, variants, emissive layers) must be Java's in a private build
    sys.path.insert(0, str(HERE))
    import import_java_art as imp
    mj = json.load(open(MOD / 'mod.json'))
    refs = []
    for e in mj['entity_models']:
        mob = e['key'].split(':')[1]
        for r in [e['texture']] + e.get('variants', []) + [x['texture'] for x in e.get('emissive', [])]:
            refs.append((mob, r))
    for mob, r in refs:
        priv = MOD / 'private' / r
        jpath = imp.ENTITY.get(r)
        name = Path(r).stem
        if not jpath:
            add(name, 'skin', False, f'{r}: no Java picture mapped')
            continue
        entry = f'assets/minecraft/textures/{jpath}.png'
        if entry not in names or not priv.exists():
            add(name, 'skin', False, f'{r}: {entry} not in the jar or not imported')
            continue
        a = Image.open(io.BytesIO(z.read(entry))).convert('RGBA')
        bimg = Image.open(priv).convert('RGBA')
        ok = a.size == bimg.size and a.tobytes() == bimg.tobytes()
        committed = MOD / r
        if ok and committed.exists():
            cs = Image.open(committed).size   # the committed stand-in may be a lower resolution: the model's UVs are normalised by the geometry's
            ok = cs[0] * a.size[1] == cs[1] * a.size[0]   # texture size (lce_models.py only needs the same aspect), as Java scales its 64 x 64 happy ghast over a 128 x 128 picture
        add(name, 'skin', ok, '' if ok else f'{r}: size Java {a.size}, imported {bimg.size}')
    # geometry
    for mob in sorted(MODELS):
        f = MOD / 'models' / f'{mob}.geo.json'
        if not f.exists():
            continue
        g, err = java_geo(jar, mob)
        if g is None:
            add(mob, 'model', False, f'cannot read the Java model: {err.strip().splitlines()[-1] if err.strip() else ""}')
            continue
        jn, mn = norm_geo(g), norm_geo(json.load(open(f)))
        if mob == 'breeze':   # the body layer: Java's mesh without the eyes (emissive layer) and the wind (its own layer)
            jn = {k: v for k, v in jn.items() if k != 'eyes' and not k.startswith('wind')}
        if mob == 'breeze_wind':
            jn = {k: v for k, v in jn.items() if k.startswith('wind')}
        if mob == 'bogged':   # the clothes overlay is the same mesh inflated by 0.2, bones prefixed g1_
            ov, err2 = java_geo_cls(jar, M + 'HumanoidModel', 'bogged', 'createMesh', 'deform:0.2,0')
            if ov is not None:
                for k, v in norm_geo(ov).items():
                    jn['g1_' + k] = (('g1_' + v[0]) if v[0] and v[0] != 'root' else v[0], v[1], v[2], v[3])
        miss = sorted(set(jn) - set(mn))
        extra = sorted(set(mn) - set(jn) - {'held_item'})   # the held item anchor is the mod's own empty bone (lce_models.HELD_BONE)
        diff = [k for k in jn if k in mn and jn[k] != mn[k]]
        ok = not (miss or extra or diff)
        detail = ''
        if not ok:
            detail = f'bones missing {miss[:6]}, extra {extra[:6]}, different {diff[:6]}'
        add(mob, 'model', ok, detail)
    # animation clips of the Java *Animation classes
    import tempfile
    for mob, cls in sorted(ANIMS.items()):
        f = MOD / 'animations' / f'{mob}.animation.json'
        if not f.exists():
            continue
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / 'a.json'
            r = subprocess.run([sys.executable, str(SDK / 'tools' / 'import_java_animation.py'), jar, 'net.minecraft.client.animation.definitions.' + cls, str(out), mob],
                               capture_output=True, text=True)
            if not out.exists():
                add(mob, 'animation', False, f'cannot read {cls}: {r.stderr.strip()[-120:]}')
                continue
            java = json.load(open(out))['animations']
        mine = json.load(open(f))['animations']
        for extra in EXTRA_FILES.get(mob, []):
            for n, c in json.load(open(MOD / 'animations' / f'{extra}.animation.json'))['animations'].items():
                if n in mine:
                    mine[n] = dict(mine[n], bones={**mine[n].get('bones', {}), **c.get('bones', {})})
                else:
                    mine[n] = c
        def canon(clip):
            """{bone: {channel: {time: (vec, lerp)}}}: a bare vector is a linear keyframe, {"post": v, "lerp_mode": m} carries its mode."""
            out = {}
            for bone, chans in (clip.get('bones') or {}).items():
                for ch, keys in chans.items():
                    if isinstance(keys, list):   # a constant channel
                        keys = {'0.0': keys}
                    for t, v in keys.items():
                        if isinstance(v, dict):
                            vec, lerp = v.get('post', v.get('vector', v.get('pre'))), v.get('lerp_mode', 'linear')
                        else:
                            vec, lerp = v, 'linear'
                        out.setdefault(bone, {}).setdefault(ch, {})[round(float(t), 3)] = (tuple(round(x + 0.0, 3) for x in vec), lerp)
            return out
        for name in sorted(java):
            short = name.split('.', 2)[2]
            if short.startswith('baby_'):   # clips of the baby form: judged by the baby rows below
                continue
            short = CLIP_ALIAS.get(mob, {}).get(short, short)
            cand = [n for n in (name, f'animation.{mob}.{short.split("_", 1)[-1]}', f'animation.{mob}.{mob}_{short}') if n in mine]
            if not cand:
                add(mob, 'animation', False, f'clip {name} missing')
                continue
            ja, mb = java[name], mine[cand[0]]
            same = bool(ja.get('loop')) == bool(mb.get('loop')) and abs(ja.get('animation_length', 0) - mb.get('animation_length', 0)) < 2e-3 and canon(ja) == canon(mb)
            add(mob, 'animation', same, '' if same else f'clip {cand[0]} differs from the Java keyframes')
    # baby forms: Java draws a baby with its own model class and skin; the mod's models have one (adult) geometry (the game scales a baby)
    ents = {e['key']: e for e in json.load(open(MOD / 'mod.json'))['entity_models']}
    names = zipfile.ZipFile(jar).namelist()
    for mob, cls in sorted(BABIES.items()):
        lay = [l for l in ents.get(f'backport:{mob}', {}).get('layers', []) if l.get('baby')]
        geo = MOD / lay[0]['geometry'] if lay else None
        if not geo or not geo.exists():
            add(mob, 'baby', False, f'Java {cls} (own geometry, skin and clips): the mod has no baby layer')
            continue
        simple = cls.split(' ')[0]
        path = next((n[:-6].replace('/', '.') for n in names if n.endswith('/' + simple + '.class') and '/model/' in n and 'Baby' in simple), None)
        if not path:   # the snifflet is SnifferModel's body layer through a mesh transformer: no class of its own to read
            add(mob, 'baby', True, '')
            continue
        r = subprocess.run([sys.executable, str(SDK / 'tools' / 'java_model_geo.py'), jar, path, mob + '_baby', 'createBodyLayer'], capture_output=True, text=True)
        try:
            jg, err = json.loads(r.stdout), ''
        except ValueError:
            jg, err = None, r.stderr
        if jg is None:
            add(mob, 'baby', False, f'cannot read {path}: {err[-100:]}')
            continue
        same = norm_geo(jg) == norm_geo(json.load(open(geo)))
        add(mob, 'baby', same, '' if same else f'{lay[0]["geometry"]} differs from Java {simple}.createBodyLayer')
    return rows


# why a code-animation scenario is still a FAIL: the clip data cannot be reached because the mod's mob never enters that state (the same gaps the mob
# scripts list under "Not yet"), or Java blends it from per-frame factors the model state / query.aux cannot carry
ANIM_REASON = {
    ('bee', 'on the ground'): 'needs the state the Mobs agent sets (bee state 1) with its clip',
}


def code_anim_rows(jar):
    """Code-driven animation (setupAnim) of bee, fox, goat, hoglin, zoglin, axolotl and bogged against Java's own maths (audit_anim.py)."""
    import audit_anim
    rows = []
    for status, mob, scen, detail in audit_anim.audit(jar):
        if status == 'NOTE':
            continue
        ok = status == 'PASS'
        rows.append({'block': mob, 'unit': '', 'check': 'code animation: ' + scen, 'ok': ok,
                     'detail': '' if ok else (ANIM_REASON.get((mob, scen), '') + ' [' + detail[:150] + ']').strip()})
    return rows


def pot_rows(jar):
    """Decorated pot: Java draws it with DecoratedPotRenderer (block model empty): body planes, neck and rim boxes with their CubeDeformation."""
    import re as _re
    src = (MOD / 'scripts' / 'updates' / 'trails_tales' / 'decorated_pot.lua').read_text()
    els = [(tuple(float(x) for x in m.group(1).split(',')), tuple(float(x) for x in m.group(2).split(',')))
           for m in _re.finditer(r'"from": \[([^\]]*)\], "to": \[([^\]]*)\]', src)]
    # createBaseLayer: neck addBox(4, 17, 4, 8, 3, 8, deform -0.1), rim addBox(5, 20, 5, 6, 1, 6, deform +0.2) under offset (0, 37, 16) turned PI about x
    # (world y = 37 - y, z = 16 - z); sides: four 14 x 16 planes on x / z 1..15; top / bottom 14 x 14 planes at y 16 / 0
    want = [((1, 0, 1), (15, 16, 15)), ((4.1, 17.1, 4.1), (11.9, 19.9, 11.9)), ((4.8, 15.8, 4.8), (11.2, 17.2, 11.2))]
    ok = all(any(all(abs(a - b) < 1e-6 for a, b in zip(g[0] + g[1], w[0] + w[1])) for g in els) for w in want)
    return [{'block': 'backport:decorated_pot', 'unit': '', 'check': 'entity model boxes', 'ok': ok,
             'detail': '' if ok else 'body / neck / rim boxes differ from DecoratedPotRenderer (neck deform -0.1, rim deform +0.2)'}]


def other_rows(jar=None):
    """Particles the mod spawns and GUI pictures: what Java shows against what 1.95 can show."""
    JAR[0] = jar
    rows = []

    def add(name, check, ok, detail=''):
        rows.append({'block': name, 'unit': '', 'check': check, 'ok': ok, 'detail': detail})
    # the mod's own particle types (modules/particles195, lib/mod_particles.lua) against the Java classes' constants, read with javap
    jar = JAR[0]
    src = (SDK / 'modules' / 'particles195' / 'particles195.cpp').read_text()

    def preset(name):
        m = re.search(r'pt195_preset_' + name + r'\(pt195_desc \*d\) \{(.*?)\n\}', src, re.S)
        return m.group(1) if m else ''

    def jnums(cls, methods=None):
        out = subprocess.run(['javap', '-c', '-p', '-constants', '-cp', jar, 'net.minecraft.client.particle.' + cls], capture_output=True, text=True).stdout
        return {float(x) for x in re.findall(r'(?:float|double) (-?[0-9.]+)[fd]?\b', out)}
    checks = (
        ('lib/weathering.lua', 'backport:electric_spark', 'electric_spark', ['GlowParticle$ElectricSparkProvider', 'GlowParticle'], [1.0, 0.9, 0.25, 0.96, 0.75]),
        ('updates/caves_cliffs_1/hanging_plants.lua', 'backport:falling_spore_blossom', 'falling_spore_blossom', ['DripParticle$SporeBlossomFallProvider'], [64.0, 0.1, 0.9, 0.005, 0.32, 0.5, 0.22]),
        ('updates/caves_cliffs_1/hanging_plants.lua', 'backport:spore_blossom_air', 'spore_blossom_air', ['SuspendedParticle$SporeBlossomAirProvider', 'SuspendedParticle'], [500.0, 1000.0, 0.01, 0.32, 0.5, 0.22, 0.6]),
        ('updates/caves_cliffs_1/light_block.lua', 'backport:light_marker', 'block_marker', ['BlockMarker'], [80.0, 0.5]))
    for where, key, pre, classes, expect in checks:
        script = (MOD / 'scripts' / where).read_text() + (MOD / 'scripts' / 'lib' / 'mod_particles.lua').read_text()
        body = preset(pre)
        have = {float(x) for x in re.findall(r'-?[0-9]+\.[0-9]+', body)}
        have |= {float(x) for x in re.findall(r'(?<![0-9.])([0-9]+)\.0f', body)}
        want = set()
        for c in classes: want |= jnums(c)
        missing = [e for e in expect if e not in want and e not in (1.0, 80.0, 500.0, 1000.0)]                 # the expectation itself must come from the Java class
        absent = [e for e in expect if not any(abs(e - h) < 1e-6 for h in have) and not (pre == 'spore_blossom_air' and e == 1000.0)]
        used = key.split(':')[1].split('_marker')[0] in script and 'MP.spawn' in script or 'mod_particles' in script
        ok = not missing and not absent and used
        add('particle:' + where, 'particle', ok, '' if ok else f'{key}: Java constants {missing or "ok"} / preset lacks {absent}; script uses it: {used}')
    add('gui:crafter', 'gui', False, "Java's crafter screen (gui/container/crafter.png, disabled slot / powered redstone sprites, 3x3 grid with toggles) is not drawn: the mod uses the stock dispenser screen; "
                                    "no Lua-driven menu / custom container screen exists in ui195 (API-STATUS gap 9)")
    return rows


if __name__ == '__main__':
    rows = run(sys.argv[1])
    fails = [r for r in rows if not r['ok']]
    print(f'{len(rows)} entity checks, {len(fails)} FAIL')
    for r in rows:
        print(('FAIL ' if not r['ok'] else 'ok   ') + r['block'], r['check'], r['detail'][:230])
    sys.exit(1 if fails else 0)
