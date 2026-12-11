## Quenching (`data/config/crafting/quenching.tres`)

Design: BLACKSMITHING_DESIGN.md section 9.4. Par is on the recipe step (8 s for the pick head,
including choosing the medium). Every value below can be changed in the Inspector; no code change
is needed.

**How a quench plays.** Click a medium. Hold the mouse button (or Space) to lower the head in.
Keep it level by moving the mouse left or right, stir with small up-and-down strokes, and let go
when the hardness needle is on the centre line. Precision is how close the hardness is to the
centre, minus the stress built up. Speed is par ÷ time to lift-out, as usual.

**What tool and station grade do (never the score).**
- Tongs: the head tilts on its own, up to `tilt_sway_degrees_max` (8°) with grade C tongs and not
  at all with grade S. The tilt is the spirit level at the top and the angle of the head. Level it
  with the mouse.
- Quench tank (the forge's part): how often you must stir. A High tank needs
  `stir_needed_per_second` (2.2 strokes a second); a Low one `stir_needed_per_second_worst_tank`
  (2.9). The blue stir bar drains until the next stroke is due.

| Setting | Value | What it does |
|---|---|---|
| `start_temperature` | 950 | Heat of the head as it arrives from the forge. |
| `waiting_cool_per_second` | 30 | Heat lost per second while it waits in the tongs. At these values there are 5 s before it drops below 800, the lowest heat that still hardens Boughsteel (`quench_min_temperature` in materials.tres). |
| `lower_seconds` | 0.35 | Time to lower it fully in. While part way in it cools unevenly. |
| `hardness_per_second` | 15 | Hardness gained per second at hardening rate 1. Oil reaches 78 in about 5.2 s. |
| `hardening_rate_water` / `oil` / `air` | 3.0 / 1.0 / 0.1 | Multipliers of the above. Air cannot reach the band before the step times out. |
| `jacket_hardening_slowdown` | 0.5 | A full steam jacket halves the hardening. |
| `cold_hardening_factor` | 0 | Share of hardening left if the head went in below 800. 0 = it cannot harden (an F when lifted out). |
| `target_min` / `target_centre` / `target_max` | 70 / 78 / 85 | The green band and its centre line. |
| `acceptable_min` / `acceptable_max` | 60 / 92 | Lifting out outside these is an F (too soft / brittle). |
| `centre_tolerance` | 1.0 | Within this many points of the centre counts as dead on. |
| `score_at_target_edge` / `score_at_acceptable_edge` | 0.5 / 0.2 | Hardness part of precision at the edge of the green band / of the acceptable range. |
| `stress_to_crack` | 100 | Stress at which the head cracks (an F). |
| `stress_free` | 10 | Stress that costs nothing. A clean oil quench builds about 9. |
| `stress_penalty_at_crack` | 1.0 | Precision lost as stress climbs from 10 to 100. |
| `uneven_stress_per_second` | 20 | Stress per second at unevenness 1 and stress rate 1. |
| `stress_rate_water` / `oil` / `air` | 2.5 / 1.0 / 0.2 | How harshly each medium turns uneven cooling into stress. |
| `shock_stress_per_second_water` / `oil` / `air` | 10 / 1 / 0 | Stress per second even when cooling is perfectly even. Makes water the wrong choice for Boughsteel even for a careful player. |
| `depth_unevenness` | 1.0 | Unevenness while only part way in (times the share still out). |
| `tilt_free_degrees` | 1 | Tilt that does no harm. |
| `tilt_full_unevenness_degrees` | 6 | Tilt beyond the free 1° that counts as fully uneven. |
| `tilt_sway_degrees_max` | 8 | Tongs' own tilt with the worst tongs (design: 0 to 8°). |
| `tilt_sway_cycle_seconds` / `tilt_wobble_cycle_seconds` / `tilt_wobble_share` | 2.8 / 1.15 / 0.35 | Shape of the sway: a slow swing with a quicker wobble on top. |
| `pixels_per_degree` | 8 | Mouse pixels sideways per degree of correction. |
| `stir_needed_per_second` / `_worst_tank` | 2.2 / 2.9 | Strokes per second the bath needs (High / Low tank). Design start value was 2; raised so stirring matters with the best tank too. |
| `jacket_build_seconds` | 0.4 | Seconds overdue for a stroke before the steam jacket is fully formed. |
| `stroke_min_pixels` | 10 | Smallest up or down mouse movement that counts as a stroke. |
| `oil_flask_quenches` | 5 | Quenches per flask. The tank starts full; when empty, choosing oil takes one `quenching_oil` from Rascal's pack or the workshop. The flask is written into the record. Practice uses no oil. |
| `bubble_interval_seconds` | 0.4 | Gap between bubbling sounds. |
| `typical_*` | | Error sizes of the typical scripted player used by the tests (reaction 0.3 s, hand jitter 6 px, strokes every 0.44 ± 0.1 s with a 15% chance of a 0.4 s lapse, lift-out timing ± 0.15 s). |

Stamina: `quench_per_second` (0.5) from stamina.tres while the head is in. A normal quench costs
about 2.7 and no mana.

**Where it lands now (40 seeded typical players, oil).** S kit / High: average 93 (about half S,
half A). A kit / High: 89. B kit / Low: 75. C kit / Low: 66 (almost all B). Water drops each of
these by 17 to 20 points. The perfect player scores 100 with every kit; perfect play in water
scores about 90.
