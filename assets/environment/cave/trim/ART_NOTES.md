# Dirt wall trim (Morrie, December 15-16, 2026)

- `dirt_wall_lip_v01.png` (2172 x 158): straight painted boundary from "Mystaria D Cave - Wide Wall
  and Surfaces". Its middle is mirror-repeated in code so long banks never restart cell by cell.
- `dirt_wall_outer_corner_v01.png` (566 x 545) and `dirt_wall_inner_corner_v01.png` (582 x 542):
  the convex and concave elbows from "Mystaria D Dirt Wall - Inner and Outer Trim Corners".

Drawn by `features/cave_art/cave_wall_trim_view.gd` along the exposed edge of earth rock tops, at
2.4 world px (about 7 screen px at 1080p and the default zoom), elbows mirrored so the pale edge
stays on the cap side. Try other widths with `-- --trim-px=N`; hide it with `-- --no-trim`.
Captures: `tests/capture_dirt_corners.tscn`. The rest of the D-scale pack (upper cap material, wide
face) is not used here.
