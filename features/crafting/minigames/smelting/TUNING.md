# Smelting tuning

All values are in `data/config/crafting/smelting.tres` (open it in the Inspector: every field has a
tooltip). Design source: `BLACKSMITHING_DESIGN.md` section 9.1. These are first guesses, expected to
move once Stalker has played it.

## How a run goes

The furnace starts lit at 1,000 degrees with 2 lumps of coal spread across the fire bed and a
little ash on the floor. Space pumps the bellows; heat leaks away all the time. Once the furnace
reaches the band (Boughsteel 1,250 to 1,400, ideal 1,325) the melt bar starts to fill, fastest in
the gold ideal zone.

The fire bed is a small physics box (`smelting_firebox.gd`, 100 x 60 units):

- **Shovel** (`smelting_shovel.gd`, its own small physics sim in the same units). The blade
  follows the mouse a little behind (`shovel_follow_rate`, `shovel_max_speed`, `shovel_max_accel`;
  critically damped, so it never swings past the mouse and back, and it never moves left or right
  by itself: Stalker, Dec 15) and goes into the bed chamber under the crucible shelf, always clear of the coal
  (`shovel_bed_clearance`). Hold left click with the blade on the coal pile: pieces of 0.15 to 0.55
  lumps come onto it, 8 a second, until it holds `shovel_capacity_lumps` (1.5 with the best
  shovel). A better shovel is bigger (Stalker, Dec 15: "Shovels of higher quality should be
  larger, scooping more coal at once"): blade length, heel and lip are `shovel_blade_length` (40),
  `shovel_heel_height` (12) and `shovel_lip_*` times power ^ `shovel_size_exponent` (0.75), and the
  painting is drawn at that size, so a grade C shovel (power 0.70) is 0.77 the size: a 31-unit
  blade carrying 1.05 lumps. The shovel faces left, its tip left of the handle (Stalker, Dec 15
  R4: "make sure both shovels face the left"; `SmeltingShovel.facing` -1), and the painting, which
  faces left itself, is drawn unmirrored at one scale. Alloying uses this same shovel. Each piece is a body on the blade: gravity, friction against the blade (the shovel's
  grip) and against the other pieces, a heel at the back and a small lip at the tip. A piece that
  slides past the tip or heel, or is thrown up off the blade, falls. Calm carrying loses nothing; a
  jerk, a hard stop or a blade tilted too far makes coal slide or fly off. Coal that falls into
  the fire bed burns there; coal that falls anywhere else goes back into the pile (the review
  counts both). The mouse wheel tilts the blade 4 degrees a notch, within 24 degrees down and 20 up;
  the blade also tilts with its own acceleration (`shovel_wobble`, the same for every shovel; it
  turns the blade about its middle, never sideways), and is clamped to the same limits, so it
  never flips over by itself. A left click anywhere but the pile and bellows tips the
  load out: the blade turns over to 115 degrees, holds, and comes back. The coal pours off the tip
  (the dashed line), so the blade is held left of where the coal should land. The pack is drawn on
  one whole lump at a time as the shovel needs it.
- **Heat balance.** Each piece heats the area around it. The fire balance is the fuel-weighted
  position of the coal across the bed (-1 all against the left wall, +1 the right). Beyond
  `balance_limit` (0.3) the uneven meter fills; 8 s in total cracks the crucible (F). It drains as
  fast as it fills while the fire is even. Time lopsided also costs precision.
- **Ash.** Burning coal sheds ash grains (40 a lump) that sift down through the coal and settle at
  the bottom, sliding off steep heaps. Coal rests on top of them. Every unit of ash or powder makes
  pumps 18% weaker, so an unbrushed bed chokes at about 5.5.
- **Brush.** Hold right click in the bed: the head sweeps over and over the way the mouse last
  moved. It destroys any dust it touches and shoves light coal along, never up. A piece over
  `brush_push_max_fuel` (0.35) stops it, and so does a row of coal pressed together
  (`brush_shove`, `brush_jam_overlap`).
- **Coal hammer** (Stalker, Dec 15: coal has durability and needs a hammer to break; it replaces
  the old Shift + click shovel smack). Every piece of coal has durability (hit points):
  `coal_durability_per_lump` (2.5) x the coal it holds, so a 0.55 lump has 1.4, a 0.3 piece 0.75.
  It burns down with the piece (the cracks stay). Pieces under `coal_unbreakable_below` (0.22
  lumps) cannot be broken at all. Hold Shift over the bed with the shovel empty and the hammer
  replaces the shovel (the line under the furnace always says "Hold Shift: hammer", and what to do
  next while it is in hand; the panel's tips say it too) (the shovel is set aside where it is; a loaded shovel must be tipped out
  first). Hold left click to wind it back (`hammer_fill_seconds`, 0.5 s to a full wind-up; no
  overcharge, holding longer costs nothing), let go and it swings down (`hammer_swing_seconds`,
  0.15 s) straight onto whatever lies highest under the aim. It is drawn rising straight up over the
  aim and coming straight back down (`CraftHammerView` with `straight`; pressing and assembly keep
  the arc over the shoulder), it never shakes or drifts, and moving the mouse after letting go does
  not move the blow. A blow does `hammer_hit_damage` (1.0)
  x the hammer's power x charge squared (`hammer_power_exponent`) to the piece under the head
  (`hammer_head_radius`), and `hammer_splash_share` (a quarter) of that to coal touching it
  (`hammer_splash_radius`). A piece breaks only when its durability reaches 0: into 2 or 3 smaller
  pieces, losing `break_powder_share` (a quarter) of its fuel as powder. So a big lump takes two
  full blows, a small piece one good blow, and weak taps only chip. Cracks are drawn over the
  coal in three steps as the durability drops (placeholder, drawn in code), and the piece under
  the head shows a ring and its durability bar. Each swing pays `hammer_stamina_share` of
  `ash_scoop`. Powder chokes the fire like ash and the brush destroys it.

A run of 2 billets needs about one extra shovelful. One billet is easy even without brushing; a
bulk melt (6 billets) chokes on ash unless the player brushes as they go.

- **Speed** = par (30 s, set on the recipe step) / time to fill the melt bar.
- **Precision** = share of the melting time spent near the ideal (full credit in the gold zone,
  falling to none 10 degrees beyond it), minus 2 seconds' credit for every second above the band
  and 1 for every second with a lopsided fire.
- **F** if: the burn meter fills (4 s in total above the band), the crucible cracks (8 s of
  lopsided fire), the coal in the bed runs out, or the step takes three par times.

## How grade makes it harder (and never lowers the score)

| Implement | Best (S / High) | Worst (C / Low) | Setting |
|---|---|---|---|
| Bellows power | 40 degrees a pump | 28 | `heat_per_pump` |
| Bellows precision | heat arrives over 0.35 s | over 2.2 s, so it is easy to overshoot | `heat_arrival_seconds_best` / `_worst` |
| Furnace + bellows precision | ideal zone 30 either side | 21 either side | `ideal_half_width` |
| Furnace + bellows sway | no draught | a slow 12 degree draught swing | `draught_sway_max`, `draught_period_seconds` |
| Furnace tier | loses 15 degrees a second | loses 25 (in `stations.tres`) | |
| Shovel power | carries 1.5 lumps on a full-size blade (40 long) | 1.05 on a blade 0.77 the size (31 long) | `shovel_capacity_lumps`, `shovel_size_exponent` |
| Shovel sway | not used (Stalker, Dec 15: no shovel moves left and right by itself) | the same as the best: grip 0.9, tilt with acceleration 0.22 | `shovel_grip`, `shovel_wobble` |
| Hammer power | a full blow takes 1.0 off a piece's durability | 0.7, so a lump needs more blows | `hammer_hit_damage` |

Smelt and sinter steps list no hammer, so a neutral stand-in (power 1.00) is used and nothing
wears; add `hammer` to a step's tools and its grade counts as above.

The brush has no grade of its own yet. Every sway is drawn: the draught needle on the chimney and
the arrow by the thermometer, and a hollow marker on the thermometer showing where the
heat already on its way will take the furnace.

## What the scripted players score (tests/unit/test_crafting_smelting.gd)

| Player | S kit, High stations | C kit, Low stations |
|---|---|---|
| Perfect | 99 (S) | 97 (S) |
| Typical (average of 8) | about 94 (S) | about 68 (B) |

Sintering (tests/unit/test_crafting_sintering.gd): perfect 98.6 / 96.4, typical 92.1 / 76.7. These
did not move when the shovel's sway gave way to size (Dec 15; before: smelting typical C 68.4,
sintering typical C 77.2). The bulk melt figures below were not re-measured then.

A bulk melt (6 billets, where lumps stop the brush and the hammer is needed) scores about 71
perfect / 65 typical with the S kit and 69 / 33 with the C kit (2 of 8 typical runs fail); speed
falls because par stays 30 s. These numbers did not move with the coal hammer (Dec 15): the
perfect player needs 3 blows a bulk melt where it smacked twice.

The typical player reads the thermometer 0.3 s late and up to 14 degrees off, ignores the hollow
marker and the draught, keeps pumping while carrying but not while scooping, tipping or brushing,
carries the shovel a quarter faster than the perfect player (`bot_typical_carry_haste`, still calm
enough to lose nothing), tips it up to 10 units off, brushes once the ash reaches 1.2, and lets the hammer go up to
`bot_hammer_early` (0.3) of a wind-up early (`bot_*` settings). Both break a lump that stops the
brush with the hammer (the perfect player always with full blows) and then carry on brushing. Both carry with a hand that speeds up and slows down smoothly (`bot_carry_speed`,
`bot_carry_accel`) at `bot_carry_y` in the bed chamber. Both brush from each wall towards the middle, stopping short of it so the coal
they shove stays on its own side, and brush from the heavy side when the fire goes lopsided.

## Knobs most likely to need changing after playtesting

- Too hard with the C kit: lower `heat_arrival_seconds_worst` (the biggest lever), raise
  `credit_falloff_degrees`.
- Grades of shovel too alike or too different: `shovel_size_exponent` (0.5 makes the blade's
  area follow what it carries; higher makes worse shovels look smaller still, with taller heaps).
- Shovel too spilly or too forgiving: `shovel_grip` (friction on the blade),
  `shovel_coal_on_coal_grip`, `shovel_wobble`, `shovel_heel_height` and `shovel_lip_height` (how
  much the blade holds back), `shovel_spill_height` (how far a piece may bounce up and still count as
  on the blade), `shovel_max_accel` (how hard the blade can jerk at all).
- Shovel feels sluggish or twitchy: `shovel_follow_rate`, `shovel_max_speed`.
- Cracking too easily: raise `balance_limit` or `uneven_seconds_to_fail`.
- Brushing too fiddly: raise `brush_push_max_fuel` (fewer lumps stop it), raise `brush_shove`
  (it jams less), make the head bigger (`brush_width`, `brush_height`).
- Coal too bouncy or too sticky: `coal_grip`, `coal_floor_friction`, `coal_max_side_speed`.
- Ash too punishing, or not enough: `airflow_loss_per_ash`, `ash_per_coal`.
- Coal too tough or too brittle: `coal_durability_per_lump` (blows a lump takes),
  `hammer_hit_damage`, `coal_unbreakable_below` (smallest piece that can still break),
  `hammer_splash_share` (how much neighbours crack). Hammer feels slow: `hammer_fill_seconds`,
  `hammer_swing_seconds`; weak swings too weak or too strong: `hammer_power_exponent`.
- Costs too much mana: lower the costs in `stamina.tres` (`bellows_pump`, `add_fuel` per
  shovelful; each sweep pays `brush_stamina_share` and each hammer swing `hammer_stamina_share` of
  `ash_scoop`).
