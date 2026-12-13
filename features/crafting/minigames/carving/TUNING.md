# Carving (fireless): tuning notes

Settings: `data/config/crafting/carving.tres` (`CarvingConfig`). Tool speed and wear on Trufula come
from `materials.tres` (`tool_speed_on`, `tool_wear_on`: Boughsteel 0.5 speed, 4x wear; Adamantite 1.0,
1x); tool durability from `tools.tres` (`crafting_tool_durability`: 100 per carving tool copy).

## How it plays

The Trufula blank (120 x 30 cells) sits in the bench clamp with the target outline drawn over it. Three
tools, switched freely (1 / 2 / 3 or the tool tray):

| Tool | What it does | Grade changes (never the best score) |
|---|---|---|
| Saw | Hold the left button to grab the handle; the blade locks to its line and back-and-forth strokes run the kerf along it. Lumps cut free of the shape fall off. Before grabbing, the tool turns toward the way it is moved; Shift moves it without turning; Q / E / wheel turn it. | Kerf half width 0.75 (best) to 1.05 (worst) cells; bite 0.42 to 0.28 cells of kerf per cell of stroke |
| Chisel | Aim, hold the left button or Space to charge the hammer (the assembly swing), let go in the green: an oval chip comes off in front of the edge along the chisel. Overcharged blows shake it off its mark. | Chip length 12 to 9 cells; hammer sweet spot ±0.10 to ±0.07 (times the forge tolerance) |
| File | Hold the left button and stroke along the face; every exposed cell under it loses a thin layer. Moving across while filing takes the face deeper. | Bite 0.065 to 0.042 per cell of stroke |

All three multiply by the tool's speed on the workpiece (0.5 for Boughsteel on Trufula). Strokes count up
to 90 cells per second; faster jiggling does nothing more.

## Wear

Wear is charged per cell of material a tool takes out (saw 0.07, chisel 0.06, file 0.07 units per cell),
times the workpiece's wear table. Lumps that fall away cost nothing. Because wear follows material removed,
the half-speed Boughsteel tools wear exactly 4x per cell, not 8x (tested).

Calibration with the demo kit (4 Boughsteel copies of each, grade C), one haft:

| Player | Saw | Chisel | File |
|---|---|---|---|
| Perfect (saw + file) | 1.65 copies | 0 | 0.8 |
| Typical (saw + chisel + file) | under 2 | under 2 | under 2 |
| Chiseller (heavy chisel use) | 1.7 | 1.4 | 0.65 |

Every scripted player finishes with at least two whole copies of each tool left.

## Scoring

Precision compares the piece with the outline, averaged over the outline's cells so it reads as "cells
deep": waste left on is free to 0.12 and costs everything at 2.0; overcut (wood gone inside the outline,
never recoverable) is free to 0.04 and costs everything at 0.9. Score split 0.3 speed / 0.7 precision, par
90 s (recipe).

F routes: the haft cut into two sizeable pieces (`severed`, immediately), finishing with more than 1.2 cells
of overcut on average (`overcut`), timeout (par x 3).

Results of the scripted players (`tests/unit/test_crafting_carving.gd`):

- Perfect: 100 with the C kit on Low stations (68 s) and with the S kit on High (52 s); half speed scores
  the same.
- Typical: about 76 with the C kit, 79 with the S kit (6 seeds each). The kit gap is smaller than the
  "B against a high A" starting target: most of the typical player's loss is aim error, which no kit grade
  changes. Widening it would mean grade-dependent visible sway on the saw or file; left for the integration
  pass to decide.

## Putting work down

"Put it down for later" (and running out of every carving tool) suspends the step: the cells, totals and
tool in hand are saved in the workpiece and come back exactly (one byte per cell), and the clock counts the
earlier sitting.

## Placeholders

Art is drawn in code (blank, outline, clamp, tools, shavings, falling lumps). Sounds are synthesised by
`tools/generate_carving_audio.py` into `cues/` (`carve_saw`, `carve_chisel`, `carve_file`, `carve_chunk`,
`carve_select`); a breaking tool plays the shared `craft_tool_break`. Chisel blows are pitched by the
workpiece material (`play_impact`).

## Integration calibration (December 13)

- `tool_sway_cells_worst` 1.2, `tool_sway_cycle_seconds` 2.4: a tool in hand wobbles in a slow,
  drawn figure eight while it is placed, up to 1.2 cells with the crudest (grade C) tool and not
  at all with grade S. The saw and file land where the wobble is when grabbed, the chisel where it
  is when struck. A perfect player steers exactly against it; the typical player reacts
  `typical_sway_lag_seconds` (0.3 s) late. Result: perfect still 100 with either kit; typical
  about 63 (B) with the C kit against 80 (A) with the S kit, where it was 77 against 80.
