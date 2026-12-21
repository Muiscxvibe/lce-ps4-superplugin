#!/usr/bin/env python3
"""Round-trip generated RGBA Lua literals with the SDK's own Lua version."""
import importlib.util
import subprocess
import sys
import tempfile
from pathlib import Path


def main(lua_host):
    path = Path(__file__).resolve().parents[1] / 'tools' / 'import_java_art.py'
    spec = importlib.util.spec_from_file_location('import_java_art', path)
    tool = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tool)
    ramp = bytes(range(256))
    samples = [b'', ramp * 4, ramp[::-1] * 32, b''.join(bytes((b,)) + b'09AFaf"\\' for b in ramp)]
    lines = []
    for sample in samples:
        literal = tool.lua_rgba_literal(sample)
        assert all(32 <= ord(c) < 127 for c in literal), 'literal is not printable ASCII'
        encoded = '"' + ''.join(f'\\x{b:02x}' for b in sample) + '"'
        if sample:
            assert len(literal) < len(encoded), 'expected fewer escapes'
        lines.append(f'assert({literal} == {encoded})')
    with tempfile.TemporaryDirectory() as temp:
        script = Path(temp) / 'art_literals.lua'
        script.write_text('\n'.join(lines) + '\n', encoding='ascii')
        subprocess.run([lua_host, str(script)], check=True)
    print(f'Backport art: {len(samples)} source literal round-trips passed')


if __name__ == '__main__':
    main(sys.argv[1])
