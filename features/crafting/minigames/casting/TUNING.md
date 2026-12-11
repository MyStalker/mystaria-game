## Casting

Design: `BLACKSMITHING_DESIGN.md` section 9.2. Settings: `data/config/crafting/casting.tres`
(class `CastingConfig`; every value has a tooltip in the Inspector). Par is on the recipe step
(`data/recipes/boughsteel_billets.tres`, cast step: 12 s for two moulds).

### How it plays

Move the mouse to aim the crucible. Hold the left button and drag down to tip it: the further
down, the faster it pours. Let go and it rights itself. Fill each billet mould to its white line
before the heat gauge reaches the freezing point. Space sets the crucible down once every mould is
past the red 80% mark; the step also ends by itself once every mould sits on or above its green
band with nothing pouring.

- **Flow gauge** (left): green band is the ideal flow (40% to 70%). Above it the stream splashes
  metal out; below it the trickle chills the metal faster.
- **Heat gauge** (right): runs from Boughsteel's `pour_max` 1,400° down to `pour_min` 1,250°
  over `freeze_seconds`, starting at the first pour.
- **Moulds**: white line = full; green band = counts as perfect; red marks = `min_fill`.
- **Sway brackets**: pale brackets under the crucible show how far a cruder crucible swings the
  stream either way. The stream visibly swings with it.
- **Aim marker**: the small triangle is where the tongs are heading; cruder tongs lag behind it.

### Scoring

Speed 0.4, precision 0.6 (the design leans casting to precision). Precision is half "share of
poured metal that landed in the moulds" and half "how close each mould is to its line" (full marks
inside the band, falling to zero `fill_error_for_zero` beyond it).

F: a mould is still under `min_fill` when the metal freezes or the crucible runs dry, or the step
passes three par times.

### What the kit changes (never the best score)

| Implement | Comes from | Best | Worst | What changes |
|---|---|---|---|---|
| Crucible | casting bench part | 0 px | 20 px | Stream sway to steer against |
| Billet moulds | casting bench part | ±5% | ±3% | Width of the "perfect" band |
| Tongs | tool kit, precision | 14 /s | 5 /s | How quickly the crucible follows the mouse |
| Tongs | tool kit, power | 6 /s | 3 /s | How quickly it tips and rights itself (more metal after you let go) |

On the bench the crucible and moulds follow the station tier (Low/High) and the tongs follow the
kit grade, so the station switch matters most here.

### Numbers that moved from the design's starting values

Tuned with the scripted players before anyone has played it; all are first guesses for Stalker's
playtest.

| Setting | Design | Now | Why |
|---|---|---|---|
| `stream_sway_max` | 10 px | 20 px | 10 px against a 40 px mould mouth barely mattered |
| `fill_tolerance_worst` | 3.5% | 3% | So Low moulds are noticeably stricter |
| `mould_mouth_width` | (new) | 40 px | Narrow enough that aim matters |
| `pour_rate` | (new) | 0.36 a second at full flow | Perfect play with the worst kit takes about 11.5 s against par 12 |
| `chill_cooling_factor` | (new) | 2x | 3x froze too many ordinary pours |
| `spare_metal_share` | (new) | 0.4 | 0.3 ran the crucible dry on bad-but-not-awful pours |

### Scripted players (tests/unit/test_crafting_casting.gd)

| Player | Grade C kit, Low stations | Grade S kit, High stations |
|---|---|---|
| Perfect | 100 (S), about 11.5 s | 100 (S), about 9.6 s |
| Typical (16 runs) | about 74 (B) | about 86 (high A) |

The typical player's error sizes are the "Scripted typical player" settings in `casting.tres`
(reaction 0.25 s, aim error 10 px, flow error 0.12, stopping error 6% of a mould, steers against
half the sway). Bad players: a trickler freezes the metal, a spiller runs the crucible dry, doing
nothing times out.

### Sound

Placeholder cues in `cues/`, synthesised by `tools/generate_casting_audio.py` (original,
no third-party material). Glugs come faster with more flow and get deeper as the stream thickens
(`cast_pour_thin`, `cast_pour`, `cast_pour_heavy`); `cast_splash` when pouring too fast,
`cast_sizzle` when metal hits the bench, `cast_tink` when a mould reaches its band, `cast_grip`
when the tongs take hold, `cast_done` and `cast_freeze` at the end. Replace a sound by
overwriting its WAV.
