class_name CraftRecipe
extends Resource
## A recipe: an ordered list of steps that ends in one item. One .tres per recipe in
## res://data/recipes/. New recipes need no code.

@export var id: StringName
@export var display_name: String = ""
## Which profession earns the XP.
@export var profession: StringName = &"blacksmithing"
## Progression tier (see records_xp.tres, tier_order).
@export var tier: StringName = &"boughsteel_basics"
## The material being worked: its temperatures and character are handed to minigames.
@export var material: StringName = &"boughsteel"
## Order in the recipe list.
@export var sort_order: int = 0
## False hides the recipe from the list (it is only made on the way to something else).
@export var listed: bool = true
@export_multiline var description: String = ""
@export var steps: Array[CraftStepDef] = []


func output_item() -> StringName:
	return steps[-1].output_item if not steps.is_empty() else &""


func output_quantity() -> int:
	return steps[-1].output_quantity if not steps.is_empty() else 0


func step(step_id: StringName) -> CraftStepDef:
	for s in steps:
		if s.id == step_id:
			return s
	return null


func step_index(step_id: StringName) -> int:
	for i in steps.size():
		if steps[i].id == step_id:
			return i
	return -1


## Total XP of every step, at grade S.
func total_xp() -> int:
	var total := 0
	for s in steps:
		total += s.xp_value
	return total
