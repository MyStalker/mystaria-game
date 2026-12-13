## Alloying (`data/config/crafting/alloying.tres`)

A short stage before smelting: pour the ingredients into the mixing crucible in the right
proportions, stir until the charge is even, tip it out as an alloy charge. Holding a prepared
alloy charge skips this step (the run marks it HELD), with no penalty.

**Precision** is half proportions and half evenness (`ratio_share_of_precision` 0.5). The step's
score is 30% speed and 70% precision (`speed_weight`, `precision_weight`), because the point of
the stage is a good mix, not a fast one.

### Alloys (`mixes`)

| Alloy | Ingredients (left bin, right bin) | Parts | Target |
|---|---|---|---|
| Boughsteel | iron ore, coal (the carbon) | 3 : 1 | 75% / 25% |
| Adamantite | sintered tungsten, iron ore | 2 : 1 | 67% / 33% |

A recipe's alloy step picks its mix with `params = {"alloy": &"boughsteel"}`. Change `parts` to
recalibrate a ratio; add an entry (and a recipe step) for a new alloy. No code. What the step
actually consumes (6 iron ore + 2 coal; 2 sintered tungsten + 1 iron ore) is the recipe's
`inputs`, which the foundations thread owns.

### Crucible and loading

- `bed_columns` 48, `bed_rows` 22: the crucible in powder cells. `fill_rows` 15: the fill line
  (a full charge is 48 x 15 = 720 cells). `min_fill_share` 0.9: least that can be tipped out.
  `capacity_share` 1.25: pouring stops at the brim.
- `pour_cells_per_second` 240. `fall_seconds` 0.3: grains in the air are drawn but not yet on
  the gauge, so letting go exactly on the target overshoots a little. That is the skill of
  loading. `stream_spread_columns` 3, `spout_margin_share` 0.2 (where the spouts stand).
- `repose_step` 1: steepest heap before powder slides.
- Overshot? Pour more of the other ingredient to bring the proportions back, up to the brim.

### Proportions

- `ratio_tolerance_best` 0.04 / `ratio_tolerance_worst` 0.005: share either side of each target
  that counts as exact, by furnace precision (High furnace 4 points, Low half a point).
- `ratio_zero_error` 0.06: error at which the proportions part of precision reaches 0.
- `fail_ratio_error` 0.25: so far off the charge will not take (F, `wrong_ratio`).

### Stirring

- `paddle_radius` 4.5 cells. `paddle_max_speed` 110 cells/s, times the material's
  `manipulation_speed` (Adamantite 0.5: 55). `paddle_accel` 900 cells/s², divided by the
  material's `mass_multiplier` (Adamantite 2.0), so the heavy charge drags and the paddle keeps
  going when you change direction. `paddle_follow_seconds` 0.06.
- `wake_length` 16: cells of the paddle's recent path that swirl together. Stirring carries
  powder along the path; every cell in the wake moves toward the wake's average, so the amount of
  each ingredient never changes.
- `mix_per_cell` 0.6: blend per cell of paddle travel (1 - e^-0.6 = 45%). Mixing is charged by
  distance moved, not time, so the speed slider and a slow paddle change nothing but the clock.
- `level_cells_per_cell` 1.5: the paddle drags powder off heaps it passes, levelling the charge.

### Evenness

Evenness is 1 minus the spread of the cells' blends around the charge's average, divided by
that spread for a charge of pure, separate cells: 0 = poured in two heaps, 1 = every cell alike.

- `evenness_zero` 0.75: at or below this the evenness part of precision is 0.
- `evenness_full_best` 0.88 / `evenness_full_worst` 0.96: counts as fully mixed, by furnace
  precision. A cruder furnace needs a more even charge; a perfect stirrer still gets there.
- `fail_evenness` 0.3: poured in streaks (F, `unmixed`).

### Stamina

`alloy_load` (0.25) per `stamina_load_cells` 40 cells poured; `alloy_stir` (0.2) per
`stamina_stir_cells` 40 cells of stirring. Both costs live in `stamina.tres`.

### Calibration (scripted players, 8 seeds)

| | S kit / High | C kit / Low |
|---|---|---|
| Perfect, Boughsteel | 100 (8.0 s) | 100 (10.6 s) |
| Perfect, Adamantite | 100 (9.2 s) | 100 (about 12 s) |
| Typical (mean) | 94 | 77 |

Par is 15 s for both alloy steps. Bad players fail by each route: only one ingredient
(`wrong_ratio`), never stirring (`unmixed`), doing nothing (timeout).

### Unfinished work

"Put it down for later" suspends the step: the crucible's cells, what was poured and the time
spent are kept and restored exactly when the run is resumed.

## Integration calibration (December 13)

- Pouring now runs at the material's manipulation speed too (`pour_cells_per_second` x 0.5 for
  Adamantite), as well as the paddle. A perfect Adamantite alloy with the C kit now takes about
  14.8 s against 10.5 s for Boughsteel (it was 11.8 s), inside the 15 s par.
