# Powder pressing tuning

All values are in `data/config/crafting/pressing.tres` (every field has an Inspector tooltip).
Design source: the Smithing Expansion spec, section 7. These are first guesses, expected to move
once Stalker has played it.

## How a run goes

The Adamantite billet chain starts here: 4 tungsten ore become 2 tungsten compacts
(`batch_units` 4 on the recipe step).

- **Loading.** Each ore is tipped from the bin as `lumps_per_ore` (2) lumps of random size (0.5x
  to 1.5x an even split). Click the bin, then the die where the lump should go. The amount of ore
  follows the batch: an armour-sized batch of 12 units is 24 lumps.
- **Crushing.** Shift + hold left click winds the hammer back (the shared `CraftHammerCharge` in
  no-overcharge mode, drawn by `CraftHammerView`, the same hammer as assembly). It pulls back
  further the longer you hold, up to full at `charge_fill_seconds` (0.35 s), and holds there:
  there is no sweet spot and no penalty for holding. Weak swings do much less: a strike does
  charge ^ `power_exponent` (2) of its work, so half a charge does a quarter. Letting go swings it
  down; the strike lands `swing_seconds` (0.12 s) later, where it was aimed when you let go.
  Each lump has a toughness of `toughness_per_unit` x size^0.85
  (2.0 for a whole ore). A full strike does `strike_work` (0.5) x hammer power x charge ^ 2. When a lump's
  cracks reach its toughness it shatters: 40% powder, the rest 2 or 3 smaller pieces. Until then
  every strike on a lump of 0.25 ore or more chips 20% of it away (30% of the chip as powder, the
  rest a small fragment that lands beside it). Pieces under 0.1 ore crush straight to powder. So
  small pieces take one strike and big lumps several, shedding fragments as they go.
- **Powder.** The powder is the smelting fire bed's dust (`SmeltingFirebox`, reused by
  `PressingTray`): 40 columns of grains, one grain per 0.01 ore, so 4 ore make 400 grains, about
  10 per column. It holds a steeper heap than ash (`slide_step_grains` 4 against the fire bed's
  2), so crushed ore stays where it fell until it is brushed. Ore is counted exactly: every unit
  is always in a lump or in grains.
- **Brushing.** Hold left click in the die (or right click anywhere in it). The brush moves only
  with the hand (Stalker, Dec 17): the head goes exactly as far as the mouse moves sideways (at
  most `brush_follow_speed`, 300 units/s, so a flick is followed over a few steps), and a mouse
  held still leaves it still. Only smelting's brush still sweeps by itself. Moving, it pushes the
  powder it touches ahead of it (it does not destroy it, unlike the fire bed's brush). Powder
  below the head stays, so holding the head at the average level (scribed on the die wall)
  screeds the surface flat and drops the excess into the low places ahead. Every `brush_reach`
  (12) x brush power of travel is one stroke (wear, stamina, a fresh carry; turning round also
  refills the carry). One stroke carries at most `brush_carry_grains` (14) x brush power. Lumps
  over 0.2 ore stop the brush: lift it over them, back away, or crush them.
- **Pressing.** Space brings the punch down (1.2 s). At the bottom it reads the powder: each column
  against the average, red above, blue below, and every lump left is circled. Crush, brush and
  press again as often as needed. "Take out the compact" ends the step, graded on the last press,
  and only while nothing has changed since it. "Put it down" keeps everything as unfinished work.

## Score

- **Precision** = evenness of the last press: 1 minus (average distance of each column from the
  average, past a 1-grain tolerance, as a share of the average height) / `unevenness_for_zero`
  (0.25), minus `coarse_penalty` (2.5) x the share of ore still in lumps. Normalised to the batch:
  the share of the average height is the same whatever the batch size.
- **Speed** = (`par_seconds_per_unit` 10 x batch units) / time. 4 units: par 40 s.
- **Weights**: 0.3 speed, 0.7 precision (evenness is the main thing).

## How grade enters (never as a cap)

| Implement | Effect |
|---|---|
| Hammer power | work per strike (S 0.5, C 0.35): more strikes per lump |
| Hammer precision | nothing since Dec 15: there is no sweet spot to narrow (open question for Stalker) |
| Hammer sway | the head drifts side to side up to 5 units (drawn), so the player leads the target |
| Brush power | travel per stroke and powder carried per stroke (S 14 grains, C 9.8) |
| Brush sway | the bristles bob up and down up to 4.5 units (drawn) |

The workbench tier does not change pressing.

## Calibration (scripted players, 8 seeds; measured Dec 15 with the new hammer)

| Player | S kit | C kit |
|---|---|---|
| Perfect | 100 (about 31 s) | about 99.5 (about 35 s) |
| Typical | about 90 (A) | about 73 (B) |
| Never crushes | F | F |
| Never brushes | about 84 | about 92 |
| Never presses | F (timeout) | F (timeout) |

An armour-sized batch (12 units) takes about three times the strikes and time, and perfect play
still scores about 100.

## Recipe note

The recipe step's `par_seconds` (60 on `adamantite_billets`) is only used for the timeout (par x 3)
and the crafting screen. Pressing measures speed against its own batch par above. Keep the two in
step: 40 for the 4-unit batch.
