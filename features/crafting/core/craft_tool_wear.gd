class_name CraftToolWear
extends RefCounted
## Durability of every crafting tool Rascal owns, one entry per physical copy. Kept on the
## workshop (CraftWorkshop.wear).
##
## Crafting tools are graded items in the ordinary Inventory, and copies of the same tool at the
## same grade stack (four C carving saws are one stack of 4). This ledger sits beside the stacks
## and remembers the durability of each copy, so stacking keeps working and nothing else in the
## inventory changes. sync() matches the ledger to what is held: new copies arrive fresh, and
## copies that left (sold, dropped) are forgotten, the least worn first.
##
## A copy at 0 is broken: it stays in the pack (so the player can see it and later repair it)
## but no minigame will hand it out. Repairs are outside this change.
##
## Wear units: one per ordinary action, or per unit of material removed where a minigame
## measures removal (carving). Maximums: tools.tres crafting_tool_durability by design, times the
## tool material's durability_multiplier.

signal changed
## A copy reached 0.
signal broke(item_id: StringName, grade: int, index: int)

## "item_id/grade" -> Array of current durability, one per copy.
var copies: Dictionary = {}
var rules: CraftRules


func _init(p_rules: CraftRules = null) -> void:
	rules = p_rules if p_rules != null else CraftRules.load_default()


static func key(item_id: StringName, grade: int) -> String:
	return "%s/%d" % [item_id, grade]


## Fresh durability of a tool item (0 = it never wears out).
func max_for(item_id: StringName) -> float:
	var d := CraftItems.def(item_id)
	if not (d is CraftItemDef) or d.tool_design == &"":
		return 0.0
	return rules.tools.max_durability(d.tool_design, rules.materials.find(d.material))


func tracks(item_id: StringName) -> bool:
	return max_for(item_id) > 0.0


## Matches the ledger to the tools held in `inventories` (the workshop rack and the pack).
func sync(inventories: Array) -> void:
	var held := {}
	for inv in inventories:
		if inv == null:
			continue
		for s in CraftItems.all_stacks(inv):
			if not tracks(s.id):
				continue
			var k := key(s.id, s.grade)
			held[k] = held.get(k, 0) + int(s.qty)
	var dirty := false
	for k: String in held:
		var list: Array = copies.get(k, [])
		var item_id := StringName(k.get_slice("/", 0))
		while list.size() < held[k]:
			list.append(max_for(item_id))
			dirty = true
		if list.size() > held[k]:
			# Forget the least worn copies first: the worn ones are the ones still in the pack.
			list.sort()
			list.resize(held[k])
			dirty = true
		copies[k] = list
	for k: String in copies.keys():
		if not held.has(k):
			copies.erase(k)
			dirty = true
	if dirty:
		changed.emit()


## Durability of each copy of a tool at a grade (empty if none are held or it never wears).
func list(item_id: StringName, grade: int) -> Array:
	return copies.get(key(item_id, grade), [])


func durability(item_id: StringName, grade: int, index: int) -> float:
	if not tracks(item_id):
		return INF
	var l := list(item_id, grade)
	return l[index] if index >= 0 and index < l.size() else 0.0


func is_broken(item_id: StringName, grade: int, index: int) -> bool:
	return tracks(item_id) and durability(item_id, grade, index) <= 0.0


## Index of the copy to hand out: the most worn copy that still works (so spares stay fresh),
## or -1 if every copy is broken. Untracked tools always give 0.
func pick(item_id: StringName, grade: int) -> int:
	if not tracks(item_id):
		return 0
	var l := list(item_id, grade)
	var best := -1
	for i in l.size():
		if l[i] > 0.0 and (best < 0 or l[i] < l[best]):
			best = i
	return best


## True if at least one copy works.
func usable(item_id: StringName, grade: int) -> bool:
	return pick(item_id, grade) >= 0


## Charges `amount` wear units to one copy. Returns {"durability", "broken" (now at 0),
## "just_broke" (this charge broke it)}.
func charge(item_id: StringName, grade: int, index: int, amount: float) -> Dictionary:
	if not tracks(item_id) or amount <= 0.0:
		return {"durability": durability(item_id, grade, index), "broken": false, "just_broke": false}
	var l: Array = copies.get(key(item_id, grade), [])
	if index < 0 or index >= l.size():
		return {"durability": 0.0, "broken": true, "just_broke": false}
	var was: float = l[index]
	l[index] = maxf(0.0, was - amount)
	changed.emit()
	var now: float = l[index]
	var just: bool = was > 0.0 and now <= 0.0
	if just:
		broke.emit(item_id, grade, index)
	return {"durability": l[index], "broken": l[index] <= 0.0, "just_broke": just}


## Every copy of every tool of `design` held, for a tool tray: [{item_id, grade, index,
## durability, max, broken, material}], best grade first.
func copies_for_design(design: StringName, inventories: Array) -> Array[Dictionary]:
	sync(inventories)
	var out: Array[Dictionary] = []
	var seen := {}
	for inv in inventories:
		if inv == null:
			continue
		for s in CraftItems.all_stacks(inv):
			var d := CraftItems.def(s.id)
			if not (d is CraftItemDef) or d.tool_design != design or s.grade < CraftGrade.C:
				continue
			var k := key(s.id, s.grade)
			if seen.has(k):
				continue
			seen[k] = true
			var mx := max_for(s.id)
			var n: int = list(s.id, s.grade).size() if mx > 0.0 else 1
			for i in n:
				var dur := durability(s.id, s.grade, i)
				out.append({"item_id": s.id, "grade": s.grade, "index": i, "durability": dur,
						"max": mx, "broken": mx > 0.0 and dur <= 0.0, "material": d.material})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.grade != b.grade:
			return a.grade > b.grade
		if a.item_id != b.item_id:
			return String(a.item_id) < String(b.item_id)
		return a.index < b.index)
	return out


## Sets every copy of a tool back to full (test switch; real repairs come later).
func repair_all() -> void:
	for k: String in copies:
		var item_id := StringName(k.get_slice("/", 0))
		var l: Array = copies[k]
		for i in l.size():
			l[i] = max_for(item_id)
	changed.emit()


func to_dict() -> Dictionary:
	return copies.duplicate(true)


func load_dict(d: Dictionary) -> void:
	copies = d.duplicate(true)
	changed.emit()
