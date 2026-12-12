class_name CraftStepReview
extends RefCounted
## The quality review of one finished step (BLACKSMITHING_DESIGN.md section 4.6): what the
## review card shows and what tests check.

var recipe_id: StringName
var step_id: StringName
var step_name: String = ""
var operation: StringName
## &"manual", &"repeat", &"transmute" or &"automatic".
var how: StringName = &"manual"
## 0 to 1 each, and the 0 to 100 score they make (manual steps only).
var speed_score: float = 0.0
var precision_score: float = 0.0
var score: float = 0.0
## The grade the play itself earned, before any input limit.
var earned_grade: int = CraftGrade.NONE
## The step's grade: the earned grade, limited by its inputs. F when the step failed.
var grade: int = CraftGrade.NONE
## The best grade the inputs allowed (S when nothing limited it) and why, in plain words.
var cap_grade: int = CraftGrade.S
var cap_reason: String = ""
## True when the inputs, not the play, decided the grade.
var limited_by_inputs: bool = false
## Why an F happened: &"" for a low score, else the minigame's reason (&"timeout", &"burned"...).
var fail_reason: StringName = &""
var fail_text: String = ""
## The implements used, as lines for the card: "Boughsteel hammer (C)".
var implements_used: Array[String] = []
## What was consumed and produced: [{item_id, qty, grade}].
var inputs: Array[Dictionary] = []
var outputs: Array[Dictionary] = []
## Scrap recovered after an F: {item_id, qty} or empty.
var scrap: Dictionary = {}
## Inputs an F handed back unharmed: [{item_id, qty, grade}] (CraftStepDef.f_returns_inputs).
var returned: Array[Dictionary] = []
## Units of the result that did not fit in Rascal's pack and were left on the workshop rack.
var stored_on_rack: int = 0
## Costs paid.
var mana: float = 0.0
var stamina: float = 0.0
var work_units: float = 0.0
var consumables: Dictionary = {}
var seconds: float = 0.0
## Rewards.
var xp_gained: int = 0
var new_record: bool = false
var level_after: int = 0
var leveled_up: bool = false
## Extra lines from the minigame.
var notes: Array[String] = []
## True if the run may be stopped here (the step left something storable).
var safe_stop: bool = true
## True if this was the last step: the item is finished.
var finished_item: bool = false


func passed() -> bool:
	return grade >= CraftGrade.C
