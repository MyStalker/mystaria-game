class_name CraftWorkpiece
extends RefCounted
## One unfinished component: a step that was started, worked part-way and put down. Kept on the
## workshop (CraftWorkshop.workpieces), so several can wait at once (a blade half carved, a
## compact half pressed) and each keeps its own progress.
##
## Between steps the existing graded items already carry a component's progress and quality (a
## cast pick head, a forged head): those are ordinary inventory items. A workpiece covers the
## part that items cannot: the middle of a step. The inputs were consumed when the step began and
## stay with the workpiece, so resuming never charges them again and never rerolls them.
##
## A minigame that supports this overrides CraftMinigame._save_state() / _restore_state() and
## calls suspend() (for instance when its only tool breaks, or when the player puts the work
## down). Everything a minigame needs to rebuild its scene goes in `state`; this class does not
## look inside it.

static var _serial := 0

var id: int = 0
var recipe_id: StringName
var step_id: StringName
var operation: StringName
## Workpiece material (&"trufula", &"adamantite").
var material: StringName
## What the step makes (the intended component), and how many.
var component: StringName
var quantity: int = 1
## What the step consumed when it began: [{item_id, qty, grade}].
var inputs: Array[Dictionary] = []
## Best grade the consumed inputs allow (CraftGrade.NONE = no limit). Carried, never rerolled.
var input_cap: int = CraftGrade.NONE
var cap_reason: String = ""
## Short stage label for lists ("Roughed out", "Pressed twice").
var stage: String = ""
## 0 to 1: how far the step has got, for lists and bars.
var progress: float = 0.0
## Precision recorded so far (0 to 1; -1 until the minigame has measured any).
var precision_so_far: float = -1.0
## Minigame seconds already spent (the speed score counts the whole step, not just the last
## sitting), stamina and mana already paid, consumables already used.
var seconds: float = 0.0
var stamina_spent: float = 0.0
var mana_spent: float = 0.0
var consumables: Dictionary = {}
var work_units: float = 0.0
## Mistakes the player cannot undo (overcuts, cracks), as short lines for the review.
var mistakes: Array[String] = []
## The minigame's own snapshot (shape, removed cells, powder heights...).
var state: Dictionary = {}


func _init() -> void:
	_serial += 1
	id = _serial


## "Trufula haft: Carve, roughed out (40%)".
func describe() -> String:
	var name := CraftItems.base_name(component) if component != &"" else String(recipe_id).capitalize()
	var where := String(step_id).capitalize()
	if stage != "":
		where += ", " + stage.to_lower()
	return "%s: %s (%d%%)" % [name, where, roundi(progress * 100.0)]


func to_dict() -> Dictionary:
	return {
		"id": id, "recipe_id": recipe_id, "step_id": step_id, "operation": operation,
		"material": material, "component": component, "quantity": quantity,
		"inputs": inputs.duplicate(true), "input_cap": input_cap, "cap_reason": cap_reason,
		"stage": stage, "progress": progress, "precision_so_far": precision_so_far,
		"seconds": seconds, "stamina_spent": stamina_spent, "mana_spent": mana_spent,
		"consumables": consumables.duplicate(), "work_units": work_units,
		"mistakes": mistakes.duplicate(), "state": state.duplicate(true),
	}


static func from_dict(d: Dictionary) -> CraftWorkpiece:
	var w := CraftWorkpiece.new()
	w.id = d.get("id", w.id)
	_serial = maxi(_serial, w.id)
	w.recipe_id = StringName(d.get("recipe_id", ""))
	w.step_id = StringName(d.get("step_id", ""))
	w.operation = StringName(d.get("operation", ""))
	w.material = StringName(d.get("material", ""))
	w.component = StringName(d.get("component", ""))
	w.quantity = d.get("quantity", 1)
	w.inputs.assign(d.get("inputs", []))
	w.input_cap = d.get("input_cap", CraftGrade.NONE)
	w.cap_reason = d.get("cap_reason", "")
	w.stage = d.get("stage", "")
	w.progress = d.get("progress", 0.0)
	w.precision_so_far = d.get("precision_so_far", -1.0)
	w.seconds = d.get("seconds", 0.0)
	w.stamina_spent = d.get("stamina_spent", 0.0)
	w.mana_spent = d.get("mana_spent", 0.0)
	w.consumables = d.get("consumables", {})
	w.work_units = d.get("work_units", 0.0)
	w.mistakes.assign(d.get("mistakes", []))
	w.state = d.get("state", {})
	return w
