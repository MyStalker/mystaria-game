#!/usr/bin/env python3
"""Builds the cave art runtime derivatives from Morrie's approved source sheets.

Usage (run from anywhere; Pillow + numpy needed):
    python3 -I tools/cave_art/extract_cave_art.py <source_dir> <repo_root>

<source_dir> holds the six Roost archives unpacked side by side, one folder each:
    terrain01/  terrain02/  props01/  effects01/  effects02/  p06/
(each with its MANIFEST.json). Every source PNG is checked against its manifest SHA-256 and is
never modified. Runtime PNGs go to <repo_root>/assets/environment/cave/, cropped to their alpha,
scaled to RUNTIME_PPU image pixels per world pixel, plus cave_art_manifest.json recording the
source file, its SHA-256, the crop box and the world size and pivot of every runtime file.
"""
import hashlib
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from components import components  # noqa: E402

RUNTIME_PPU = 3  # image pixels per world pixel (a tile is 32 world px)
OUT_SUBDIR = os.path.join("assets", "environment", "cave")

# name: (archive folder, source file prefix, component index or None for whole/opaque,
#        dilation, world width, pivot (x, y as fractions of the crop), group)
# A component index refers to components() reading order (rows top to bottom, left to right).
SPRITES = {
    # Ground textures: whole opaque sheets, square, sized in world px (they repeat).
    "floor_earth": ("terrain01", "T01_", None, 0, 256, (0.5, 0.5), "ground"),
    "floor_stone": ("terrain01", "T02_", None, 0, 256, (0.5, 0.5), "ground"),
    # Wall modules (T04): row 1 stone, row 2 compacted earth.
    "wall_stone_run": ("terrain01", "T04_", 0, 6, 67, (0.5, 1.0), "wall"),
    "wall_stone_end": ("terrain01", "T04_", 1, 6, 14, (0.5, 1.0), "wall"),
    "wall_earth_run": ("terrain01", "T04_", 4, 6, 67, (0.5, 1.0), "wall"),
    "wall_earth_end": ("terrain01", "T04_", 5, 6, 14, (0.5, 1.0), "wall"),
    # Stone-to-earth north wall join (T00), stone on the left.
    "wall_join_stone_earth": ("terrain01", "T00_", 0, 6, 171, (0.5, 1.0), "wall"),
    # Floor decals (T05), flat on the ground.
    "decal_damp_stain": ("terrain02", "T05_", 2, 1, 40, (0.5, 0.5), "decal"),
    "decal_silt": ("terrain02", "T05_", 3, 1, 40, (0.5, 0.5), "decal"),
    "decal_chips": ("terrain02", "T05_", 4, 1, 34, (0.5, 0.5), "decal"),
    "decal_pebbles": ("terrain02", "T05_", 5, 1, 34, (0.5, 0.5), "decal"),
    "decal_split": ("terrain02", "T05_", 6, 1, 34, (0.5, 0.5), "decal"),
    "decal_crack": ("terrain02", "T05_", 7, 1, 34, (0.5, 0.5), "decal"),
    "decal_root": ("terrain02", "T05_", 8, 1, 34, (0.5, 0.5), "decal"),
    "decal_discolour": ("terrain02", "T05_", 9, 1, 36, (0.5, 0.5), "decal"),
    "decal_striation": ("terrain02", "T05_", 10, 1, 34, (0.5, 0.5), "decal"),
    "decal_fractured_clay": ("terrain02", "T05_", 11, 1, 34, (0.5, 0.5), "decal"),
    # Ore seams on rock (T06), one cell wide, drawn over the rock cap.
    "ore_coal": ("terrain02", "T06_", 0, 1, 32, (0.5, 0.5), "ore"),
    "ore_copper": ("terrain02", "T06_", 1, 1, 32, (0.5, 0.5), "ore"),
    "ore_speckled": ("terrain02", "T06_", 7, 1, 32, (0.5, 0.5), "ore"),
    # Wet surfaces (T07): water pool and mud.
    "pool_water": ("terrain02", "T07_", 0, 1, 78, (0.5, 0.5), "wet"),
    "pool_mud": ("terrain02", "T07_", 8, 1, 60, (0.5, 0.5), "wet"),
    "pool_mud_patch": ("terrain02", "T07_", 11, 1, 50, (0.5, 0.5), "wet"),
    # Vegetation (T08).
    "veg_grass_small": ("terrain02", "T08_", 0, 1, 16, (0.5, 0.92), "veg"),
    "veg_grass_pair": ("terrain02", "T08_", 1, 1, 24, (0.5, 0.92), "veg"),
    "veg_grass_tuft": ("terrain02", "T08_", 2, 1, 26, (0.5, 0.92), "veg"),
    "veg_flowers": ("terrain02", "T08_", 4, 1, 22, (0.5, 0.95), "veg"),
    "veg_moss": ("terrain02", "T08_", 5, 1, 28, (0.5, 0.7), "veg"),
    "veg_bracket_fungus": ("terrain02", "T08_", 7, 1, 26, (0.5, 0.8), "veg"),
    "veg_mushrooms": ("terrain02", "T08_", 8, 1, 24, (0.5, 0.95), "veg"),
    "veg_fern": ("terrain02", "T08_", 9, 1, 22, (0.5, 0.95), "veg"),
    # Props (P00, P01, P02, P05, P07): pivot = ground contact.
    "exit_frame": ("props01", "P00_", 0, 6, 38, (0.5, 0.985), "prop"),
    "wall_torch": ("props01", "P01_", 2, 6, 11, (0.5, 0.62), "light"),
    "oil_lantern": ("props01", "P01_", 3, 6, 14, (0.5, 0.97), "light"),
    "mine_frame": ("props01", "P02_", 0, 6, 54, (0.5, 0.93), "prop"),
    "mine_frame_broken": ("props01", "P02_", 1, 6, 56, (0.5, 0.9), "prop"),
    "rubble_heap": ("props01", "P02_", 2, 6, 44, (0.5, 0.85), "prop"),
    "rubble_small_a": ("props01", "P02_", 3, 6, 18, (0.5, 0.85), "prop"),
    "rubble_small_b": ("props01", "P02_", 4, 6, 22, (0.5, 0.85), "prop"),
    "collapsed_shaft": ("props01", "P05_", 0, 6, 60, (0.5, 0.88), "prop"),
    "rubble_planks": ("props01", "P05_", 2, 6, 52, (0.5, 0.85), "prop"),
    "mine_rails": ("props01", "P05_", 3, 6, 52, (0.5, 0.5), "decal"),
    "planks": ("props01", "P07_", 0, 6, 28, (0.5, 0.8), "prop"),
    "rope_coil": ("props01", "P07_", 1, 6, 18, (0.5, 0.85), "prop"),
    "pick_and_shovel": ("props01", "P07_", 2, 6, 24, (0.5, 0.9), "prop"),
    "mine_cart": ("props01", "P07_", 3, 6, 32, (0.5, 0.92), "prop"),
    "bucket": ("props01", "P07_", 4, 6, 15, (0.5, 0.95), "prop"),
    "bedroll": ("props01", "P07_", 6, 6, 30, (0.5, 0.85), "prop"),
    "crate_and_sack": ("props01", "P07_", 7, 6, 30, (0.5, 0.92), "prop"),
    "fire_pit": ("props01", "P07_", 8, 6, 30, (0.5, 0.75), "prop"),
    # Approved six-species remains (P06 replacement), each its own file.
    "remains_thornguard": ("p06", "cave_remains_thornguard", None, 0, 40, (0.5, 0.88), "remains"),
    "remains_bloomkin": ("p06", "cave_remains_bloomkin", None, 0, 22, (0.5, 0.9), "remains"),
    "remains_centaur": ("p06", "cave_remains_centaur", None, 0, 74, (0.5, 0.9), "remains"),
    "skull_mossback": ("p06", "cave_skull_mossback", None, 0, 38, (0.5, 0.9), "remains"),
    "skull_nightfox": ("p06", "cave_skull_nightfox", None, 0, 20, (0.5, 0.9), "remains"),
    "remains_nightfox": ("p06", "cave_remains_nightfox", None, 0, 40, (0.5, 0.88), "remains"),
}
# Flame frames: (archive, prefix, component indices, world height of the tallest frame).
FLAMES = {
    "flame_lantern": ("effects01", "F00_", [0, 2, 1, 3], 9),
    "flame_torch": ("effects01", "F01_", [0, 1, 2], 13),
}


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def load_manifests(src):
    files = {}
    for folder in sorted(os.listdir(src)):
        mpath = os.path.join(src, folder, "MANIFEST.json")
        if not os.path.isfile(mpath):
            continue
        data = json.load(open(mpath))
        items = data["art"] if isinstance(data, dict) else data
        for it in items:
            path = os.path.join(src, folder, it["file"])
            if sha256(path) != it["sha256"]:
                sys.exit("SHA-256 mismatch: %s" % path)
            files[(folder, it["file"])] = it["sha256"]
    return files


def find_source(files, folder, prefix):
    hits = [f for (d, f) in files if d == folder and f.startswith(prefix)]
    if len(hits) != 1:
        sys.exit("expected one source for %s/%s*, found %s" % (folder, prefix, hits))
    return hits[0]


def crop_alpha(im, box=None, pad=2):
    if box is None:
        a = np.array(im)[..., 3]
        if a.min() == 255:
            return im, (0, 0, im.width, im.height)
        ys, xs = np.nonzero(a > 8)
        box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    x0, y0, x1, y1 = [int(v) for v in box]
    x0, y0 = max(0, x0 - pad), max(0, y0 - pad)
    x1, y1 = min(im.width, x1 + pad), min(im.height, y1 + pad)
    return im.crop((x0, y0, x1, y1)), (x0, y0, x1, y1)


def main():
    src, repo = sys.argv[1], sys.argv[2]
    out_dir = os.path.join(repo, OUT_SUBDIR)
    os.makedirs(out_dir, exist_ok=True)
    files = load_manifests(src)
    manifest = {"runtime_ppu": RUNTIME_PPU, "tile_world_px": 32, "sprites": {}, "flames": {}}
    comp_cache = {}

    def comps(path, dilate):
        key = (path, dilate)
        if key not in comp_cache:
            comp_cache[key] = components(path, dilate)
        return comp_cache[key]

    for name, (folder, prefix, idx, dil, world_w, pivot, group) in SPRITES.items():
        fname = find_source(files, folder, prefix)
        path = os.path.join(src, folder, fname)
        im = Image.open(path).convert("RGBA")
        box = None if idx is None else comps(path, dil)[idx]
        if group == "ground":
            crop, box = im, (0, 0, im.width, im.height)
        else:
            crop, box = crop_alpha(im, box)
        out_w = int(round(world_w * RUNTIME_PPU))
        out_h = max(1, int(round(crop.height * out_w / crop.width)))
        rt = crop.resize((out_w, out_h), Image.LANCZOS)
        if group == "ground":
            rt = rt.convert("RGB")
        rt.save(os.path.join(out_dir, name + ".png"), optimize=True)
        manifest["sprites"][name] = {
            "file": name + ".png", "group": group,
            "source": "%s/%s" % (folder, fname), "source_sha256": files[(folder, fname)],
            "source_crop_xyxy": list(box), "image_px": [out_w, out_h],
            "world_px": [round(out_w / RUNTIME_PPU, 2), round(out_h / RUNTIME_PPU, 2)],
            "pivot": list(pivot),
        }

    for name, (folder, prefix, idxs, world_h) in FLAMES.items():
        fname = find_source(files, folder, prefix)
        path = os.path.join(src, folder, fname)
        im = Image.open(path).convert("RGBA")
        boxes = [comps(path, 6)[i] for i in idxs]
        crops = [crop_alpha(im, b)[0] for b in boxes]
        # One canvas for every frame, aligned at the bottom centre (the wick).
        cw = max(c.width for c in crops)
        ch = max(c.height for c in crops)
        scale = world_h * RUNTIME_PPU / ch
        fw, fh = int(round(cw * scale)), int(round(ch * scale))
        frames = []
        for k, c in enumerate(crops):
            canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            canvas.alpha_composite(c, ((cw - c.width) // 2, ch - c.height))
            f = canvas.resize((fw, fh), Image.LANCZOS)
            f.save(os.path.join(out_dir, "%s_%d.png" % (name, k)), optimize=True)
            frames.append("%s_%d.png" % (name, k))
        manifest["flames"][name] = {
            "frames": frames, "source": "%s/%s" % (folder, fname),
            "source_sha256": files[(folder, fname)],
            "source_crops_xyxy": [[int(v) for v in b] for b in boxes],
            "world_px": [round(fw / RUNTIME_PPU, 2), round(fh / RUNTIME_PPU, 2)], "pivot": [0.5, 0.96],
        }

    # Horizontally repeating wall-face strips: the inner part of each run module (ragged ends
    # cut off), its two ends cross-faded so the strip tiles along a wall without a hard seam.
    for style in ("stone", "earth"):
        run = Image.open(os.path.join(out_dir, "wall_%s_run.png" % style)).convert("RGBA")
        a = np.asarray(run).astype(np.float32)
        w = a.shape[1]
        inner = a[:, int(w * 0.07): int(w * 0.93)]
        k = inner.shape[1] // 4
        body = inner[:, : inner.shape[1] - k].copy()
        t = (np.arange(k, dtype=np.float32) / (k - 1))[None, :, None]
        body[:, :k] = inner[:, inner.shape[1] - k:] * (1 - t) + inner[:, :k] * t
        strip = Image.fromarray(np.clip(body + 0.5, 0, 255).astype(np.uint8), "RGBA")
        name = "wall_%s_strip" % style
        strip.save(os.path.join(out_dir, name + ".png"), optimize=True)
        base = manifest["sprites"]["wall_%s_run" % style]
        manifest["sprites"][name] = {
            "file": name + ".png", "group": "wall", "source": base["source"],
            "source_sha256": base["source_sha256"], "source_crop_xyxy": base["source_crop_xyxy"],
            "derived_from": base["file"], "image_px": [strip.width, strip.height],
            "world_px": [round(strip.width / RUNTIME_PPU, 2), round(strip.height / RUNTIME_PPU, 2)],
            "pivot": [0.0, 1.0], "note": "inner 86% of the run, ends cross-faded to repeat",
        }

    with open(os.path.join(out_dir, "cave_art_manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1, sort_keys=True)
    print("wrote %d sprites and %d flame sets to %s" % (len(manifest["sprites"]), len(manifest["flames"]), out_dir))


if __name__ == "__main__":
    main()
