#!/usr/bin/env python3
"""Generate the mod's sounds. Standard library only; deterministic (fixed random seed).

Outputs (mono, 16-bit, 44.1 kHz, the most common format among vanilla WAVs):
  Contents/mods/TotalBlindness/42/media/sound/TotalBlindness_Click.wav
      Echolocation tongue click, doubled ("tsk-tsk"): a sharp noise burst plus a short resonance
      around 2.5 kHz, like the palatal clicks real echolocators use.

Usage: python3 tools/gen_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOUND_DIR = ROOT / "Contents" / "mods" / "TotalBlindness" / "42" / "media" / "sound"
RATE = 44100


def tongue_click(rng, freq, amplitude, length_s=0.05, ring_decay_s=0.010, burst_decay_s=0.0015):
    samples = []
    for i in range(int(RATE * length_s)):
        t = i / RATE
        ring = math.sin(2 * math.pi * freq * t) * math.exp(-t / ring_decay_s)
        burst = (rng.random() * 2 - 1) * math.exp(-t / burst_decay_s)
        samples.append(amplitude * (0.65 * ring + 0.35 * burst))
    return samples


def write_wav(path, samples, peak=0.7):
    scale = peak / max(abs(v) for v in samples)
    frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v * scale)) * 32767)) for v in samples)
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(frames)
    print(f"wrote {path.relative_to(ROOT)} ({len(samples) / RATE * 1000:.0f} ms)")


def main():
    rng = random.Random(42)
    samples = [0.0] * int(RATE * 0.25)
    for start_s, amplitude, freq in ((0.005, 1.0, 2600), (0.115, 0.75, 2400)):
        start = int(start_s * RATE)
        for i, value in enumerate(tongue_click(rng, freq, amplitude)):
            samples[start + i] += value
    write_wav(SOUND_DIR / "TotalBlindness_Click.wav", samples)


if __name__ == "__main__":
    main()
