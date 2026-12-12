class_name CraftStationsConfig
extends Resource
## Station tiers and what they change. Edit res://data/config/crafting/stations.tres.

## Worst tier first.
@export var tiers: Array[CraftStationTier] = []
## The tier every station starts at.
@export var starting_tier: StringName = &"a"
## Old tier ids still accepted (saved records, tests, the bench): id -> current id.
@export var legacy_ids: Dictionary[StringName, StringName] = {&"low": &"a", &"high": &"s"}
## Map kinds where the workshop stands beside Rascal's home. A map can also place it itself with
## metadata "workshop_cell".
@export var in_world_kinds: Array[StringName] = [&"sandbox", &"hub"]


func find(id: StringName) -> CraftStationTier:
	id = resolve_id(id)
	for t in tiers:
		if t.id == id:
			return t
	return tiers[0] if not tiers.is_empty() else null


## The current id for `id` (an old id such as &"low" becomes &"a").
func resolve_id(id: StringName) -> StringName:
	return legacy_ids.get(id, id)


## The tier whose forge has this grade (1 = C ... 4 = S), or null.
func for_grade(grade: int) -> CraftStationTier:
	for t in tiers:
		if t.like_grade == grade:
			return t
	return null
