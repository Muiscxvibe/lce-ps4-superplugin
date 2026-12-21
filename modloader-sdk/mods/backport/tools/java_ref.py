"""Java Edition reference reader for the visual audit: blockstates, block models (parents flattened), item models and
textures straight from the user's own client jar (read at run time; nothing from the jar is stored in the repository).
"""
import io
import json
import zipfile

from PIL import Image

DIRS = ('down', 'up', 'north', 'south', 'west', 'east')


class Jar:
    def __init__(self, path):
        self.z = zipfile.ZipFile(path)
        self.names = set(self.z.namelist())
        self._json = {}
        self._tex = {}
        self._model = {}

    def json(self, entry):
        if entry not in self._json:
            self._json[entry] = json.loads(self.z.read(entry)) if entry in self.names else None
        return self._json[entry]

    @staticmethod
    def _id(s):
        return s.split(':', 1)[1] if ':' in s else s

    def blockstate(self, name):
        return self.json(f'assets/minecraft/blockstates/{name}.json')

    def item_def(self, name):
        return self.json(f'assets/minecraft/items/{name}.json')

    def raw_model(self, ref):
        return self.json(f'assets/minecraft/models/{self._id(ref)}.json')

    def texture(self, ref):
        """16x16 RGBA bytes of a texture id ("block/stone"), first frame of an animated strip; None when absent."""
        ref = self._id(ref)
        if ref not in self._tex:
            entry = f'assets/minecraft/textures/{ref}.png'
            if entry not in self.names:
                self._tex[ref] = None
            else:
                im = Image.open(io.BytesIO(self.z.read(entry))).convert('RGBA')
                w, h = im.size
                if (w, h) == (18, 18):   # a GUI sprite with a one pixel frame
                    im = im.crop((1, 1, 17, 17))
                    w, h = im.size
                if w != h:   # an animated strip: the first frame played (the .png.mcmeta frame list may start elsewhere)
                    first = 0
                    meta = entry + '.mcmeta'
                    if meta in self.names:
                        fl = json.loads(self.z.read(meta)).get('animation', {}).get('frames')
                        if fl:
                            first = fl[0]['index'] if isinstance(fl[0], dict) else fl[0]
                    im = im.crop((0, first * w, w, first * w + w))
                if im.size != (16, 16):
                    im = im.resize((16, 16), Image.NEAREST)
                self._tex[ref] = im.tobytes()
        return self._tex[ref]

    def frames(self, ref):
        """Animation frames of a texture: height / width of an animated strip, 1 for a still picture."""
        entry = f'assets/minecraft/textures/{self._id(ref)}.png'
        if entry not in self.names:
            return 1
        im = Image.open(io.BytesIO(self.z.read(entry)))
        return max(1, im.size[1] // im.size[0])

    def model(self, ref):
        """Flattened model: {'textures': {var: final texture id}, 'elements': [...], 'parent_chain': [...]}"""
        ref = self._id(ref)
        if ref in self._model:
            return self._model[ref]
        chain, textures, elements, gui, display = [], {}, None, None, {}
        cur = ref
        guard = 0
        while cur and guard < 20:
            guard += 1
            raw = self.raw_model(cur)
            chain.append(cur)
            if raw is None:
                break
            for k, v in raw.get('textures', {}).items():
                textures.setdefault(k, v)
            for k, v in (raw.get('display') or {}).items():
                display.setdefault(k, v)
            if elements is None and 'elements' in raw:
                elements = raw['elements']
            if gui is None and 'gui_light' in raw:
                gui = raw['gui_light']
            cur = self._id(raw['parent']) if 'parent' in raw else None
        res = {}
        for k in textures:
            v, n = textures[k], 0
            while isinstance(v, str) and v.startswith('#') and n < 20:
                v = textures.get(v[1:])
                n += 1
            res[k] = v
        m = {'textures': res, 'display': display, 'elements': elements or [], 'chain': chain, 'builtin': chain[-1] if chain and chain[-1].startswith('builtin/') else None}
        self._model[ref] = m
        return m


def default_uv(face, f, t):
    x1, y1, z1 = f
    x2, y2, z2 = t
    return {'down': [x1, 16 - z2, x2, 16 - z1], 'up': [x1, z1, x2, z2], 'north': [16 - x2, 16 - y2, 16 - x1, 16 - y1],
            'south': [x1, 16 - y2, x2, 16 - y1], 'west': [z1, 16 - y2, z2, 16 - y1], 'east': [16 - z2, 16 - y2, 16 - z1, 16 - y1]}[face]


def norm(v):
    return round(float(v), 3)


def element_sig(el, resolve, tex_id):
    """Order-insensitive signature of one element: geometry, rotation and every face (dir, uv, face rotation, cullface, tint, texture id)."""
    f = [norm(x) for x in el['from']]
    t = [norm(x) for x in el['to']]
    rot = el.get('rotation')
    if rot and norm(rot.get('angle', 0)) != 0:
        rs = (norm(rot['angle']), rot['axis'], tuple(norm(x) for x in rot.get('origin', [8, 8, 8])), bool(rot.get('rescale')))
    else:
        rs = None
    faces = []
    for d in DIRS:
        fc = el.get('faces', {}).get(d)
        if not fc:
            continue
        uv = fc.get('uv') or default_uv(d, f, t)
        faces.append((d, tuple(norm(x) for x in uv), int(fc.get('rotation', 0)) % 360, fc.get('cullface'), fc.get('tintindex', -1), tex_id(resolve(fc['texture']))))
    return (tuple(f), tuple(t), rs, bool(el.get('shade', True)), tuple(faces))


def _when_ok(when, state):
    if when is None:
        return True
    if 'OR' in when:
        return any(_when_ok(w, state) for w in when['OR'])
    if 'AND' in when:
        return all(_when_ok(w, state) for w in when['AND'])
    return all(state.get(k) in str(v).split('|') for k, v in when.items())


def _when_props(when, out):
    if when is None:
        return
    for k, v in when.items():
        if k in ('OR', 'AND'):
            for w in v:
                _when_props(w, out)
        else:
            out.setdefault(k, set()).update(str(v).split('|'))


def java_states(jar, name):
    """[(state dict, [(model ref, x, y, uvlock), ...])]: every state of a Java blockstate file with the model parts it draws
    (the first alternative of a weighted list). Multipart states enumerate every combination of the properties the parts read."""
    import itertools
    bs = jar.blockstate(name)
    out = []
    if not bs:
        return out

    def first(v):
        return v[0] if isinstance(v, list) else v
    if 'variants' in bs:
        for s, v in bs['variants'].items():
            st = dict(kv.split('=') for kv in s.split(',')) if s else {}
            p = first(v)
            out.append((st, [(p['model'], p.get('x', 0), p.get('y', 0), p.get('uvlock', False))]))
        return out
    props = {}
    for part in bs.get('multipart', []):
        _when_props(part.get('when'), props)
    names = sorted(props)
    doms = [['false', 'true'] if props[n] <= {'true', 'false'} else sorted(props[n] | {'__other__'}) for n in names]
    for combo in itertools.product(*doms):
        st = dict(zip(names, combo))
        parts = []
        for part in bs['multipart']:
            if _when_ok(part.get('when'), st):
                p = first(part['apply'])
                parts.append((p['model'], p.get('x', 0), p.get('y', 0), p.get('uvlock', False)))
        out.append((st, parts))
    return out
