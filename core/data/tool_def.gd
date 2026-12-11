class_name ToolDef
extends ItemDef
## Data definition for a tool (pickaxe, prospector ...). Durability *values* are per-instance
## state held by ToolInstance; this resource only holds the static stats.

enum ToolType { PICKAXE, PROSPECTOR, WEAPON }

@export var tool_type: ToolType = ToolType.PICKAXE
## Work applied to a terrain cell per successful strike.
@export var mining_power: float = 1.0
## Seconds between swings while the mining input is held.
@export var swing_interval: float = 0.35
@export var max_durability: int = 200
## How far the tool reaches, in tiles, from Rascal's centre to the nearest edge of the target cell.
## Mining strikes the first solid cell in the mouse direction within this distance.
@export var reach_tiles: float = 1.0
## Prospector settings (ignored by pickaxes).
@export var scan_range_tiles: float = 12.0
@export var scan_cone_degrees: float = 30.0
@export var surface_scan_radius_tiles: float = 40.0
