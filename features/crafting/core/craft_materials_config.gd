class_name CraftMaterialsConfig
extends Resource
## The material character table. Edit res://data/config/crafting/materials.tres.

@export var materials: Array[CraftMaterialDef] = []


func find(id: StringName) -> CraftMaterialDef:
	for m in materials:
		if m.id == id:
			return m
	return null
