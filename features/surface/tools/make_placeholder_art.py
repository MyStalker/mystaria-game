"""Draws the placeholder surface mineral node tiles (32x32 PNG) in ../art/.

Each ore tile is a grass background (matching data/terrain/grass.tres) with a rounded boulder
and coloured ore flecks, so surface nodes read as individual rocks lying on a meadow rather than
as cave walls. Trufula is a wood, not a metal, so its node is a knot of pale green root pushing
up through the grass instead of a boulder. Replace the PNGs with illustrated tiles at any time;
nothing else needs to change.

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
    "iron_node": ((124, 106, 98), (179, 77, 56), 8, 3),
    "adamantite_node": ((100, 98, 114), (115, 89, 204), 5, 3),
}
# Fleck colours are the ore items' placeholder colours (data/items/*.tres).
TRUFULA_ROOT = (173, 214, 133)  # trufula_root.tres placeholder_color (0.68, 0.84, 0.52)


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
    img = grass(rng)
    d = ImageDraw.Draw(img)
    # Irregular rounded outline.
    cx, cy = 16, 17
    pts = []
    for i in range(14):
        a = i / 14 * math.tau
        r = 12.5 + rng.uniform(-1.6, 1.2)
        pts.append((cx + math.cos(a) * r * 1.05, cy + math.sin(a) * r * 0.9))
    shadow = [(x + 1, y + 3) for x, y in pts]
    d.polygon(shadow, fill=darken(GRASS, 0.45) + (255,))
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


def arc_points(cx, cy, rx, ry, start_deg, end_deg, steps=14):
    pts = []
    for i in range(steps + 1):
        a = math.radians(start_deg + (end_deg - start_deg) * i / steps)
        pts.append((cx + math.cos(a) * rx, cy + math.sin(a) * ry))
    return pts


def root_knot(name, root):
    """Trufula root: thick roots arching out of the grass and back in, with a knot in the middle."""
    rng = random.Random(name)
    img = grass(rng)
    d = ImageDraw.Draw(img)
    cx, cy = 16, 18
    edge = darken(root, 0.5) + (255,)
    d.ellipse((cx - 13, cy - 2, cx + 13, cy + 10), fill=darken(GRASS, 0.4) + (255,))
    # Three arches of root, back to front; each ends in the ground.
    arches = [
        (arc_points(cx - 3, cy + 5, 9, 15, 180, 360), 5),
        (arc_points(cx + 4, cy + 6, 8, 12, 180, 360), 5),
        (arc_points(cx, cy + 7, 12, 9, 180, 360), 4),
    ]
    for pts, width in arches:
        d.line(pts, fill=edge, width=width + 2, joint="curve")
        d.line(pts, fill=root + (255,), width=width, joint="curve")
        d.line([(x - 1, y - 1) for x, y in pts[3:-3]], fill=lighten(root, 0.4) + (255,), width=1)
    # The knot where they cross, with a growth ring so it reads as wood.
    d.ellipse((cx - 5, cy - 6, cx + 5, cy + 3), fill=root + (255,), outline=edge)
    d.ellipse((cx - 2, cy - 4, cx + 2, cy), outline=darken(root, 0.3) + (255,))
    # Earth pushed up where the roots break the surface.
    for x in (cx - 12, cx - 5, cx + 4, cx + 11):
        d.rectangle((x - 1, cy + 6, x + 1, cy + 7), fill=darken(GRASS, 0.55) + (255,))
    return img


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    tiles = {name: boulder(name, *spec) for name, spec in NODES.items()}
    tiles["trufula_root_node"] = root_knot("trufula_root_node", TRUFULA_ROOT)
    for name, img in tiles.items():
        path = os.path.join(OUT, name + ".png")
        img.save(path)
        print("wrote", os.path.normpath(path))
