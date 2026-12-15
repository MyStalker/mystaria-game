#!/usr/bin/env python3
"""Generates the placeholder sounds for the smelting minigame.

Synthesised from scratch (noise, sines, envelopes, FFT filters) with a fixed seed, so the output is
original, reproducible and free of third-party licences, like audio/tools/generate_placeholder_audio.py
(whose DSP helpers are copied below unchanged).

Usage (from the repository root):
    python3 features/crafting/minigames/smelting/tools/generate_smelting_audio.py

Requires Python 3.9+ and numpy. Writes 16-bit mono 44.1 kHz WAV files into
features/crafting/minigames/smelting/cues/. To replace a placeholder, drop a WAV with the same
name over it, or point the cue (.tres next to it) at another file.
"""

from __future__ import annotations

import pathlib
import wave

import numpy as np

SR = 44100
ROOT = pathlib.Path(__file__).resolve().parents[1]
CUE_DIR = ROOT / "cues"
rng = np.random.default_rng(20261211)


# --- DSP helpers --------------------------------------------------------------------------------

def samples(seconds: float) -> int:
    return int(round(seconds * SR))


def t_axis(n: int) -> np.ndarray:
    return np.arange(n) / SR


def white(n: int) -> np.ndarray:
    return rng.standard_normal(n)


def spectral_filter(x: np.ndarray, gain_fn, circular: bool = False) -> np.ndarray:
    """Filters x by multiplying its spectrum by gain_fn(freqs). Zero-padded unless circular
    (circular filtering keeps a loop seamless)."""
    n = len(x)
    size = n if circular else int(2 ** np.ceil(np.log2(n * 2)))
    spec = np.fft.rfft(x, size)
    freqs = np.fft.rfftfreq(size, 1 / SR)
    out = np.fft.irfft(spec * gain_fn(freqs), size)
    return out[:n]


def lowpass(x, cutoff, order=2, circular=False):
    return spectral_filter(x, lambda f: 1 / np.sqrt(1 + (f / cutoff) ** (2 * order)), circular)


def highpass(x, cutoff, order=2, circular=False):
    return spectral_filter(x, lambda f: 1 / np.sqrt(1 + (cutoff / np.maximum(f, 1e-3)) ** (2 * order)), circular)


def bandpass(x, centre, q=2.0, circular=False):
    def gain(f):
        f = np.maximum(f, 1e-3)
        return 1 / np.sqrt(1 + q * q * (f / centre - centre / f) ** 2)
    return spectral_filter(x, gain, circular)


def exp_env(n: int, decay: float, attack: float = 0.002) -> np.ndarray:
    t = t_axis(n)
    env = np.exp(-t / decay)
    a = samples(attack)
    if a > 0:
        env[:a] *= np.linspace(0, 1, a)
    return env


def modal(n: int, partials) -> np.ndarray:
    """Sum of decaying sine partials: [(freq, decay_seconds, amplitude), ...]."""
    t = t_axis(n)
    out = np.zeros(n)
    for freq, decay, amp in partials:
        phase = rng.uniform(0, 2 * np.pi)
        out += amp * np.sin(2 * np.pi * freq * t + phase) * np.exp(-t / decay)
    return out


def thump(n: int, f_start: float, f_end: float, decay: float, amp: float = 1.0) -> np.ndarray:
    """Low sine with a falling pitch: the body of an impact."""
    t = t_axis(n)
    freq = f_end + (f_start - f_end) * np.exp(-t / (decay * 0.5))
    phase = 2 * np.pi * np.cumsum(freq) / SR
    return amp * np.sin(phase) * exp_env(n, decay, 0.001)


def grains(n: int, count: int, start: float, spread: float, length: float = 0.006,
           low: float = 800, high: float = 6000, density_decay: float | None = None) -> np.ndarray:
    """Scatter of tiny filtered noise clicks (gravel, debris, crumbs)."""
    out = np.zeros(n)
    g = samples(length)
    for _ in range(count):
        if density_decay:
            offset = start + rng.exponential(density_decay)
        else:
            offset = start + rng.uniform(0, spread)
        i = samples(offset)
        if i + g >= n:
            continue
        click = white(g) * exp_env(g, length / 4, 0.0005)
        click = bandpass(click, rng.uniform(low, high), 1.5)
        out[i:i + g] += click * rng.uniform(0.3, 1.0)
    return out


def tone(n: int, freq, kind: str = "sine") -> np.ndarray:
    """Oscillator. freq may be a number or a per-sample array (glides)."""
    freq = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    phase = 2 * np.pi * np.cumsum(freq) / SR
    if kind == "sine":
        return np.sin(phase)
    if kind == "saw":
        return 2 * ((phase / (2 * np.pi)) % 1.0) - 1
    if kind == "soft_square":
        return np.tanh(3 * np.sin(phase))
    raise ValueError(kind)


def finish(x: np.ndarray, peak_db: float, fade: float = 0.01) -> np.ndarray:
    x = x - np.mean(x)
    f = samples(fade)
    if f > 0:
        x[-f:] *= np.linspace(1, 0, f)
    peak = np.max(np.abs(x))
    if peak > 0:
        x = x / peak * (10 ** (peak_db / 20))
    return x


def write_wav(path: pathlib.Path, x: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = np.clip(x, -1, 1)
    pcm = (data * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"  {path.relative_to(ROOT)}  {len(x) / SR:.2f}s")


# --- Sounds -------------------------------------------------------------------------------------

def bellows_whoosh() -> np.ndarray:
    """Leather bellows: a breathy push of air that swells and falls, with a wooden creak."""
    n = samples(0.42)
    t = t_axis(n)
    env = np.sin(np.pi * np.clip(t / 0.38, 0, 1)) ** 1.5
    air = bandpass(white(n), rng.uniform(500, 650), 1.2) * env
    rush = lowpass(white(n), 1800) * env * 0.4
    creak = modal(n, [(rng.uniform(180, 220), 0.05, 0.15), (rng.uniform(430, 480), 0.04, 0.08)])
    return air + rush + creak


def coal_clatter() -> np.ndarray:
    """A lump of coal dropped on the fire bed: a dull knock and a scatter of hard bits."""
    n = samples(0.45)
    knock = thump(n, 220, 90, 0.05, 0.8)
    bits = grains(n, 26, 0.0, 0.0, length=0.008, low=1500, high=6500, density_decay=0.06) * 1.3
    hiss = highpass(white(n), 3000) * exp_env(n, 0.15, 0.03) * 0.08
    return knock + bits + hiss


def ash_scrape() -> np.ndarray:
    """A shovel scraping ash out of the pit: rough mid noise with a gritty texture."""
    n = samples(0.5)
    t = t_axis(n)
    env = np.clip(t / 0.05, 0, 1) * np.exp(-np.maximum(t - 0.25, 0) / 0.08)
    rough = 0.6 + 0.4 * np.sin(2 * np.pi * rng.uniform(28, 40) * t) ** 2
    scrape = bandpass(white(n), rng.uniform(1400, 1900), 2.0) * env * rough
    grit = grains(n, 30, 0.02, 0.35, length=0.004, low=2500, high=7000) * 0.5
    clank = modal(n, [(rng.uniform(900, 1000), 0.06, 0.2), (2350, 0.04, 0.1)])
    return scrape + grit + clank


def melt_done() -> np.ndarray:
    """The charge turns liquid: thick bubbles rising in pitch over a warm swell."""
    n = samples(1.3)
    t = t_axis(n)
    out = np.zeros(n)
    for k in range(9):
        start = 0.05 + k * 0.11 + rng.uniform(-0.02, 0.02)
        i = samples(start)
        m = samples(0.09)
        if i + m >= n:
            break
        f0 = 160 + k * 35 + rng.uniform(-10, 10)
        blip = tone(m, np.linspace(f0, f0 * 1.9, m)) * exp_env(m, 0.03, 0.004)
        out[i:i + m] += blip * (0.6 + 0.04 * k)
    swell = lowpass(white(n), 400) * np.sin(np.pi * np.clip(t / 1.25, 0, 1)) * 0.5
    chime = modal(n, [(660, 0.6, 0.12), (990, 0.4, 0.06)]) * np.clip((t - 0.9) / 0.05, 0, 1)
    return out + swell + chime


def fire_roar(seconds: float = 4.0) -> np.ndarray:
    """Looping furnace roar: low rumbling air with flickering crackles. Seamless."""
    n = samples(seconds)
    t = t_axis(n)
    body = lowpass(white(n), 260, 2, circular=True) * 1.2
    breath = bandpass(white(n), 700, 0.8, circular=True) * (0.55 + 0.45 * np.sin(2 * np.pi * t / seconds * 3) ** 2) * 0.35
    crack = np.zeros(n)
    g = samples(0.01)
    for _ in range(40):
        i = rng.integers(0, n - g)
        c = bandpass(white(g), rng.uniform(1500, 5000), 1.5) * exp_env(g, 0.002, 0.0003)
        crack[i:i + g] += c * rng.uniform(0.3, 1.0)
    return body + breath + crack * 0.6


def overheat_warning() -> np.ndarray:
    """Too hot: a steam hiss with a two-note warning tone."""
    n = samples(0.6)
    t = t_axis(n)
    hiss = highpass(white(n), 3500) * exp_env(n, 0.25, 0.01) * 0.5
    beep = np.where(t < 0.18, tone(n, 880, "soft_square"), np.where((t > 0.24) & (t < 0.42), tone(n, 660, "soft_square"), 0))
    beep = beep * 0.35 * np.clip(np.sin(np.pi * ((t % 0.24) / 0.18)), 0, 1)
    return hiss + beep


def fire_low() -> np.ndarray:
    """The fire is starving: a few weak sputters that fade."""
    n = samples(0.7)
    out = np.zeros(n)
    for k in range(4):
        i = samples(0.03 + k * 0.15 + rng.uniform(0, 0.03))
        m = samples(0.08)
        out[i:i + m] += lowpass(white(m), 1200) * exp_env(m, 0.025, 0.002) * (1.0 - 0.2 * k)
    return out + thump(n, 120, 60, 0.08, 0.3)


def smelt_fail() -> np.ndarray:
    """Ruined charge: a heavy dull thud, a falling groan and a dying hiss."""
    n = samples(1.1)
    t = t_axis(n)
    thud = thump(n, 120, 45, 0.18, 1.0)
    groan = tone(n, 220 * np.exp(-t / 0.5) + 60, "saw")
    groan = lowpass(groan, 600) * exp_env(n, 0.35, 0.02) * 0.3
    hiss = highpass(white(n), 2500) * exp_env(n, 0.4, 0.05) * 0.25
    return thud + groan + hiss


def refused() -> np.ndarray:
    """An action that could not happen: a short soft low blip."""
    n = samples(0.12)
    return tone(n, 180, "soft_square") * exp_env(n, 0.035, 0.003)


CUE_SOUNDS = {
    "smelt_bellows": ([bellows_whoosh, bellows_whoosh], -4.0),
    "smelt_coal": ([coal_clatter, coal_clatter], -3.0),
    "smelt_ash": ([ash_scrape, ash_scrape], -4.0),
    "smelt_melt_done": ([melt_done], -2.0),
    "smelt_fire_roar": ([fire_roar], -6.0),
    "smelt_overheat": ([overheat_warning], -4.0),
    "smelt_fire_low": ([fire_low], -3.0),
    "smelt_fail": ([smelt_fail], -2.0),
    "smelt_refused": ([refused], -8.0),
}


def main() -> None:
    print("Writing smelting cues:")
    for cue, (makers, peak) in CUE_SOUNDS.items():
        for k, make in enumerate(makers, 1):
            name = f"{cue}_{k}.wav" if len(makers) > 1 else (f"{cue}_loop.wav" if cue == "smelt_fire_roar" else f"{cue}.wav")
            fade = 0.0 if cue == "smelt_fire_roar" else 0.01
            write_wav(CUE_DIR / name, finish(make(), peak, fade))


if __name__ == "__main__":
    main()
