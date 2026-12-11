class_name CraftChainEntry
extends RefCounted
## One chip on the step bar: a step of the chain that leads to the finished item.

enum Status {
	HELD,     ## Already done before this run: Rascal holds what it makes. Shown in that item's colour.
	PENDING,  ## Still to do.
	ACTIVE,   ## Being played right now.
	DONE,     ## Passed in this run.
	FAILED,   ## An F: the run stopped here.
}

var recipe: CraftRecipe
var step: CraftStepDef
var status: Status = Status.PENDING
## The step's grade once known (HELD, DONE, FAILED); NONE while pending.
var grade: int = CraftGrade.NONE
## How it was resolved: &"manual", &"repeat", &"transmute", &"automatic" (empty until done).
var how: StringName = &""
var review: CraftStepReview
## For HELD chips: the item Rascal holds that stands for this step, and how many the run uses.
var held_item: StringName = &""
var held_qty: int = 0


func _init(p_recipe: CraftRecipe, p_step: CraftStepDef, p_status: Status = Status.PENDING, p_grade: int = CraftGrade.NONE) -> void:
	recipe = p_recipe
	step = p_step
	status = p_status
	grade = p_grade


func is_resolved() -> bool:
	return status == Status.HELD or status == Status.DONE or status == Status.FAILED
