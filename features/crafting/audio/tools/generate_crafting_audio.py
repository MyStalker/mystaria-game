#!/usr/bin/env python3
"""Original placeholder sounds for the crafting screens (not the minigames, which bring their own).

Synthesised from scratch with numpy, like audio/tools/generate_placeholder_audio.py; free to use
and meant to be replaced. Run from the repository root:

    python3 features/crafting/audio/tools/generate_crafting_audio.py

Writes features/crafting/audio/sfx/*.wav and a SoundCue .tres for each into
features/crafting/audio/cues/ (the file name is the cue id).
"""
import pathlib
import wave

import numpy as np

SR = 44100
ROOT = pathlib.Path(__file__).resolve().parents[1]
SFX = ROOT / "sfx"
CUES = ROOT / "cues"
rng = np.random.default_rng(20261211)


def n_of(seconds):
    return int(SR * seconds)


def t_axis(n):
    return np.arange(n) / SR


def env(n, decay, attack=0.003):
    t = t_axis(n)
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-t / decay)


def bell(freq, seconds, decay, partials=((1, 1.0), (2.76, 0.35), (5.4, 0.15))):
    n = n_of(seconds)
    t = t_axis(n)
    x = sum(a * np.sin(2 * np.pi * freq * m * t) for m, a in partials)
    return x * env(n, decay)


def noise(n):
    return rng.standard_normal(n)


def lowpass(x, cutoff):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1 / np.sqrt(1 + (f / cutoff) ** 4)
    return np.fft.irfft(spec, len(x))


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def delay(x, seconds):
    return np.concatenate([np.zeros(n_of(seconds)), x])


def finish(x, peak_db):
    x = x - np.mean(x)
    fade = min(len(x), n_of(0.01))
    x[-fade:] *= np.linspace(1, 0, fade)
    peak = np.max(np.abs(x)) or 1.0
    return x / peak * (10 ** (peak_db / 20))


def write(name, x):
    SFX.mkdir(parents=True, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(SFX / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def thunk(freq=110, seconds=0.25):
    n = n_of(seconds)
    t = t_axis(n)
    f = freq * (1 + 0.6 * np.exp(-t / 0.02))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.07)
    click = lowpass(noise(n), 2500) * env(n, 0.008)
    return body + 0.5 * click


SOUNDS = {
    # Opening the workshop: a wooden door knock and a metallic rattle.
    "craft_open": lambda: finish(mix(thunk(140, 0.3), delay(0.25 * bell(1800, 0.3, 0.05), 0.03)), -8),
    # A step begins: a short anvil tap.
    "craft_step_start": lambda: finish(mix(bell(1320, 0.5, 0.12), 0.3 * thunk(200, 0.15)), -9),
    # Grades, from a bright rising arpeggio (S) to a dull low thud with a buzz (F).
    "craft_grade_s": lambda: finish(mix(bell(1046.5, 1.2, 0.5), delay(bell(1318.5, 1.1, 0.5), 0.09),
                                        delay(bell(1568, 1.0, 0.5), 0.18), delay(bell(2093, 0.9, 0.55), 0.27)), -6),
    "craft_grade_a": lambda: finish(mix(bell(880, 0.9, 0.35), delay(bell(1108.7, 0.8, 0.35), 0.09),
                                        delay(bell(1318.5, 0.8, 0.4), 0.18)), -7),
    "craft_grade_b": lambda: finish(mix(bell(784, 0.7, 0.25), delay(bell(987.8, 0.6, 0.25), 0.1)), -8),
    "craft_grade_c": lambda: finish(mix(bell(392, 0.6, 0.2, ((1, 1), (2.3, 0.3))), delay(bell(370, 0.5, 0.2, ((1, 1), (2.3, 0.3))), 0.12)), -9),
    "craft_grade_f": lambda: finish(mix(thunk(70, 0.6),
                                        0.4 * np.sign(np.sin(2 * np.pi * 55 * t_axis(n_of(0.45)))) * env(n_of(0.45), 0.15)), -8),
    # A new record: a soft sparkle.
    "craft_record": lambda: finish(mix(*(delay(0.6 * bell(f, 0.4, 0.12), d) for f, d in
                                         ((2637, 0.0), (3136, 0.05), (3951, 0.1), (4699, 0.15)))), -14),
    # Assembly: a wedge driven home, two solid knocks.
    "craft_assemble": lambda: finish(mix(thunk(120, 0.3), delay(thunk(150, 0.3), 0.16)), -7),
    # Transmutation: a rising shimmer.
    "craft_transmute": lambda: finish(_shimmer(), -9),
    # The stand-in minigame's Finish button.
    "craft_standin_done": lambda: finish(mix(bell(1600, 0.2, 0.04), 0.2 * thunk(300, 0.08)), -12),
    # Assembly: one hammer blow landing on the end of the handle (a woody knock, a steel tick).
    "craft_assemble_hit": lambda: finish(mix(thunk(170, 0.22), 0.35 * bell(2400, 0.12, 0.02, ((1, 1), (2.1, 0.4)))), -6),
}


def _shimmer():
    n = n_of(1.0)
    t = t_axis(n)
    f = 500 * 2 ** (2 * t)
    x = sum(np.sin(2 * np.pi * np.cumsum(f * m) / SR) / m for m in (1, 1.5, 2.01, 3.02))
    return x * np.sin(np.pi * np.clip(t / 1.0, 0, 1)) ** 2 * (0.6 + 0.4 * np.sin(2 * np.pi * 14 * t))


CUE = """[gd_resource type="Resource" script_class="SoundCue" format=3]

[ext_resource type="Script" path="res://audio/sound_cue.gd" id="1_cue"]
[ext_resource type="AudioStream" path="res://features/crafting/audio/sfx/{name}.wav" id="2_wav"]

[resource]
script = ExtResource("1_cue")
streams = Array[AudioStream]([ExtResource("2_wav")])
volume_db = {volume}
pitch_variation = {pitch}
positional = false
max_instances = 2
min_interval = 0.05
"""

if __name__ == "__main__":
    import sys
    # Optional: names of the sounds to write (default all), e.g. craft_assemble_hit.
    only = set(sys.argv[1:])
    CUES.mkdir(parents=True, exist_ok=True)
    for name, make in SOUNDS.items():
        if only and name not in only:
            make()  # keep the noise generator in step so every sound comes out the same
            continue
        write(name, make())
        pitch = "0.02" if name.startswith("craft_grade") else "0.05"
        (CUES / f"{name}.tres").write_text(CUE.format(name=name, volume="-4.0", pitch=pitch))
    print(f"wrote {len(SOUNDS)} sounds to {SFX}")
