"""Makes the sound effects in android/app/src/main/res/raw. Needs only Python."""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).parent.parent / "android/app/src/main/res/raw"


def noise(seconds, decay, cutoff, volume, seed):
    """A soft burst of filtered noise, like a card touching felt."""
    rng = random.Random(seed)
    level, out = 0.0, []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        level += cutoff * (rng.uniform(-1, 1) - level)
        attack = min(1, t / 0.003)
        out.append(level * attack * math.exp(-t * decay) * volume)
    return out


def tone(pitch, seconds, decay, volume):
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        wave_ = math.sin(2 * math.pi * pitch * t)
        wave_ += 0.3 * math.sin(4 * math.pi * pitch * t)
        attack = min(1, t / 0.005)
        out.append(wave_ * attack * math.exp(-t * decay) * volume)
    return out


def mix(*parts):
    """Adds up (start time, samples) pairs."""
    length = max(int(start * RATE) + len(samples) for start, samples in parts)
    out = [0.0] * length
    for start, samples in parts:
        offset = int(start * RATE)
        for i, sample in enumerate(samples):
            out[offset + i] += sample
    return out


def save(name, samples):
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        clipped = (max(-1, min(1, s)) for s in samples)
        file.writeframes(b"".join(struct.pack("<h", int(s * 32000)) for s in clipped))


OUT.mkdir(parents=True, exist_ok=True)
save("place", noise(0.09, 60, 0.35, 0.9, 1))
save("draw", noise(0.14, 28, 0.6, 0.45, 2))
save("home", mix((0, noise(0.06, 70, 0.35, 0.5, 3)), (0, tone(784, 0.3, 14, 0.22))))
save("deal", mix(*((i * 0.055, noise(0.07, 60, 0.5, 0.5, 10 + i)) for i in range(7))))
notes = [523, 659, 784, 1047, 784, 1047]
save("win", mix(*((i * 0.13, tone(n, 0.7, 5, 0.22)) for i, n in enumerate(notes))))
