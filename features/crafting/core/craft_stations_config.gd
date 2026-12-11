class_name CraftStationsConfig
extends Resource
## Station tiers and what they change. Edit res://data/config/crafting/stations.tres.

## Worst tier first.
@export var tiers: Array[CraftStationTier] = []
## The tier every station starts at.
@export var starting_tier: StringName = &"low"


func find(id: StringName) -> CraftStationTier:
	for t in tiers:
		if t.id == id:
			return t
	return tiers[0] if not tiers.is_empty() else null
