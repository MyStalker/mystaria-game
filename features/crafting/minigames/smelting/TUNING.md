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

- **Shovel.** Hold left click on the coal pile: pieces of 0.15 to 0.55 lumps come onto the shovel,
  8 a second, until it holds `shovel_capacity_lumps` (1.5 with the best shovel). The pack is drawn
  on one whole lump at a time as the shovel needs it. One left click over the bed drops the whole
  shovelful under the blade; the pieces fall, settle and grip what they rest on, so coal can heap.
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
- **Smack.** Shift + left click breaks every piece near the mouse into 2 or 3 smaller ones, losing
  a quarter of the fuel as powder. Powder chokes the fire like ash and the brush destroys it.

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
| Shovel power | carries 1.5 lumps | 1.05 | `shovel_capacity_lumps` |
| Shovel sway | drops right under the mouse | the blade swings up to 22 units either side; coal lands under the blade | `shovel_drop_sway`, `shovel_swing_period_seconds` |

The brush has no grade of its own yet. Every sway is drawn: the draught needle on the chimney and
the arrow by the thermometer, the shovel blade swinging away from the yellow mouse mark with a
dashed line to where the coal will land, and a hollow marker on the thermometer showing where the
heat already on its way will take the furnace.

## What the scripted players score (tests/unit/test_crafting_smelting.gd)

| Player | S kit, High stations | C kit, Low stations |
|---|---|---|
| Perfect | 99 (S) | 96 (S) |
| Typical (average of 8) | about 91 (S) | about 67 (B) |

The typical player reads the thermometer 0.3 s late and up to 14 degrees off, ignores the hollow
marker and the draught, stops pumping while their hand is on the shovel or brush, drops coal up
to 10 units off and without always waiting for the blade, and brushes once the ash reaches 1.2
(`bot_*` settings). Both brush from each wall towards the middle, stopping short of it so the coal
they shove stays on its own side, and brush from the heavy side when the fire goes lopsided.

## Knobs most likely to need changing after playtesting

- Too hard with the C kit: lower `heat_arrival_seconds_worst` (the biggest lever), raise
  `credit_falloff_degrees`, lower `shovel_drop_sway`.
- Cracking too easily: raise `balance_limit` or `uneven_seconds_to_fail`.
- Brushing too fiddly: raise `brush_push_max_fuel` (fewer lumps stop it), raise `brush_shove`
  (it jams less), make the head bigger (`brush_width`, `brush_height`).
- Coal too bouncy or too sticky: `coal_grip`, `coal_floor_friction`, `coal_max_side_speed`.
- Ash too punishing, or not enough: `airflow_loss_per_ash`, `ash_per_coal`.
- Costs too much mana: lower the costs in `stamina.tres` (`bellows_pump`, `add_fuel` per
  shovelful; each sweep pays `brush_stamina_share` and each smack `smack_stamina_share` of
  `ash_scoop`).
