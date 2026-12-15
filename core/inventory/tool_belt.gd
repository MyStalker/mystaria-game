class_name ToolBelt
extends RefCounted
## The tools Rascal carries and which one is selected (keys 1-3): the selected one is in his hands. Minimal by design: the full
## equipment system is not designed yet. Mining uses the selected PICKAXE, prospecting the
## selected PROSPECTOR; each feature ignores input while its tool type isn't selected.

signal selected_changed(tool: ToolInstance)
## The off hand changed: a light put on or taken off, or its shutter opened or closed.
signal off_hand_changed

var tools: Array[ToolInstance] = []
var selected_index := 0
## Worn in the off hand (the oil lantern), or null. Carried between maps with the belt.
var off_hand: ItemDef = null
## Shutter of a light in the off hand: true gives light.
var off_hand_lit := true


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


# --- Off hand ----------------------------------------------------------------------------

## The light worn in the off hand, or null.
func off_hand_light() -> LightItemDef:
	return off_hand as LightItemDef


## True while a worn light is giving light.
func light_on() -> bool:
	return off_hand_light() != null and off_hand_lit


## Wears `item` in the off hand (lit). Returns the item it replaced, or null.
func wear_off_hand(item: ItemDef) -> ItemDef:
	var old := off_hand
	off_hand = item
	off_hand_lit = true
	off_hand_changed.emit()
	return old


## Takes the off-hand item off and returns it (null if nothing was worn).
func take_off_hand() -> ItemDef:
	var old := off_hand
	off_hand = null
	off_hand_changed.emit()
	return old


## Opens or closes the shutter of a worn light. Returns the new state (false with no light).
func toggle_light() -> bool:
	if off_hand_light() == null:
		return false
	off_hand_lit = not off_hand_lit
	off_hand_changed.emit()
	return off_hand_lit


## Starting kit for the prototype: basic pickaxe (1) and prospector (2), and the oil lantern lit
## in the off hand (the cave is dark: only lit tiles can be seen).
static func starting_kit() -> ToolBelt:
	var belt := ToolBelt.new()
	belt.add(ToolInstance.new(Defs.item(&"basic_pickaxe")))
	belt.add(ToolInstance.new(Defs.item(&"prospector")))
	belt.off_hand = Defs.item(&"oil_lantern")
	return belt
