#!/usr/bin/env python3
"""Mob sounds from your own Java Edition game files, converted for audio195 (PRIVATE builds only).

  python3 -I tools/import_java_sounds.py [<assets dir>]       (default: ~/.local/share/ModrinthApp/meta/assets)

Reads the asset index (the newest indexes/*.json) and `minecraft/sounds.json` of your Java Edition install, and for each mob and role in
tools/mob_sounds.json (ambient, hurt, death) picks up to 3 of the event's sound files, spread across its list, and converts them with
ffmpeg to 16-bit mono 22.05 kHz WAV files in private/sounds/<mob>_<role>_<n>.wav (at most 2.5 seconds each). mod.json lists the same names
as optional `sounds`: the packer takes the ones that exist. Entities name them "backport:<mob>_<role>#<vanilla fallback, e.g. entity.pig.hurt>"; entities195
plays one of backport:<mob>_<role>_1..3 at random and the vanilla sound while none is registered.
private/ is git-ignored. Mojang's audio must never be committed or published: release tooling refuses a package that contains it.
"""
import json
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
OUT = HERE / 'private' / 'sounds'
MAP = json.loads((HERE / 'tools' / 'mob_sounds.json').read_text())
VARIANTS = 3
DISCS = ('pigstep', 'otherside', '5', 'relic', 'creator', 'creator_music_box', 'precipice', 'tears', 'lava_chicken', 'bounce')   # the discs Java 1.16..26.2 added (lib/record_discs.lua)


def spread(names, n):
    uniq = list(dict.fromkeys(names))
    if len(uniq) <= n:
        return uniq
    return [uniq[round(i * (len(uniq) - 1) / (n - 1))] for i in range(n)]


def main():
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.home() / '.local/share/ModrinthApp/meta/assets'
    indexes = sorted((root / 'indexes').glob('*.json'), key=lambda p: p.stat().st_size)
    if not indexes:
        sys.exit(f'no asset index under {root}/indexes')
    objects = json.loads(indexes[-1].read_text())['objects']

    def obj(name):
        h = objects[name]['hash']
        path = root / 'objects' / h[:2] / h
        if not path.exists():   # the launcher only caches what it played: fetch the file from Mojang's own asset server (the same game file, checked by its hash)
            import hashlib, urllib.request
            try:
                data = urllib.request.urlopen(f'https://resources.download.minecraft.net/{h[:2]}/{h}', timeout=30).read()
                if hashlib.sha1(data).hexdigest() == h:
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(data)
            except Exception as e:   # offline: the caller reports the missing file
                print(f'cannot download {name}: {e}', file=sys.stderr)
        return path

    sounds = json.loads(obj('minecraft/sounds.json').read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    written = 0
    def files_of(event, depth=0):   # an event's sound files; an entry that names another event (note block imitations) is followed
        ev = sounds.get(event)
        if not ev or depth > 3:
            return []
        out = []
        for x in ev['sounds']:
            n = x if isinstance(x, str) else x['name']
            if n in sounds:
                out += files_of(n, depth + 1)
            else:
                out.append(n)
        return out
    for key, event in MAP.get('_single', {}).items():   # one file per mod sound: the event's first file, or the one at "event@index" (warden, breeze, mace, goat horns, spears ...)
        event, _, pitch = event.partition('~')   # "event~0.75": Java plays this entry at pitch 0.75 (the bulb's turn_off); the file is resampled the same way
        event, _, pick = event.partition('@')
        names = files_of(event)
        names = names[int(pick):] if pick else names
        src = obj(f'minecraft/sounds/{names[0]}.ogg') if names and f'minecraft/sounds/{names[0]}.ogg' in objects else None
        if not src or not src.exists():
            print(f'skip {key}: {event} not downloaded', file=sys.stderr)
            continue
        af = []
        if pitch:   # pitch p = playing p times as fast: relabel the sample rate, then resample back to 22.05 kHz
            rate = int(subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'a:0', '-show_entries', 'stream=sample_rate', '-of', 'csv=p=0', str(src)],
                                      check=True, capture_output=True, text=True).stdout.strip())
            af = ['-af', f'asetrate={round(rate * float(pitch))},aresample=22050']
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(src), *af, '-t', '2.5', '-ac', '1', '-ar', '22050', '-c:a', 'pcm_s16le', str(OUT / f'{key}.wav')], check=True)
        written += 1
    for mob, roles in MAP.items():
        if mob == '_single':
            continue
        for role, event in roles.items():
            names = files_of(event)
            if not names:
                print(f'skip {mob} {role}: {event} is not in sounds.json', file=sys.stderr)
                continue
            for n, name in enumerate(spread(names, VARIANTS), 1):
                src = obj(f'minecraft/sounds/{name}.ogg') if f'minecraft/sounds/{name}.ogg' in objects else None
                if not src or not src.exists():
                    print(f'skip {mob} {role} {name}: not downloaded', file=sys.stderr)
                    continue
                dst = OUT / f'{mob}_{role}_{n}.wav'
                subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(src), '-t', '2.5', '-ac', '1', '-ar', '22050',
                                '-c:a', 'pcm_s16le', str(dst)], check=True)
                written += 1
    # music discs (API 1.44): Java's own Ogg files, copied as they are (audio195 decodes them while they play); minecraft/sounds/records/<name>.ogg -> record_<name>.ogg
    for name in DISCS:
        key = f'minecraft/sounds/records/{name}.ogg'
        src = obj(key) if key in objects else None
        if not src or not src.exists():
            print(f'skip disc {name}: not downloaded', file=sys.stderr)
            continue
        (OUT / f'record_{name}.ogg').write_bytes(src.read_bytes())
        written += 1
    print(f'{written} sounds -> {OUT}')


if __name__ == '__main__':
    main()
