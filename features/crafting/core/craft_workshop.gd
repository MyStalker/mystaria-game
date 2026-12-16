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
## Durability of every crafting tool copy (on the rack and in Rascal's pack).
var wear: CraftToolWear
## Unfinished components: steps left part-way (CraftWorkpiece), each with its own progress.
var workpieces: Array[CraftWorkpiece] = []


func _init(rules: CraftRules = null) -> void:
	wear = CraftToolWear.new(rules)


## The slice workshop: one of every station in the catalogue at the starting tier, and the
## starting tool kit on the rack.
static func build_default(rules: CraftRules, catalog: CraftCatalog) -> CraftWorkshop:
	var w := CraftWorkshop.new(rules)
	for station_def: CraftStationDef in catalog.station_list():
		w.stations[station_def.id] = CraftStation.new(station_def, rules.stations.starting_tier)
	w.set_kit(rules, rules.tools.starting_kit_grade)
	return w


func station(station_kind: StringName) -> CraftStation:
	return stations.get(station_kind)


func set_tier(station_kind: StringName, tier_id: StringName) -> void:
	tier_id = CraftRules.load_default().stations.resolve_id(tier_id)
	var s := station(station_kind)
	if s != null and s.tier_id != tier_id:
		s.tier_id = tier_id
		changed.emit()


func set_all_tiers(tier_id: StringName) -> void:
	tier_id = CraftRules.load_default().stations.resolve_id(tier_id)
	for s: CraftStation in stations.values():
		s.tier_id = tier_id
	changed.emit()


## The grade of the forge in the workshop (1 = C ... 4 = S): the lowest tier among its stations.
## CraftGrade.NONE if there are no stations.
func forge_grade(rules: CraftRules) -> int:
	var g := CraftGrade.NONE
	for s: CraftStation in stations.values():
		var tier := rules.stations.find(s.tier_id)
		if tier != null:
			g = tier.like_grade if g == CraftGrade.NONE else mini(g, tier.like_grade)
	return g


## Puts a bought forge of `grade` in the workshop. The forge is one multi-use station: it sets the
## tier of every station (furnace, casting bench, anvil and quench tank, workbench). Returns
## false if no tier has that grade.
func install_forge(rules: CraftRules, grade: int) -> bool:
	var tier := rules.stations.for_grade(grade)
	if tier == null:
		return false
	set_all_tiers(tier.id)
	return true


## Test toggle: replaces the kit tools on the rack with the same tools at `grade`. Other things
## on the rack (tools Rascal made and hung up) are left alone.
func set_kit(rules: CraftRules, grade: int) -> void:
	for item_id in rules.tools.starting_kit:
		for s in CraftItems.stacks(rack, item_id):
			CraftItems.remove(rack, item_id, s.qty, s.grade)
		CraftItems.add(rack, item_id, rules.tools.kit_copies(item_id), grade)
	wear.sync([rack])
	changed.emit()


## The grade of the kit tools on the rack (the lowest, if they differ), NONE if there are none.
func kit_grade(rules: CraftRules) -> int:
	var g := CraftGrade.NONE
	for item_id in rules.tools.starting_kit:
		g = CraftGrade.lowest(g, CraftItems.best_grade(rack, item_id))
	return g


## Every place crafting takes a tool from (Stalker, December 16: "crafting works with items both
## from your inventory and storage"): the rack (home storage), Rascal's pack and its Shimmer.
func tool_places(carried: Inventory = null) -> Array[Inventory]:
	var out: Array[Inventory] = [rack]
	if carried != null:
		out.append(carried)
		if carried.shimmer != null:
			out.append(carried.shimmer)
	return out


## Rascal's best working tool of a design, looking on the rack and in `carried` (his
## inventory). Broken copies are skipped. With `workpiece` given, a tool that works that
## material faster wins over a higher grade (an Adamantite file beats a grade S Boughsteel file
## on Trufula). Returns {"item_id", "grade", "index"} or an empty dictionary.
func best_tool(design: StringName, carried: Inventory = null, workpiece: CraftMaterialDef = null) -> Dictionary:
	var best := {}
	var best_speed := -1.0
	var places := tool_places(carried)
	wear.sync(places)
	for inv: Inventory in places:
		if inv == null:
			continue
		for s in CraftItems.all_stacks(inv):
			var d := CraftItems.def(s.id)
			if not (d is CraftItemDef) or d.tool_design != design or s.grade < CraftGrade.C:
				continue
			var index := wear.pick(s.id, s.grade)
			if index < 0:
				continue
			var spd := 1.0
			if workpiece != null:
				spd = workpiece.speed_for_tool(wear.rules.materials.find(d.material))
			if best.is_empty() or spd > best_speed + 0.0001 \
					or (is_equal_approx(spd, best_speed) and s.grade > best.grade):
				best = {"item_id": s.id, "grade": s.grade, "index": index}
				best_speed = spd
	return best


# --- Unfinished work ----------------------------------------------------------------------------

func add_workpiece(w: CraftWorkpiece) -> void:
	if not workpieces.has(w):
		workpieces.append(w)
	changed.emit()


func remove_workpiece(w: CraftWorkpiece) -> void:
	workpieces.erase(w)
	changed.emit()


## Unfinished work for one recipe step (all of it when step_id is empty), oldest first.
func workpieces_for(recipe_id: StringName, step_id: StringName = &"") -> Array[CraftWorkpiece]:
	var out: Array[CraftWorkpiece] = []
	for w in workpieces:
		if w.recipe_id == recipe_id and (step_id == &"" or w.step_id == step_id):
			out.append(w)
	return out


func workpiece(id: int) -> CraftWorkpiece:
	for w in workpieces:
		if w.id == id:
			return w
	return null
