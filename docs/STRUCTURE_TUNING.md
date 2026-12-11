# Supports and cave-ins tuning guide

Every setting for structural stability, wooden supports and cave-ins lives in one file:
`data/config/structure.tres`. Open it in Godot (double-click it in the FileSystem dock; every value
has a tooltip) or as text. No code changes are needed. Ask in plain words ("give me 5 seconds to
escape", "supports should hold 4 tiles", "cave-ins should hurt less") and the change is usually one
number here.

## How it works, in one paragraph

Natural passages (open when the cave was made) never collapse. Every tile Rascal digs out is
measured in steps through open ground to the nearest natural passage, wooden support or pile of
rubble. Up to 3 steps is **stable**, 4 is **unstable** (pebbles fall and the tile gets a thin amber
outline), and 5 or more is **critical**: a cave-in starts. The tiles about to fall pulse red,
pebbles rain, the ground rumbles, and Rascal has 3 seconds to get clear or put a support up
nearby. The rumble starts quiet and grows louder, and the screen shake builds with it. If the
support makes the ground safe in time, the cave-in is called off. Otherwise the tiles become rubble.
If Rascal is still under them he loses health and is moved to the nearest safe tile he has already
explored, following open ground (never through walls). Rubble is soft, digs out in 2 strikes and
never contains ore. Roofs only fall after a warning, with one exception Rascal chooses: breaking a
support that is holding the roof up (see below).

## Stability

| Setting | Now | What it does |
|---|---|---|
| `stable_max_distance` | 3 | Dug tiles this many steps or fewer from a support, natural passage or rubble are stable. Raise it to let Rascal dig farther between supports. |
| `unstable_max_distance` | 4 | Up to this many steps is unstable (a warning only). Farther is critical and caves in. |
| `diagonal_steps` | on | A diagonal step counts as one step, so "3 tiles" means 3 in any direction. Off: only straight steps count, so the corners of a dug-out room are less safe. |
| `rubble_braces` | on | Rubble holds the roof up for the tiles beside it, so a cave-in that blocks a tunnel doesn't set off another one beyond it. |

## Cave-ins

| Setting | Now | What it does |
|---|---|---|
| `warning_seconds` | 3.0 | Time between the warning (rumble, red tiles, falling stones) and the roof coming down. |
| `collapse_includes_unstable` | on | The unstable tiles joined to a critical tile come down with it. Off: only the critical tiles fall (gentler). |
| `unstable_collapse_chance_per_second` | 0 | Chance per second that each unstable tile caves in on its own. 0 means unstable tiles are only a warning (Stalker's choice). |
| `collapse_damage` | 70 | Health lost if Rascal is caught (health is out of 100). |
| `relocation_max_tiles` | 10 | How far (in steps along open ground) a caught Rascal can be moved to safety. If there's no safe explored tile that close, the roof spares the tile he's standing on. |
| `rubble_terrain` | rubble | What collapsed tiles turn into. Rubble's own hardness (2) is in `data/terrain/rubble.tres`. |

## Wooden supports

Hold the **right mouse button** on an open tile within reach to put a support up; hold it on a
support to take it down and get the item back. Rascal walks straight through supports.

A support that is holding the roof up is different. The first click is refused and a yellow danger
symbol pops up over Rascal's head. For the next 60 seconds, one more click on a load-bearing support
breaks it (he still gets the item back) and the roof it was holding falls **at once**, with no
countdown. After 60 seconds the symbol comes back as the first step again.

| Setting | Now | What it does |
|---|---|---|
| `supports_on_expedition_start` | 10 | Rascal is topped up to this many supports when a cave starts. Stand-in for crafting; 0 turns it off. |
| `reach_tiles` | 2.0 | How far from Rascal a support can be placed or taken down. |
| `place_seconds` | 0.5 | How long to hold the button to put a support up. |
| `remove_seconds` | 0.75 | How long to hold the button to take one down. |
| `unsafe_removal_window_seconds` | 60 | After the danger symbol, how long the next click on a load-bearing support breaks it without another symbol. |
| `danger_symbol_seconds` | 1.5 | How long the danger symbol stays over Rascal's head. |
| `instant_collapse_on_support_removal` | on | The roof falls at once when its support is broken. Off: the usual 3-second warning. |

## Look and feel

| Setting | Now | What it does |
|---|---|---|
| `show_unstable_tiles` | on | Amber outline and the odd pebble on unstable tiles Rascal can see. |
| `unstable_color` / `warning_color` | amber / red | Colours of the unstable outline and the falling area. |
| `unstable_pebbles_per_second` | 0.6 | Pebbles per second from each visible unstable tile. |
| `warning_pebbles_per_second` | 6 | Pebbles per second from each tile about to fall (more as time runs out). |
| `warning_shake_pixels` / `warning_shake_end_pixels` | 0.4 / 2 | Camera shake when the warning starts, building to the second value just before the roof falls. |
| `collapse_shake_pixels` | 7 | Jolt when the roof comes down. 0 turns it off. |
| `support_color` | brown | Placeholder timber colour. |
| `enabled_kinds` | underground | Map kinds with cave-ins. The surface never has them. |

## The warning sound

The rumble is one looping file, `audio/sfx/structure_rumble_loop.wav` (grinding rock, groans and
trickling pebbles). The game plays it quietly when a warning starts and raises it to full volume as
the roof is about to fall. Two numbers at the top of `autoload/audio.gd` set that: `RUMBLE_QUIET_DB`
(-26, how quiet it starts) and `RUMBLE_RAMP_SECONDS` (3, how long the swell takes). Its full volume
is on the cue `audio/cues/structure_rumble.tres`. To use a different sound, drop a new file over the
old one.

## Debug

**F4** shows the stability overlay: every dug tile tinted green, amber or red with its step count,
supports marked "S", natural passages outlined in blue, and the seconds left on each cave-in.
