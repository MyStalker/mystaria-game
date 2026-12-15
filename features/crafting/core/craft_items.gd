class_name CraftItems
## Graded items in the ordinary Inventory (BLACKSMITHING_DESIGN.md sections 4.4 and 15).
##
## A graded item (a grade B billet) is stored as its own ItemDef: a copy of the base definition
## that remembers its grade and Quality. The existing Inventory stacks by ItemDef, so two B
## billets stack and a B and an S do not, with no change to the Inventory. Everything that cares
## about grades goes through this class and never looks at how it is stored:
##
##     CraftItems.add(inventory, &"boughsteel_billet", 2, CraftGrade.B)
##     CraftItems.count(inventory, &"boughsteel_billet")              # every grade
##     CraftItems.count(inventory, &"boughsteel_billet", CraftGrade.B)
##     CraftItems.grade_of(slot.item)                                 # for any inventory slot
##
## Ungraded items (ore, coal, handles) are stored as their plain ItemDef, exactly as before.

const META_GRADE := &"craft_grade"
const META_QUALITY := &"craft_quality"
const META_BASE := &"craft_base"
const FALLBACK_DIR := "res://features/crafting/data/fallback_items/"
## The only Quality in the slice.
const DEFAULT_QUALITY := 1

static var _variants: Dictionary = {}
static var _fallbacks: Dictionary = {}
static var _fallbacks_loaded := false


## The base definition for an item id. Looks in Defs first; items another thread has not added
## yet (iron_ore) come from the crafting fallback folder so nothing breaks before they land.
static func def(item_id: StringName) -> ItemDef:
	if Defs.has_item(item_id):
		return Defs.item(item_id)
	if not _fallbacks_loaded:
		_fallbacks_loaded = true
		if DirAccess.dir_exists_absolute(FALLBACK_DIR):
			for file in ResourceLoader.list_directory(FALLBACK_DIR):
				if file.ends_with("/"):
					continue
				var res := load(FALLBACK_DIR + file)
				if res is ItemDef:
					_fallbacks[res.id] = res
	return _fallbacks.get(item_id)


static func exists(item_id: StringName) -> bool:
	return def(item_id) != null


## True if items of this kind carry a grade.
static func is_graded(item_id: StringName) -> bool:
	var d := def(item_id)
	return d is CraftItemDef and d.graded


## The ItemDef that stands for `item_id` at `grade` (and Quality). For ungraded items, or with
## grade NONE, this is the base definition itself.
static func variant(item_id: StringName, grade: int = CraftGrade.NONE, quality: int = DEFAULT_QUALITY) -> ItemDef:
	var base := def(item_id)
	if base == null:
		push_error("CraftItems: unknown item '%s'" % item_id)
		return null
	if grade < CraftGrade.C or not is_graded(item_id):
		return base
	var key := "%s|%d|%d" % [item_id, quality, grade]
	if _variants.has(key):
		return _variants[key]
	var v: ItemDef = base.duplicate()
	v.display_name = "%s (%s)" % [base.display_name, CraftGrade.letter(grade)]
	v.set_meta(META_GRADE, grade)
	v.set_meta(META_QUALITY, quality)
	v.set_meta(META_BASE, base)
	_variants[key] = v
	return v


## The grade of any ItemDef found in an inventory slot (NONE for ungraded items).
static func grade_of(item: ItemDef) -> int:
	return item.get_meta(META_GRADE, CraftGrade.NONE) if item != null else CraftGrade.NONE


## The Quality (1 to 5) of any ItemDef found in an inventory slot (0 for ungraded items).
static func quality_of(item: ItemDef) -> int:
	return item.get_meta(META_QUALITY, 0) if item != null else 0


## The plain definition behind any ItemDef found in an inventory slot.
static func base_of(item: ItemDef) -> ItemDef:
	return item.get_meta(META_BASE, item) if item != null else null


## Name without the grade letter.
static func base_name(item_id: StringName) -> String:
	var d := def(item_id)
	return d.display_name if d != null else String(item_id)


## Adds `qty` of an item at a grade. Returns how many did NOT fit.
static func add(inventory: Inventory, item_id: StringName, qty: int, grade: int = CraftGrade.NONE, quality: int = DEFAULT_QUALITY) -> int:
	var v := variant(item_id, grade, quality)
	if v == null or qty <= 0:
		return qty
	return inventory.add(v, qty)


## How many of an item are held. With no grade given, every grade counts.
static func count(inventory: Inventory, item_id: StringName, grade: int = CraftGrade.NONE) -> int:
	var total := 0
	for slot in inventory.slots:
		if slot != null and base_of(slot.item).id == item_id \
				and (grade == CraftGrade.NONE or grade_of(slot.item) == grade):
			total += slot.qty
	return total


## How many are held at `min_grade` or better (ungraded items always count).
static func count_at_least(inventory: Inventory, item_id: StringName, min_grade: int) -> int:
	var total := 0
	for s in stacks(inventory, item_id):
		if s.grade == CraftGrade.NONE or s.grade >= min_grade:
			total += s.qty
	return total


## What is held of one item, merged by grade, best grade first: [{grade, quality, qty}].
static func stacks(inventory: Inventory, item_id: StringName) -> Array[Dictionary]:
	var by_grade := {}
	for slot in inventory.slots:
		if slot == null or base_of(slot.item).id != item_id:
			continue
		var g := grade_of(slot.item)
		if not by_grade.has(g):
			by_grade[g] = {"grade": g, "quality": quality_of(slot.item), "qty": 0}
		by_grade[g].qty += slot.qty
	var out: Array[Dictionary] = []
	out.assign(by_grade.values())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.grade > b.grade)
	return out


## Every graded or ungraded stack in the inventory: [{id, grade, quality, qty, item}].
static func all_stacks(inventory: Inventory) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot in inventory.slots:
		if slot != null:
			out.append({"id": base_of(slot.item).id, "grade": grade_of(slot.item),
				"quality": quality_of(slot.item), "qty": slot.qty, "item": slot.item})
	return out


## Removes `qty` of an item at exactly `grade` (NONE = the ungraded stack). False if not held.
static func remove(inventory: Inventory, item_id: StringName, qty: int, grade: int = CraftGrade.NONE) -> bool:
	var v := variant(item_id, grade)
	return v != null and inventory.remove(v, qty)


## Takes `qty` of an item, best grades first (or worst-first with `best_first` = false), using
## only stacks at `min_grade` or better. All or nothing. Returns
## {ok, taken: [{grade, qty}], lowest_grade} where lowest_grade is the worst grade taken (NONE
## for ungraded items).
static func take(inventory: Inventory, item_id: StringName, qty: int, best_first: bool = true, min_grade: int = CraftGrade.NONE) -> Dictionary:
	var available := stacks(inventory, item_id).filter(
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
	for t in taken:
		remove(inventory, item_id, t.qty, t.grade)
	return {"ok": true, "taken": taken, "lowest_grade": lowest}


## The best grade held of an item (NONE if none held or ungraded).
static func best_grade(inventory: Inventory, item_id: StringName) -> int:
	var s := stacks(inventory, item_id)
	return s[0].grade if not s.is_empty() else CraftGrade.NONE


## "Boughsteel billet (B)" for a graded amount, "Coal" for an ungraded one.
static func label(item_id: StringName, grade: int = CraftGrade.NONE) -> String:
	var v := variant(item_id, grade)
	return v.display_name if v != null else String(item_id)
