#!/usr/bin/env python3
"""Generates the placeholder sounds for the quenching minigame.

Everything is synthesised from noise, sine partials and envelopes with a fixed seed, so the output
is original, reproducible and free of third-party licences (like audio/tools/). Writes 16-bit
mono 44.1 kHz WAV files and their SoundCue .tres files into ../cues/. The WAV name is the cue id
(with _1, _2... for variants).

Usage (from the repository root, needs numpy):
    python3 features/crafting/minigames/quenching/tools/generate_quench_audio.py

To replace a placeholder, drop a WAV with the same name over it, or edit the cue's streams.
"""

from __future__ import annotations

import pathlib
import wave

import numpy as np

SR = 44100
CUES = pathlib.Path(__file__).resolve().parents[1] / "cues"
RES = "res://features/crafting/minigames/quenching/cues/"
rng = np.random.default_rng(20261211)


def n_of(seconds: float) -> int:
    return int(round(seconds * SR))


def t_of(n: int) -> np.ndarray:
    return np.arange(n) / SR


def spectral(x: np.ndarray, gain_fn) -> np.ndarray:
    n = len(x)
    size = int(2 ** np.ceil(np.log2(n * 2)))
    spec = np.fft.rfft(x, size)
    f = np.fft.rfftfreq(size, 1 / SR)
    return np.fft.irfft(spec * gain_fn(np.maximum(f, 1e-3)), size)[:n]


def bandpass(x, centre, q=1.5):
    return spectral(x, lambda f: 1 / np.sqrt(1 + q * q * (f / centre - centre / f) ** 2))


def lowpass(x, cutoff, order=2):
    return spectral(x, lambda f: 1 / np.sqrt(1 + (f / cutoff) ** (2 * order)))


def highpass(x, cutoff, order=2):
    return spectral(x, lambda f: 1 / np.sqrt(1 + (cutoff / f) ** (2 * order)))


def env(n, attack, decay):
    t = t_of(n)
    e = np.exp(-t / decay)
    a = n_of(attack)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return e


def norm(x, peak=0.9):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def fade_out(x, seconds=0.02):
    k = min(len(x), n_of(seconds))
    x[-k:] *= np.linspace(1, 0, k)
    return x


def partials(n, specs):
    t = t_of(n)
    out = np.zeros(n)
    for freq, decay, amp in specs:
        out += amp * np.sin(2 * np.pi * freq * t + rng.uniform(0, 2 * np.pi)) * np.exp(-t / decay)
    return out


def bubble(n, start, f0, length=0.04, amp=1.0):
    """A small rising sine blip: one bubble."""
    out = np.zeros(n)
    k = n_of(length)
    i = n_of(start)
    if i + k >= n:
        return out
    t = t_of(k)
    freq = f0 * (1 + 2.5 * t / length)
    ph = 2 * np.pi * np.cumsum(freq) / SR
    out[i:i + k] = amp * np.sin(ph) * np.sin(np.pi * t / length) ** 2
    return out


def bubbles(n, count, start, spread, low=500, high=1400, amp=0.5):
    out = np.zeros(n)
    for _ in range(count):
        out += bubble(n, start + rng.uniform(0, spread), rng.uniform(low, high), rng.uniform(0.02, 0.06), amp * rng.uniform(0.4, 1.0))
    return out


# --- Sounds -------------------------------------------------------------------------------------

def select():
    n = n_of(0.22)
    clink = partials(n, [(2350, 0.05, 0.6), (3720, 0.03, 0.4), (5480, 0.02, 0.25)])
    knock = lowpass(rng.standard_normal(n), 600) * env(n, 0.001, 0.025) * 2.0
    return fade_out(norm(clink + knock, 0.8))


def refused():
    n = n_of(0.3)
    t = t_of(n)
    buzz = np.sign(np.sin(2 * np.pi * 110 * t)) * 0.3 + np.sin(2 * np.pi * 165 * t) * 0.3
    return fade_out(norm(lowpass(buzz, 900) * env(n, 0.005, 0.12), 0.6))


def enter_water():
    n = n_of(1.6)
    t = t_of(n)
    hiss = highpass(rng.standard_normal(n), 2500) * (np.exp(-t / 0.35) * 0.9 + 0.1 * np.exp(-t / 1.2))
    roar = bandpass(rng.standard_normal(n), 700, 0.8) * np.exp(-t / 0.25) * 0.8
    crackle = np.zeros(n)
    for _ in range(140):
        i = n_of(rng.exponential(0.35))
        if i < n - 200:
            crackle[i:i + 60] += rng.uniform(-1, 1) * np.hanning(60)
    out = hiss + roar + highpass(crackle, 1500) * 0.6 + bubbles(n, 40, 0.15, 1.3, amp=0.25)
    out[:n_of(0.004)] *= np.linspace(0, 1, n_of(0.004))
    return fade_out(norm(out, 0.92), 0.2)


def enter_oil():
    n = n_of(1.4)
    t = t_of(n)
    f = 90 + 60 * np.exp(-t / 0.08)
    whoomp = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.18) * 0.9
    sizzle = bandpass(rng.standard_normal(n), 3200, 0.7) * (0.6 * np.exp(-t / 0.5) + 0.15)
    crackle = np.zeros(n)
    for _ in range(220):
        i = n_of(rng.uniform(0.02, 1.3))
        if i < n - 120:
            crackle[i:i + 40] += rng.uniform(-1, 1) * np.hanning(40)
    out = whoomp + sizzle * 0.5 + highpass(crackle, 2000) * 0.5 * np.exp(-t / 0.7)
    return fade_out(norm(out, 0.9), 0.25)


def enter_air():
    n = n_of(0.7)
    t = t_of(n)
    sweep = np.sin(np.pi * t / t[-1]) ** 2
    out = bandpass(rng.standard_normal(n), 900, 0.6) * sweep
    return fade_out(norm(out, 0.6))


def bubble_cue():
    n = n_of(0.35)
    out = bubbles(n, int(rng.integers(3, 6)), 0.0, 0.25, 350, 1100, 0.8)
    out += lowpass(rng.standard_normal(n), 1200) * 0.05 * env(n, 0.02, 0.15)
    return fade_out(norm(out, 0.5))


def stir():
    n = n_of(0.22)
    t = t_of(n)
    swish = bandpass(rng.standard_normal(n), rng.uniform(500, 800), 1.0) * np.sin(np.pi * t / t[-1]) ** 2
    out = swish + bubbles(n, 2, 0.05, 0.12, 600, 1200, 0.3)
    return fade_out(norm(out, 0.45))


def band_chime():
    n = n_of(0.9)
    a = partials(n, [(1046.5, 0.35, 0.6), (2093, 0.2, 0.2), (3140, 0.1, 0.08)])
    b = partials(n, [(1568, 0.4, 0.6), (3136, 0.2, 0.15)])
    b = np.concatenate([np.zeros(n_of(0.09)), b[:n - n_of(0.09)]])
    return fade_out(norm(a + b, 0.55), 0.1)


def crack():
    n = n_of(0.9)
    ping = partials(n, [(4186, 0.25, 0.7), (5274, 0.18, 0.45), (6644, 0.12, 0.35), (8370, 0.06, 0.2)])
    snap = highpass(rng.standard_normal(n), 3000) * env(n, 0.0005, 0.012) * 3.0
    return fade_out(norm(ping + snap, 0.95), 0.1)


def lift():
    n = n_of(0.8)
    t = t_of(n)
    slosh = bandpass(rng.standard_normal(n), 450, 0.9) * env(n, 0.03, 0.15) * 1.2
    drips = np.zeros(n)
    for start in rng.uniform(0.2, 0.7, 5):
        drips += bubble(n, start, rng.uniform(900, 1500), 0.03, 0.5)
    return fade_out(norm(slosh + drips, 0.6), 0.1)


# --- Files --------------------------------------------------------------------------------------

def write_wav(name: str, x: np.ndarray) -> str:
    CUES.mkdir(parents=True, exist_ok=True)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(CUES / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"  cues/{name}.wav  {len(x) / SR:.2f}s")
    return f"{name}.wav"


def write_cue(cue_id: str, files: list[str], volume_db=0.0, volume_var=0.0, pitch_var=0.0, max_instances=4, min_interval=0.0):
    lines = ['[gd_resource type="Resource" script_class="SoundCue" format=3]', "",
             '[ext_resource type="Script" path="res://audio/sound_cue.gd" id="1_cue"]']
    for i, f in enumerate(files):
        lines.append(f'[ext_resource type="AudioStream" path="{RES}{f}" id="{i + 2}_s"]')
    streams = ", ".join(f'ExtResource("{i + 2}_s")' for i in range(len(files)))
    lines += ["", "[resource]", 'script = ExtResource("1_cue")',
              f"streams = Array[AudioStream]([{streams}])",
              f"volume_db = {volume_db}", f"volume_variation_db = {volume_var}", f"pitch_variation = {pitch_var}",
              "positional = false", f"max_instances = {max_instances}", f"min_interval = {min_interval}", ""]
    (CUES / f"{cue_id}.tres").write_text("\n".join(lines))


def main():
    write_cue("quench_select", [write_wav("quench_select", select())], -4.0, 1.0, 0.05)
    write_cue("quench_refused", [write_wav("quench_refused", refused())], -6.0)
    write_cue("quench_enter_water", [write_wav("quench_enter_water", enter_water())], 0.0, 0.5, 0.04, 2)
    write_cue("quench_enter_oil", [write_wav("quench_enter_oil", enter_oil())], -1.0, 0.5, 0.04, 2)
    write_cue("quench_enter_air", [write_wav("quench_enter_air", enter_air())], -6.0, 0.5, 0.05, 2)
    write_cue("quench_bubble", [write_wav(f"quench_bubble_{i + 1}", bubble_cue()) for i in range(3)], -12.0, 2.0, 0.08, 3, 0.15)
    write_cue("quench_stir", [write_wav(f"quench_stir_{i + 1}", stir()) for i in range(2)], -14.0, 2.0, 0.1, 2, 0.1)
    write_cue("quench_band", [write_wav("quench_band", band_chime())], -6.0)
    write_cue("quench_crack", [write_wav("quench_crack", crack())], -1.0)
    write_cue("quench_lift", [write_wav("quench_lift", lift())], -5.0, 1.0, 0.05)


if __name__ == "__main__":
    main()
