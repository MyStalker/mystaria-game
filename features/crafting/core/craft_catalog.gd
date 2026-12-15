class_name CraftCatalog
extends RefCounted
## Crafting content: every recipe in res://data/recipes/ and every station in
## res://data/stations/. Adding a .tres file adds content; no code changes.

const RECIPE_DIR := "res://data/recipes/"
const STATION_DIR := "res://data/stations/"

var recipes: Dictionary = {}   # StringName -> CraftRecipe
var station_defs: Dictionary = {}  # StringName -> CraftStationDef

static var _default: CraftCatalog


static func load_default() -> CraftCatalog:
	if _default == null:
		_default = CraftCatalog.new()
		for res in Defs._load_dir(RECIPE_DIR):
			if res is CraftRecipe:
				_default.recipes[res.id] = res
		for res in Defs._load_dir(STATION_DIR):
			if res is CraftStationDef:
				_default.station_defs[res.id] = res
	return _default


func recipe(id: StringName) -> CraftRecipe:
	return recipes.get(id)


## Recipes in list order.
func recipe_list(listed_only: bool = false) -> Array[CraftRecipe]:
	var out: Array[CraftRecipe] = []
	for r: CraftRecipe in recipes.values():
		if r.listed or not listed_only:
			out.append(r)
	out.sort_custom(func(a: CraftRecipe, b: CraftRecipe) -> bool:
		return a.sort_order < b.sort_order if a.sort_order != b.sort_order else String(a.id) < String(b.id))
	return out


func station_list() -> Array[CraftStationDef]:
	var out: Array[CraftStationDef] = []
	out.assign(station_defs.values())
	out.sort_custom(func(a: CraftStationDef, b: CraftStationDef) -> bool: return String(a.id) < String(b.id))
	return out


## The recipe whose finished item is `item_id` (null for raw and bought items).
func recipe_producing(item_id: StringName) -> CraftRecipe:
	for r in recipe_list():
		if r.output_item() == item_id:
			return r
	return null


## Total XP of a tier: the sum of every step of every recipe in it, at grade S.
func tier_total_xp(tier: StringName, profession: StringName = &"blacksmithing") -> int:
	var total := 0
	for r: CraftRecipe in recipes.values():
		if r.tier == tier and r.profession == profession:
			total += r.total_xp()
	return total


## Plain-language problems in the data (unknown items, steps that cannot chain). Empty when
## everything is consistent. Used by the automated tests.
func validate() -> Array[String]:
	var problems: Array[String] = []
	for r in recipe_list():
		if r.steps.is_empty():
			problems.append("%s has no steps" % r.id)
			continue
		if not r.steps[-1].has_storable_output():
			problems.append("%s: the last step must leave an item" % r.id)
		var seen := {}
		for i in r.steps.size():
			var s := r.steps[i]
			if seen.has(s.id):
				problems.append("%s: two steps are called %s" % [r.id, s.id])
			seen[s.id] = true
			if s.station != &"" and not station_defs.has(s.station):
				problems.append("%s/%s: unknown station %s" % [r.id, s.id, s.station])
			for item_id in s.inputs.keys() + s.input_substitutes.values():
				if not CraftItems.exists(item_id):
					problems.append("%s/%s: unknown input item %s" % [r.id, s.id, item_id])
			if s.has_storable_output() and not CraftItems.exists(s.output_item):
				problems.append("%s/%s: unknown output item %s" % [r.id, s.id, s.output_item])
			if s.scrap_item != &"" and not CraftItems.exists(s.scrap_item):
				problems.append("%s/%s: unknown scrap item %s" % [r.id, s.id, s.scrap_item])
			if s.automatic and s.xp_value != 0:
				problems.append("%s/%s: automatic steps pay no XP" % [r.id, s.id])
	return problems
