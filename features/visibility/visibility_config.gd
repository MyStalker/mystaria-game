class_name VisibilityConfig
extends Resource
## Tunables for line of sight, fog of war and the minimap. Edit
## res://data/config/visibility.tres in the inspector. Prototype values, not final art direction.

@export_group("Sight")
## Map kinds that use line of sight. Surface/overworld can opt in later.
@export var enabled_kinds: Array[StringName] = [&"underground", &"sandbox"]
## Rendering extent in tiles (eye to cell centre). Not a gameplay sight radius: keep it larger
## than half the screen at the widest zoom so open caverns are not cut off.
@export var max_sight_tiles: float = 32.0
## Evaluate sight only out to the corner of the screen (plus a margin) at the current zoom,
## capped by max_sight_tiles. Rascal still sees everything on screen; areas never on screen are
## not mapped until they are. Turn off to always use max_sight_tiles (slower in open caverns).
@export var limit_sight_to_screen: bool = true
## Extra tiles beyond the screen corner, so walking or zooming never shows an unmapped edge.
@export var screen_margin_tiles: float = 2.0
## Sight is recomputed whenever Rascal moves this many pixels (or visible terrain changes).
## Smaller is smoother peeking around corners, larger is cheaper.
@export var recompute_distance_px: float = 4.0

@export_group("Fog")
## Brightness of remembered (out of sight) areas after they are turned monochrome.
@export_range(0.0, 1.0) var remembered_brightness: float = 0.75
## Added after greying, so dark floors in memory stay distinguishable from unexplored black.
@export_range(0.0, 0.5) var remembered_lift: float = 0.1
## Tint multiplied into remembered areas (white = pure grey).
@export var remembered_tint: Color = Color(0.86, 0.9, 1.0)
## Colour of never-seen areas.
@export var unseen_color: Color = Color(0.0, 0.0, 0.0)
## Soft fog edges (Stalker, 2026-12-15: no squares). Drawing only; sight stays per cell.
## Narrow soft edge (tiles) inside a seen cell against any hidden cell. Nothing inside a hidden
## cell ever shows, whatever these are set to.
@export_range(0.05, 0.9) var soft_edge_tiles: float = 0.3
## Blur of the wide soft edge against hidden cells: tap offset in tiles (the fade spans about
## 0.5 + this inside the seen cells).
@export_range(0.0, 0.6) var soft_blur_tiles: float = 0.35
## Where sight needs light: each light is fully seen out to this share of its radius, then fades
## smoothly to nothing `light_edge_tiles` past its radius (so the lit area reads as a circle).
@export_range(0.1, 1.0) var light_full_share: float = 0.55
@export_range(0.0, 1.5) var light_edge_tiles: float = 0.25
## Rascal's own cell is always seen: a soft disc this wide round his feet (tiles).
@export var eye_full_tiles: float = 0.35
@export var eye_reach_tiles: float = 0.95

@export_group("Minimap")
@export var minimap_enabled: bool = true
## Unused since the minimap became a fixed-size disc (Minimap.DIAMETER; the window of cells fills it).
@export var minimap_cell_px: int = 5
## Cells shown across the minimap (square window centred on Rascal).
@export var minimap_window_cells: int = 40
## Colour of open ground on the minimap (solid terrain uses its own placeholder colour).
@export var minimap_open_color: Color = Color(0.78, 0.7, 0.58)
@export var minimap_player_color: Color = Color(1.0, 0.95, 0.4)
@export var minimap_background: Color = Color(0.0, 0.0, 0.0, 0.7)
