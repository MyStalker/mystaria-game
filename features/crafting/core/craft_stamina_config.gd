class_name CraftStaminaConfig
extends Resource
## Working stamina and work costs (BLACKSMITHING_DESIGN.md section 7).
## Edit res://data/config/crafting/stamina.tres.

@export_group("Working stamina pool")
## Pool size as a share of maximum mana (0.30 = 30 points at 100 mana).
@export_range(0.0, 1.0) var working_stamina_fraction: float = 0.30
## Free regeneration per second, measured in minigame time (so the speed slider changes nothing).
@export var working_stamina_regen_per_second: float = 1.0
## Mana paid per point of stamina the pool could not cover.
@export var stamina_overdraft_to_mana: float = 1.0

@export_group("Stamina per action")
## Minigames look these up by name with cost(&"bellows_pump"). A minigame thread may add its own
## entries here; unknown names cost 0 and print a warning.
@export var action_costs: Dictionary[StringName, float] = {
	&"bellows_pump": 1.0,
	&"ash_scoop": 1.5,
	&"add_fuel": 0.5,
	&"pour_per_second": 0.5,
	&"blow_light": 0.75,
	&"blow_standard": 1.5,
	&"blow_heavy": 3.0,
	&"quench_per_second": 0.5,
}

@export_group("Work units per step")
## Work units charged when a step starts, by operation. One unit is one starting-pickaxe strike
## (0.25 food and 0.5 water). A recipe step can override its own.
@export var work_units_by_operation: Dictionary[StringName, float] = {
	&"smelt": 4.0, &"cast": 2.0, &"forge": 6.0, &"quench": 1.0, &"assemble": 1.0,
}
## Used for operations missing from the table above.
@export var work_units_default: float = 1.0


func cost(action: StringName) -> float:
	if not action_costs.has(action):
		push_warning("CraftStaminaConfig: no stamina cost named '%s' (stamina.tres, action_costs)" % action)
		return 0.0
	return action_costs[action]


func work_units(operation: StringName) -> float:
	return work_units_by_operation.get(operation, work_units_default)
