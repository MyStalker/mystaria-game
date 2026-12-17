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
## Sprint reserve size as a fraction of maximum mana: the free sprint before mana is touched.
## Was 20%; doubled to 40% (Stalker, Dec 17: "twice as much free sprint").
@export_range(0.0, 1.0) var sprint_reserve_fraction: float = 0.4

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
## Sprint reserve spent per tile sprinted (always, not only near enemies: Stalker, 2026-12-10).
@export var sprint_cost_per_tile: float = 0.5
## Sprint reserve regained per second whenever Rascal isn't sprinting, standing or moving. Free.
@export var sprint_regen_per_second: float = 4.0
## Provisional: once the reserve is empty, keep sprinting on ordinary mana.
@export var sprint_uses_mana_when_reserve_empty: bool = true

@export_group("Home recovery")
## Sleeping at home raises health to at least this fraction of maximum (approved: 50%).
@export_range(0.0, 1.0) var home_min_health_fraction: float = 0.5
## How close (tiles) Rascal must be to the bed to sleep with the interact key.
@export var home_interact_range_tiles: float = 1.5
## Map kinds that get a home bed. A map can also set metadata "home_cell".
@export var home_map_kinds: Array[StringName] = [&"sandbox", &"hub"]
