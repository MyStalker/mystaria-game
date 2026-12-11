## Forging (`data/config/crafting/forging.tres`)

Forging turns the hot billet into the shape drawn on the anvil (design section 9.3). Every number
below lives in `forging.tres`; open it in Godot to see each one with a tooltip, or edit it as
text. Grade never changes the best possible score: a worse hammer, chisel, anvil or forge only
makes clean play harder.

**How a blow works.** The piece is a 14 × 8 grid of metal. A finished cell holds 1.0. Metal above
that is "excess" and shows as a raised lump with its amount (+1.2). A hammer pushes a cell's
excess into the neighbour on the side you hit; hit the middle of a cell and it spreads four
ways. Flat cells don't move, so a well-worked piece settles at exactly 1.0 everywhere. The chisel
trims a thick cell's excess off the top; on a flat cell it cuts into the metal itself. The billet
holds a little spare metal, which is trimmed away at the end.

**The ring.** A ring closes on the cursor before each blow. Click as it closes (inside the faint
inner circle) and the blow lands exactly where you aimed. Click early or late and it lands off
to one side. The ring's centre is always drawn exactly where the blow would land at that
moment, so the sway is never hidden.

### Shapes

| Setting | Now | What it does |
|---|---|---|
| `shapes` | pickaxe head, hammer head, chisel, shovel blade, tongs | One drawing per shape, one line per row: `.` empty anvil, `#` part of the shape, `B` part of the shape where the billet starts. Each forge step picks one by name (its `shape` setting in the recipe). |
| `grid_columns` / `grid_rows` | 14 / 8 | Size of the anvil grid. Every drawing must match it. |
| `billet_spare_share` | 0.08 | Spare metal in the billet beyond what the shape needs (8 %). |
| `flat_thickness` | 1.0 | How much metal a finished cell holds. |

Keep each billet at about 2 cells' worth of metal per `B` (shape cells × 1.08 ÷ billet cells
between 1.7 and 2.2). Thicker billets need more blows per lump with a grade C hammer.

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
(standard) 1.0 and Adamantite (heavy) 1.8 and hits three cells. Lighter tools also land
mistimed blows closer (fine control).

### Timing ring

| Setting | Now | What it does |
|---|---|---|
| `ring_close_seconds_light` / `_standard` / `_heavy` | 0.38 / 0.45 / 0.60 | How long the ring takes to close. Heavier tools swing slower. |
| `timing_window_best` / `_worst` | 0.20 / 0.14 s | How long around the closing counts as on time, with a High (S) anvil down to a Low (C) one. |
| `mistimed_offset_best` / `_worst` | 0.40 / 0.60 cells | How far a badly timed blow lands from the aim with a grade S tool, up to grade C. |
| `mistimed_full_offset_seconds` | 0.15 | How far outside the window a click has to be to land the full distance off. |
| `offset_turn_per_second` | 2.3 | How fast the direction of the drift turns. |

### Heat

| Setting | Now | What it does |
|---|---|---|
| `start_temperature` | 0 | Where the piece starts. 0 means the top of the material's working band (1150 for Boughsteel). |
| `cool_seconds_high` / `_low` | 10 / 8 | Seconds from the top of the working band to the bottom at a High or Low forge. |
| `reheat_seconds_high` / `_low` | 2 / 2.5 | Seconds a reheat takes at a High or Low forge. |
| `burn_seconds_in_forge` | 5 | Leaving the piece in the fire longer than this burns it (an F). |
| `cold_share_at_half` | 0.5 | Below the working band blows move less: this share at the material's "half" temperature (800), nothing at 700. |

The working band and burn temperature come from Boughsteel in `materials.tres`
(`forge_band_min` 900, `forge_band_max` 1150, `forge_half_below` 800, `forge_burn_above` 1250).

### Light tools on hot work

| Setting | Now | What it does |
|---|---|---|
| `hot_contact_seconds_per_blow` | 0.25 | Seconds of contact each blow counts for a tool that isn't safe on hot work (Trufula). Its `ignite_seconds` (1.0) of contact sets it on fire, so the fourth hot blow burns it. |
| `scorch_offset_growth` | 1.0 | How much wider a scorched tool lands mistimed blows, up to twice as wide just before it ignites. |
| `practice_offers_all_weights` | true | On the bench and in practice, all six tools are on the rack at the kit's grade. In a real craft only the tools Rascal owns are. |

### Scripted players (for tuning only)

| Setting | Now | What it does |
|---|---|---|
| `typical_aim_error_cells` | 0.08 | The typical player's hand wobble when clicking. |
| `typical_aim_lean_cells` | 0.33 | How far from a cell's centre they aim to push it. |
| `typical_timing_error_seconds` | 0.11 | How far from the ring's closing they click. |
| `typical_think_seconds` | 0.5 | Thought before each blow; the blow falls on the next closing after it. |
| `typical_give_up_par_multiple` | 2.5 | After this many par times they press Done if the piece would pass. |
| `typical_reheat_late_degrees` | 40 | How far below the working band they let the piece cool before reheating. |

### Where the numbers land now (pickaxe head)

- Perfect player: 100 with the S kit on High stations (about 17 s, 34 blows) and 100 with the C
  kit on Low stations (about 26 s, 48 blows). Every other forge shape also scores 100 with the C kit.
- Typical player, average of six runs: about 90 (a high A, often S) with the S kit on High
  stations and about 69 (a B) with the C kit on Low stations. Grade A and B kits fall in between.

### Common requests

- **"Forging is too slow."** Raise `metal_moved_per_blow`, or draw shapes closer to the billet.
- **"Grade C tools don't feel worse enough."** Lower `timing_window_worst` or raise
  `mistimed_offset_worst`. To make a C hammer need more blows, lower `metal_moved_per_blow`, but
  check the perfect player still finishes inside par (the tests do).
- **"The piece cools too fast."** Raise `cool_seconds_high` / `_low`.
- **"New tool shape."** Add a drawing to `shapes` and name it in the recipe's forge step.
