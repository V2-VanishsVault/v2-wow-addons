#!/usr/bin/env python3
"""Make Lightning Bug's buzz: an insect flying past, about a second long.

    python3 tools/lightning-bug-art/generate_sound.py [folder]

Encodes with macOS's afconvert, else ffmpeg (libvorbis, or its own vorbis).

Synthesized from scratch, nothing sampled: a buzzing tone whose pitch wobbles
with the wing beat and rises then falls as the insect passes, panned from
left to right, with a little breath of noise. Writes buzz.ogg into
the folder, or into addons/!LightningBug/Media.
"""
import math
import os
import random
import struct
import subprocess
import sys
import tempfile
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MEDIA = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "addons", "!LightningBug", "Media")
OUT = os.path.join(MEDIA, "buzz.ogg")

RATE = 44100
LENGTH = 1.15      # seconds
PEAK = 0.5         # of full scale


def buzz():
    random.seed(7)
    n = int(RATE * LENGTH)
    left, right = [], []
    phase = 0.0
    noise = 0.0
    for i in range(n):
        t = i / RATE
        p = t / LENGTH                       # 0..1 through the flight
        # Passing by: pitch rises as it nears, falls as it leaves.
        doppler = 1.0 + 0.10 * math.tanh((0.5 - p) * 6)
        # Wing beat wobble, slightly uneven.
        wobble = 1.0 + 0.035 * math.sin(2 * math.pi * 7.3 * t) + 0.02 * math.sin(2 * math.pi * 13.1 * t)
        freq = 215.0 * doppler * wobble
        phase += 2 * math.pi * freq / RATE
        # A buzzy wave: a few odd and even harmonics, falling off.
        s = 0.0
        for k, a in ((1, 1.0), (2, 0.55), (3, 0.42), (4, 0.25), (5, 0.2), (6, 0.12), (7, 0.09), (9, 0.05)):
            s += a * math.sin(k * phase)
        # Flutter of the wings.
        s *= 0.75 + 0.25 * math.sin(2 * math.pi * 31 * t)
        # A breath of noise, smoothed.
        noise = 0.85 * noise + 0.15 * (random.random() * 2 - 1)
        s += 0.35 * noise
        # Loudest as it passes, in and out softly.
        near = math.exp(-((p - 0.5) / 0.28) ** 2)
        env = min(1.0, t / 0.12) * min(1.0, (LENGTH - t) / 0.3) * (0.35 + 0.65 * near)
        s *= env
        pan = 0.5 + 0.4 * math.tanh((p - 0.5) * 4)    # left to right
        left.append(s * math.cos(pan * math.pi / 2))
        right.append(s * math.sin(pan * math.pi / 2))
    top = max(max(abs(x) for x in left), max(abs(x) for x in right))
    k = PEAK / top
    return [x * k for x in left], [x * k for x in right]


def main():
    left, right = buzz()
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "buzz.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(RATE)
            frames = bytearray()
            for a, b in zip(left, right):
                frames += struct.pack("<hh", int(a * 32767), int(b * 32767))
            w.writeframes(bytes(frames))
        encoders = (
            ["afconvert", "-f", "Oggf", "-d", "vorb", wav, OUT],
            ["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", OUT],
            ["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "vorbis", "-strict", "-2", "-q:a", "5", OUT],
        )
        for cmd in encoders:
            try:
                if subprocess.run(cmd, capture_output=True).returncode == 0:
                    break
            except FileNotFoundError:
                pass
        else:
            raise SystemExit("no Ogg Vorbis encoder found (afconvert or ffmpeg)")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
