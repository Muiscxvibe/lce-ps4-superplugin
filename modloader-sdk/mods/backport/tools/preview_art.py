#!/usr/bin/env python3
"""Contact sheet of Backport's pixel art: python3 -I tools/preview_art.py <lua54> <out.png> (needs Pillow)."""
import os, subprocess, sys
from PIL import Image, ImageDraw
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = subprocess.run([sys.argv[1], os.path.join(here, 'tools', 'dump_art.lua'), os.path.join(here, 'scripts')],
                     check=True, capture_output=True, text=True).stdout.split('\n')
items = [l.split(' ') for l in out if l]
S, cols = 8, 8
rows = (len(items) + cols - 1) // cols
sheet = Image.new('RGBA', (cols * (16 * S + 8), rows * (16 * S + 22)), (60, 60, 70, 255))
d = ImageDraw.Draw(sheet)
for i, (name, hexs) in enumerate(items):
    im = Image.frombytes('RGBA', (16, 16), bytes.fromhex(hexs)).resize((16 * S, 16 * S), Image.NEAREST)
    x, y = (i % cols) * (16 * S + 8), (i // cols) * (16 * S + 22)
    sheet.alpha_composite(im, (x + 4, y + 18))
    d.text((x + 4, y + 4), name.split('/')[1][:20], fill=(255, 255, 255, 255))
sheet.save(sys.argv[2])
print(len(items), 'textures ->', sys.argv[2])
