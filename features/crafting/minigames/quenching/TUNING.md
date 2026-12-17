## Quenching (`data/config/crafting/quenching.tres`)

Design: BLACKSMITHING_DESIGN.md section 9.4, reworked to the playtest feedback of December 2026.
Par is on the recipe step (20 s for the pick head and the chisel). Every value below can be
changed in the Inspector; no code change is needed.

**How a quench plays.** The head lies on a shelf. Click it to grab it with the tongs at that spot:
grab near the balance point (the white ring) or the far end sags. Carry it with the mouse; it has
weight and swings. Hold A or D to turn it (it settles on a 5° step when you let go). Every block
of the head hardens only while it is under a liquid; out of the liquid it cools in open air,
which is the default and is no longer a bucket. Thin blocks (the tips) harden fast, thick ones
(the middle) slowly, so the clean way to do a pickaxe is to dip the tips a little, lift out when
they turn green, flip the head over and dip the middle. With nothing held, A and D slide the oil
tank and the water bucket along their rail (the water bucket starts off screen, right); they
build up speed and the liquid sloshes, and can spill over the rim. Press Enter or click Done.

Precision is the average block score (1 on the centre line, falling to 0 outside 60–92) minus the
stress penalty. Speed is par ÷ time, as usual.

**Forgiving by design (December 2026 playtest).** A part already in the green is slow to change
(its hardening eases to a quarter of normal at the centre line), a part being quenched hardens its
touching neighbours a little (far less if they are already green), so a careful dip evens out.
**Shift** holds the head dead still: no moving, no turning, no swinging. With at least 60 % of the
blocks green the head is never an F for soft or brittle parts and its precision is at least 0.3
(a B at par time); every part green but off centre is an A or better, and every part on the
centre line is an S. Below that, more than a quarter of the blocks too soft (or brittle) is an F.

**What tool and station grade do (never the score).**
- Tongs: how firmly they grip (grade C grips at `grip_share_worst_tongs`, so an off-centre grab
  sags further) and how much the head bobs up and down on its own (`tongs_bob_max` with grade C,
  none with grade S). Move the mouse against the bob to hold it steady.
- Quench tank (the forge's part): how much hot metal makes the oil boil fully
  (`boil_blocks_for_full` with a High tank, `boil_blocks_for_full_worst_tank` with a Low one).

| Setting | Value | What it does |
|---|---|---|
| `shapes` | pickaxe_head, chisel | Head shapes, one line per row: `.` empty, `1` thin, `2` medium, `3` thick. The quench step uses the shape the recipe's forge step names. |
| `shape_art` / `shape_art_px_per_unit` | pickaxe_head / 2 | Painted layers for a shape (Morrie's cold, quenched, glow mask and cracks PNGs). The pick head's 34 parts were traced from the cold layer's outline; thickness comes from how far each part is from the edge. A shape with no art is drawn as blocks. |
| `cell_size` | 28 | Size of one block in world units (the scene is 1000 × 640). The pick head is 17 blocks wide. |
| `hardening_thin` / `_medium` / `_thick` | 1.8 / 1.0 / 1.0 | Hardening speed by thickness, times `hardness_per_second`. |
| `cooling_thin` / `_medium` / `_thick` | 1.4 / 1.0 / 0.75 | Cooling speed by thickness (air and liquid). |
| `start_temperature` | 950 | Heat of the head as it arrives from the forge. |
| `air_cool_per_second` | 6 | Open-air cooling of a medium block. A block that drops below 800 (`quench_min_temperature`) before it has been dipped can no longer harden. |
| `conduction_per_second` | 0.008 | Heat flowing between touching blocks: quenched tips pull heat from their neighbours. |
| `liquid_cool_oil` / `_water` | 0.35 / 1.0 | How fast a dipped block falls to the bath's temperature. |
| `hardness_per_second` | 15 | Hardness per second of a medium block fully under oil, bath calm. Thin tips reach 78 in about 3 s, the middle in about 5 s. |
| `hardening_rate_water` / `_oil` | 3.0 / 1.0 | Multipliers of the above. |
| `boil_hardening_slowdown` | 0.4 | A fully boiling bath hardens 40 % slower. |
| `target_min` / `target_centre` / `target_max` | 70 / 78 / 85 | The green band and its centre line. |
| `acceptable_min` / `acceptable_max` | 60 / 92 | Outside these a block scores 0 (too soft / brittle). |
| `centre_tolerance` | 1.5 | Within this many points of the centre counts as dead on. |
| `score_at_target_edge` / `score_at_acceptable_edge` | 0.7 / 0.35 | Block score at the edge of the green band / the acceptable range. |
| `green_hardening_share` | 0.05 | A block's own hardening eases across the green band to this share at the centre line and above. Low so the thin tips of the crescent stay green while the thick middle catches up in a whole-head dip (Dec 17, 2026). |
| `neighbour_hardening_share` / `neighbour_share_when_green` | 0.3 / 0.1 | Share of a quenching block's hardening its out-of-liquid neighbours take along, and the extra factor for a neighbour already green. |
| `mostly_green_share` / `mostly_green_precision_floor` | 0.6 / 0.3 | With this share of blocks green: never an F for soft or brittle parts, and precision at least the floor. |
| `bad_block_share` | 0.25 | Otherwise, share of blocks too soft (or brittle) that makes the step an F. |
| `stress_to_crack` | 100 | Stress at which the head cracks (an F). |
| `stress_free` | 10 | Stress that costs nothing. A clean oil quench builds about 7. |
| `stress_penalty_at_crack` | 1.0 | Precision lost as stress climbs from 10 to 100. |
| `shock_stress_per_second_water` / `_oil` | 20 / 1 | Stress per second with the whole head under, scaled by the share that is under. |
| `boil_stress_per_second` / `boil_stress_free` | 12 / 0.65 | Stress per second from boiling above 65 %, rising steeply to the full rate at 100 %. |
| `stress_rate_water` / `_oil` | 2.5 / 1.0 | Multipliers of the boiling stress. |
| `gradient_free_degrees` / `gradient_stress_per_second` | 500 / 1 | Stress from touching blocks more than 500° apart. |
| `gravity` / `block_mass` | 1500 / 0.037 | Weight of the head (the pick head has mass 1). |
| `grip_stiffness` | 200000 | How firmly the best tongs hold the angle you set. Grabbed by one tip, the pick hangs about 30° (S) to 40° (C) down. |
| `grip_share_worst_tongs` | 0.7 | Grip of the worst tongs, as a share. |
| `tongs_bob_max` / `bob_cycle_seconds` / `bob_wobble_cycle_seconds` / `bob_wobble_share` | 18 / 2.8 / 1.15 / 0.35 | The grade C tongs' up-and-down bob: a slow swing with a quicker wobble on top. |
| `grip_damping_ratio` | 0.7 | How quickly a swing dies down. |
| `hand_stiffness` / `hand_max_accel` | 60 / 3000 | How quickly the hand follows the mouse, and its top acceleration (heavier heads accelerate slower). |
| `turn_degrees_per_second` / `turn_snap_degrees` | 120 / 5 | A and D turning speed, and the step the angle settles on. |
| `grab_reach_cells` | 0.4 | How far outside a block a click still grabs it. |
| `buoyancy_oil` / `_water` / `liquid_drag` | 0.11 / 0.13 / 6 | Lift and drag of a liquid on the parts that are in it. |
| `bucket_inner_width` / `bucket_depth` / `bucket_fill` / `bucket_gap` | 560 / 210 / 0.7 / 140 | Bucket size and how full they start. |
| `scroll_accel` / `scroll_max_speed` / `scroll_friction` / `scroll_bounce` | 1400 / 900 / 1600 / 0.3 | Sliding the buckets: speed gained while A or D is held, top speed, slowing once let go, bounce off the rail's end. |
| `fluid_columns` / `wave_speed` / `wave_damping` | 48 / 420 / 0.8 | The liquid surface: columns, wave speed, how fast waves die. |
| `slosh_gain` / `splash_gain` | 0.35 / 0.3 | How hard sliding the buckets, and the head moving in the liquid, make waves. A hard reversal at full speed spills about a quarter of a bucket. |
| `boil_blocks_for_full` / `_worst_tank` | 48 / 30 | Hot blocks under the surface that make the bath boil fully (High / Low tank). Raised for the 34-part crescent, which goes in whole (Dec 17, 2026). |
| `boil_response_seconds` / `boil_agitation` | 0.3 / 160 | How fast the boil follows the hot metal, and how hard it shakes the surface. |
| `oil_bath_start` / `water_bath_start` / `bath_heat_per_block_degree` / `bath_cool_per_second` | 40 / 18 / 0.002 / 0.5 | Bath temperatures. A bucket that has spilled heats up faster. |
| `oil_flask_quenches` | 5 | Quenches per flask. The first dip into oil uses one; when the tank is empty it takes a `quenching_oil` from Rascal's pack or the workshop. With none, the oil tank is drawn empty. Practice uses no oil. |
| `typical_*` | | Error sizes of the typical scripted player used by the tests: reaction 0.35 s, grabs 0.8 blocks off the balance point, hand jitter 5, lift-out timing ± 0.15 s, levels when more than 4° off. |

Stamina: `quench_per_second` (0.5) from stamina.tres while the head is held.

**Where it lands now (seeded typical players, oil).** S kit / High: about 94. A / High: 94.
B / Low: 93. C / Low: about 89 to 95 (the odd careless run still fails). The perfect player scores
about 96 with every kit; perfect play in water about 86, a typical player in water about 82.
