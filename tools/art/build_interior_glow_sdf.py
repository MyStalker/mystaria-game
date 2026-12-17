"""Build glow-outline distance maps for interior objects that sit partly behind props.

Why (Stalker, 2026-12-17): the attic chest passes behind the coal bucket and the sack, and the
furnace behind the coal bucket and shovel. The click masks (and so their distance maps) only
cover what is visible, so the hover glow stopped at those props. This tool takes each named
object's whole painted silhouette (its layer's alpha, stretched into the layer's canvas rect,
exactly as InteriorView draws it), unions it with the click mask, and writes a distance map of
the parts of that silhouette that are covered by the room's front props (foreground_clutter and
foreground_rocks; never parts covered by another clickable object such as the chest in front of
the bellows), and writes a distance map of that outline beside the click mask:
    .../<name>_glowmask_<obj>.png   the union mask (for inspection)
    .../<name>_glowsdf_<obj>_subpx.png   same encoding as build_interior_sdf.py
Clicks keep using the visible masks; only the glow uses these.

    python3 -I tools/art/build_interior_glow_sdf.py data/interiors/attic.tres storage smelting
    godot --headless --path . --import
"""
import os
import re
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_interior_sdf as sdf  # noqa: E402


PROPS = ["foreground_clutter", "foreground_rocks"]  # full-canvas front layers with no hotspot


def layer_blocks(text):
    """{(variant, hotspot): (layer res path, rect)} from the .tres's layer sub_resources."""
    out = {}
    for block in re.split(r"\n(?=\[)", text):
        m_path = re.search(r'^path = "(res://[^"]+/layers/(\w+)/[^"]+\.png)"', block, re.M)
        m_rect = re.search(r"^rect = Rect2\(([^)]*)\)", block, re.M)
        m_hot = re.search(r"^hotspot = &\"(\w+)\"", block, re.M)
        if m_path and m_rect and m_hot:
            rect = [float(x) for x in m_rect.group(1).split(",")]
            out[(m_path.group(2), m_hot.group(1))] = (m_path.group(1), rect)
    return out


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    def_path, objs = sys.argv[1], sys.argv[2:]
    root = sdf.repo_root(def_path)
    text = open(def_path, encoding="utf-8").read()
    masks, rng = sdf.read_def(text)
    layers = layer_blocks(text)
    for mask_res in masks:
        m = re.search(r"/(\w+)/(\w+)_mask_(\w+)\.png$", mask_res)
        variant, name, obj = m.group(1), m.group(2), m.group(3)
        if obj not in objs:
            continue
        hit = sdf.load_mask(sdf.res_to_fs(root, mask_res))
        h, w = hit.shape
        lres, rect = layers[(variant, obj)]
        alpha = Image.open(sdf.res_to_fs(root, lres)).getchannel("A")
        x, y, rw, rh = rect
        alpha = alpha.resize((int(round(rw)), int(round(rh))), Image.LANCZOS)
        canvas = Image.new("L", (w, h), 0)
        canvas.paste(alpha, (int(round(x)), int(round(y))))
        whole = np.asarray(canvas, dtype=np.float32) / 255.0
        props = np.zeros_like(whole)
        for pid in PROPS:
            pres = lres.rsplit("/", 1)[0] + "/" + pid + ".png"
            pa = np.asarray(Image.open(sdf.res_to_fs(root, pres)).getchannel("A"), dtype=np.float32) / 255.0
            props = np.maximum(props, pa)
        full = np.maximum(np.minimum(whole, props), hit)
        head = mask_res.rsplit("/", 1)[0]
        mask_out = "%s/%s_glowmask_%s.png" % (head, name, obj)
        sdf_out = "%s/%s_glowsdf_%s%s.png" % (head, name, obj, sdf.SUFFIX)
        Image.fromarray(np.round(full * 255).astype(np.uint8), "L").save(sdf.res_to_fs(root, mask_out), optimize=True)
        enc = sdf.encode(sdf.build_sdf(full, rng), rng)
        Image.fromarray(enc, "L").save(sdf.res_to_fs(root, sdf_out), optimize=True)
        added = int(((full >= 0.5) & (hit < 0.5)).sum())
        print("%s %s: +%d px behind props -> %s" % (variant, obj, added, sdf_out))


if __name__ == "__main__":
    main()
