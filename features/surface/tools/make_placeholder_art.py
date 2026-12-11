"""Draws the placeholder surface mineral node tiles (32x32 PNG) in ../art/.

Each tile is a rounded boulder with coloured ore flecks on a transparent background (Stalker,
2026-12-11), so surface nodes read as individual rocks lying on the meadow. TerrainView lays the
tile over the ground it breaks into (grass), and crack darkening follows the boulder's shape. Replace the PNGs with illustrated tiles at any time; nothing else needs to change.

Run from anywhere:  python3 features/surface/tools/make_placeholder_art.py
Needs Pillow.
"""
import math
import os
import random

from PIL import Image, ImageDraw

SIZE = 32
GRASS = (84, 120, 61)  # grass.tres placeholder_color (0.33, 0.47, 0.24)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art")

# name: (rock colour, ore fleck colour, fleck count, fleck size)
NODES = {
    "coal_node": ((104, 100, 98), (30, 28, 31), 9, 3),
    "copper_node": ((122, 110, 98), (217, 128, 64), 8, 3),
    "ruby_node": ((120, 108, 114), (230, 31, 56), 5, 3),
}


def darken(c, f):
    return tuple(max(0, int(v * (1.0 - f))) for v in c)


def lighten(c, f):
    return tuple(min(255, int(v + (255 - v) * f)) for v in c)


def grass(rng):
    img = Image.new("RGBA", (SIZE, SIZE), GRASS + (255,))
    px = img.load()
    for y in range(SIZE):
        for x in range(SIZE):
            if rng.random() < 0.35:
                px[x, y] = darken(GRASS, rng.uniform(0.0, 0.12)) + (255,)
    return img


def boulder(name, rock, fleck, flecks, fsize):
    rng = random.Random(name)
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Irregular rounded outline.
    cx, cy = 16, 17
    pts = []
    for i in range(14):
        a = i / 14 * math.tau
        r = 12.5 + rng.uniform(-1.6, 1.2)
        pts.append((cx + math.cos(a) * r * 1.05, cy + math.sin(a) * r * 0.9))
    shadow = [(x + 1, y + 3) for x, y in pts]
    shadow_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(shadow_layer).polygon(shadow, fill=(0, 0, 0, 90))
    img.alpha_composite(shadow_layer)
    d.polygon(pts, fill=rock + (255,), outline=darken(rock, 0.45) + (255,))
    # Light top face and dark lower rim for a three-quarter view.
    d.ellipse((cx - 9, cy - 11, cx + 6, cy - 3), fill=lighten(rock, 0.18) + (255,))
    d.arc((cx - 12, cy - 6, cx + 12, cy + 11), 20, 160, fill=darken(rock, 0.3) + (255,), width=2)
    for _ in range(flecks):
        x = rng.randint(cx - 8, cx + 6)
        y = rng.randint(cy - 8, cy + 6)
        d.rectangle((x, y, x + fsize - 1, y + max(1, fsize - 2)), fill=fleck + (255,))
        d.point((x, y), fill=lighten(fleck, 0.45) + (255,))
    return img


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, spec in NODES.items():
        path = os.path.join(OUT, name + ".png")
        boulder(name, *spec).save(path)
        print("wrote", os.path.normpath(path))
