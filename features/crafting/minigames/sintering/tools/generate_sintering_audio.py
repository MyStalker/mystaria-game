#!/usr/bin/env python3
"""Generates the placeholder sounds for the sintering minigame.

Every sound is synthesised from scratch (sine partials, noise, envelopes) with a fixed seed, so
the output is original, reproducible and free of third-party licences, like the forging and
smelting generators. Run from the repository root:

    python3 features/crafting/minigames/sintering/tools/generate_sintering_audio.py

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
RES_DIR = "res://features/crafting/minigames/sintering/cues/"
rng = np.random.default_rng(20261214)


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


def done(_v: int) -> np.ndarray:
    t = t_axis(1.1)
    clank = bell(t, 620, [(1, 1, 1), (2.1, 0.6, 0.5)], 0.1)
    chime = bell(t, 784, [(1, 1, 1), (2, 0.4, 0.7)], 0.5)
    return 0.5 * clank + 0.5 * chime


def slump(_v: int) -> np.ndarray:
    t = t_axis(1.0)
    f = 260 - 120 * t
    sag = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(t, 0.05, 0.4)
    hiss = highpass(noise(len(t)), 1800) * env(t, 0.05, 0.4)
    return 0.5 * sag + 0.4 * hiss


# cue id: (generator, variants, volume_db, pitch_variation, min_interval)
CUES = {
    "sinter_done": (done, 1, -5.0, 0.0, 0.0),
    "sinter_slump": (slump, 1, -4.0, 0.0, 0.0),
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
