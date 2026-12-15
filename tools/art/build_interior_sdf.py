"""Rebuild an illustrated interior's signed distance maps with sub-pixel accuracy.

Why: the art pack's attic_sdf_<obj>.png maps were built from a thresholded (hard) copy of each
mask, so distances jump straight from -1 to +1 px across the outline and the glow's rim runs on
pixel stairs. This tool measures the distance to the mask's own soft (antialiased) edge instead:
it upsamples the mask bilinearly, finds the 50% coverage crossing to a fraction of a pixel, and
stores the true Euclidean distance to that line.

Output encoding is exactly the art pack's (ART_NOTES.md, interior_glow.gdshader, InteriorHitMap):
8-bit grayscale PNG, one value per source pixel centre, 128 at the outline, positive inside,
value = round(128 + d * 127 / range), clamped to 0..255, range = the interior's sdf_range_px
(64 source px for the attic). Inside/outside is decided by the mask pixel itself (>= 50%), the
same test InteriorHitMap.is_inside uses, so clicks and glow agree.

It never overwrites the art pack's PNGs: each mask .../<name>_mask_<obj>.png gets a new file
.../<name>_sdf_<obj>_subpx.png next to it (re-running replaces only those _subpx files).

Re-run it whenever the masks change (e.g. when Morrie delivers tighter masks), then re-import:
    python3 -I tools/art/build_interior_sdf.py data/interiors/attic.tres --write-def
    godot --headless --path . --import
The masks to process are read from the interior definition (every hotspot's `masks` entry, day
and night); --write-def points the definition's `sdfs` entries at the new files. Add --check to
compare against the existing maps without writing anything.
"""
import argparse
import os
import re
import sys

import numpy as np
from PIL import Image

SUFFIX = "_subpx"
SUPERSAMPLE = 4  # crossings are searched on a 4x bilinear copy of the mask


def repo_root(def_path):
    d = os.path.dirname(os.path.abspath(def_path))
    while d != os.path.dirname(d):
        if os.path.exists(os.path.join(d, "project.godot")):
            return d
        d = os.path.dirname(d)
    sys.exit("no project.godot above " + def_path)


def res_to_fs(root, res):
    return os.path.join(root, res[len("res://"):])


def sdf_res_for(mask_res):
    head, name = mask_res.rsplit("/", 1)
    if "_mask_" not in name or not name.endswith(".png"):
        sys.exit("unexpected mask name " + mask_res)
    return head + "/" + name.replace("_mask_", "_sdf_")[:-4] + SUFFIX + ".png"


def read_def(text):
    """(mask res paths, sdf_range) from an InteriorDef .tres."""
    masks = []
    for block in re.findall(r"^masks = \{(.*)\}$", text, re.M):
        masks += re.findall(r'"(res://[^"]+)"', block)
    m = re.search(r"^sdf_range_px = ([0-9.]+)$", text, re.M)
    return masks, float(m.group(1)) if m else 64.0


def load_mask(path):
    im = Image.open(path)
    arr = np.asarray(im)
    if arr.ndim == 3:
        arr = arr[..., 0]  # art pack: use the red channel
    if arr.dtype != np.uint8:
        sys.exit("mask must be 8-bit: " + path)
    return arr.astype(np.float32) / 255.0


def bilinear_upsample(m, ss):
    """Samples the mask's bilinear interpolant (pixel centres at i + 0.5) on an ss-times grid."""
    h, w = m.shape
    sx = (np.arange(w * ss, dtype=np.float32) + 0.5) / ss - 0.5
    sy = (np.arange(h * ss, dtype=np.float32) + 0.5) / ss - 0.5
    sx = np.clip(sx, 0, w - 1)
    sy = np.clip(sy, 0, h - 1)
    x0 = np.floor(sx).astype(int); y0 = np.floor(sy).astype(int)
    x1 = np.minimum(x0 + 1, w - 1); y1 = np.minimum(y0 + 1, h - 1)
    tx = (sx - x0)[None, :]; ty = (sy - y0)[:, None]
    top = m[y0][:, x0] * (1 - tx) + m[y0][:, x1] * tx
    bot = m[y1][:, x0] * (1 - tx) + m[y1][:, x1] * tx
    return top * (1 - ty) + bot * ty


def crossings(m, ss):
    """Points (source px, x/y) where the mask's interpolated coverage crosses 0.5."""
    big = bilinear_upsample(m, ss)
    inside = big >= 0.5
    pts = []
    a, b = big[:, :-1], big[:, 1:]
    yy, xx = np.nonzero(inside[:, :-1] != inside[:, 1:])
    t = (0.5 - a[yy, xx]) / (b[yy, xx] - a[yy, xx])
    pts.append(np.stack([(xx + 0.5 + t) / ss, (yy + 0.5) / ss], 1))
    a, b = big[:-1, :], big[1:, :]
    yy, xx = np.nonzero(inside[:-1, :] != inside[1:, :])
    t = (0.5 - a[yy, xx]) / (b[yy, xx] - a[yy, xx])
    pts.append(np.stack([(xx + 0.5) / ss, (yy + 0.5 + t) / ss], 1))
    return np.concatenate(pts).astype(np.float64)


def nearest_distance(pts, h, w, reach):
    """Euclidean distance from every pixel centre to the nearest point, exact within 2 px of the
    outline (local search) and propagated outwards by jump flooding; capped at `reach`."""
    n = h * w
    best = np.full(n, np.inf)
    seed = np.full((n, 2), np.nan)
    if len(pts) == 0:
        return np.full((h, w), np.inf)
    cx = np.floor(pts[:, 0]).astype(int)
    cy = np.floor(pts[:, 1]).astype(int)
    idx_all, d2_all, p_all = [], [], []
    for oy in range(-2, 3):
        for ox in range(-2, 3):
            px, py = cx + ox, cy + oy
            ok = (px >= 0) & (py >= 0) & (px < w) & (py < h)
            d2 = (px[ok] + 0.5 - pts[ok, 0]) ** 2 + (py[ok] + 0.5 - pts[ok, 1]) ** 2
            idx_all.append(py[ok] * w + px[ok]); d2_all.append(d2); p_all.append(pts[ok])
    idx = np.concatenate(idx_all); d2 = np.concatenate(d2_all); pp = np.concatenate(p_all)
    order = np.lexsort((d2, idx))
    idx, d2, pp = idx[order], d2[order], pp[order]
    first = np.unique(idx, return_index=True)[1]
    best[idx[first]] = d2[first]
    seed[idx[first]] = pp[first]
    best = best.reshape(h, w); seed = seed.reshape(h, w, 2)
    gy, gx = np.mgrid[0:h, 0:w].astype(np.float64) + 0.5
    steps = []
    k = 1
    while k < reach:
        k *= 2
    while k >= 1:
        steps.append(k); k //= 2
    steps += [2, 1]
    for k in steps:
        for oy in (-k, 0, k):
            for ox in (-k, 0, k):
                if (ox == 0 and oy == 0) or abs(ox) >= w or abs(oy) >= h:
                    continue
                # candidate seed from the neighbour at (x + ox, y + oy)
                cand = np.full((h, w, 2), np.nan)
                ys0, ys1 = max(0, -oy), min(h, h - oy)
                xs0, xs1 = max(0, -ox), min(w, w - ox)
                cand[ys0:ys1, xs0:xs1] = seed[ys0 + oy:ys1 + oy, xs0 + ox:xs1 + ox]
                d = (gx - cand[..., 0]) ** 2 + (gy - cand[..., 1]) ** 2
                better = d < best  # NaN compares False
                best[better] = d[better]
                seed[better] = cand[better]
    return np.sqrt(best)


def build_sdf(mask, rng):
    """Signed distance (source px, + inside) to the mask's 50% line, clamped to +-(rng + 1)."""
    H, W = mask.shape
    inside = mask >= 0.5
    pad = int(rng) + 4
    ys, xs = np.nonzero((mask > 0.0) & (mask < 1.0) | inside)
    out = np.where(inside, rng + 1.0, -(rng + 1.0))
    if len(xs) == 0:
        return out
    x0, y0 = max(xs.min() - pad, 0), max(ys.min() - pad, 0)
    x1, y1 = min(xs.max() + pad + 1, W), min(ys.max() + pad + 1, H)
    sub = mask[y0:y1, x0:x1]
    pts = crossings(sub, SUPERSAMPLE)
    dist = nearest_distance(pts, *sub.shape, reach=rng + 2)
    signed = np.where(sub >= 0.5, dist, -dist)
    out[y0:y1, x0:x1] = np.clip(signed, -(rng + 1.0), rng + 1.0)
    return out


def encode(d, rng):
    return np.clip(np.round(128.0 + d * 127.0 / rng), 0, 255).astype(np.uint8)


def decode(v, rng):
    return (v.astype(np.float32) - 128.0) * rng / 127.0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("definition", help="interior .tres, e.g. data/interiors/attic.tres")
    ap.add_argument("--write-def", action="store_true", help="point the definition's sdfs at the new files")
    ap.add_argument("--check", action="store_true", help="report only, write nothing")
    args = ap.parse_args()
    root = repo_root(args.definition)
    text = open(args.definition, encoding="utf-8").read()
    masks, rng = read_def(text)
    if not masks:
        sys.exit("no masks found in " + args.definition)
    for mask_res in masks:
        out_res = sdf_res_for(mask_res)
        out_fs = res_to_fs(root, out_res)
        assert out_fs.endswith(SUFFIX + ".png")  # never touch the art pack's own maps
        mask = load_mask(res_to_fs(root, mask_res))
        d = build_sdf(mask, rng)
        enc = encode(d, rng)
        # edge check: how many distinct levels the outline's own pixels use (stairs use ~2)
        edge = (mask > 0.02) & (mask < 0.98)
        levels = len(np.unique(enc[edge]))
        old_fs = res_to_fs(root, out_res.replace(SUFFIX, ""))
        diff = ""
        if os.path.exists(old_fs):
            old = decode(np.asarray(Image.open(old_fs).convert("L")), rng)
            near = np.abs(decode(enc, rng)) < 8
            diff = " | vs old within 8px: mean |delta| %.2f px" % np.abs(old[near] - decode(enc, rng)[near]).mean()
        print("%s -> %s  (%d edge levels%s)" % (mask_res, out_res, levels, diff))
        if not args.check:
            Image.fromarray(enc, "L").save(out_fs, optimize=True)
    if args.write_def and not args.check:
        def repl(m):
            line = m.group(0)
            return re.sub(r'"(res://[^"]+)_sdf_([^"/]+?)(%s)?\.png"' % SUFFIX,
                          lambda q: '"%s_sdf_%s%s.png"' % (q.group(1), q.group(2), SUFFIX), line)
        new = re.sub(r"^sdfs = \{.*\}$", repl, text, flags=re.M)
        if new != text:
            open(args.definition, "w", encoding="utf-8").write(new)
            print("updated", args.definition)


if __name__ == "__main__":
    main()
