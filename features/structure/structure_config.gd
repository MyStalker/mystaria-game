class_name StructureConfig
extends Resource
## Tunables for structural stability, wooden supports and cave-ins. Edit
## res://data/config/structure.tres in the inspector (every value has a tooltip) or as text.
## Plain-language guide: docs/STRUCTURE_TUNING.md. Prototype values, not balance.

@export_group("Where it applies")
## Map kinds with stability and cave-ins. Surface mining has no cave-ins (MINING_DESIGN.md).
@export var enabled_kinds: Array[StringName] = [&"underground"]

@export_group("Stability")
## Dug tiles this many steps (or fewer) from a support, a natural passage or settled rubble are
## stable. Natural passages themselves are always stable.
@export var stable_max_distance: int = 3
## Dug tiles up to this many steps away are unstable (a warning: pebbles fall, the tile is marked).
## Anything farther is critical and starts a cave-in.
@export var unstable_max_distance: int = 4
## Count a diagonal step as one step, so "3 tiles" means 3 in any direction (a square). Off: only
## straight steps count, so diagonal corners of a dug room are farther away (a diamond).
@export var diagonal_steps: bool = true
## Collapsed rubble holds the roof up like a support for the tiles beside it. Stops one cave-in
## from setting off a chain of others when it blocks a tunnel.
@export var rubble_braces: bool = true

@export_group("Cave-ins")
## Seconds of warning (rumble, falling stones, red tiles) between a cave-in starting and the roof
## coming down. Placing a support in time stops it.
@export var warning_seconds: float = 3.0
## When a critical tile starts a cave-in, the unstable tiles joined to it come down too. Off: only
## the critical tiles collapse.
@export var collapse_includes_unstable: bool = true
## Chance per second that each unstable tile starts a cave-in by itself (with the usual warning).
## Stalker, 2026-12-11: keep 0, unstable tiles are only a warning; roofs fall only when warned.
@export_range(0.0, 1.0) var unstable_collapse_chance_per_second: float = 0.0
## Health Rascal loses if he is still under the falling roof (out of 100 by default).
@export var collapse_damage: float = 70.0
## After being caught, Rascal is moved to the nearest safe open tile he has explored, at most this
## many steps away, following open ground (never through walls). If there is none, the roof spares
## the tile he is standing on instead.
@export var relocation_max_tiles: int = 10
## Terrain the collapsed tiles turn into (soft, gives nothing when dug).
@export var rubble_terrain: StringName = &"rubble"

@export_group("Wooden supports")
## The item placed as a support.
@export var support_item: StringName = &"wooden_support"
## Supports Rascal is topped up to when an underground expedition starts (stand-in for crafting).
## 0 disables the top-up.
@export var supports_on_expedition_start: int = 10
## How far from Rascal (tiles, to the tile centre) a support can be placed or taken down.
@export var reach_tiles: float = 2.0
## Seconds to hold the right mouse button to put a support up.
@export var place_seconds: float = 0.5
## Seconds to hold the right mouse button to take a support down (the item comes back).
@export var remove_seconds: float = 0.75
## Taking down a support that holds up the roof: the first try, Rascal refuses and a danger symbol
## appears over his head. For this many seconds after that, the next click on a load-bearing
## support breaks it at once (no hold needed) and the symbol doesn't appear again.
@export var unsafe_removal_window_seconds: float = 60.0
## How long the danger symbol stays over Rascal's head.
@export var danger_symbol_seconds: float = 1.5
## A roof brought down by breaking its support falls at once, with no warning (Stalker,
## 2026-12-11; he was warned by the danger symbol). Off: the usual warning applies.
@export var instant_collapse_on_support_removal: bool = true

@export_group("Look and feel")
## Thin outline on unstable tiles Rascal can see.
@export var show_unstable_tiles: bool = true
@export var unstable_color: Color = Color(1.0, 0.7, 0.2, 0.55)
## Colour of tiles about to cave in (pulses faster as time runs out).
@export var warning_color: Color = Color(1.0, 0.2, 0.15, 0.35)
## Pebbles falling per second from each visible unstable tile, and from each tile about to fall.
@export var unstable_pebbles_per_second: float = 0.6
@export var warning_pebbles_per_second: float = 6.0
## Camera shake while the roof rumbles: light when the warning starts, building to the second
## value just before it falls; then a jolt when it comes down (pixels; 0 disables).
@export var warning_shake_pixels: float = 0.4
@export var warning_shake_end_pixels: float = 2.0
@export var collapse_shake_pixels: float = 7.0
@export var support_color: Color = Color(0.63, 0.45, 0.24, 1.0)
