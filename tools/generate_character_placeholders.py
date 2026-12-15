#!/usr/bin/env python3
"""Generates the simple four-way placeholder sprites in assets/characters/.

Every character gets one PNG per facing, named by its stable asset ID:

    assets/characters/<character>/char_<character>_<down|up|left|right>.png

Final art replaces these files one for one (same name, same canvas, same foot point), so nothing
in the game has to change when it arrives. See assets/characters/README.md for the art spec.

Run from the repository root:  python3 tools/generate_character_placeholders.py
Needs Pillow. The shapes are deliberately plain: a body, a head, a face only on the side the
character is looking toward, one accessory that tells the characters apart, and a pale chevron
on the ground shadow that points the way they face.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "characters"

# Canvas per footprint tile, in world pixels. Files are saved at 2x (PIXELS_PER_UNIT) so the
# placeholders stay crisp when the camera zooms in. The foot point is FOOT, measured from the
# canvas's top-left corner.
TILE_W, TILE_H = 32, 48
FOOT = (16, 44)
PIXELS_PER_UNIT = 2
SUPERSAMPLE = 4

DIRECTIONS = ("down", "up", "left", "right")


def hexc(h: str, a: int = 255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, k: float):
    """k < 0 darkens, k > 0 lightens."""
    r, g, b, a = c
    if k < 0:
        return (int(r * (1 + k)), int(g * (1 + k)), int(b * (1 + k)), a)
    return (int(r + (255 - r) * k), int(g + (255 - g) * k), int(b + (255 - b) * k), a)


# Characters. `kobold` adds a snout and a tail; the others are upright figures without either.
CHARACTERS = {
    "rascal": dict(body="3b3340", belly="f3ede6", kobold=True, scale=1.0, footprint=1, extra="rascal"),
    "kobold_runt": dict(body="c78c59", belly="e8c9a0", kobold=True, scale=0.85, footprint=1, extra="runt"),
    "kobold_miner": dict(body="8c806b", belly="cfc4ad", kobold=True, scale=1.0, footprint=1, extra="miner"),
    "kobold_hunter": dict(body="669959", belly="c9dbb8", kobold=True, scale=1.0, footprint=1, extra="hunter"),
    "kharak": dict(body="994d4d", belly="d9b0a0", kobold=True, scale=0.85, footprint=2, extra="kharak"),
    "vespera": dict(body="23232a", belly="3a3a44", kobold=False, scale=1.05, footprint=1, extra="vespera"),
    "mel": dict(body="7a5a8c", belly="efe3c8", kobold=False, scale=1.0, footprint=1, extra="mel"),
}


class Pen:
    """Draws in world-pixel coordinates with the foot point at (0, 0)."""

    def __init__(self, footprint: int, scale: float):
        self.footprint = footprint
        self.k = scale * footprint
        self.unit = PIXELS_PER_UNIT * SUPERSAMPLE
        w, h = TILE_W * footprint, TILE_H * footprint
        self.img = Image.new("RGBA", (w * self.unit, h * self.unit), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.ox = FOOT[0] * footprint
        self.oy = FOOT[1] * footprint

    def p(self, x, y):
        return ((self.ox + x * self.k) * self.unit, (self.oy + y * self.k) * self.unit)

    def ell(self, cx, cy, rx, ry, c):
        x0, y0 = self.p(cx - rx, cy - ry)
        x1, y1 = self.p(cx + rx, cy + ry)
        self.d.ellipse((x0, y0, x1, y1), fill=c)

    def rect(self, x, y, w, h, c):
        x0, y0 = self.p(x, y)
        x1, y1 = self.p(x + w, y + h)
        self.d.rectangle((x0, y0, x1, y1), fill=c)

    def poly(self, pts, c):
        self.d.polygon([self.p(x, y) for x, y in pts], fill=c)

    def line(self, a, b, c, width):
        self.d.line([self.p(*a), self.p(*b)], fill=c, width=max(1, int(width * self.k * self.unit)))

    def finish(self):
        w, h = self.img.size
        return self.img.resize((w // SUPERSAMPLE, h // SUPERSAMPLE), Image.LANCZOS)


EYE_WHITE = hexc("f3ede6")
EYE_DARK = hexc("1e1a22")
CHEVRON = (255, 255, 255, 210)


def draw_character(cfg: dict, facing: str) -> Image.Image:
    """Draws the right, down or up view. Left is the right view mirrored."""
    pen = Pen(cfg["footprint"], cfg["scale"])
    body = hexc(cfg["body"])
    belly = hexc(cfg["belly"])
    dark = shade(body, -0.3)
    light = shade(body, 0.12)
    extra = cfg["extra"]
    kobold = cfg["kobold"]

    # The facing chevron sits where the ground shadow goes. The shadow itself is drawn by the game
    # (CharacterSprites.draw_character) so it stays on the floor while the sprite bobs; final art
    # should leave it out too.
    if facing == "down":
        pen.poly([(-3.5, 0.2), (3.5, 0.2), (0, 3.4)], CHEVRON)
    elif facing == "up":
        pen.poly([(-3.5, 3.6), (3.5, 3.6), (0, 0.6)], CHEVRON)
    else:
        pen.poly([(6.0, -2.4), (6.0, 2.4), (9.6, 0)], CHEVRON)

    # Capes and quivers that sit behind the body.
    if extra in ("kharak", "vespera"):
        cape = hexc("5a1f22") if extra == "kharak" else hexc("7a1d2a")
        if facing == "down":
            pen.poly([(-9, -20), (-12, -1), (12, -1), (9, -20)], cape)
        elif facing == "right":
            pen.poly([(-3, -21), (-13, -1), (2, -1), (3, -21)], cape)
    if extra == "hunter" and facing in ("down", "right"):
        qx = -8 if facing == "right" else 6
        pen.rect(qx, -22, 3.2, 12, hexc("6b4a2b"))
        pen.line((qx + 1, -22), (qx + 3, -26), hexc("d8d0b8"), 0.8)

    # Tail (kobolds): behind the body except from behind.
    if kobold and facing == "right":
        pen.poly([(-6, -9), (-15, -3), (-14, -1), (-5, -5)], dark)
    if kobold and facing == "down":
        pen.poly([(5, -6), (12, -2), (11, 0), (4, -3)], dark)

    # Legs.
    if facing == "right":
        pen.rect(-4, -6, 4, 6, dark)
        pen.rect(1, -6, 4, 6, shade(dark, 0.1))
    else:
        pen.rect(-6, -6, 4, 6, dark)
        pen.rect(2, -6, 4, 6, dark)

    # Body.
    pen.ell(0, -13, 8, 9, body)
    if facing == "down":
        pen.ell(0, -12, 5, 6, belly)
    elif facing == "right":
        pen.ell(3.5, -12, 3.5, 5.5, belly)
    else:
        pen.ell(0, -14, 2.6, 6, dark)  # back stripe

    # Body accessories in front.
    if extra == "mel" and facing != "up":
        ax = 0 if facing == "down" else 3
        pen.poly([(ax - 5, -16), (ax + 5, -16), (ax + 6, -6), (ax - 6, -6)], hexc("efe3c8"))
    if extra == "vespera":
        for sx in (-8, 8) if facing != "right" else (0,):
            pen.poly([(sx - 3, -19), (sx, -25), (sx + 3, -19)], hexc("3a3a44"))
    if extra == "runt" and facing != "up":
        pen.line((-7, -8), (7, -6), shade(body, -0.45), 1.0)
    if extra == "kharak" and facing == "up":
        pen.poly([(-9, -21), (-12, -1), (12, -1), (9, -21)], hexc("5a1f22"))
    if extra == "hunter" and facing == "up":
        pen.rect(-2, -24, 3.6, 13, hexc("6b4a2b"))
        pen.line((-0.5, -24), (1.5, -28), hexc("d8d0b8"), 0.8)
    if kobold and facing == "up":
        pen.poly([(-1.5, -7), (1.5, -7), (1.8, -2), (-1.2, -1.6)], dark)

    # Head.
    hx = 2 if facing == "right" else 0
    hy = -26
    pen.ell(hx, hy, 7.5, 7, light if extra != "vespera" else hexc("2e2e36"))

    # Headgear and horns.
    horn = hexc("f3ede6") if extra == "rascal" else hexc("e8dcc0")
    if extra in ("rascal", "kharak"):
        big = 1.4 if extra == "kharak" else 1.0
        if facing == "right":
            pen.poly([(hx - 4, hy - 4), (hx - 8 * big, hy - 12 * big), (hx - 1, hy - 6)], shade(horn, -0.25))
            pen.poly([(hx + 1, hy - 5), (hx - 2 * big, hy - 13 * big), (hx + 4, hy - 6)], horn)
        else:
            pen.poly([(hx - 6, hy - 4), (hx - 9 * big, hy - 12 * big), (hx - 3, hy - 6)], horn)
            pen.poly([(hx + 6, hy - 4), (hx + 9 * big, hy - 12 * big), (hx + 3, hy - 6)], horn)
    if extra == "runt":
        ear = shade(body, -0.15)
        if facing == "right":
            pen.poly([(hx - 3, hy - 5), (hx - 5, hy - 11), (hx, hy - 6)], ear)
        else:
            pen.poly([(hx - 4, hy - 5), (hx - 6, hy - 11), (hx - 1, hy - 6)], ear)
            pen.poly([(hx + 4, hy - 5), (hx + 6, hy - 11), (hx + 1, hy - 6)], ear)
    if extra == "miner":
        pen.poly([(hx - 8, hy - 3), (hx - 7, hy - 8), (hx + 7, hy - 8), (hx + 8, hy - 3)], hexc("8a8a7a"))
        if facing == "down":
            pen.ell(hx, hy - 5, 2, 2, hexc("ffe27a"))
        elif facing == "right":
            pen.ell(hx + 7, hy - 5, 1.8, 2, hexc("ffe27a"))
    if extra == "hunter":
        hood = hexc("3d5a33")
        if facing == "up":
            pen.ell(hx, hy, 7.8, 7.3, hood)
        elif facing == "down":
            pen.poly([(hx - 8, hy + 1), (hx - 6, hy - 7), (hx, hy - 10), (hx + 6, hy - 7), (hx + 8, hy + 1), (hx + 5, hy - 4), (hx - 5, hy - 4)], hood)
        else:
            pen.poly([(hx - 8, hy + 3), (hx - 7, hy - 6), (hx - 1, hy - 10), (hx + 6, hy - 6), (hx + 2, hy - 4), (hx - 4, hy + 2)], hood)
    if extra == "vespera":
        gold = hexc("d8c06a")
        pen.poly([(hx - 1, hy - 7), (hx + 1, hy - 7), (hx + 3 if facing != "up" else hx + 1, hy - 14), (hx - 1, hy - 13)], hexc("b02a3a"))
        if facing == "down":
            pen.rect(hx - 5, hy - 1.5, 10, 2.2, gold)
        elif facing == "right":
            pen.rect(hx + 1, hy - 1.5, 6, 2.2, gold)
    if extra == "mel":
        scarf = hexc("d07a3a")
        pen.ell(hx, hy - 3, 8, 4.5, scarf)
        if facing == "right":
            pen.poly([(hx - 6, hy - 2), (hx - 11, hy + 4), (hx - 8, hy + 5), (hx - 4, hy)], scarf)
        if facing == "up":
            pen.ell(hx, hy, 7.6, 6.8, scarf)

    # Face: only on the side the character looks toward.
    if facing == "down":
        if kobold:
            pen.ell(hx, hy + 3, 4.2, 3, belly)
        for ex in (-3, 3):
            if extra == "vespera":
                pen.rect(hx + ex - 1.5, hy - 0.5, 3, 1.4, hexc("ffd27a"))
            else:
                pen.ell(hx + ex, hy - 1, 1.8, 1.8, EYE_WHITE)
                pen.ell(hx + ex, hy - 0.8, 1.1, 1.1, EYE_DARK)
        if kobold:
            pen.ell(hx, hy + 2.5, 0.9, 0.7, EYE_DARK)
    elif facing == "right":
        if kobold:
            pen.ell(hx + 7, hy + 2.5, 4.5, 2.8, belly)
            pen.ell(hx + 10.6, hy + 1.8, 0.8, 0.7, EYE_DARK)
        if extra == "vespera":
            pen.rect(hx + 3, hy - 0.5, 3.5, 1.4, hexc("ffd27a"))
        else:
            pen.ell(hx + 4, hy - 1.5, 1.8, 1.8, EYE_WHITE)
            pen.ell(hx + 4.6, hy - 1.3, 1.1, 1.1, EYE_DARK)
    elif extra == "rascal":
        for i in range(3):
            pen.ell(0, -19 + i * 4, 0.9, 0.9, hexc("cfc8d3"))

    # Held kit, on the leading side.
    if extra == "miner" and facing != "up":
        sx = 8 if facing == "right" else 9
        pen.line((sx - 1, -8), (sx + 2, -19), hexc("6b4a2b"), 1.4)
        pen.line((sx - 3, -19), (sx + 7, -17), hexc("9aa0a6"), 1.4)
    if extra == "hunter" and facing != "up":
        bx = 9 if facing == "right" else -10
        pen.d.arc(
            (*pen.p(bx - 4, -21), *pen.p(bx + 4, -5)),
            start=-80 if facing == "right" else 100,
            end=80 if facing == "right" else 260,
            fill=hexc("8a5a2b"),
            width=int(1.4 * pen.k * pen.unit),
        )
    if extra == "vespera" and facing != "up":
        sx = 9 if facing == "right" else 10
        pen.line((sx, -30), (sx, -1), hexc("9aa0a6"), 1.4)
        pen.poly([(sx - 2, -30), (sx, -36), (sx + 2, -30)], hexc("c8ccd0"))

    return pen.finish()


def main() -> None:
    for name, cfg in CHARACTERS.items():
        folder = OUT / name
        folder.mkdir(parents=True, exist_ok=True)
        right = draw_character(cfg, "right")
        images = {
            "down": draw_character(cfg, "down"),
            "up": draw_character(cfg, "up"),
            "right": right,
            "left": right.transpose(Image.FLIP_LEFT_RIGHT),
        }
        for facing in DIRECTIONS:
            path = folder / f"char_{name}_{facing}.png"
            images[facing].save(path)
            print("wrote", path.relative_to(ROOT))


if __name__ == "__main__":
    main()
