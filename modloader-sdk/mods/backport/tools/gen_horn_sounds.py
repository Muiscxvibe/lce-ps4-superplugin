#!/usr/bin/env python3
"""Own-synthesised goat horn sounds (the Java recordings are Mojang's): eight 2-note motifs, a brass-like saw stack with vibrato, a slow attack and a long decay,
16-bit mono WAV at 22.05 kHz. Writes mods/backport/sounds/goat_horn_<name>.wav. Deterministic: rerunning writes the same bytes.

    python3 mods/backport/tools/gen_horn_sounds.py
"""
import math, os, struct, wave

RATE = 22050
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'sounds')
# name: (first note Hz, second note Hz); Java's instruments are ponder, sing, seek, feel, admire, call, yearn, dream
MOTIFS = {'ponder': (233.1, 311.1), 'sing': (293.7, 392.0), 'seek': (349.2, 261.6), 'feel': (196.0, 233.1),
          'admire': (329.6, 440.0), 'call': (261.6, 392.0), 'yearn': (311.1, 233.1), 'dream': (220.0, 277.2)}


def tone(freq, seconds, rate=RATE):
    n = int(seconds * rate)
    out = []
    for i in range(n):
        t = i / rate
        vib = 1 + 0.004 * math.sin(2 * math.pi * 5.2 * t)
        ph = 2 * math.pi * freq * vib * t
        s = sum(math.sin(ph * h) / h for h in range(1, 7))   # a stack of harmonics: brass-like
        att = min(1.0, t / 0.09)
        dec = math.exp(-1.6 * t / seconds)
        out.append(s * att * dec)
    return out


def render(f1, f2):
    a, b = tone(f1, 1.0), tone(f2, 1.35)
    pcm = a + b
    peak = max(abs(x) for x in pcm) or 1
    # a short fade at the very end so nothing clicks
    n = len(pcm)
    fade = int(0.05 * RATE)
    for i in range(fade):
        pcm[n - 1 - i] *= i / fade
    return [int(max(-1, min(1, x / peak * 0.8)) * 32767) for x in pcm]


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (f1, f2) in MOTIFS.items():
        path = os.path.join(OUT, 'goat_horn_%s.wav' % name)
        with wave.open(path, 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(b''.join(struct.pack('<h', v) for v in render(f1, f2)))
        print(path, os.path.getsize(path))


if __name__ == '__main__':
    main()
