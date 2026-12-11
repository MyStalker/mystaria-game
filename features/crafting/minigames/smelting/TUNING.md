# Smelting tuning

All values are in `data/config/crafting/smelting.tres` (open it in the Inspector: every field has a
tooltip). Design source: `BLACKSMITHING_DESIGN.md` section 9.1. These are first guesses, expected to
move once Stalker has played it.

## How a run goes

The furnace starts lit at 1,000 degrees with 2 lumps of coal and a little ash. Space pumps the
bellows; heat leaks away all the time. Once the furnace reaches the band (Boughsteel 1,250 to
1,400, ideal 1,325) the melt bar starts to fill, fastest in the gold ideal zone. Coal burns down
(faster when hotter) and turns to ash; ash makes pumps weaker; the fire bed holds 3 lumps. A normal
run needs one or two extra lumps from the pack.

- **Speed** = par (30 s, set on the recipe step) / time to fill the melt bar.
- **Precision** = share of the melting time spent near the ideal (full credit in the gold zone,
  falling to none 10 degrees beyond it), minus 2 seconds' credit for every second above the band.
- **F** if: the burn meter fills (4 s in total above the band), the coal in the bed runs out, or
  the step takes three par times.

## How grade makes it harder (and never lowers the score)

| Implement | Best (S / High) | Worst (C / Low) | Setting |
|---|---|---|---|
| Bellows power | 40 degrees a pump | 28 | `heat_per_pump` |
| Bellows precision | heat arrives over 0.35 s | over 2.2 s, so it is easy to overshoot | `heat_arrival_seconds_best` / `_worst` |
| Furnace + bellows precision | ideal zone 30 either side | 21 either side | `ideal_half_width` |
| Furnace + bellows sway | no draught | a slow 12 degree draught swing | `draught_sway_max`, `draught_period_seconds` |
| Furnace tier | loses 15 degrees a second | loses 25 (in `stations.tres`) | |
| Shovel power | clears 1 ash a scoop | 0.7 | `ash_per_scoop` |
| Shovel sway | still | swings across the ash door; off-centre scoops spill up to half | `shovel_spill_max`, `shovel_swing_period_seconds` |

Every sway is drawn: the draught needle on the chimney and the arrow by the thermometer, the
swinging shovel over the ash door, and a hollow marker on the thermometer showing where the heat
already on its way will take the furnace.

## What the scripted players score (tests/unit/test_crafting_smelting.gd)

| Player | S kit, High stations | C kit, Low stations |
|---|---|---|
| Perfect | 99 (S) | 97 (S) |
| Typical (average of 8) | about 89 (high A) | about 73 (B) |

The typical player reads the thermometer 0.3 s late and up to 14 degrees off, ignores the hollow
marker and the draught, and stops pumping for a moment while clicking coal or ash
(`bot_*` settings). A person who watches the hollow marker will do better than it.

## Knobs most likely to need changing after playtesting

- Too hard with the C kit: lower `heat_arrival_seconds_worst` (the biggest lever), raise
  `credit_falloff_degrees`.
- S too easy: lower `melt_seconds_per_billet` is the wrong way; instead lower
  `credit_falloff_degrees` or raise `overheat_penalty`.
- Too much busywork: raise `coal_burn_seconds` or `start_fuel_lumps`, lower `ash_per_coal`.
- Costs too much mana: lower the costs in `stamina.tres` (`bellows_pump`, `ash_scoop`,
  `add_fuel`). The C kit uses about 45 pumps a run; at par pace that stays within the pool.
