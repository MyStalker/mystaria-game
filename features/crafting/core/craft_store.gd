class_name CraftStore
extends RefCounted
## The places crafting looks for materials and puts results: Rascal's carried inventory first,
## then the workshop's own storage (its rack). Results that do not fit in his pack are left on
## the rack, so a full pack never destroys a finished piece.

## Carried inventory first, workshop storage after. Results go here (add).
var inventories: Array[Inventory] = []
## Where materials are counted and taken from: each inventory followed by its Shimmer, so
## crafting draws from the pack, the Shimmer and home storage alike (Stalker, December 16).
var sources: Array[Inventory] = []


func _init(p_inventories: Array[Inventory] = []) -> void:
	for inv in p_inventories:
		if inv != null:
			inventories.append(inv)
			sources.append(inv)
			if inv.shimmer != null:
				sources.append(inv.shimmer)


func count(item_id: StringName, grade: int = CraftGrade.NONE) -> int:
	var total := 0
	for inv in sources:
		total += CraftItems.count(inv, item_id, grade)
	return total


## How many are held at `min_grade` or better (ungraded items always count).
func count_at_least(item_id: StringName, min_grade: int) -> int:
	var total := 0
	for inv in sources:
		total += CraftItems.count_at_least(inv, item_id, min_grade)
	return total


## Everything held of one item, merged by grade, best first: [{grade, quality, qty}].
func stacks(item_id: StringName) -> Array[Dictionary]:
	var by_grade := {}
	for inv in sources:
		for s in CraftItems.stacks(inv, item_id):
			if by_grade.has(s.grade):
				by_grade[s.grade].qty += s.qty
			else:
				by_grade[s.grade] = s
	var out: Array[Dictionary] = []
	out.assign(by_grade.values())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.grade > b.grade)
	return out


## What taking `qty` would use, without taking it: {ok, taken: [{grade, qty}], lowest_grade}.
## Best grades first, or worst first with `best_first` = false; only `min_grade` or better.
func preview_take(item_id: StringName, qty: int, best_first: bool = true, min_grade: int = CraftGrade.NONE) -> Dictionary:
	var available := stacks(item_id).filter(
		func(s: Dictionary) -> bool: return s.grade == CraftGrade.NONE or s.grade >= min_grade)
	if not best_first:
		available.reverse()
	var remaining := qty
	var taken: Array[Dictionary] = []
	var lowest := CraftGrade.NONE
	for s in available:
		if remaining <= 0:
			break
		var n := mini(remaining, s.qty)
		taken.append({"grade": s.grade, "qty": n})
		lowest = CraftGrade.lowest(lowest, s.grade)
		remaining -= n
	if remaining > 0:
		return {"ok": false, "taken": [], "lowest_grade": CraftGrade.NONE}
	return {"ok": true, "taken": taken, "lowest_grade": lowest}


## Takes `qty` of an item. All or nothing. Same result shape as preview_take().
func take(item_id: StringName, qty: int, best_first: bool = true, min_grade: int = CraftGrade.NONE) -> Dictionary:
	var plan := preview_take(item_id, qty, best_first, min_grade)
	if not plan.ok:
		return plan
	for t in plan.taken:
		var left: int = t.qty
		for inv in sources:
			var n := mini(left, CraftItems.count(inv, item_id, t.grade))
			if n > 0:
				CraftItems.remove(inv, item_id, n, t.grade)
				left -= n
			if left <= 0:
				break
	return plan


## Adds items: the carried inventory first, the workshop storage for what does not fit.
## Returns {"lost": units that fit nowhere, "stored": units that went to workshop storage}.
func add(item_id: StringName, qty: int, grade: int = CraftGrade.NONE) -> Dictionary:
	var remaining := qty
	var stored := 0
	for i in inventories.size():
		if remaining <= 0:
			break
		var left := CraftItems.add(inventories[i], item_id, remaining, grade)
		if i > 0:
			stored += remaining - left
		remaining = left
	return {"lost": remaining, "stored": stored}
