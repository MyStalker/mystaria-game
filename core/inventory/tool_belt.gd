class_name ToolBelt
extends RefCounted
## The tools Rascal carries and which one is selected (keys 1-3). Minimal by design: the full
## equipment system is not designed yet. Mining uses the selected PICKAXE, prospecting the
## selected PROSPECTOR; each feature ignores input while its tool type isn't selected.

signal selected_changed(tool: ToolInstance)

var tools: Array[ToolInstance] = []
var selected_index := 0


func add(tool: ToolInstance) -> void:
	tools.append(tool)
	if tools.size() == 1:
		selected_changed.emit(tool)


func selected() -> ToolInstance:
	if selected_index < 0 or selected_index >= tools.size():
		return null
	return tools[selected_index]


## The selected tool if it is of `type`, else null.
func selected_of_type(type: ToolDef.ToolType) -> ToolInstance:
	var t := selected()
	return t if t != null and t.def.tool_type == type else null


func select(index: int) -> void:
	if index < 0 or index >= tools.size() or index == selected_index:
		return
	selected_index = index
	selected_changed.emit(tools[index])


func find(tool_id: StringName) -> ToolInstance:
	for t in tools:
		if t.def.id == tool_id:
			return t
	return null


## Starting kit for the prototype: basic pickaxe (1) and prospector (2).
static func starting_kit() -> ToolBelt:
	var belt := ToolBelt.new()
	belt.add(ToolInstance.new(Defs.item(&"basic_pickaxe")))
	belt.add(ToolInstance.new(Defs.item(&"prospector")))
	return belt
