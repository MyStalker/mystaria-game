#!/usr/bin/env python3
"""Generates the placeholder sounds for the powder pressing minigame.

Every sound is synthesised from scratch (sine partials, noise, envelopes) with a fixed seed, so
the output is original, reproducible and free of third-party licences, like the forging and
smelting generators. Run from the repository root:

    python3 features/crafting/minigames/pressing/tools/generate_pressing_audio.py

Writes 16-bit mono 44.1 kHz WAV files and one SoundCue .tres per cue into ../cues/ (the file name
of the .tres is the cue id). To replace a placeholder, drop a WAV with the same name over it.
Needs Python 3.9+ and numpy.
"""

from __future__ import annotations

import pathlib
import wave

import numpy as np

SR = 44100
OUT = pathlib.Path(__file__).resolve().parents[1] / "cues"
RES_DIR = "res://features/crafting/minigames/pressing/cues/"
rng = np.random.default_rng(20261213)


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(round(seconds * SR))) / SR


def env(t: np.ndarray, attack: float, decay: float) -> np.ndarray:
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay)


def noise(n: int) -> np.ndarray:
    return rng.standard_normal(n)


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    size = int(2 ** np.ceil(np.log2(len(x) * 2)))
    spec = np.fft.rfft(x, size)
    f = np.fft.rfftfreq(size, 1 / SR)
    return np.fft.irfft(spec / np.sqrt(1 + (f / cutoff) ** 4), size)[: len(x)]


def highpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    return x - lowpass(x, cutoff)


def bell(t, base, partials, decay, inharm=1.0):
    out = np.zeros_like(t)
    for ratio, amp, dec in partials:
        f = base * ratio ** inharm
        out += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / (decay * dec))
    return out


ANVIL = [(1.0, 1.0, 1.0), (2.76, 0.55, 0.7), (5.40, 0.35, 0.45), (8.93, 0.2, 0.3), (13.3, 0.1, 0.2)]


def pick(v: int) -> np.ndarray:
    t = t_axis(0.25)
    return 0.6 * lowpass(noise(len(t)), 1800) * env(t, 0.005, 0.04) + 0.3 * bell(t, 900 + 60 * v, [(1, 1, 1), (2.4, 0.4, 0.5)], 0.03)


def drop(v: int) -> np.ndarray:
    t = t_axis(0.35)
    thump = np.sin(2 * np.pi * (95 + 8 * v) * t) * np.exp(-t / 0.05)
    clatter = highpass(noise(len(t)), 1800) * env(t, 0.003, 0.05)
    return 0.8 * thump + 0.4 * clatter


def chip(v: int) -> np.ndarray:
    t = t_axis(0.4)
    hit = highpass(noise(len(t)), 2500) * np.exp(-t / 0.01)
    ring = bell(t, 1500 * (1 + 0.06 * v), ANVIL[:3], 0.05)
    thud = np.sin(2 * np.pi * 120 * t) * np.exp(-t / 0.04)
    return 0.6 * hit + 0.35 * ring + 0.5 * thud


def crack(v: int) -> np.ndarray:
    t = t_axis(0.6)
    snap = highpass(noise(len(t)), 1500) * np.exp(-t / 0.02)
    grit = lowpass(highpass(noise(len(t)), 600), 4000) * env(t, 0.01, 0.15) * (rng.random(len(t)) > 0.7)
    thud = np.sin(2 * np.pi * (90 + 10 * v) * t) * np.exp(-t / 0.07)
    return 0.7 * snap + 0.5 * grit + 0.6 * thud


def thud(v: int) -> np.ndarray:
    t = t_axis(0.3)
    return 0.8 * np.sin(2 * np.pi * (65 + 5 * v) * t) * np.exp(-t / 0.05) + 0.4 * lowpass(noise(len(t)), 500) * np.exp(-t / 0.03)


def brush(v: int) -> np.ndarray:
    t = t_axis(0.35)
    return 0.6 * lowpass(highpass(noise(len(t)), 1500 + 200 * v), 7000) * env(t, 0.06, 0.12)


def screw(_v: int) -> np.ndarray:
    t = t_axis(0.6)
    clicks = (np.sin(2 * np.pi * 14 * t) > 0.92) * highpass(noise(len(t)), 2000)
    groan = np.sin(2 * np.pi * np.cumsum(140 + 40 * t) / SR) * env(t, 0.1, 0.4)
    return 0.5 * clicks + 0.3 * groan


def thunk(_v: int) -> np.ndarray:
    t = t_axis(0.7)
    body = np.sin(2 * np.pi * 70 * t) * np.exp(-t / 0.12)
    crunch = lowpass(noise(len(t)), 1200) * env(t, 0.005, 0.08)
    return 0.9 * body + 0.5 * crunch + 0.2 * bell(t, 300, ANVIL[:2], 0.15)


def refused(_v: int) -> np.ndarray:
    t = t_axis(0.25)
    return 0.4 * np.sin(2 * np.pi * 220 * t) * env(t, 0.01, 0.08)


def done(_v: int) -> np.ndarray:
    t = t_axis(1.0)
    return 0.6 * bell(t, 523, [(1, 1, 1), (2, 0.5, 0.8), (3, 0.3, 0.6)], 0.45) + 0.4 * bell(t, 659, [(1, 1, 1)], 0.45)


# cue id: (generator, variants, volume_db, pitch_variation, min_interval)
CUES = {
    "press_pick": (pick, 2, -9.0, 0.05, 0.0),
    "press_drop": (drop, 2, -6.0, 0.06, 0.0),
    "press_chip": (chip, 3, -5.0, 0.06, 0.0),
    "press_crack": (crack, 3, -4.0, 0.05, 0.0),
    "press_thud": (thud, 2, -8.0, 0.06, 0.0),
    "press_brush": (brush, 2, -10.0, 0.08, 0.08),
    "press_screw": (screw, 1, -8.0, 0.03, 0.0),
    "press_thunk": (thunk, 1, -4.0, 0.03, 0.0),
    "press_refused": (refused, 1, -12.0, 0.0, 0.3),
    "press_done": (done, 1, -5.0, 0.0, 0.0),
}


def write_wav(path: pathlib.Path, x: np.ndarray) -> None:
    fade = min(len(x), int(0.01 * SR))
    x = x.copy()
    x[-fade:] *= np.linspace(1, 0, fade)
    peak = np.max(np.abs(x)) or 1.0
    data = (x / peak * 0.89 * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def write_cue(cue_id: str, files: list[str], volume_db: float, pitch: float, min_interval: float) -> None:
    lines = ['[gd_resource type="Resource" script_class="SoundCue" format=3]', "",
             '[ext_resource type="Script" path="res://audio/sound_cue.gd" id="1_cue"]']
    for i, f in enumerate(files):
        lines.append(f'[ext_resource type="AudioStream" path="{RES_DIR}{f}" id="{i + 2}_s"]')
    streams = ", ".join(f'ExtResource("{i + 2}_s")' for i in range(len(files)))
    lines += ["", "[resource]", 'script = ExtResource("1_cue")', f"streams = Array[AudioStream]([{streams}])",
              f"volume_db = {volume_db}", "volume_variation_db = 1.0", f"pitch_variation = {pitch}",
              "positional = false", f"min_interval = {min_interval}", ""]
    (OUT / f"{cue_id}.tres").write_text("\n".join(lines))


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for cue_id, (gen, variants, vol, pitch, gap) in CUES.items():
        files = []
        for v in range(variants):
            name = f"{cue_id}_{v + 1}.wav"
            write_wav(OUT / name, gen(v))
            files.append(name)
        write_cue(cue_id, files, vol, pitch, gap)
    print(f"Wrote {len(CUES)} cues to {OUT}")


if __name__ == "__main__":
    main()
