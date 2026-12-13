#!/usr/bin/env python3
"""Placeholder cues for tool wear: a tool breaking and a spare being taken in hand.

Original, synthesised with numpy; meant to be replaced. Run from the repository root:

    python3 features/crafting/audio/tools/generate_tool_wear_audio.py
"""
import pathlib
import wave

import numpy as np

SR = 44100
ROOT = pathlib.Path(__file__).resolve().parents[1]
rng = np.random.default_rng(20261212)


def write(name, x, volume_db=-3.0):
    x = x / max(1e-6, np.max(np.abs(x))) * 0.85
    pcm = (x * 32767).astype(np.int16)
    with wave.open(str(ROOT / "sfx" / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    (ROOT / "cues" / f"{name}.tres").write_text(f'''[gd_resource type="Resource" script_class="SoundCue" format=3]

[ext_resource type="Script" path="res://audio/sound_cue.gd" id="1_cue"]
[ext_resource type="AudioStream" path="res://features/crafting/audio/sfx/{name}.wav" id="2_wav"]

[resource]
script = ExtResource("1_cue")
streams = Array[AudioStream]([ExtResource("2_wav")])
volume_db = {volume_db}
pitch_variation = 0.04
positional = false
max_instances = 2
min_interval = 0.05
''')


def t(n):
    return np.arange(n) / SR


# A tool breaking: a sharp metallic snap, a dissonant ring and pieces clattering down.
n = int(SR * 0.9)
tt = t(n)
snap = rng.standard_normal(n) * np.exp(-tt / 0.012)
ring = sum(a * np.sin(2 * np.pi * f * tt) for f, a in ((1830, 0.6), (2470, 0.45), (3310, 0.3))) * np.exp(-tt / 0.18)
clatter = np.zeros(n)
for k, at in enumerate((0.22, 0.31, 0.37, 0.52)):
    s = int(at * SR)
    m = n - s
    tm = t(m)
    clatter[s:] += (0.5 - 0.08 * k) * (np.sin(2 * np.pi * (2900 - 300 * k) * tm) + rng.standard_normal(m) * 0.4) * np.exp(-tm / 0.03)
write("craft_tool_break", snap * 0.9 + ring + clatter, -2.0)

# Taking a spare in hand: a short wooden knock and a soft metal touch.
n = int(SR * 0.18)
tt = t(n)
knock = np.sin(2 * np.pi * 220 * tt) * np.exp(-tt / 0.03) + rng.standard_normal(n) * 0.2 * np.exp(-tt / 0.008)
touch = np.sin(2 * np.pi * 1400 * tt) * 0.3 * np.exp(-tt / 0.05)
write("craft_tool_swap", knock + touch, -8.0)
