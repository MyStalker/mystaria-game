class_name CraftStationDef
extends Resource
## A kind of workshop station. One .tres per station in res://data/stations/. A station is data:
## its behaviour comes from its tier and the parts in its slots, never from code that knows
## which station it is.

## Also the kind recipes ask for: &"furnace", &"casting_bench", &"forge", &"workbench".
@export var id: StringName
@export var display_name: String = ""
## Named part slots (&"bellows", &"anvil", &"quench_tank", &"crucible", &"mould"). Each slot is
## an implement handed to minigames under that name. An empty slot holds the built-in part,
## which is as good as the station's tier.
@export var part_slots: Array[StringName] = []
## Display names for the slots above.
@export var part_names: Dictionary[StringName, String] = {}
## Placeholder colour for the station prop.
@export var placeholder_color: Color = Color(0.5, 0.45, 0.4)
@export_multiline var description: String = ""
