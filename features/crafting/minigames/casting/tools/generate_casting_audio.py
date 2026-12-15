#!/usr/bin/env python3
"""Generates the casting minigame's placeholder sounds.

Every sound is synthesised from scratch (sine partials, noise, envelopes) with a fixed seed, so it
is original, reproducible and free of third-party licences, like audio/tools/. Writes 16-bit mono
44.1 kHz WAV files into ../cues/ next to the SoundCue .tres files that use them.

Usage (from the repository root, needs numpy):
    python3 features/crafting/minigames/casting/tools/generate_casting_audio.py

To replace a placeholder with a real recording, overwrite the WAV with a file of the same name
(do not run this script afterwards, it would overwrite it again).
"""

from __future__ import annotations

import pathlib
import wave

import numpy as np

SR = 44100
OUT = pathlib.Path(__file__).resolve().parents[1] / "cues"
rng = np.random.default_rng(20261211)


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(round(seconds * SR))) / SR


def band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    n = len(x)
    size = int(2 ** np.ceil(np.log2(n * 2)))
    spec = np.fft.rfft(x, size)
    f = np.fft.rfftfreq(size, 1 / SR)
    gain = 1 / np.sqrt(1 + (f / hi) ** 4) * (1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4))
    return np.fft.irfft(spec * gain, size)[:n]


def fade(x: np.ndarray, attack: float = 0.004, release: float = 0.02) -> np.ndarray:
    a = min(len(x), int(attack * SR))
    r = min(len(x), int(release * SR))
    x = x.copy()
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if r:
        x[-r:] *= np.linspace(1, 0, r)
    return x


def norm(x: np.ndarray, peak: float = 0.8) -> np.ndarray:
    m = np.max(np.abs(x))
    return x if m == 0 else x / m * peak


def write(name: str, x: np.ndarray, peak: float = 0.8) -> None:
    data = (norm(fade(x), peak) * 32767).astype(np.int16)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def glug(base: float, seconds: float, thick: float) -> np.ndarray:
    """A bubble: a sine whose pitch rises as it pops, over a low liquid rumble."""
    t = t_axis(seconds)
    f = base * (1 + 0.9 * (t / seconds) ** 1.6) * rng.uniform(0.95, 1.05)
    phase = 2 * np.pi * np.cumsum(f) / SR
    env = np.exp(-t / (seconds * 0.35)) * (1 - np.exp(-t / 0.006))
    body = np.sin(phase) * env + 0.35 * np.sin(2 * phase + 0.4) * env
    rumble = band(rng.standard_normal(len(t)), 60, 400 + 600 * (1 - thick)) * np.exp(-t / (seconds * 0.6))
    return body + thick * 0.6 * norm(rumble, 1.0)


def bell(freq: float, seconds: float) -> np.ndarray:
    t = t_axis(seconds)
    partials = [(1.0, 1.0, 1.0), (2.76, 0.5, 0.6), (5.4, 0.25, 0.35), (8.9, 0.12, 0.2)]
    out = np.zeros_like(t)
    for ratio, amp, life in partials:
        out += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t / (seconds * life * 0.5))
    return out


def hiss(seconds: float, lo: float, hi: float, decay: float) -> np.ndarray:
    t = t_axis(seconds)
    env = (1 - np.exp(-t / 0.01)) * np.exp(-t / decay)
    return band(rng.standard_normal(len(t)), lo, hi) * env


def crackle(seconds: float, pops: int, lo: float) -> np.ndarray:
    t = t_axis(seconds)
    out = np.zeros_like(t)
    for _ in range(pops):
        start = int(rng.uniform(0, 0.8) * len(t))
        n = int(rng.uniform(0.003, 0.012) * SR)
        seg = rng.standard_normal(n) * np.exp(-np.arange(n) / (n / 4))
        out[start:start + n] += seg[: len(out) - start] * rng.uniform(0.4, 1.0)
    return band(out, lo, 9000)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    # Pour glugs: thin stream high and light, ideal round, heavy deep and thick.
    for i in range(3):
        write(f"cast_pour_thin_{i + 1}", glug(300, 0.14, 0.2), 0.55)
        write(f"cast_pour_{i + 1}", glug(190, 0.18, 0.5), 0.7)
        write(f"cast_pour_heavy_{i + 1}", glug(120, 0.22, 0.9), 0.8)
    for i in range(2):
        write(f"cast_splash_{i + 1}", hiss(0.32, 2500, 9000, 0.09) + 0.6 * crackle(0.32, 12, 1500), 0.6)
        write(f"cast_sizzle_{i + 1}", hiss(0.4, 1500, 7000, 0.15) * 0.5 + crackle(0.4, 22, 800), 0.55)
    write("cast_tink_1", bell(1568, 0.9), 0.6)
    t = t_axis(0.09)
    clink = (np.sin(2 * np.pi * 3100 * t) + 0.6 * np.sin(2 * np.pi * 4700 * t)) * np.exp(-t / 0.018)
    write("cast_grip_1", clink + 0.3 * hiss(0.09, 3000, 9000, 0.01), 0.45)
    t = t_axis(1.1)
    thump = np.sin(2 * np.pi * 70 * t) * np.exp(-t / 0.08)
    write("cast_done_1", hiss(1.1, 1200, 8000, 0.35) + 0.8 * thump + 0.25 * bell(784, 1.1), 0.65)
    t = t_axis(0.9)
    drop = np.sin(2 * np.pi * np.cumsum(220 * np.exp(-t / 0.3)) / SR) * np.exp(-t / 0.25)
    write("cast_freeze_1", crackle(0.9, 40, 600) + 0.7 * drop, 0.7)


if __name__ == "__main__":
    main()
