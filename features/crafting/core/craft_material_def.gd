class_name CraftMaterialDef
extends Resource
## One tool / workpiece material (BLACKSMITHING_DESIGN.md sections 5.2 and 8). Listed in
## res://data/config/crafting/materials.tres.

@export var id: StringName
@export var display_name: String = ""
## &"light", &"standard" or &"heavy": which of the three hammers and chisels a tool of this
## material is.
@export var weight_class: StringName = &"standard"

@export_group("As a tool")
## Force of one action, relative to Boughsteel (1.0).
@export var force_per_action: float = 1.0
## How wide an area one action affects, relative to Boughsteel (1.0). Small / medium / wide.
@export var area: float = 1.0
## Smallest useful correction, relative to Boughsteel (1.0). Lower is finer.
@export var fine_control: float = 1.0
## Working stamina one action costs.
@export var stamina_per_action: float = 1.5
## Force multiplier on Adamantite and other resistant stock (0 = cannot work it at all).
@export var force_on_resistant_stock: float = 0.5
## False for Trufula: the tool scorches and then burns above `safe_temperature`.
@export var safe_on_hot_work: bool = true
## Hottest workpiece a tool of this material may touch (only used when not safe on hot work).
@export var safe_temperature: float = 200.0
## Seconds held above the safe temperature before the tool catches fire and is destroyed.
@export var ignite_seconds: float = 1.0
## Wear per action relative to Boughsteel (0 = practically none). Not used yet.
@export var wear: float = 1.0

@export_group("As a workpiece")
## True for Adamantite: resistant stock that ordinary tools work at reduced force.
@export var resistant_stock: bool = false
## Temperatures and other working facts for minigames and the Guide, by name. For Boughsteel:
## smelt_band_min, smelt_band_max, smelt_ideal, pour_max, pour_min, forge_band_min,
## forge_band_max, forge_half_below, forge_burn_above, quench_min_temperature. Read with
## value(&"smelt_ideal").
@export var working_values: Dictionary[StringName, float] = {}
## The Guide's recommended quenching medium (&"oil", &"water", &"air"; empty = never quenched).
@export var quench_medium: StringName = &""


func value(key: StringName, default: float = 0.0) -> float:
	return working_values.get(key, default)
