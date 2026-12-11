## Forging (`data/config/crafting/forging.tres`)

Forging turns the hot billet into the shape drawn on the anvil (design section 9.3). Every number
below lives in `forging.tres`; open it in Godot to see each one with a tooltip, or edit it as
text. Grade never changes the best possible score: a worse hammer, chisel, anvil or forge only
makes clean play harder.

**How a blow works.** The piece is a 14 × 8 grid of metal. A finished cell holds 1.0. Metal above
that is "excess" and shows as a raised lump with its amount (+1.2). A hammer drives a cell's
excess away from the hammer: hit the top of a lump and the metal goes down, hit its left side
and it goes right. Hit the middle of a cell and it spreads four ways. Flat cells don't move, so a well-worked piece settles at exactly 1.0 everywhere. The chisel
trims a thick cell's excess off the top; on a flat cell it cuts into the metal itself. The billet
holds a little spare metal, which is trimmed away at the end.

**Charging and the sway.** Hold the left mouse button and the charge bar under the cursor
fills. Let go inside the green sweet spot for a full blow. Let go early and the blow carries
only part of its power. Hold past the sweet spot and the hammer starts to rattle: the landing
point jumps about at random, fast, and further the longer you hold. Separately, worse tools
carry the landing point round a slow, steady figure 8 (drawn faintly around the cursor); grade S
tools don't sway at all. The sway always moves at the same speed; a worse tool only traces a
bigger 8. The landing marker is always drawn exactly where the blow would land at that moment,
so you can steer against it. The charge logic lives in `CraftHammerCharge`
(`features/crafting/minigame/craft_hammer_charge.gd`), shared with assembly.

**Reheating and strain.** Hold Space (or hold the mouse on the forge) and the tongs carry the
piece into the fire over one second; let go and they carry it back out over one second. No blows
while it is in the tongs. While the piece is in the fire a strain bar rises. Above 75 % strain
the piece loses precision quickly. Out of the fire, strain falls twice as fast as the heat does,
so short, regular visits to the fire are safe and long ones are not.

### Shapes

| Setting | Now | What it does |
|---|---|---|
| `shapes` | pickaxe head, hammer head, chisel, shovel blade, tongs | One drawing per shape, one line per row: `.` empty anvil, `#` part of the shape, `B` part of the shape where the billet starts. Each forge step picks one by name (its `shape` setting in the recipe). |
| `grid_columns` / `grid_rows` | 14 / 8 | Size of the anvil grid. Every drawing must match it. |
| `billet_spare_share` | 0.08 | Spare metal in the billet beyond what the shape needs (8 %). |
| `flat_thickness` | 1.0 | How much metal a finished cell holds. |

Keep each billet at about 2 cells' worth of metal per `B` (shape cells × 1.08 ÷ billet cells
between 1.7 and 2.2). Thicker billets need more blows per lump with a grade C hammer.

### Cast pieces

When the forge step's input is a casting (an item whose id ends in `_casting`, such as the pick
head cast in the pickaxe head mould, or a step setting `start = "casting"`), the piece starts in
the shape instead of as a billet: the thick body holds the extra metal, the cells next to it are
partly full and the thin edges run short. A better casting grade starts more even. The total
metal is the same as a billet's, so the job is to drive the body's excess out to the edges and
trim the spare.

| Setting | Now | What it does |
|---|---|---|
| `cast_fill_thin_worst` / `_best` | 0.2 / 0.5 | How full the thin edges start, from a grade C casting to a grade S one. |
| `cast_fill_near_worst` / `_best` | 0.5 / 0.75 | The same for shape cells next to the body. |
| `cast_evenness_unknown` | 0.5 | How even a casting of no known grade starts (bench and practice). |

Keep even the best casting below `match_for_zero_precision` (it starts at about 67 % now), or
Done on a raw casting would pass with a free speed score.

### Scoring

| Setting | Now | What it does |
|---|---|---|
| `match_for_full_precision` | 0.97 | Shape match that gives full precision. |
| `match_for_zero_precision` | 0.70 | Shape match that gives zero precision. Pressing Done below this is an F ("nowhere near the shape"), so Done on a raw billet can't earn a free speed score. |
| `cut_needed_penalty` | 1.0 | Precision lost per share of needed metal cut away. Cutting 10 % of the shape's metal costs another 0.10 on top of the worse match. |
| `min_mass_share` | 0.85 | Cutting the piece below 85 % of the metal the shape needs is an F. |
| `chime_match` | 0.90 | Match at which the rising chime plays. |

Speed is par ÷ time taken, as for every step. Par is 30 s, set on the recipe's forge step.

### Blows

| Setting | Now | What it does |
|---|---|---|
| `metal_moved_per_blow` | 1.6 | Metal a hammer blow moves with a grade S Boughsteel hammer on hot metal. Grade C moves 0.7 of that (1.12), so thick lumps take two blows instead of one. The design's starting value was 1.0; at 1.0 a perfect player could not finish a pickaxe head inside par with grade C tools, so it was raised. |
| `metal_cut_per_blow` | 1.0 | Metal a chisel blow cuts, scaled the same way. |
| `spread_zone_cells` | 0.12 | How close to a cell's centre counts as "spread four ways". |
| `wide_area_from` | 1.4 | Tools whose material area is at least this (Adamantite) hit three cells side by side. |

Material character comes from `materials.tres`: Trufula (light) moves 0.6 per blow, Boughsteel
(standard) 1.0 and Adamantite (heavy) 1.8 and hits three cells. Lighter tools also sway a
little less (fine control).

### Charge

| Setting | Now | What it does |
|---|---|---|
| `charge_seconds_light` / `_standard` / `_heavy` | 0.5 / 0.6 / 0.8 | Seconds of holding from an empty to a full charge. Heavier tools wind up slower. |
| `sweet_centre` | 0.75 | Centre of the sweet spot on the charge bar. Below its low edge a blow carries charge ÷ low edge of its power. |
| `sweet_half_width_best` / `_worst` | 0.10 / 0.06 | Half the sweet spot's width with a High (S) anvil down to a Low (C) one: 65–85 % down to 69–81 %. |
| `overcharge_shake_cells` | 0.6 | How far the hammer rattles at a full overcharge. It starts at the spot's top edge and grows to this at a full bar. |
| `overcharge_shake_interval` | 0.03 s | Time between rattle jumps (a fast, random shake). |

### Sway

| Setting | Now | What it does |
|---|---|---|
| `sway_cells_c` / `_b` / `_a` | 1.2 / 0.6 / 0.3 cells | How far a tool of that grade sways either side of the aim (the 8 is half as tall). Grade S does not sway. Lighter tools sway a little less (fine control). |
| `sway_speed_cells_per_second` | 0.5 | How fast the landing point travels along the 8. The same for every tool. |

### Heat

| Setting | Now | What it does |
|---|---|---|
| `start_temperature` | 0 | Where the piece starts. 0 means the top of the material's working band (1150 for Boughsteel). |
| `cool_seconds_high` / `_low` | 15 / 12 | Seconds from the top of the working band to the bottom at a High or Low forge (was 10 / 8: heat now falls 50 % slower). |
| `reheat_seconds_high` / `_low` | 1 / 1.25 | Seconds a reheat takes through the working band at a High or Low forge (was 2 / 2.5: heat now rises twice as fast). |
| `tongs_seconds` | 1.0 | Seconds the tongs take to carry the piece into the fire while Space is held, and back out after it is let go. |
| `burn_seconds_in_forge` | 5 | Leaving the piece in the fire longer than this burns it (an F). |
| `cold_share_at_half` | 0.5 | Below the working band blows move less: this share at the material's "half" temperature (800), nothing at 700. |

The working band and burn temperature come from Boughsteel in `materials.tres`
(`forge_band_min` 900, `forge_band_max` 1150, `forge_half_below` 800, `forge_burn_above` 1250).

### Strain

| Setting | Now | What it does |
|---|---|---|
| `strain_full_seconds` | 3.2 | Seconds in the fire that take strain from empty to full. A normal reheat through the working band (2 s High, 2.5 s Low) stays under the limit if strain had time to fall first. |
| `strain_limit` | 0.75 | Strain above this (75 %) damages the piece. |
| `strain_damage_per_second` | 0.25 | Precision lost per second above the limit (a quarter of the step's precision every second). |
| `strain_fall_vs_heat` | 2.0 | How much faster strain falls than heat out of the fire: the bar empties in half the time the piece takes to cool through its working band. |

### Light tools on hot work

| Setting | Now | What it does |
|---|---|---|
| `hot_contact_seconds_per_blow` | 0.25 | Seconds of contact each blow counts for a tool that isn't safe on hot work (Trufula). Its `ignite_seconds` (1.0) of contact sets it on fire, so the fourth hot blow burns it. |
| `scorch_sway_cells` | 0.6 | Sway (cells) a scorched light tool has gained by the time it ignites. |
| `practice_offers_all_weights` | true | On the bench and in practice, all six tools are on the rack at the kit's grade. In a real craft only the tools Rascal owns are. |

### Scripted players (for tuning only)

| Setting | Now | What it does |
|---|---|---|
| `typical_aim_error_cells` | 0.08 | The typical player's hand wobble when clicking. |
| `typical_aim_lean_cells` | 0.33 | How far from a cell's centre they aim to push it. |
| `typical_charge_error` | 0.07 | How far from the sweet spot's centre they let go (share of the bar, one standard deviation). |
| `typical_think_seconds` | 0.5 | Thought before each blow; the blow falls on the next closing after it. |
| `typical_give_up_par_multiple` | 2.5 | After this many par times they press Done if the piece would pass. |
| `typical_sway_lag_seconds` | 0.3 | How late the typical player reacts to the sway when steering against it. |
| `typical_reheat_late_degrees` | 40 | How far below the working band they let the piece cool before reheating. |

### Where the numbers land now (pickaxe head)

- Perfect player: 100 with the S kit on High stations (about 17 s, 34 blows) and 100 with the C
  kit on Low stations (about 26 s, 48 blows). Every other forge shape also scores 100 with the C kit.
- Typical player, average of six runs: about 90 (S) with the S kit on High stations (no sway)
  and about 67 (a B) with the C kit on Low stations. Grade A and B kits fall in between.

### Common requests

- **"Forging is too slow."** Raise `metal_moved_per_blow`, or draw shapes closer to the billet.
- **"Grade C tools don't feel worse enough."** Lower `sweet_half_width_worst` or raise
  `sway_cells_c`. To make a C hammer need more blows, lower `metal_moved_per_blow`, but
  check the perfect player still finishes inside par (the tests do).
- **"The piece cools too fast."** Raise `cool_seconds_high` / `_low`.
- **"Strain punishes too hard."** Raise `strain_full_seconds` or lower `strain_damage_per_second`.
- **"New tool shape."** Add a drawing to `shapes` and name it in the recipe's forge step.
