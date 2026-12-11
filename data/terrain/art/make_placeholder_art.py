"""Draws the placeholder cave tile for Trufula root seams (32x32 PNG) next to this file.

Other cave rock gets its placeholder art from its colours at startup (world/terrain_view.gd).
Trufula is a wood, not a metal, so its seam has its own tile: the same bevelled rock block with
pale green roots running through it instead of ore flecks. The roots leave each tile at the
middle of every edge, so neighbouring seam tiles join up into one root network. Replace the PNG
with an illustrated tile at any time; nothing else needs to change.

Run from anywhere:  python3 data/terrain/art/make_placeholder_art.py
Needs Pillow.
"""
import math
import os
import random

from PIL import Image, ImageDraw

SIZE = 32
OUT = os.path.dirname(os.path.abspath(__file__))
ROCK = (94, 99, 82)      # trufula_root_rock.tres placeholder_color (0.37, 0.39, 0.32)
ROOT = (173, 214, 133)   # trufula_root.tres placeholder_color (0.68, 0.84, 0.52)


def darken(c, f):
    return tuple(max(0, int(v * (1.0 - f))) for v in c)


def lighten(c, f):
    return tuple(min(255, int(v + (255 - v) * f)) for v in c)


def rock_block(rng):
    """Same look as TerrainView._tile_image for a solid tile: speckle plus a bevelled edge."""
    img = Image.new("RGBA", (SIZE, SIZE))
    px = img.load()
    for y in range(SIZE):
        for x in range(SIZE):
            c = darken(ROCK, rng.uniform(0.0, 0.12)) if rng.random() < 0.35 else ROCK
            if y < 3 or x < 2:
                c = lighten(c, 0.18)
            elif y >= SIZE - 4 or x >= SIZE - 2:
                c = darken(c, 0.35)
            px[x, y] = c + (255,)
    return img


def root_path(start, end, rng, wobble):
    """Points of a wavy line from start to end."""
    pts = []
    (x0, y0), (x1, y1) = start, end
    length = math.hypot(x1 - x0, y1 - y0)
    nx, ny = -(y1 - y0) / length, (x1 - x0) / length
    phase = rng.uniform(0, math.tau)
    for i in range(17):
        t = i / 16
        off = math.sin(t * math.pi) * math.sin(t * math.tau * 1.25 + phase) * wobble
        pts.append((x0 + (x1 - x0) * t + nx * off, y0 + (y1 - y0) * t + ny * off))
    return pts


def draw_root(d, pts, width):
    d.line(pts, fill=darken(ROOT, 0.5) + (255,), width=width + 2, joint="curve")
    d.line(pts, fill=ROOT + (255,), width=width, joint="curve")
    # A lighter grain line along the upper side, so it reads as wood rather than a mineral vein.
    d.line([(x, y - 1) for x, y in pts[2:-2]], fill=lighten(ROOT, 0.35) + (255,), width=1)


def trufula_root_rock():
    rng = random.Random("trufula_root_rock")
    img = rock_block(rng)
    d = ImageDraw.Draw(img)
    mid = SIZE // 2
    knot = (mid + rng.randint(-2, 2), mid + rng.randint(-2, 2))
    draw_root(d, root_path((0, mid), knot, rng, 3.0) + root_path(knot, (SIZE - 1, mid), rng, 3.0)[1:], 4)
    draw_root(d, root_path(knot, (mid, SIZE - 1), rng, 2.5), 3)
    draw_root(d, root_path(knot, (mid, 0), rng, 2.5), 2)
    # Fine side roots.
    for _ in range(3):
        a = rng.uniform(0, math.tau)
        tip = (knot[0] + math.cos(a) * 11, knot[1] + math.sin(a) * 11)
        d.line(root_path(knot, tip, rng, 1.5), fill=darken(ROOT, 0.2) + (255,), width=1)
    return img


if __name__ == "__main__":
    path = os.path.join(OUT, "trufula_root_rock.png")
    trufula_root_rock().save(path)
    print("wrote", os.path.normpath(path))
