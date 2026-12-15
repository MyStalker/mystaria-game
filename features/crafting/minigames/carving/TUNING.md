# Carving (fireless): tuning notes

Settings: `data/config/crafting/carving.tres` (`CarvingConfig`). Tool speed and wear on Trufula come
from `materials.tres` (`tool_speed_on`, `tool_wear_on`: Boughsteel 0.5 speed, 4x wear; Adamantite 1.0,
1x); tool durability from `tools.tres` (`crafting_tool_durability`: 100 per carving tool copy).

## How it plays

The Trufula log (120 x 30 cells, rounded off: see "The log" below) sits in the bench clamp with the target
outline drawn over it. It has two working faces, side and top (Ctrl + Q / E or "Turn the work" turns it a quarter
turn at once; R before R4), each with its own grid and outline. Three tools, switched freely (1 / 2 / 3 or the
tool bar buttons; spares in the tool tray):

| Tool | What it does | Grade changes (never the best score) |
|---|---|---|
| Saw | Hold the left button to grab the handle; the blade locks to its line and back-and-forth strokes run the kerf along it. Lumps cut free of the shape fall off. Before grabbing, Q / E turn it (tap: `rotate_step_degrees` 4, hold: `rotate_hold_degrees_per_second` 90 after `rotate_hold_delay_seconds` 0.18); the mouse only moves it (R4). | Kerf half width 0.75 (best) to 1.05 (worst) cells; bite 0.42 to 0.28 cells of kerf per cell of stroke |
| Chisel | Aim, hold the left button or Space to charge the hammer (the assembly swing), let go in the green: an oval chip comes off in front of the edge along the chisel. Overcharged blows shake it off its mark. | Chip length 12 to 9 cells; hammer sweet spot ±0.10 to ±0.07 (times the forge tolerance) |
| File | Hold the left button and stroke along the face; every exposed cell under it loses a thin layer. Moving across while filing takes the face deeper. | Bite 0.065 to 0.042 per cell of stroke |

All three multiply by the tool's speed on the workpiece (0.5 for Boughsteel on Trufula). Strokes count up
to 90 cells per second; faster jiggling does nothing more.

## Wear

Wear is charged per cell of material a tool takes out (saw 0.035, chisel 0.03, file 0.035 units per cell;
halved in R3 when the second face doubled the wood taken out, so a haft still costs about the same tools),
times the workpiece's wear table. Lumps that fall away cost nothing. Because wear follows material removed,
the half-speed Boughsteel tools wear exactly 4x per cell, not 8x (tested).

Calibration with the demo kit (4 Boughsteel copies of each, grade C), one haft, both faces (R3):

| Player | Saw | Chisel | File |
|---|---|---|---|
| Perfect (saw + file) | 1.4 copies | 0 | 0.75 |
| Typical (saw + chisel + file) | about 1.45 | about 0.9 | about 0.8 |
| Chiseller (heavy chisel use) | 1.2 | 1.55 | 0.4 |

Every scripted player finishes with at least two whole copies of each tool left.

## Scoring

Precision compares the piece with the outlines of both faces, averaged over both outlines' cells so it reads
as "cells deep" all round the piece: waste left on is free to 0.12 and costs everything at 2.0; overcut (wood gone inside the outline,
never recoverable) is free to 0.04 and costs everything at 0.9. Score split 0.3 speed / 0.7 precision, par
135 s (recipe; 90 s before R3, raised for the second face).

F routes: the haft cut into two sizeable pieces (`severed`, immediately), finishing with more than 1.2 cells
of overcut on average on either face (`overcut`), timeout (par x 3).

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

Art is drawn in code (blank, outline, clamp, tools, shavings, falling lumps). Sounds in `cues/` are CC0 recordings
(see `audio/SOUND_AUDIT.md`) (`carve_saw`, `carve_chisel`, `carve_file`, `carve_chunk`,
`carve_select`); a breaking tool plays the shared `craft_tool_break`. Chisel blows are pitched by the
workpiece material (`play_impact`).

## Integration calibration (December 13)

- `tool_sway_cells_worst` 1.2, `tool_sway_cycle_seconds` 2.4: a tool in hand wobbles in a slow,
  drawn figure eight while it is placed, up to 1.2 cells with the crudest (grade C) tool and not
  at all with grade S. The saw and file land where the wobble is when grabbed, the chisel where it
  is when struck. A perfect player steers exactly against it; the typical player reacts
  `typical_sway_lag_seconds` (0.3 s) late. Result: perfect still 100 with either kit; typical
  about 63 (B) with the C kit against 80 (A) with the S kit, where it was 77 against 80.

## R3: the log, two faces, focus, the review (Stalker's playtest notes, December 15)

- **The log.** `log_radius_share` 0.9 of the half height at the thick end, `log_taper` 0.08 thinner at the
  far end, `log_wobble_cells` 1.0 of long, gentle bumps, sawn ends `log_end_inset_cells` 1.5 in with
  `log_end_wobble_cells` 0.8 of wander, `log_corner_cells` 6 of rounding where bark meets end. The target always
  keeps `log_min_margin_cells` 1 of wood around it. Wood outside the log never existed: it is neither waste nor
  overcut. Drawn in code: bark on the outer `bark_cells` 2.2, pale end grain on the last `end_grain_cells` 2.5,
  the whole log shaded round.
- **Two faces.** Side profile `shapes`, top profile `top_shapes` (the haft's top is a little slimmer; a shape
  missing there uses its side profile). A column with no wood left on one face loses its waste on the other
  (an end sawn off from the side is gone when the piece is turned).
- **Focus (hold Shift).** `focus_stamina_per_second` 2.0 of working stamina while held (regen is 1.0/s, so it
  drains), then real mana once the pool is empty; it drops when neither can pay. Waste is drawn at
  `focus_waste_alpha` 0.2 and the target's cells as a grid. Ctrl now moves a tool without turning.
- **Review.** Finish measures the piece (score fixed then) and shows it turning
  (`review_spin_degrees_per_second` 40, drag `review_drag_degrees_per_pixel` 0.6, R a quarter turn); the
  step's clock is stopped meanwhile. The shape is drawn with an oval cross-section filling its two profiles;
  waste with at least `review_waste_min` 0.75 left, thicker than one cell, hangs off as rough boxes.
  `finished_art` (per shape, empty) is the hook for Morrie's final asset, shown as "How it should look";
  until then the target shape turns there.

Results (scripted players, both faces): perfect 100 with the C kit on Low (127 s) and the S kit on High (98 s);
half speed the same. Typical about 59 (C kit, 222 s) against 74 (S kit, 200 s), 4 seeds. Chiseller 74 in 319 s.

## R4: only Q and E turn things, a tool bar, up to 99 tools (Stalker's notes after the full demo, December 15)

- **Turning.** Q / E are the only turning. Carving: they turn the tool in hand (`rotate_step_degrees` per tap,
  `rotate_hold_degrees_per_second` while held after `rotate_hold_delay_seconds`, all on the minigame clock);
  Ctrl + Q / E turn the work a quarter turn (side face and top face). Review: Q / E turn the finished piece while
  held (`review_spin_degrees_per_second`, now 90, drawing only), Ctrl + Q / E a quarter turn. Gone: the tool
  turning toward the way it is moved (`handle_trail_cells` removed), the wheel turning the tool, the review
  spinning by itself and by dragging (`review_drag_degrees_per_pixel` removed), R. The "Turn the work" button stays.
- **Tool bar.** `CarvingToolBar` under the bench: one button per tool with its name (`tool_labels`), an icon
  (`tool_icons`, empty: shapes drawn in code until Morrie's), its number hotkey on a badge, how many working copies
  are at hand and the wear of the one in hand. The button or the number key (top row or keypad) of a tool whose
  copy in hand is broken takes a spare at once. The slots use the project's action-slot art for now.
- **Up to 99.** The six carving tool items (Boughsteel and Adamantite saw, chisel, file) stack to 99 (`max_stack`,
  was 1), so up to 99 of each can be brought to the bench in one pack or rack slot; the tool bar counts them. The
  Shimmer still holds one tool a slot (inventory design). A guess at Stalker's "being able to bring up to 99".
- Scoring, bots, par and wear are unchanged (the scripted players never used mouse turning).
