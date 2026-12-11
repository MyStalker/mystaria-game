#!/usr/bin/env python3
"""Generates every placeholder sound for the Mystaria mining prototype.

All sounds are synthesised from scratch (noise, sine partials, envelopes, FFT filters) with a fixed
seed, so the output is original, reproducible and free of third-party licences. See
audio/LICENSES.md.

Usage (from the repository root):
    python3 audio/tools/generate_placeholder_audio.py
    python3 audio/tools/generate_placeholder_audio.py --only-rumble   # just structure_rumble_loop.wav

Requires Python 3.9+ and numpy. Writes 16-bit mono 44.1 kHz WAV files into audio/sfx/ and
audio/ambience/, overwriting what is there. To replace a placeholder with real audio you do not
need this script at all: drop a file with the same name over the old one (or point the cue in
audio/cues/ at a new file).
"""

from __future__ import annotations

import pathlib
import wave

import numpy as np

SR = 44100
ROOT = pathlib.Path(__file__).resolve().parents[1]
SFX_DIR = ROOT / "sfx"
AMB_DIR = ROOT / "ambience"
rng = np.random.default_rng(20261210)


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
    print(f"  {path.relative_to(ROOT.parent)}  {len(x) / SR:.2f}s")


# --- Sounds -------------------------------------------------------------------------------------

def footstep(sprint: bool) -> np.ndarray:
    n = samples(0.16 if sprint else 0.13)
    body = thump(n, 140 if sprint else 110, 60, 0.03, 0.7 if sprint else 0.5)
    scuff = lowpass(white(n), 2200 if sprint else 1400) * exp_env(n, 0.035 if sprint else 0.03, 0.004)
    crunch = grains(n, 14 if sprint else 6, 0.005, 0.06, low=1500, high=5000) * (0.5 if sprint else 0.25)
    return finish(body + scuff * 1.2 + crunch, -6 if sprint else -9)


def pickaxe_swing() -> np.ndarray:
    n = samples(0.2)
    t = t_axis(n)
    env = np.sin(np.pi * np.clip(t / 0.2, 0, 1)) ** 2
    # Whoosh: noise through a band that sweeps up then down, applied in short overlapping slices.
    noise = white(n)
    out = np.zeros(n)
    hop = samples(0.01)
    win = np.hanning(hop * 2)
    centre_curve = 500 + 1400 * np.sin(np.pi * np.clip(t / 0.2, 0, 1))
    for start in range(0, n - hop * 2, hop):
        seg = noise[start:start + hop * 2] * win
        out[start:start + hop * 2] += bandpass(seg, centre_curve[start + hop], 1.2)
    return finish(out * env, -10)


def impact(kind: str) -> np.ndarray:
    if kind == "soft":
        n = samples(0.22)
        body = thump(n, 160, 55, 0.06, 1.0)
        dirt = lowpass(white(n), 900) * exp_env(n, 0.05)
        crumbs = grains(n, 18, 0.01, 0.15, low=600, high=2500) * 0.35
        return finish(body + dirt * 1.5 + crumbs, -5)
    if kind == "stone":
        n = samples(0.3)
        click = highpass(white(n), 2000) * exp_env(n, 0.004, 0.0003)
        ring = modal(n, [(880 * rng.uniform(0.97, 1.03), 0.05, 0.6), (1710, 0.035, 0.45),
                         (2630, 0.025, 0.35), (3900, 0.015, 0.25)])
        body = thump(n, 220, 90, 0.04, 0.8)
        chips = grains(n, 10, 0.01, 0.12, low=2500, high=7000) * 0.3
        return finish(click * 1.3 + ring + body + chips, -4)
    if kind == "hard":
        n = samples(0.4)
        click = highpass(white(n), 3500) * exp_env(n, 0.003, 0.0002)
        ring = modal(n, [(1240 * rng.uniform(0.98, 1.02), 0.09, 0.7), (2390, 0.07, 0.5),
                         (3570, 0.05, 0.35), (5120, 0.03, 0.2)])
        body = thump(n, 260, 120, 0.03, 0.6)
        return finish(click * 1.5 + ring + body, -4)
    if kind == "ore":
        n = samples(0.55)
        stone = impact("stone")
        stone = np.pad(stone, (0, n - len(stone)))
        # Bright crystalline chime on top: the "there's something good in here" cue.
        base = 1568 * rng.uniform(0.99, 1.01)  # roughly G6
        chime = modal(n, [(base, 0.22, 0.5), (base * 2.0, 0.15, 0.25), (base * 2.76, 0.1, 0.2),
                          (base * 5.4, 0.05, 0.1)])
        delay = samples(0.012)
        chime = np.concatenate([np.zeros(delay), chime[:-delay]])
        return finish(stone + chime * 0.9, -4)
    raise ValueError(kind)


def terrain_break() -> np.ndarray:
    n = samples(0.7)
    crack = highpass(white(n), 1500) * exp_env(n, 0.008, 0.0003)
    body = thump(n, 180, 45, 0.12, 1.0)
    rumble = lowpass(white(n), 500) * exp_env(n, 0.12, 0.005)
    debris = grains(n, 70, 0.02, 0, low=700, high=5000, density_decay=0.12) * 0.55
    return finish(crack * 1.2 + body + rumble * 1.4 + debris, -3)


def resource_collect() -> np.ndarray:
    n = samples(0.35)
    t = t_axis(n)
    out = np.zeros(n)
    for start, freq in ((0.0, 1318.5), (0.07, 1975.5)):  # E6 then B6, a rising fifth
        i = samples(start)
        m = n - i
        note = tone(m, freq) + 0.25 * tone(m, freq * 2) + 0.1 * tone(m, freq * 3)
        out[i:] += note * exp_env(m, 0.09, 0.003)
    sparkle = highpass(white(n), 6000) * exp_env(n, 0.05, 0.01) * 0.05
    return finish(out + sparkle * (t < 0.3), -8)


def wood_knock(n: int, base: float) -> np.ndarray:
    exc = lowpass(white(n), 3000) * exp_env(n, 0.003, 0.0003)
    modes = modal(n, [(base, 0.05, 0.8), (base * 2.3, 0.03, 0.45), (base * 3.9, 0.018, 0.25)])
    return exc * 0.6 + modes


def support_place() -> np.ndarray:
    n = samples(0.45)
    out = np.zeros(n)
    for start, base, amp in ((0.0, 310, 1.0), (0.13, 340, 0.8)):
        i = samples(start)
        out[i:] += wood_knock(n - i, base) * amp
    out += thump(n, 120, 60, 0.05, 0.4)
    return finish(out, -5)


def support_remove() -> np.ndarray:
    n = samples(0.5)
    t = t_axis(n)
    # Creak: a sawtooth with a wobbling low pitch, band-limited so it sounds woody.
    freq = 95 + 25 * np.sin(2 * np.pi * 6 * t) + 40 * t
    creak = bandpass(tone(n, freq, "saw"), 900, 2.5) * np.sin(np.pi * np.clip(t / 0.3, 0, 1)) ** 2
    knock_start = samples(0.3)
    knock = np.zeros(n)
    knock[knock_start:] = wood_knock(n - knock_start, 240)
    return finish(creak * 0.6 + knock, -6)


def prospect_positive(level: int) -> np.ndarray:
    """Positive reading that grows with the signal: 1 = faint (one soft low note), 2 = moderate
    (two rising notes), 3 = strong (three higher, brighter notes with a shimmer)."""
    notes = {
        1: [(0.0, 784.0)],                                   # G5
        2: [(0.0, 880.0), (0.11, 1318.5)],                   # A5, E6
        3: [(0.0, 1046.5), (0.09, 1568.0), (0.18, 2093.0)],  # C6, G6, C7
    }[level]
    brightness = {1: 0.0, 2: 0.2, 3: 0.35}[level]
    n = samples(0.32 + 0.1 * level)
    out = np.zeros(n)
    for start, freq in notes:
        i = samples(start)
        m = n - i
        body = tone(m, freq, "soft_square") * (0.25 + brightness) + tone(m, freq) * (0.75 - brightness)
        note = body + tone(m, freq * 2) * brightness
        out[i:] += note * exp_env(m, 0.08 + 0.03 * level, 0.004)
    if level == 3:
        # Own generator so adding this sound did not shift the shared seed for later sounds.
        own = np.random.default_rng(level)
        shimmer = highpass(own.standard_normal(n), 7000) * exp_env(n, 0.12, 0.02) * 0.06
        out += shimmer
    return finish(lowpass(out, 3000 + 1500 * level), -8)


def prospect_negative() -> np.ndarray:
    n = samples(0.4)
    t = t_axis(n)
    freq = 300 - 90 * np.clip(t / 0.3, 0, 1)
    buzz = lowpass(tone(n, freq, "saw"), 1200) * exp_env(n, 0.12, 0.005)
    return finish(buzz, -10)


def structure_rumble(seconds: float = 4.0) -> np.ndarray:
    """Unsettling roof rumble, a seamless loop: a deep rumble, rock grinding on rock that swells
    and fades unevenly, groaning creaks from strained stone, and trickling pebbles. Circular
    filtering and modulo-placed events keep the ends matching. The game raises its volume over the
    cave-in warning (Audio), so it starts quiet and grows."""
    n = samples(seconds)
    t = t_axis(n)
    loop_rng = np.random.default_rng(1211)
    brown = lowpass(white(n), 80, order=3, circular=True)
    brown /= np.std(brown)
    # Deep, uneven throb (whole cycles per loop so the seam lines up).
    throb = 0.65 + 0.35 * np.sin(2 * np.pi * 2 / seconds * t) * np.sin(2 * np.pi * 5 / seconds * t + 0.7)
    out = brown * throb
    # Grinding: rough mid-band noise, amplitude-modulated by a jittery envelope.
    grind = bandpass(white(n), 520, 1.2, circular=True) + bandpass(white(n), 1100, 2.5, circular=True) * 0.4
    grind /= np.std(grind)
    grit = np.abs(lowpass(white(n), 25, order=2, circular=True))
    grit /= np.max(grit)
    swell = np.clip(np.sin(2 * np.pi * 3 / seconds * t + 1.3), 0, 1) ** 2
    out += grind * (0.15 + 0.55 * grit * swell)
    # Groans: low creaking glides with a rough sawtooth edge, wrapped around the loop.
    for _ in range(3):
        g = samples(loop_rng.uniform(0.35, 0.7))
        f0 = loop_rng.uniform(70, 140)
        glide = f0 * (1 + 0.25 * np.sin(np.linspace(0, np.pi * loop_rng.uniform(0.8, 1.6), g)))
        jitter = 1 + 0.04 * lowpass(white(g), 40)
        creak = lowpass(tone(g, glide * jitter, "saw"), 900)
        env = np.sin(np.linspace(0, np.pi, g)) ** 1.5
        idx = (np.arange(g) + loop_rng.integers(0, n)) % n
        out[idx] += creak * env * loop_rng.uniform(0.9, 1.4)
    # Stone cracks and pebble ticks.
    for _ in range(int(seconds * 7)):
        g = samples(0.012)
        click = bandpass(white(g) * exp_env(g, 0.002), loop_rng.uniform(1500, 4500), 2) * loop_rng.uniform(0.4, 1.0)
        idx = (np.arange(g) + loop_rng.integers(0, n)) % n
        out[idx] += click * 3
    for _ in range(4):
        g = samples(0.08)
        crack = highpass(white(g), 900) * exp_env(g, 0.012, 0.0005)
        idx = (np.arange(g) + loop_rng.integers(0, n)) % n
        out[idx] += crack * loop_rng.uniform(1.5, 2.5)
    out = out - np.mean(out)
    return out / np.max(np.abs(out)) * 10 ** (-3 / 20)


def cave_in() -> np.ndarray:
    n = samples(1.8)
    crack = highpass(white(n), 1200) * exp_env(n, 0.02, 0.0005)
    boom = thump(n, 90, 32, 0.35, 1.0)
    roar = lowpass(white(n), 350) * exp_env(n, 0.45, 0.01)
    debris = grains(n, 260, 0.03, 0, low=500, high=5000, length=0.01, density_decay=0.4) * 0.6
    late = grains(n, 40, 0.6, 1.0, low=1500, high=6000) * 0.25
    return finish(crack * 0.8 + boom * 1.2 + roar * 1.6 + debris + late, -1, fade=0.15)


def player_hurt() -> np.ndarray:
    n = samples(0.3)
    t = t_axis(n)
    hit = thump(n, 200, 70, 0.05, 1.0)
    freq = 420 * np.exp(-t / 0.25) + 160
    yelp = lowpass(tone(n, freq, "saw"), 1500) * exp_env(n, 0.09, 0.01)
    return finish(hit * 0.8 + yelp * 0.7, -5)


def tool_exhausted() -> np.ndarray:
    n = samples(0.45)
    clunk = modal(n, [(410, 0.06, 0.7), (1030, 0.04, 0.4), (1890, 0.025, 0.25)])
    body = thump(n, 150, 70, 0.06, 0.8)
    rattle = grains(n, 12, 0.05, 0.2, low=1200, high=3500) * 0.3
    return finish(clunk + body + rattle, -6)


def cave_ambience(seconds: float = 24.0) -> np.ndarray:
    """Very quiet seamless loop: low air movement, occasional water drips and distant creaks."""
    n = samples(seconds)
    t = t_axis(n)
    air = lowpass(white(n), 250, order=2, circular=True)
    air = air / np.std(air)
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * 2 / seconds * t + 0.5)
    hiss = bandpass(white(n), 900, 1.0, circular=True)
    hiss = hiss / np.std(hiss) * 0.08
    out = air * swell * 0.5 + hiss
    # Drips: short downward "plink" sines, placed modulo the loop length.
    for _ in range(9):
        g = samples(0.12)
        i = rng.integers(0, n)
        gt = t_axis(g)
        f0 = rng.uniform(1100, 1900)
        drip = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.6 * np.exp(-gt / 0.01))) / SR) * exp_env(g, 0.025, 0.001)
        idx = (np.arange(g) + i) % n
        out[idx] += drip * rng.uniform(0.6, 1.2)
        # A faint echo of each drip.
        idx2 = (idx + samples(0.18)) % n
        out[idx2] += drip * 0.25
    # Distant creaks/settling, heavily low-passed.
    for _ in range(3):
        g = samples(0.6)
        i = rng.integers(0, n)
        gt = t_axis(g)
        creak = lowpass(tone(g, 70 + 15 * np.sin(2 * np.pi * 4 * gt), "saw"), 300) * np.sin(np.pi * gt / 0.6) ** 2
        idx = (np.arange(g) + i) % n
        out[idx] += creak * 0.5
    out = out - np.mean(out)
    return out / np.max(np.abs(out)) * 10 ** (-6 / 20)


def main() -> None:
    import sys
    if "--only-rumble" in sys.argv:
        # Regenerates just the roof rumble, leaving every other sound (possibly replaced) alone.
        write_wav(SFX_DIR / "structure_rumble_loop.wav", structure_rumble())
        return
    print("Generating placeholder audio")
    for i in range(4):
        write_wav(SFX_DIR / f"footstep_walk_{i + 1}.wav", footstep(False))
        write_wav(SFX_DIR / f"footstep_sprint_{i + 1}.wav", footstep(True))
    for i in range(2):
        write_wav(SFX_DIR / f"pickaxe_swing_{i + 1}.wav", pickaxe_swing())
    for kind in ("soft", "stone", "hard", "ore"):
        for i in range(3):
            write_wav(SFX_DIR / f"impact_{kind}_{i + 1}.wav", impact(kind))
    for i in range(2):
        write_wav(SFX_DIR / f"terrain_break_{i + 1}.wav", terrain_break())
    write_wav(SFX_DIR / "resource_collect.wav", resource_collect())
    write_wav(SFX_DIR / "support_place.wav", support_place())
    write_wav(SFX_DIR / "support_remove.wav", support_remove())
    for level, name in ((1, "faint"), (2, "moderate"), (3, "strong")):
        write_wav(SFX_DIR / f"prospect_{name}.wav", prospect_positive(level))
    write_wav(SFX_DIR / "prospect_negative.wav", prospect_negative())
    write_wav(SFX_DIR / "structure_rumble_loop.wav", structure_rumble())
    for i in range(2):
        write_wav(SFX_DIR / f"cave_in_{i + 1}.wav", cave_in())
    for i in range(2):
        write_wav(SFX_DIR / f"player_hurt_{i + 1}.wav", player_hurt())
    write_wav(SFX_DIR / "tool_exhausted.wav", tool_exhausted())
    write_wav(AMB_DIR / "cave_ambience_loop.wav", cave_ambience())


if __name__ == "__main__":
    main()
