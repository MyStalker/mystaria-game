class_name ToolBelt
extends RefCounted
## The tools Rascal carries and which one is selected (keys 1-3): the selected one is in his hands. Minimal by design: the full
## equipment system is not designed yet. Mining uses the selected PICKAXE, prospecting the
## selected PROSPECTOR; each feature ignores input while its tool type isn't selected.

signal selected_changed(tool: ToolInstance)
## The off hand changed: a torch taken in hand or put away.
signal off_hand_changed
## The carried lantern's shutter opened or closed (or another lantern became the one in use).
signal lantern_changed

var tools: Array[ToolInstance] = []
var selected_index := 0
## Held in the off hand (a torch: a LightItemDef with `needs_hand`), or null. Carried between maps
## with the belt.
var off_hand: ItemDef = null
## Lanterns (R4, Stalker 2026-12-15: "It should be possible to activate a lantern as an item in
## your hotbar, you don't need an off hand slot for it. You do need an off hand slot for a torch."):
## a lantern is an ordinary carried item (pack or Shimmer) that hangs at Rascal's belt; its hotbar
## button (or L) opens and closes the shutter whatever is in his hands. `lantern` is the one last
## used (null: the first one carried), `lantern_lit` its shutter. It starts open, as before.
var lantern: LightItemDef = null
var lantern_lit := true
## Older name of the shutter (captures and tools written for the off-hand lantern).
var off_hand_lit: bool:
	get:
		return lantern_lit
	set(v):
		if v != lantern_lit:
			lantern_lit = v
			lantern_changed.emit()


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


# --- Off hand and lights -------------------------------------------------------------------

## A lantern: a light that hangs at the belt and works from the hotbar, no hand needed.
static func is_lantern(item: ItemDef) -> bool:
	return item is LightItemDef and not (item as LightItemDef).needs_hand


## A torch: a light that only gives light while held in the off hand.
static func is_hand_light(item: ItemDef) -> bool:
	return item is LightItemDef and (item as LightItemDef).needs_hand


## The light held in the off hand (a torch), or null.
func off_hand_light() -> LightItemDef:
	return off_hand if is_hand_light(off_hand) else null


## True while a torch in the off hand is giving light (a held torch always burns).
func light_on() -> bool:
	return off_hand_light() != null


## Holds `item` in the off hand. Returns the item it replaced, or null.
func wear_off_hand(item: ItemDef) -> ItemDef:
	var old := off_hand
	off_hand = item
	off_hand_changed.emit()
	return old


## Takes the off-hand item off and returns it (null if nothing was held).
func take_off_hand() -> ItemDef:
	var old := off_hand
	off_hand = null
	off_hand_changed.emit()
	return old


## The lantern Rascal has with him (`lantern` if carried, else the first one in the pack, then the
## Shimmer), or null when he carries none.
func carried_lantern(inv: Inventory) -> LightItemDef:
	if inv == null:
		return null
	if lantern != null and inv.count(lantern) > 0:
		return lantern
	for c: Inventory in [inv, inv.shimmer]:
		if c == null:
			continue
		for slot in c.slots:
			if slot != null and is_lantern(slot.item):
				return slot.item
	return null


## The lantern giving light now (carried and its shutter open), or null.
func lit_lantern(inv: Inventory) -> LightItemDef:
	return carried_lantern(inv) if lantern_lit else null


## Opens or closes the shutter of `item` (null: the carried lantern). Pressing another lantern's
## button makes that one the lantern in use, lit. Returns whether a lantern is now lit (false when
## none is carried).
func toggle_lantern(inv: Inventory, item: LightItemDef = null) -> bool:
	if item != null and (inv == null or inv.count(item) <= 0 or not is_lantern(item)):
		return false
	var current := carried_lantern(inv)
	if current == null:
		return false
	if item != null and item != current:
		lantern = item
		lantern_lit = true
	else:
		lantern = current
		lantern_lit = not lantern_lit
	lantern_changed.emit()
	return lantern_lit


## Takes the torch `item` from the carried inventory into the off hand (what was held goes back
## to the pack). Pressing it again while held puts it back. Returns what happened: "held",
## "stowed", "none" (not carried) or "full" (no room in the pack for what was held).
func take_torch(inv: Inventory, item: LightItemDef) -> String:
	if inv == null or not is_hand_light(item):
		return "none"
	if off_hand == item:
		if inv.add(item, 1) > 0:
			return "full"
		take_off_hand()
		return "stowed"
	if inv.count(item) <= 0:
		return "none"
	inv.remove(item, 1)
	if off_hand != null and inv.add(off_hand, 1) > 0:
		inv.add(item, 1)
		return "full"
	wear_off_hand(item)
	return "held"


## Starting kit for the prototype: basic pickaxe (1) and prospector (2). The oil lantern (lit) is
## in the starting pack (starting_lights), not in a hand.
static func starting_kit() -> ToolBelt:
	var belt := ToolBelt.new()
	belt.add(ToolInstance.new(Defs.item(&"basic_pickaxe")))
	belt.add(ToolInstance.new(Defs.item(&"prospector")))
	return belt


## Item ids of the lights a fresh game starts with in the pack: the oil lantern (shutter open:
## the cave is dark and only lit tiles can be seen) and one torch to hold in the off hand.
## GUESS (R4 lantern): the torch is given so the off-hand torch can be tried in the demo (nothing
## sells or makes torches yet).
const STARTING_LIGHTS: Array[StringName] = [&"oil_lantern", &"torch"]


static func starting_lights(inv: Inventory) -> void:
	for id in STARTING_LIGHTS:
		if Defs.has_item(id):
			inv.add(Defs.item(id), 1)
