# Sintering tuning

All values are in `data/config/crafting/sintering.tres`. Design source: the Smithing Expansion
spec, section 7 ("Sintering": reuse the existing heating mechanics, temperatures and duration
subject to playtesting). These are first guesses.

## What it is

Sintering is the smelting minigame with a different goal. `SinteringMinigame` extends
`SmeltingMinigame` and `SinteringConfig` extends `SmeltingConfig`, so the furnace, bellows, coal,
ash, brush, draught, lopsided-fire meter and burn meter all work exactly as in smelting, and every
smelting setting can be tuned separately for sintering in `sintering.tres` (it starts as a copy of
`smelting.tres`). The smelting scripted players play it unchanged.

What is different:

| Setting | Value | Meaning |
|---|---:|---|
| `sinter_band_min` | 1,300 | Below this the compacts do not sinter. |
| `sinter_band_max` | 1,450 | Above this the slump meter (smelting's burn meter) fills; 4 s slumps them (F). |
| `sinter_ideal` | 1,375 | Centre of the gold zone. |
| `soak_seconds_per_compact` | 9 | Gold-zone seconds each compact needs. 2 compacts: 18 s. |
| `compact_item` | `tungsten_compact` | Counted from the step's inputs to size the soak. |

The band sits below the Low furnace's 1,500 maximum so it can be reached with every furnace. The
forge tier's tolerance widens or narrows it around the ideal, as in smelting.

When the soak bar is full the compacts are drawn out with the tongs (one tongs action of wear;
tongs do not wear at the moment, `tools.tres`).

## Score

As smelting: speed = par (30 s, recipe step) / time to fill the soak bar; precision = share of the
soak near the ideal, minus penalties for time above the band and with a lopsided fire.

## Calibration (smelting's scripted players)

Perfect play scores about 100 with the S kit on High and the C kit on Low. Typical play scores
clearly lower with the C kit. Pumping without stopping slumps the compacts; never adding coal lets
the fire die.

## Recipe note

The step lists only `tongs`; the coal shovel the furnace needs is supplied as a neutral built-in
implement when the step does not list one. Adding `shovel` to the sinter step's tools would let
the shovel's grade count as it does in smelting.

Since Dec 15 (Stalker) no shovel and no coal hammer moves left and right by itself; a better
shovel is bigger and carries more (`shovel_size_exponent`), and the line under the furnace always
shows "Hold Shift: hammer". All as in smelting's TUNING.md.

The coal hammer (Dec 15) works exactly as in smelting (`coal_durability_per_lump`, `hammer_*`,
`break_*` in sintering.tres). The sinter step lists no hammer, so the furnace's neutral stand-in
hammer is used.
