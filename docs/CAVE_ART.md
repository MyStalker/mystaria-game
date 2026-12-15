# Painted cave (walkable demo v0)

Morrie's approved cave environment art, drawn over the generated underground cave. The cave
generator, terrain, digging, collision, pathing, the exit and Rascal's controls are unchanged:
everything here is presentation and can be switched off.

## Run it

1. Open the project in Godot 4.7.2 (the editor imports the new PNGs on first open).
2. Run the main scene with these arguments (Project > Project Settings > Editor > Run > Main Run
   Args, or from a terminal):

   ```
   godot --path . -- --seed=12345 --peaceful
   ```

   - `--seed=N` repeats a cave exactly (12345 and 777 are the two checked seeds).
   - `--peaceful` turns off wandering enemies for a quiet walk.
   - `--classic-cave` shows the old tile art for comparison.
   - `--classic-ore` draws coal with the old boulder sprite on every coal cell (the A control
     for Morrie's ore pilot) instead of the face seam.
   - F9 rolls a new cave in game, as before.
3. Walk with WASD, Shift to sprint. The exit is the painted timber frame with the oil lantern;
   press E there to leave.

The Windows build is made on Kratos from this branch (Project > Export > Windows Desktop). The
export preset now includes `assets/environment/cave/*.json`, which the art needs.

## What is in the cave

| Goal | How it shows |
| --- | --- |
| Repeatable seed | `CaveDressingPlan` seeds its random numbers from the cave seed only, so a seed dresses the same way every time. |
| Stone to earth bend | The floor and wall faces blend between Terrain 01 (stone) and Terrain 02 (earth) by how much earth is in the rock nearby; the T00 join piece is used where a wall run changes from earth to stone. |
| Side alcove and damp pool bank | The side room nearest the start gets the pool, mud, damp stains, moss, ferns and fungus. |
| Worked tunnel and collapsed shaft | The route room closest to half way gets the collapsed shaft, mine frames, rubble, rails, the mine cart and tools. |
| Painted exit | The exit door draws the painted timber frame; the oil lantern hangs beside it. |
| One torch with light | A wall torch 2 to 7 cells from the start, with an animated flame and a flickering light that casts shadows from the rock. A second warm light comes from the exit lantern. |
| Remains | One of the six approved P06 species (thornguard, bloomkin, centaur, nightfox, mossback skull, nightfox skull) in a sealed pocket or a quiet side room. |

Other side rooms get a small kobold camp (bedroll, fire pit, crate, rope) or dry floor detail.

## How it works

- `features/cave_art/cave_art_feature.gd`: runs only in the underground world. Builds the plan,
  adds the ground, wall and decal layers to the TerrainView, the props and lights to World/Props,
  a dim CanvasModulate, and gives the exit door its frame.
- `cave_ground_view.gd` + `cave_ground.gdshader`: one quad that paints the floor and rock tops
  from a small per-cell texture; it updates when a cell is dug or collapses.
- `cave_wall_view.gd`: the far-wall faces (rock with open floor below), drawn from a seamless
  strip of each terrain, with end pieces and ore overlays for iron and tungsten (and for coal
  with `--classic-ore`). A stone/earth switch too short for the T00 join is blended over half a
  cell each side instead of a hard seam.
- `cave_ore_face_view.gd`: the coal seam (Morrie's T06 crop, `assets/environment/cave/ore/`)
  laid over the face of exposed `coal_ore_rock` only, never the rock top, floor or a hidden vein.
  Stamps sit on a world-anchored grid, so a run reads as one seam, nothing moves on reload, and
  mining one cell takes away only that face's pieces. Coal still mines and drops as before.
- Lighting (torches, the lantern, rock and actor shadows, sight needing light) is its own
  feature: see `docs/LIGHTING.md`.
- `cave_decal_view.gd`, `cave_light.gd`, `cave_dressing_plan.gd`, `cave_art_library.gd`.
- `world/terrain_view.gd` gained `hide_tile_art()`: painted terrain tiles keep their collision
  but draw nothing, so the painted layers show instead. Tiles the art does not cover (rubble,
  supports, plants and so on) keep their old art.

## Source art

Unzipped outside the repo; every PNG matched the SHA-256 in its zip's MANIFEST.json. The sources
are unchanged; `tools/cave_art/extract_cave_art.py` checks those hashes, cuts each piece out and
writes downscaled runtime copies (3 pixels per world pixel) plus `cave_art_manifest.json`, which
records the source sheet, its hash and the crop box for every sprite.

```
python3 tools/cave_art/extract_cave_art.py <folder with the six unzipped packs> .
```

## Checks

- `tests/unit/test_cave_art.gd`: every sprite loads, a seed dresses identically twice, the demo
  landmarks exist on seeds 12345 and 777, props keep 2 cells clear of the start and ladder and 3
  of the exit, painted and classic runs of a seed have identical terrain and tile collision, the
  route from start to exit is open, props add no collision, and the lights and exit frame exist.
- `tests/capture_cave_art.tscn`: screenshots at gameplay zoom of each landmark:
  `xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/capture_cave_art.tscn -- --seeds=12345,777 --out=/tmp/cave`

## Known issues (v0)

- Short earth/stone switches are blended, not given a proper join piece.
- Coal exposed only from the side or from above (no face) shows nothing until a face opens.
- Outer (convex) rock corners have no dedicated art; they show the plain rock top.
- Props are flat pictures with no collision, so Rascal walks through the mine cart and crates.
- Remembered (fogged) areas show the current painted floor, not a frozen copy.
- Prop anchors were set by eye from the sheets; a few may sit a few pixels high or low.
