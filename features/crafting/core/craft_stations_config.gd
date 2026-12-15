class_name CraftStationsConfig
extends Resource
## Station tiers and what they change. Edit res://data/config/crafting/stations.tres.

## Worst tier first.
@export var tiers: Array[CraftStationTier] = []
## The tier every station starts at.
@export var starting_tier: StringName = &"low"
## Map kinds where the workshop stands beside Rascal's home. A map can also place it itself with
## metadata "workshop_cell".
@export var in_world_kinds: Array[StringName] = [&"sandbox", &"hub"]


func find(id: StringName) -> CraftStationTier:
	for t in tiers:
		if t.id == id:
			return t
	return tiers[0] if not tiers.is_empty() else null
