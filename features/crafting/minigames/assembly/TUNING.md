## Assembly (`data/config/crafting/assembly.tres`)

Assembly puts the finished head on its handle (design section 9.5). It is meant to be the easiest
step of the chain. Every number below lives in `assembly.tres`; open it in Godot to see each one
with a tooltip. Grade never changes the best possible score: a worse hammer only makes clean play
harder, a worse workbench only straightens less.

**How a blow works (since Dec 15: the same hammer as crush and press).** Hold the left mouse
button (or Space) and the hammer winds back (`CraftHammerView`: it pulls up and back over the
smith's shoulder in proportion to the charge) while the charge bar fills. It cannot be
overcharged: at full it holds there and holding longer costs nothing. Weak swings do much less:
a blow drives charge ^ `power_exponent` (2) of a full one, so half a charge drives a quarter as
far. Let go and the hammer swings down; the blow lands `swing_seconds` (0.12 s) later, where the
hammer was when you let go. Square blows take lean out of the handle, a full one most. The small
white tick beside the bar shows where a tap would stop the head exactly home. A crude hammer
drifts side to side (drawn; `hammer_sway_max_widths`), so the player leads the handle's top.
The step ends by itself as soon as the head is home. Precision is lost for driving past home,
for lean and for any split. Driving past home splits the wood; a handle that splits through is
an F; the head comes back unharmed and only the handle is lost.

**Two fits, picked by the recipe step's `fit` setting.**

- **Haft** (pickaxe, hammer): the head has an eye. The handle runs through it and its swelled end
  is driven into the tapered eye until it locks. This is how picks are hung: the taper holds the
  head without a wedge, and seating it is done by driving the handle home.
- **Tang** (shovel; later chisels, files, knives): the blade ends in a tapered spike. A handle
  with a metal ferrule round its mouth is driven down onto it until the ferrule meets the
  shoulder. The ferrule keeps the wood from splitting, but wood still splits more easily here,
  so overcharged blows and overdriving cost more.

### Hammer charge

| Setting | Now | What it does |
|---|---|---|
| `charge_fill_seconds_best` / `_worst` | 0.9 / 0.65 | Seconds from empty to full charge with the S / C hammer. A cruder hammer's charge rises faster, so a finishing tap is harder to time. |
| `power_exponent` | 2.0 | A release at charge c drives c ^ this of a full blow. |
| `swing_seconds` | 0.12 | Seconds from letting go to the blow landing (on the minigame clock). |
| `hammer_sway_max_widths` / `hammer_sway_period_seconds` | 0.25 / 1.1 | How far the C hammer drifts side to side (handle widths; 0 with the S hammer) and how fast. |
| `hammer_length` | 170 | Drawn hammer length in pixels (drawing only). |
| `glance_drive_loss` | 0.5 | Drive lost per handle width a blow lands off centre. |
| `recover_seconds` | 0.2 | Pause after a blow before the hammer can be raised again. |
| `blow_stamina_action` | `blow_light` | Working stamina a blow costs (from `stamina.tres`). |

### Per fit (haft / tang)

| Setting | Haft | Tang | What it does |
|---|---|---|---|
| `seat_per_blow_best` / `_worst` | 0.30 / 0.21 | 0.25 / 0.18 | Share of the depth one full blow drives with the S / C hammer. |
| `seat_tolerance` | 0.03 | 0.03 | How close to home counts as perfect. The step ends once the head is this close. |
| `overshoot_for_zero` | 0.20 | 0.18 | Driven this far past home scores no precision for the seat. |
| `overshoot_weight` | 0.6 | 0.6 | Most precision the seat can cost. |
| `tilt_degrees_per_offset` | 25 | 22 | Degrees of lean per handle width a blow lands off centre. |
| `tilt_tolerance_degrees` / `tilt_for_zero_degrees` | 2 / 12 | 2 / 12 | Lean that is still straight / that scores nothing for straightness. |
| `tilt_weight` | 0.5 | 0.5 | Most precision the lean can cost. |
| `straighten_best` / `_worst` | 0.60 / 0.45 | 0.60 / 0.45 | Share of the lean a clean blow takes out on a High / Low workbench. |
| `split_per_overshoot` | 1.5 | 2.5 | Split per share of the depth driven past home. |
| `split_precision_weight` | 0.5 | 0.5 | Precision lost per unit of split that did not break the handle. |

### Scoring

| Setting | Now | What it does |
|---|---|---|
| `speed_weight` / `precision_weight` | 0.3 / 0.7 | Assembly is about the fit, so precision counts for more. Par is 12 s on each recipe step. |

### Measured (scripted players, 12 runs each)

| Player | Pickaxe (haft) | Shovel (tang) |
|---|---|---|
| Perfect, S kit on High | 100 | 100 |
| Perfect, C kit on Low | 100 | 100 |
| Typical, S kit on High | 95 (S) | 99 (S) |
| Typical, C kit on Low | 93.5 (S/A) | 94.5 (S/A) |
| Holds every blow to full, S kit | 50 | 86 |
| Holds every blow to full, C kit | 66 | 68 |

(Measured Dec 15 with the new hammer. Holding to full is no longer an F: the cost is driving the
last blow past home. The shovel's S drive, 0.25, happens to reach home in exactly four full
blows.) The design's usual target is a typical B with the C kit; assembly is deliberately easier
than that. To make it harder, raise `hammer_sway_max_widths`, lower `charge_fill_seconds_worst`
or raise `split_per_overshoot`.
