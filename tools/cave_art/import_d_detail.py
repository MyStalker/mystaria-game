#!/usr/bin/env python3
"""Imports Morrie's D-scale test art (2026-12-15) for the D demo flags (see DScaleDemo).

Usage (Pillow + numpy needed):
    python3 -I tools/cave_art/import_d_detail.py <hidetail_dir> <wide_dir> <characters_dir> <repo_root>

<hidetail_dir>   "High Detail Native Layers" unpacked: art/*.png + d_detail_manifest.json
<wide_dir>       "Wide Wall and Surfaces" unpacked: d_wall_wide_clean_face_v01.png
<characters_dir> "Rascal and Runt placeholders" unpacked: high_detail/ + sprite_manifest.json

Writes, never touching the base cave art:
- assets/environment/cave_d/*.png + cave_d_manifest.json: the high-detail textures with their
  unchanged world sizes and pivots, and image_px, so the game binds each texture's own pixels per
  world pixel instead of the base set's global 3. The two wall strips are rebuilt from the
  high-detail run modules with the same recipe as extract_cave_art.py (the supplied strips carry a
  damaged top-left patch). The stone-to-earth join is replaced by the wide clean face
  (d_wall_wide_clean_face_v01), fitted to the join's world rectangle (fit-test art).
- assets/characters_d/<character>/*.png + characters_d.json: the 384x384 four-way facings of
  Rascal and the runt with their foot pivot and one frame scale (world px per image px) that
  keeps their projected height equal to the 64x96 compatibility set.
"""
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image

D_OUT = os.path.join("assets", "environment", "cave_d")
CHAR_OUT = os.path.join("assets", "characters_d")
WIDE = "d_wall_wide_clean_face_v01.png"
CHARACTERS = ("rascal", "kobold_runt")


def alpha_height(path):
    a = np.asarray(Image.open(path).convert("RGBA"))[:, :, 3]
    rows = np.where(a.max(axis=1) > 16)[0]
    return int(rows[-1] - rows[0] + 1)


def rebuild_strip(run_path, out_path):
    a = np.asarray(Image.open(run_path).convert("RGBA")).astype(np.float32)
    w = a.shape[1]
    inner = a[:, int(w * 0.07): int(w * 0.93)]
    k = inner.shape[1] // 4
    body = inner[:, : inner.shape[1] - k].copy()
    t = (np.arange(k, dtype=np.float32) / (k - 1))[None, :, None]
    body[:, :k] = inner[:, inner.shape[1] - k:] * (1 - t) + inner[:, :k] * t
    strip = Image.fromarray(np.clip(body + 0.5, 0, 255).astype(np.uint8), "RGBA")
    strip.save(out_path, optimize=True)
    return strip.size


def main():
    if len(sys.argv) != 5:
        print(__doc__)
        sys.exit(2)
    hidetail, wide, chars, repo = sys.argv[1:]
    out = os.path.join(repo, D_OUT)
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(hidetail, "d_detail_manifest.json")) as f:
        src = json.load(f)
    manifest = {
        "note": "D-scale demo textures (Morrie, 2026-12-15). World sizes and pivots match the base "
                "cave set; bind scale per texture from image_px / world_px.",
        "provenance": src.get("provenance", ""),
        "sprites": {}, "flames": {},
    }
    for name, e in src["textures"].items():
        e = dict(e)
        dst = os.path.join(out, e["file"])
        if name in ("wall_stone_strip", "wall_earth_strip"):
            style = name.split("_")[1]
            size = rebuild_strip(os.path.join(hidetail, "art", "wall_%s_run.png" % style), dst)
            e["image_px"] = list(size)
            e["note"] = ("rebuilt from the high-detail run module (inner 86%, ends cross-faded); "
                         "the supplied strip had a damaged top-left patch")
        else:
            shutil.copyfile(os.path.join(hidetail, "art", e["file"]), dst)
        manifest["sprites"][name] = e
    for name, e in src.get("flames", {}).items():
        for frame in e["frames"]:
            shutil.copyfile(os.path.join(hidetail, "art", frame), os.path.join(out, frame))
        manifest["flames"][name] = dict(e)
    # The wide clean face stands in for the stone-to-earth join (stone left, earth right), fitted
    # to the join's world rectangle and baseline.
    join = manifest["sprites"]["wall_join_stone_earth"]
    shutil.copyfile(os.path.join(wide, WIDE), os.path.join(out, WIDE))
    im = Image.open(os.path.join(wide, WIDE))
    manifest["sprites"]["wall_join_stone_earth"] = {
        "file": WIDE, "group": "wall", "image_px": list(im.size),
        "world_px": [join["world_px"][0], round(join["world_px"][0] * im.size[1] / im.size[0], 2)],
        "pivot": [0.5, 1.0],
        "note": "D wide clean face v01 (Wide Wall and Surfaces), fit-test art in place of the T00 join",
        "replaces": join["file"],
    }
    with open(os.path.join(out, "cave_d_manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1, sort_keys=True)
    print("wrote %d D textures and %d flame sets to %s" % (len(manifest["sprites"]), len(manifest["flames"]), out))

    # Characters.
    with open(os.path.join(chars, "sprite_manifest.json")) as f:
        cm = json.load(f)
    cout = os.path.join(repo, CHAR_OUT)
    chars_out = {"note": "D demo four-way placeholders (Morrie, 2026-12-15): not final art.",
                 "pixels_per_world_px_preview": 2, "characters": {}}
    for fam in cm["families"]:
        char = next((c for c in CHARACTERS if fam["id"].startswith("char_%s_" % c)), None)
        if char is None:
            continue
        os.makedirs(os.path.join(cout, char), exist_ok=True)
        det = fam["detail"]
        prev = fam["preview"]
        dst = os.path.join(cout, char, os.path.basename(det["file"]))
        shutil.copyfile(os.path.join(chars, det["file"]), dst)
        # Frame scale from the projected height of the compatibility set (2 image px per world px).
        k = (alpha_height(os.path.join(chars, prev["file"])) / 2.0) / alpha_height(os.path.join(chars, det["file"]))
        entry = chars_out["characters"].setdefault(char, {"facings": {}, "feet_px": det["feet"],
                                                         "size_px": det["size"], "scales": []})
        entry["facings"][fam["facing"]] = "%s/%s" % (char, os.path.basename(det["file"]))
        entry["scales"].append(k)
    for char, entry in chars_out["characters"].items():
        entry["world_per_px"] = round(sum(entry["scales"]) / len(entry["scales"]), 5)
        del entry["scales"]
    with open(os.path.join(cout, "characters_d.json"), "w") as f:
        json.dump(chars_out, f, indent=1, sort_keys=True)
    print("wrote %s" % ", ".join("%s (%.4f world px per image px)" % (c, e["world_per_px"])
                                 for c, e in chars_out["characters"].items()))


if __name__ == "__main__":
    main()
