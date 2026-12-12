class_name ToolBelt
extends RefCounted
## The tools Rascal carries and which one is selected (keys 1-3): the selected one is in his hands. Minimal by design: the full
## equipment system is not designed yet. Mining uses the selected PICKAXE, prospecting the
## selected PROSPECTOR; each feature ignores input while its tool type isn't selected.

signal selected_changed(tool: ToolInstance)

var tools: Array[ToolInstance] = []
var selected_index := 0


func add(tool: ToolInstance) -> void:
	tools.append(tool)
	if tools.size() == 1:
		selected_changed.emit(tool)


## Takes the tool at `index` off the belt (to stow it). The selection stays on the same tool when
## it can; if the selected tool itself leaves, the one now in its place is selected. Returns the
## tool, or null for a bad index.
func remove_at(index: int) -> ToolInstance:
	if index < 0 or index >= tools.size():
		return null
	var was_selected := index == selected_index
	var tool := tools[index]
	tools.remove_at(index)
	if index < selected_index:
		selected_index -= 1
	selected_index = clampi(selected_index, 0, maxi(tools.size() - 1, 0))
	if was_selected or tools.is_empty():
		selected_changed.emit(selected())
	return tool


## Puts a tool on the belt at `index` (the end when out of range) and, when `select_it`, makes it
## the held tool.
func insert(tool: ToolInstance, index: int = -1, select_it: bool = true) -> void:
	var at := index if index >= 0 and index <= tools.size() else tools.size()
	tools.insert(at, tool)
	if at <= selected_index and tools.size() > 1:
		selected_index += 1
	if select_it or tools.size() == 1:
		selected_index = at
		selected_changed.emit(tool)


func index_of(tool: ToolInstance) -> int:
	return tools.find(tool)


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
