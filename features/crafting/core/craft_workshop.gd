class_name CraftWorkshop
extends RefCounted
## A workshop: its stations and the rack of crafting tools that hang in it. Pre-built for the
## slice; carpentry will build and upgrade stations later by changing this data.

signal changed

const RACK_CAPACITY := 40

## Station kind -> CraftStation.
var stations: Dictionary = {}
## Crafting tools kept in the workshop (hammers, chisels, tongs, shovels), as graded items.
## Tools Rascal carries in his own inventory count too.
var rack: Inventory = Inventory.new(RACK_CAPACITY)


## The slice workshop: one of every station in the catalogue at the starting tier, and the
## starting tool kit on the rack.
static func build_default(rules: CraftRules, catalog: CraftCatalog) -> CraftWorkshop:
	var w := CraftWorkshop.new()
	for station_def: CraftStationDef in catalog.station_list():
		w.stations[station_def.id] = CraftStation.new(station_def, rules.stations.starting_tier)
	w.set_kit(rules, rules.tools.starting_kit_grade)
	return w


func station(station_kind: StringName) -> CraftStation:
	return stations.get(station_kind)


func set_tier(station_kind: StringName, tier_id: StringName) -> void:
	var s := station(station_kind)
	if s != null and s.tier_id != tier_id:
		s.tier_id = tier_id
		changed.emit()


func set_all_tiers(tier_id: StringName) -> void:
	for s: CraftStation in stations.values():
		s.tier_id = tier_id
	changed.emit()


## Test toggle: replaces the kit tools on the rack with the same tools at `grade`. Other things
## on the rack (tools Rascal made and hung up) are left alone.
func set_kit(rules: CraftRules, grade: int) -> void:
	for item_id in rules.tools.starting_kit:
		for s in CraftItems.stacks(rack, item_id):
			CraftItems.remove(rack, item_id, s.qty, s.grade)
		CraftItems.add(rack, item_id, 1, grade)
	changed.emit()


## The grade of the kit tools on the rack (the lowest, if they differ), NONE if there are none.
func kit_grade(rules: CraftRules) -> int:
	var g := CraftGrade.NONE
	for item_id in rules.tools.starting_kit:
		g = CraftGrade.lowest(g, CraftItems.best_grade(rack, item_id))
	return g


## Rascal's best tool of a design, looking on the rack and in `carried` (his inventory).
## Returns {"item_id", "grade"} or an empty dictionary.
func best_tool(design: StringName, carried: Inventory = null) -> Dictionary:
	var best := {}
	for inv: Inventory in [rack, carried]:
		if inv == null:
			continue
		for s in CraftItems.all_stacks(inv):
			var d := CraftItems.def(s.id)
			if d is CraftItemDef and d.tool_design == design and s.grade >= CraftGrade.C \
					and (best.is_empty() or s.grade > best.grade):
				best = {"item_id": s.id, "grade": s.grade}
	return best
