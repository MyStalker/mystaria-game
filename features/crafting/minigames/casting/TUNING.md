## Casting

Design: `BLACKSMITHING_DESIGN.md` section 9.2 (reworked to a top-down mould on 2026-12-11).
Settings: `data/config/crafting/casting.tres` (class `CastingConfig`; every value has a tooltip in
the Inspector). Mould shapes: `data/config/crafting/moulds/*.tres` (class `CastingMould`). Par is
on the recipe step (`data/recipes/boughsteel_billets.tres`, cast step: 12 s for two moulds).

### How it plays

You look down on the mould. Move the mouse to aim the crucible's spout. **W** pours faster, **S**
pours slower; the flow stays where you leave it, so hold S to stop. Space sets the crucible down
once every mould is past the red 80% mark; the step also ends by itself once every mould is in
its green band with nothing pouring.

- **Cells**: each mould is a grid. Darker cells are deeper (thick parts), lighter ones are thin
  edges and tips. Metal shows as a glowing pool that grows until the cell is full.
- **Safe flow**: a cell takes depth × `safe_flow_per_depth` without splashing (thin 0.3, medium
  0.6, thick 0.9). The green tick on the flow gauge is the safe flow for the cell under the
  stream; above it the gauge turns red and metal splashes out over the mould face.
- **Spreading**: metal runs from a higher surface to a lower one (`spread_rate`), so deep parts
  fill first and the rest levels out by itself. A fast pour piles up under the stream; near the
  top the pile spills over (anything more than `meniscus` above the face). Thin arms far from the
  body fill slowly from the middle, so the clean way is to pour into them directly, slowly.
- **Fill bars** under each mould: green band = perfect, red mark = `min_fill`.
- **Heat gauge** (right): runs from Boughsteel's `pour_max` 1,400° down to `pour_min` 1,250° over
  `freeze_seconds`, starting at the first pour. Holding a trickle (below `trickle_flow`) chills it
  twice as fast; passing through a trickle while W or S is held does not.
- **Sway ring**: the pale ring around the spout shows how far a cruder crucible makes the stream
  drift. It traces a figure of eight; the small dot is where it lands now.
- **Aim cross**: where the tongs are heading; cruder tongs lag behind it.

### Moulds

Each recipe's cast step names its mould in `params` (`"mould": "billet"`, `"moulds": 2`). A mould
file draws the shape in text, one string per row: `3` thick, `2` medium, `1` thin, `.` no cavity.

| Mould | Size | Holds |
|---|---|---|
| `billet` | 10 × 3, thick core, medium rim | 68 depth units |
| `pickaxe_head` | 10 × 4, the forge's pickaxe head shape | 56 depth units. Built from the forging shape `pickaxe_head` (`forge_shape` in the mould file), so the casting is exactly what the forge then works: billet cells thick, shape cells next to them medium, tips thin. Pickaxe recipe, cast step, par 7 s |

A mould for a forged part can name a forging shape (`forge_shape = &"pickaxe_head"`) instead of
drawing its own rows; if the forging thread changes that shape, the mould follows.

### Scoring

Speed 0.4, precision 0.6 (the design leans casting to precision). Precision is half "metal kept"
(full marks with nothing wasted, zero once `waste_for_zero` of the poured metal is splashed,
spilled over or missed) and half "how full each mould is" (the average over its cells; full marks
inside the band, falling to zero `fill_error_for_zero` below it).

F: a mould is still under `min_fill` when the metal freezes or the crucible runs dry, or the step
passes three par times.

### What the kit changes (never the best score)

| Implement | Comes from | Best | Worst | What changes |
|---|---|---|---|---|
| Crucible | casting bench part | 0 px | 28 px | Figure-of-eight stream drift to steer against |
| Moulds | casting bench part | 5% | 3% | Width of the "perfect" band |
| Tongs | tool kit, precision | 14 /s | 5 /s | How quickly the spout follows the mouse |
| Tongs | tool kit, power | 2.4 /s | 1.4 /s | How quickly W and S change the flow (slower tongs pour more while you stop) |

### Numbers, all first guesses for Stalker's playtest

| Setting | Value | Why |
|---|---|---|
| `pour_rate` | 32 depth units a second at full flow | Perfect play with the worst kit takes about 11.9 s against par 12 |
| `spread_rate` | 30 | Runny enough that billets level out; thin tips still need their own pour |
| `stream_sway_max` | 28 px (one cell) | Smaller drifts never pushed a typical player off the billet's thick row |
| `waste_for_zero` | 0.25 | Wasting a tenth of the metal costs about a fifth of precision |
| `spare_metal_share` | 0.4 | Enough for a sloppy pour; pouring onto the face runs it dry |

### Scripted players (tests/unit/test_crafting_casting.gd)

| Player | Grade C kit, Low stations | Grade S kit, High stations |
|---|---|---|
| Perfect (billets) | 100 (S), about 11.9 s | 100 (S), about 10.2 s |
| Typical (16 runs) | about 67 (B) | about 90 (A) |
| Perfect (pickaxe head) | 100 (S), about 6 s against par 7 | |

The perfect player pours into the deepest cell at just under its safe flow, slows as the room
around the stream runs out, then moves to whatever part is still mostly empty (thin tips),
stopping the stream before it crosses the mould face. The typical player's error sizes are the
"Scripted typical player" settings in `casting.tres` (reaction 0.25 s, aim error 7 px, flow error
0.1, stopping error 5% of a mould, steers against half the sway, and never adjusts its flow for
the cell under the stream). Bad players: a trickler freezes the metal, a spiller pours onto the
face and runs the crucible dry, a splasher pours fast over the thin rim, doing nothing times out.

### Sound

Placeholder cues in `cues/`, synthesised by `tools/generate_casting_audio.py` (original,
no third-party material). Glugs come faster with more flow and get deeper as the stream thickens
(`cast_pour_thin`, `cast_pour`, `cast_pour_heavy`); `cast_splash` when pouring too fast for the
cell, `cast_sizzle` when metal hits the mould face, `cast_tink` when a mould reaches its band,
`cast_grip` when the pour starts, `cast_done` and `cast_freeze` at the end. Replace a sound by
overwriting its WAV.
