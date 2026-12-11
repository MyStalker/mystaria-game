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
nearby. If the support makes the ground safe in time, the cave-in is called off. Otherwise the tiles
become rubble. If Rascal is still under them he loses health and is moved to the nearest safe tile
he has already explored, following open ground (never through walls). Rubble is soft, digs out in
2 strikes and never contains ore.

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
| `unstable_collapse_chance_per_second` | 0 | Chance per second that each unstable tile caves in on its own. 0 means unstable tiles are only a warning. Try 0.02 for a little risk. |
| `collapse_damage` | 35 | Health lost if Rascal is caught (health is out of 100). |
| `relocation_max_tiles` | 10 | How far (in steps along open ground) a caught Rascal can be moved to safety. If there's no safe explored tile that close, the roof spares the tile he's standing on. |
| `rubble_terrain` | rubble | What collapsed tiles turn into. Rubble's own hardness (2) is in `data/terrain/rubble.tres`. |

## Wooden supports

Hold the **right mouse button** on an open tile within reach to put a support up; hold it on a
support to take it down and get the item back.

| Setting | Now | What it does |
|---|---|---|
| `supports_on_expedition_start` | 10 | Rascal is topped up to this many supports when a cave starts. Stand-in for crafting; 0 turns it off. |
| `reach_tiles` | 2.0 | How far from Rascal a support can be placed or taken down. |
| `place_seconds` | 0.5 | How long to hold the button to put a support up. |
| `remove_seconds` | 0.75 | How long to hold the button to take one down. |
| `allow_unsafe_removal` | on | Lets Rascal take down a support that is holding the roof (a cave-in warning then starts). Off: he refuses. |

## Look and feel

| Setting | Now | What it does |
|---|---|---|
| `show_unstable_tiles` | on | Amber outline and the odd pebble on unstable tiles Rascal can see. |
| `unstable_color` / `warning_color` | amber / red | Colours of the unstable outline and the falling area. |
| `unstable_pebbles_per_second` | 0.6 | Pebbles per second from each visible unstable tile. |
| `warning_pebbles_per_second` | 6 | Pebbles per second from each tile about to fall (more as time runs out). |
| `warning_shake_pixels` / `collapse_shake_pixels` | 1 / 7 | Camera shake during the rumble and when the roof comes down. 0 turns it off. |
| `support_color` | brown | Placeholder timber colour. |
| `enabled_kinds` | underground | Map kinds with cave-ins. The surface never has them. |

## Debug

**F4** shows the stability overlay: every dug tile tinted green, amber or red with its step count,
supports marked "S", natural passages outlined in blue, and the seconds left on each cave-in.
