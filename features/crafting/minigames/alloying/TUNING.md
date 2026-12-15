## Alloying (`data/config/crafting/alloying.tres`)

A short stage before smelting: measure the ingredients in the cups, tip them into the mixing bin
(the crucible) in the right proportions, stir until the charge is even, tip it out as an alloy
charge. Holding a prepared
alloy charge skips this step (the run marks it HELD), with no penalty.

**Precision** is half proportions and half evenness (`ratio_share_of_precision` 0.5). The step's
score is 30% speed and 70% precision (`speed_weight`, `precision_weight`), because the point of
the stage is a good mix, not a fast one.

### Alloys (`mixes`)

| Alloy | Ingredients (in book order) | Parts | Target |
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
- `fall_seconds` 0.3: grains tipped from a cup fall into the bin and are drawn before they land. `stream_spread_columns` 3,
  `spout_margin_share` 0.2 (where the cups stand over the bin).
- `repose_step` 1: steepest heap before powder slides.
- Overshot? Pour more of the other ingredient to bring the proportions back, up to the brim.

### The shovel (Stalker, Dec 15 R4)

"For dragging on alloy, make it instead so it works off a shovel visibly filling up. Use the
same shovels and controls as for smelt." Powder is moved with smelting's shovel
(`AlloyingShovel` extends `SmeltingShovel`: the same blade, physics, spill and tip-out), now
listed as a tool on every alloy step. Its feel (spring, tilt, grip, wobble, tip-out, physics
rate, size exponent, bot carry speed) is `shovel_config`, which points at `smelting.tres`: change
the shovel there and both minigames change.

- Controls, as in smelting: the shovel follows the mouse; hold left click in a supply (the tubs
  bottom left) and grains of it come onto the blade, drawn one by one, until it is full or the
  button is let go; carry it calmly (a jerk spills grains, as coal spills in smelting) and left
  click over a cup to tip it in; the mouse wheel tilts the blade. A dashed line shows where a
  tip-out will land (red over the mixing bin). The line above the blade reads what is on it out
  of what it can carry, in grams.
- `cells_per_grain` 15 (75 g): one grain on the blade. `grain_radius` 2.0 bench units.
  `scoop_grains_per_second` 30, at the material's manipulation speed (half for Adamantite).
- `shovel_capacity_cells` 300 (1,500 g) times the shovel's power: the grade's capacity (a C
  shovel 210 cells, 1,050 g). The blade's size is power ^ `shovel_size_exponent` (0.75), as in
  smelting, so the same shovel is the same size in both minigames.
- A tip-out over the mixing bin is refused: measure it in a cup first. Grains that fall off the
  shovel on the way into the bin go in unmeasured (with a warning); anywhere else they go back
  to their supply and count as spilled.
- Both shovels face left (Stalker: "make sure both shovels face the left"): the blade's tip is
  left of the handle. The painting faces left itself, so it is drawn at one scale, unmirrored
  and unsquashed (`UiTokens.SHOVEL_LEFT_SQUASH` 1.0).
- Bench layout, in bench units (the mixing bin's rim is y 0, it runs from x 0 to `bin_width`
  110): `supply_width` 44, `supply_depth` 22, `supply_gap` 10, `supply_left` -112, `supply_top`
  -10; `cup_width` 28, `cup_height` 30, `cup_top` -82; `scale_overhang` 6; `floor_y` 64;
  `bin_clearance` 8 (the blade stays this far above the powder in the bin). The bench is drawn at
  one uniform scale to fit the work area.
- Scripted players: `bot_pour_height` 22 (blade over a cup's rim when tipping), `bot_carry_height`
  30.

### The bench: measuring cups, the mixing bin and the recipe book (Stalker, Dec 15)

Three containers: two measuring cups on scales and the mixing bin.

- `cup_count` 2. `cup_capacity_share` 0.85: a cup holds 85% of the fill line (612 cells), enough
  for the biggest share any alloy asks for (Boughsteel's iron ore, 540).
- `grams_per_cell` 5: what the scales read. One weight for every ingredient, so the share by
  weight is the share that is scored. A full Boughsteel charge is 2,700 g iron ore + 900 g coal.
- A cup holds one ingredient at a time; a shovel of a second one will not tip into it. Fill the
  shovel in a supply and tip it over a cup (see The shovel); right click a cup to scoop
  `scoop_cells` (6 cells, 30 g) back out; Dump back pours it all back. An empty cup takes any ingredient, so a third
  ingredient (or a share bigger than a cup) is measured after a cup has been tipped.
- Left click a cup (shovel empty) to tip it into the bin under it: `tip_cells_per_second` 900,
  not slowed by a heavy material (a tipped cup empties by gravity).
- Tipping the shovel straight into the bin is refused: measure it in a cup first.
- "Empty the bin back to the supply" works only while the bin holds one ingredient. Once a second
  is in (a crumb of coal in the iron) it is refused, unless Rascal has learned the alloy step's
  transmutation (`CraftProgress.knows_transmutation`, the test workshop's switch): then the
  button reads "Transmute it back apart" and separates the bin for the step's transmutation cost
  (work units 1 x `transmute_mana_per_work_unit` 3 = 3 real mana, free in practice).
- The proportion bars show what is in the bin with no target band or marker; the Guide and the
  hint line no longer give the proportions away. The small recipe book on the bench (bottom left;
  click to open, click or Escape to close) lists every alloy in `mixes` by Quality tier
  (`book_quality_tiers` 5: Quality I to V) and grade letter (C, B, A, S). A tier's proportions
  come from the mix's `quality_parts` (entry 0 = Quality I); Quality I falls back to `parts`, the
  proportions scored. Undecided tiers are blank (—). The proportions do not change with the grade
  in the current design, so a decided tier shows the same mix in every grade column.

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

`alloy_load` (0.25) per `stamina_load_cells` 40 cells scooped onto the shovel; `alloy_stir` (0.2) per
`stamina_stir_cells` 40 cells of stirring. Both costs live in `stamina.tres`.

### Calibration (scripted players, 8 seeds)

| | S kit / High | C kit / Low |
|---|---|---|
| Perfect, Boughsteel | 100 (18.6 s, 3 shovelfuls) | 100 (26.1 s, 4 shovelfuls) |
| Perfect, Adamantite | 100 (22.4 s, 3 shovelfuls) | 97.2 (33.0 s, 5 shovelfuls, just over par) |
| Typical (mean), Boughsteel | 94.9 | 76.8 |
| Typical (mean), Adamantite | 94.9 | 76.2 |

(Re-measured December 15 R4 with the shovel: carrying shovelfuls takes longer than the old
drag, so par went from 15 s to 30 s on all three alloy steps, in the recipe files.)

Par is 30 s for the alloy steps. Bad players fail by each route: only one ingredient
(`wrong_ratio`), never stirring (`unmixed`), doing nothing (timeout).

### Unfinished work

"Put it down for later" suspends the step: the crucible's cells, what was poured and the time
spent, and what is in the cups, are kept and restored exactly when the run is resumed.

## Integration calibration (December 13)

- Pouring now runs at the material's manipulation speed too (`pour_cells_per_second` x 0.5 for
  Adamantite), as well as the paddle. A perfect Adamantite alloy with the C kit now takes about
  14.8 s against 10.5 s for Boughsteel (it was 11.8 s), inside the 15 s par.
  (Superseded December 15 R4: `pour_cells_per_second` is gone; scooping onto the shovel,
  `scoop_grains_per_second`, runs at the manipulation speed instead.)
