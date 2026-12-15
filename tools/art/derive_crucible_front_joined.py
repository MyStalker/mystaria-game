"""Derive smelt_crucible_foreground_joined.png from the approved crucible front.

The approved front piece ends its rim in two "horns" at the back corners; the approved rear
piece is the back half of a taller, straighter pot. Drawn together they read as two rims. The
smelting view now squashes and widens the rear (UiTokens.SMELT_CRUCIBLE_REAR_FIT) so its back
rim continues the front's rim, and this script fades the horn tips out where the rear's rim lies
behind them, so the two rims join into one ring. The originals are never overwritten.

Run from the repo root:  python3 -I tools/art/derive_crucible_front_joined.py
Keep FIT in step with UiTokens.SMELT_CRUCIBLE_REAR_FIT (scale x, scale y, offset x, offset y
in the 1312x1199 crucible canvas).
"""
import os
import numpy as np
from PIL import Image, ImageFilter

DIR = "assets/ui/smelting/"
FRONT = DIR + "smelt_crucible_foreground_full_canvas.png"
REAR = DIR + "smelt_crucible_rear_alpha_candidate_full_canvas.png"
OUT = DIR + "smelt_crucible_foreground_joined.png"
FIT = (1.035, 0.706, -17.0, -64.0)
# Only the horn tips are faded: left of TIP_LEFT_X or right of TIP_RIGHT_X, above TIP_BOTTOM_Y.
TIP_LEFT_X, TIP_RIGHT_X, TIP_BOTTOM_Y = 310, 1000, 90
GROW, BLUR, GAIN = 5, 8.0, 2.4


def main() -> None:
    front = Image.open(FRONT).convert("RGBA")
    rear = Image.open(REAR).convert("RGBA")
    sx, sy, ox, oy = FIT
    w, h = front.size
    scaled = rear.resize((round(w * sx), round(h * sy)), Image.LANCZOS)
    pad = 400
    big = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
    big.alpha_composite(scaled, (round(pad + ox), round(pad + oy)))
    rear_a = np.asarray(big.crop((pad, pad, pad + w, pad + h)))[:, :, 3].astype(float) / 255.0
    yy, xx = np.mgrid[0:h, 0:w]
    tips = ((xx < TIP_LEFT_X) | (xx > TIP_RIGHT_X)) & (yy < TIP_BOTTOM_Y)
    mask = np.where(tips, rear_a, 0.0)
    m_img = Image.fromarray((mask * 255).astype(np.uint8))
    m_img = m_img.filter(ImageFilter.MaxFilter(GROW)).filter(ImageFilter.GaussianBlur(BLUR))
    fade = np.clip(np.asarray(m_img).astype(float) / 255.0 * GAIN, 0.0, 1.0)
    px = np.asarray(front).copy()
    px[:, :, 3] = (px[:, :, 3] * (1.0 - fade)).astype(np.uint8)
    Image.fromarray(px).save(OUT)
    print("wrote", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
