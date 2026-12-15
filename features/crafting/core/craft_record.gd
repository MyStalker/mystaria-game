class_name CraftRecord
extends RefCounted
## A stored result for one recipe step (BLACKSMITHING_DESIGN.md section 10): the grade reached,
## what it was made from and with, and everything it cost. A record can be repeated instantly:
## it produces its grade again and charges its costs again.

var recipe_id: StringName
var step_id: StringName
## The grade the step produced.
var grade: int = CraftGrade.C
## The worst graded input it consumed (NONE if the step has no graded inputs). A repeat needs
## inputs at least this good.
var input_grade: int = CraftGrade.NONE
## What it was made with: role -> {"name": String, "grade": int, "label": String}. A repeat
## needs every one of these to be at least as good. Empty for transmuted records.
var equipment: Dictionary = {}
## True for a record set by transmutation (kept apart from manual records).
var transmuted: bool = false
## Real mana paid on top of the stamina pool (for transmutation: the whole mana cost).
var mana: float = 0.0
## Working stamina spent from the pool.
var stamina: float = 0.0
## Work units charged when the step started (food and water).
var work_units: float = 0.0
## Extra items used up: item id -> quantity.
var consumables: Dictionary = {}
## Minigame seconds it took. Nothing charges time yet; it is kept for a later day clock.
var seconds: float = 0.0
## Pinned records are never dropped to make room.
var pinned: bool = false
## Order in which records were set (higher is newer).
var serial: int = 0


## True if this record is cheaper to repeat than `other`: less mana, then fewer consumables,
## then less time.
func cheaper_than(other: CraftRecord) -> bool:
	if not is_equal_approx(mana, other.mana):
		return mana < other.mana
	var mine := _consumable_total()
	var theirs := other._consumable_total()
	if mine != theirs:
		return mine < theirs
	return seconds < other.seconds - 0.0001


func _consumable_total() -> int:
	var n := 0
	for q in consumables.values():
		n += q
	return n


func to_dict() -> Dictionary:
	return {
		"recipe_id": String(recipe_id), "step_id": String(step_id), "grade": grade,
		"input_grade": input_grade, "equipment": equipment.duplicate(true), "transmuted": transmuted,
		"mana": mana, "stamina": stamina, "work_units": work_units,
		"consumables": consumables.duplicate(), "seconds": seconds, "pinned": pinned, "serial": serial,
	}


static func from_dict(d: Dictionary) -> CraftRecord:
	var r := CraftRecord.new()
	r.recipe_id = StringName(d.get("recipe_id", ""))
	r.step_id = StringName(d.get("step_id", ""))
	r.grade = d.get("grade", CraftGrade.C)
	r.input_grade = d.get("input_grade", CraftGrade.NONE)
	r.equipment = d.get("equipment", {}).duplicate(true)
	r.transmuted = d.get("transmuted", false)
	r.mana = d.get("mana", 0.0)
	r.stamina = d.get("stamina", 0.0)
	r.work_units = d.get("work_units", 0.0)
	r.consumables = d.get("consumables", {}).duplicate()
	r.seconds = d.get("seconds", 0.0)
	r.pinned = d.get("pinned", false)
	r.serial = d.get("serial", 0)
	return r
