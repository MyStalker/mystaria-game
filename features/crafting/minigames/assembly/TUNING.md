## Assembly (`data/config/crafting/assembly.tres`)

Assembly puts the finished head on its handle (design section 9.5). It is meant to be the easiest
step of the chain. Every number below lives in `assembly.tres`; open it in Godot to see each one
with a tooltip. Grade never changes the best possible score: a worse hammer only makes clean play
harder, a worse workbench only straightens less.

**How a blow works.** Hold the left mouse button (or Space) and the hammer rises while a charge
bar fills. Let go in the green sweet spot for a full, square blow; clean blows also take some
lean out of the handle. Let go below it for a lighter tap that drives less: the small white tick
beside the bar shows where a tap would stop the head exactly home. Hold past the sweet spot and
the hammer rattles (the shared `CraftHammerCharge`, also used by forging): the blow lands off
centre, cocks the handle over and starts to split the wood. The step ends by itself as soon as
the head is home. Precision is lost for driving past home, for lean and for any split. A handle
that splits through is an F; the head comes back unharmed and only the handle is lost.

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
| `charge_fill_seconds_best` / `_worst` | 0.9 / 0.65 | Seconds from empty to full charge with the S / C hammer. A cruder hammer is harder to hold steady, so the sweet spot passes sooner. |
| `sweet_centre` | 0.70 | Centre of the sweet spot (share of a full charge). |
| `sweet_half_width_best` / `_worst` | 0.12 / 0.07 | Half the sweet spot's width with the S / C hammer. |
| `shake_max_widths` | 0.9 | How far the hammer rattles at a full overcharge, in handle widths. |
| `shake_interval` | 0.03 | Seconds between rattle jumps. |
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
| `split_per_overcharged_blow` | 0.30 | 0.45 | Split from a blow at full overcharge. At 1.0 the handle splits (F). |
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
| Typical, S kit on High | 96 (S) | 99 (S) |
| Typical, C kit on Low | 94 (S/A) | 91 (S/A) |
| Holds every blow to full | F (split) | F (split) |

The design's usual target is a typical B with the C kit; assembly is deliberately easier than
that. To make it harder, narrow `sweet_half_width_worst`, lower `charge_fill_seconds_worst` or
raise `split_per_overcharged_blow`.
