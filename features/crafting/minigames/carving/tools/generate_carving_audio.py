#!/usr/bin/env python3
"""Generates the placeholder sounds for the fireless carving minigame.

Every sound is synthesised from scratch (noise, resonances, envelopes) with a fixed seed, so the
output is original, reproducible and free of third-party licences, like the forging generator.
Run from the repository root:

    python3 features/crafting/minigames/carving/tools/generate_carving_audio.py

Writes 16-bit mono 44.1 kHz WAV files and one SoundCue .tres per cue into ../cues/ (the file name
of the .tres is the cue id). To replace a placeholder, drop a WAV with the same name over it.
Needs Python 3.9+ and numpy.

Cues: carve_saw (one rasping saw stroke), carve_chisel (mallet on chisel into wood),
carve_file (a dry, fine rasp), carve_chunk (a cut-free lump dropping on the bench),
carve_select (picking up a tool). A breaking tool plays the shared craft_tool_break.
"""

from __future__ import annotations

import pathlib
import wave

import numpy as np

SR = 44100
OUT = pathlib.Path(__file__).resolve().parents[1] / "cues"
RES_DIR = "res://features/crafting/minigames/carving/cues/"
rng = np.random.default_rng(20261213)


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(round(seconds * SR))) / SR


def env(t: np.ndarray, attack: float, decay: float) -> np.ndarray:
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay)


def noise(n: int) -> np.ndarray:
    return rng.standard_normal(n)


def band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    size = int(2 ** np.ceil(np.log2(len(x) * 2)))
    spec = np.fft.rfft(x, size)
    f = np.fft.rfftfreq(size, 1 / SR)
    gain = 1 / np.sqrt(1 + (f / hi) ** 4) * (1 - 1 / np.sqrt(1 + (f / max(lo, 1)) ** 4))
    return np.fft.irfft(spec * gain, size)[: len(x)]


def resonance(t: np.ndarray, freqs, decay: float) -> np.ndarray:
    out = np.zeros_like(t)
    for f, a in freqs:
        out += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / decay)
    return out


def saw_stroke(v: int) -> np.ndarray:
    # A push of the blade: a train of tooth bites riding a swelling and fading envelope.
    dur = 0.32 + 0.04 * v
    t = t_axis(dur)
    teeth = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * (70 + 12 * v) * t))
    body = band(noise(len(t)), 900, 4200) * (0.4 + 0.6 * teeth)
    shape = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
    return body * shape


def chisel(v: int) -> np.ndarray:
    t = t_axis(0.35)
    knock = resonance(t, [(420 + 30 * v, 1.0), (980 + 50 * v, 0.5), (2150, 0.25)], 0.045)
    crack = band(noise(len(t)), 1500, 6000) * env(t, 0.001, 0.02)
    thud = np.sin(2 * np.pi * 140 * t) * env(t, 0.002, 0.06)
    return knock * env(t, 0.001, 0.08) + 0.8 * crack + 0.6 * thud


def file_rasp(v: int) -> np.ndarray:
    dur = 0.28 + 0.03 * v
    t = t_axis(dur)
    grit = band(noise(len(t)), 2500 + 300 * v, 9000)
    flutter = 0.6 + 0.4 * np.sin(2 * np.pi * (38 + 5 * v) * t)
    shape = np.sin(np.pi * np.clip(t / dur, 0, 1))
    return grit * flutter * shape


def chunk(v: int) -> np.ndarray:
    t = t_axis(0.5)
    hit = resonance(t, [(180 + 25 * v, 1.0), (390 + 20 * v, 0.6), (760, 0.3)], 0.07)
    rattle_t = t - 0.12
    rattle = resonance(np.maximum(rattle_t, 0), [(260 + 30 * v, 0.5), (610, 0.3)], 0.04) * (rattle_t > 0)
    scrape = band(noise(len(t)), 300, 2000) * env(t, 0.002, 0.05)
    return hit * env(t, 0.002, 0.12) + 0.6 * rattle + 0.5 * scrape


def select(v: int) -> np.ndarray:
    t = t_axis(0.18)
    clink = resonance(t, [(1900 + 200 * v, 0.6), (3100, 0.3)], 0.03)
    wood = resonance(t, [(520, 0.6)], 0.025)
    return (clink + wood) * env(t, 0.001, 0.05)


CUES = {
    # cue_id: (generator, variants, volume_db, pitch_variation, min_interval)
    "carve_saw": (saw_stroke, 3, -8.0, 0.05, 0.12),
    "carve_chisel": (chisel, 3, -4.0, 0.05, 0.0),
    "carve_file": (file_rasp, 3, -12.0, 0.06, 0.1),
    "carve_chunk": (chunk, 2, -5.0, 0.08, 0.05),
    "carve_select": (select, 1, -14.0, 0.0, 0.0),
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
