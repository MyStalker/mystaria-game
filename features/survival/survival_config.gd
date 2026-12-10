class_name SurvivalConfig
extends Resource
## Tunable survival values (prototype, not balance). Edit res://data/config/survival.tres.
##
## "Work unit": the cost of one strike with a basic pickaxe. The excavation feature decides how
## many units an action costs and calls PlayerStats.try_spend_work(units).

@export_group("Maximums")
@export var max_health: float = 100.0
@export var max_mana: float = 100.0
@export var max_food: float = 100.0
@export var max_water: float = 100.0
## Sprint reserve size as a fraction of maximum mana (assignment: about 20%).
@export_range(0.0, 1.0) var sprint_reserve_fraction: float = 0.2

@export_group("Work costs")
## Food consumed per work unit. Approved ratio is 1 food : 2 water.
@export var food_per_work_unit: float = 0.25
## Water consumed per work unit.
@export var water_per_work_unit: float = 0.5
## Mana paid for each point of food the work needed but could not get (reserve energy).
@export var mana_per_missing_food: float = 2.0
## Mana paid for each point of water the work needed but could not get.
@export var mana_per_missing_water: float = 2.0

@export_group("Sprint")
## Sprint reserve spent per tile sprinted while in danger.
@export var sprint_cost_per_tile: float = 0.5
## Sprint reserve regained per tile walked normally (not sprinting, not standing still).
@export var sprint_regen_per_tile: float = 0.25
## Danger radius = enemy view range x this (assignment: three times).
@export var danger_range_multiplier: float = 3.0
## Provisional: once the reserve is empty, keep sprinting in danger on ordinary mana.
@export var sprint_uses_mana_when_reserve_empty: bool = true

@export_group("Home recovery")
## Sleeping at home raises health to at least this fraction of maximum (approved: 50%).
@export_range(0.0, 1.0) var home_min_health_fraction: float = 0.5
## How close (tiles) Rascal must be to the bed to sleep with the interact key.
@export var home_interact_range_tiles: float = 1.5
## Map kinds that get a home bed. A map can also set metadata "home_cell".
@export var home_map_kinds: Array[StringName] = [&"sandbox", &"hub"]

@export_group("Debug danger marker")
## Spawn a stationary test enemy so sprint costs can be verified without combat.
@export var debug_danger_marker_enabled: bool = true
@export var debug_danger_marker_map_kinds: Array[StringName] = [&"sandbox", &"underground", &"surface"]
## Test enemy's view range in tiles (its danger radius is this x danger_range_multiplier).
@export var debug_danger_view_range_tiles: float = 3.0
## The marker is placed on the open cell whose distance from spawn is closest to this.
@export var debug_danger_distance_tiles: float = 18.0
