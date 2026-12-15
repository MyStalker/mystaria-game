# Attic distance maps: which ones the game uses

The game reads `day/attic_sdf_<obj>_subpx.png` and `night/attic_sdf_<obj>_subpx.png`
(paths in `data/interiors/attic.tres`). They are rebuilt by code from the masks:

    python3 -I tools/art/build_interior_sdf.py data/interiors/attic.tres --write-def
    godot --headless --path . --import

The tool measures the true distance to each mask's own soft (antialiased) edge, to a fraction
of a pixel, so the glow's outline is smooth. The art pack's original `attic_sdf_<obj>.png` maps
(built from a hard, thresholded copy of each mask, which made the outline run on pixel steps)
are kept untouched next to them for reference; nothing loads them any more.

Same encoding as the art pack: 8-bit grayscale, 128 = outline, positive inside, +-64 source px
over 127 levels, linear data, lossless import, no mipmaps.

**When new masks arrive** (e.g. tighter traces from Morrie): replace the `attic_mask_<obj>.png`
files, run the two commands above, and look at `tests/capture_attic.tscn` captures. The
`_subpx` maps are derived files; re-running the tool overwrites only them. Add `--check` to see
what would change without writing anything.
