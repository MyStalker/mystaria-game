#!/usr/bin/env python3
"""Generates the placeholder sounds for the forging minigame.

Every sound is synthesised from scratch (sine partials, noise, envelopes) with a fixed seed, so
the output is original, reproducible and free of third-party licences, like audio/tools/.
Run from the repository root:

    python3 features/crafting/minigames/forging/tools/generate_forging_audio.py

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
RES_DIR = "res://features/crafting/minigames/forging/cues/"
rng = np.random.default_rng(20261211)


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


def anvil_bright(variant: int) -> np.ndarray:
    t = t_axis(1.3)
    base = 880 * (1 + 0.03 * variant)
    ring = bell(t, base, ANVIL, 0.45)
    hit = highpass(noise(len(t)), 2500) * np.exp(-t / 0.008)
    thump = np.sin(2 * np.pi * 110 * t) * np.exp(-t / 0.05)
    return 0.55 * ring + 0.5 * hit + 0.5 * thump


def anvil_dull(variant: int) -> np.ndarray:
    t = t_axis(0.5)
    base = 420 * (1 + 0.04 * variant)
    ring = bell(t, base, ANVIL[:3], 0.08)
    hit = lowpass(noise(len(t)), 1500) * np.exp(-t / 0.02)
    thump = np.sin(2 * np.pi * 85 * t) * np.exp(-t / 0.07)
    return 0.35 * ring + 0.6 * hit + 0.7 * thump


def thud(variant: int) -> np.ndarray:
    t = t_axis(0.3)
    return 0.9 * np.sin(2 * np.pi * (70 + 6 * variant) * t) * np.exp(-t / 0.06) + 0.4 * lowpass(noise(len(t)), 600) * np.exp(-t / 0.03)


def chisel(variant: int) -> np.ndarray:
    t = t_axis(0.35)
    click = highpass(noise(len(t)), 3000) * np.exp(-t / 0.012)
    tick = bell(t, 1900 * (1 + 0.05 * variant), [(1, 1, 1), (2.3, 0.5, 0.6)], 0.05)
    scrape = lowpass(highpass(noise(len(t)), 1200), 5000) * env(t, 0.01, 0.06) * 0.4
    return 0.7 * click + 0.5 * tick + scrape


def miss(_variant: int) -> np.ndarray:
    t = t_axis(0.35)
    sweep = np.sin(2 * np.pi * np.cumsum(600 - 1200 * t) / SR)
    return 0.3 * lowpass(noise(len(t)), 900) * env(t, 0.08, 0.08) + 0.05 * sweep * env(t, 0.05, 0.1)


def roar(_variant: int) -> np.ndarray:
    t = t_axis(1.4)
    body = lowpass(noise(len(t)), 400) * env(t, 0.15, 0.6)
    crackle = highpass(noise(len(t)), 3000) * (rng.random(len(t)) > 0.997) * 3.0
    return 0.9 * body + 0.3 * crackle * env(t, 0.1, 0.8)


def take_out(_variant: int) -> np.ndarray:
    t = t_axis(0.4)
    clank = bell(t, 650, [(1, 1, 1), (2.1, 0.6, 0.5)], 0.08)
    return 0.5 * clank + 0.3 * lowpass(noise(len(t)), 2000) * np.exp(-t / 0.03)


def chime(_variant: int) -> np.ndarray:
    t = t_axis(1.0)
    out = np.zeros_like(t)
    for i, f in enumerate([784, 988, 1175, 1568]):
        start = int(i * 0.09 * SR)
        tt = t[: len(t) - start]
        out[start:] += np.sin(2 * np.pi * f * tt) * np.exp(-tt / 0.35) * 0.4
    return out


def done(_variant: int) -> np.ndarray:
    t = t_axis(1.2)
    return 0.6 * bell(t, 523, [(1, 1, 1), (2, 0.5, 0.8), (3, 0.3, 0.6)], 0.5) + 0.4 * bell(t, 784, [(1, 1, 1)], 0.5)


def fail(_variant: int) -> np.ndarray:
    t = t_axis(0.9)
    f = 330 - 140 * t
    return 0.5 * np.sin(2 * np.pi * np.cumsum(f) / SR) * env(t, 0.02, 0.4) + 0.3 * lowpass(noise(len(t)), 500) * env(t, 0.01, 0.2)


def burn(_variant: int) -> np.ndarray:
    t = t_axis(1.3)
    hiss = highpass(noise(len(t)), 1500) * env(t, 0.05, 0.5)
    pop = (rng.random(len(t)) > 0.995) * noise(len(t)) * 2.0
    return 0.5 * hiss + 0.4 * pop * env(t, 0.02, 0.6) + 0.5 * roar(0)[: len(t)]


def tool_pick(_variant: int) -> np.ndarray:
    t = t_axis(0.2)
    return 0.5 * bell(t, 1300, [(1, 1, 1), (2.7, 0.4, 0.5)], 0.04)


def scorch(_variant: int) -> np.ndarray:
    t = t_axis(0.4)
    return 0.5 * highpass(noise(len(t)), 2500) * env(t, 0.01, 0.12)


def tired(_variant: int) -> np.ndarray:
    t = t_axis(0.5)
    return 0.4 * lowpass(noise(len(t)), 700) * env(t, 0.12, 0.15)


def start(_variant: int) -> np.ndarray:
    t = t_axis(0.6)
    return 0.6 * bell(t, 700, ANVIL[:3], 0.12) + 0.4 * np.sin(2 * np.pi * 95 * t) * np.exp(-t / 0.08)


# cue id: (generator, variants, volume_db, pitch_variation, min_interval)
CUES = {
    "forge_ring_bright": (anvil_bright, 3, -3.0, 0.04, 0.0),
    "forge_ring_dull": (anvil_dull, 3, -4.0, 0.05, 0.0),
    "forge_thud": (thud, 2, -6.0, 0.06, 0.0),
    "forge_chisel": (chisel, 3, -5.0, 0.06, 0.0),
    "forge_miss": (miss, 1, -10.0, 0.08, 0.0),
    "forge_reheat": (roar, 1, -6.0, 0.03, 0.0),
    "forge_take_out": (take_out, 1, -8.0, 0.05, 0.0),
    "forge_match_chime": (chime, 1, -6.0, 0.0, 0.0),
    "forge_done": (done, 1, -5.0, 0.0, 0.0),
    "forge_fail": (fail, 1, -5.0, 0.0, 0.0),
    "forge_burn": (burn, 1, -4.0, 0.0, 0.0),
    "forge_tool_burn": (burn, 1, -6.0, 0.1, 0.0),
    "forge_tool_pick": (tool_pick, 1, -12.0, 0.05, 0.05),
    "forge_scorch": (scorch, 1, -10.0, 0.08, 0.1),
    "forge_tired": (tired, 1, -10.0, 0.05, 0.3),
    "forge_start": (start, 1, -8.0, 0.0, 0.0),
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
