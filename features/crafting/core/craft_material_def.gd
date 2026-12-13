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
## How much work a tool of this material gets done per action, before the workpiece's own
## table (tool_speed_on) is applied. 1.0 = Boughsteel.
@export var processing_efficiency: float = 1.0
## Durability of a crafting tool of this material, as a multiple of the design's base value
## (tools.tres, crafting_tool_durability).
@export var durability_multiplier: float = 1.0

@export_group("As a workpiece")
## True for Adamantite: resistant stock that ordinary tools work at reduced force.
@export var resistant_stock: bool = false
## Physical mass of a workpiece of this material relative to Boughsteel (1.0). Heavier pieces
## resist acceleration, keep their momentum and hit harder in collisions (CraftHandling).
@export var mass_multiplier: float = 1.0
## How fast a workpiece of this material can be moved, turned or swung, relative to Boughsteel
## (1.0). Independent of mass: Adamantite is 0.5 (half speed) and 2.0 mass.
@export var manipulation_speed: float = 1.0
## Pitch of impact sounds on this material (below 1 is deeper). Placeholder for real cues.
@export var impact_pitch: float = 1.0
## Base tool wear when working this material (multiplies every tool's wear).
@export var wear_multiplier: float = 1.0
## Operations this material may go through (&"carve", &"forge"...). Empty = any. Trufula is
## never fired: it lists no smelt, cast, forge or quench.
@export var allowed_operations: Array[StringName] = []
## Work speed of a tool, by the tool's material, when it works this material: share of full
## speed (Trufula: Adamantite 1.0, Boughsteel 0.5). Materials not listed work at 1.0.
@export var tool_speed_on: Dictionary[StringName, float] = {}
## Wear multiplier of a tool, by the tool's material, when it works this material (Trufula:
## Adamantite 1, Boughsteel 4). Wear is charged per amount of material removed, so a slower
## tool does not also wear faster by taking longer. Materials not listed: 1.0.
@export var tool_wear_on: Dictionary[StringName, float] = {}
## Temperatures and other working facts for minigames and the Guide, by name. For Boughsteel:
## smelt_band_min, smelt_band_max, smelt_ideal, pour_max, pour_min, forge_band_min,
## forge_band_max, forge_half_below, forge_burn_above, quench_min_temperature. Read with
## value(&"smelt_ideal").
@export var working_values: Dictionary[StringName, float] = {}
## The Guide's recommended quenching medium (&"oil", &"water", &"air"; empty = never quenched).
@export var quench_medium: StringName = &""


func value(key: StringName, default: float = 0.0) -> float:
	return working_values.get(key, default)


## True if this material may go through `operation`.
func allows(operation: StringName) -> bool:
	return allowed_operations.is_empty() or allowed_operations.has(operation)


## Work speed of a tool made of `tool_material` on this material (tool efficiency x this
## material's table).
func speed_for_tool(tool_material: CraftMaterialDef) -> float:
	if tool_material == null:
		return 1.0
	return tool_material.processing_efficiency * tool_speed_on.get(tool_material.id, 1.0)


## Wear multiplier of a tool made of `tool_material` on this material.
func wear_for_tool(tool_material: CraftMaterialDef) -> float:
	var id: StringName = tool_material.id if tool_material != null else &""
	return wear_multiplier * tool_wear_on.get(id, 1.0)
