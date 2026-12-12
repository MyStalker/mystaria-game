class_name HotbarLayout
extends RefCounted
## What sits in each hotbar slot, per tab. Plain data: the HUD hotbar draws it, rearranging and
## dropping items edits it, and HotbarState keeps it between maps (and on disk).
##
## Tabs are data (TABS): each has the modes it shows in. Out of combat the Tools tab is the
## overworld equipment; when combat starts it closes and the Combat tab opens. Wakecraft shows in
## both and is empty until spells exist. A new tab is one more TABS entry.
##
## An entry is a Dictionary { "kind": &"action" | &"tool" | &"item", "id": StringName }:
##   action  a combat action id (Encounter.QUICK_ATTACK ...)
##   tool    a tool's item id; pressing it takes that tool from the belt in hand
##   item    a usable item's id (potion, food, rope); the button reuses the item's art

signal changed

const ROWS := 2
const COLUMNS := 12
const SIZE := ROWS * COLUMNS

const OVERWORLD := &"overworld"
const COMBAT := &"combat"

## id, label, icon id (UiTheme.tex, placeholder until drawn), modes it shows in.
const TABS := [
	{ "id": &"tools", "label": "Tools", "icon": "icon_tab_tools", "modes": [OVERWORLD] },
	{ "id": &"combat", "label": "Combat", "icon": "icon_tab_combat", "modes": [COMBAT] },
	{ "id": &"wakecraft", "label": "Wakecraft", "icon": "icon_tab_wakecraft", "modes": [OVERWORLD, COMBAT] },
]

## The combat tab's starting order (top row, so keys 1-8 by default).
const DEFAULT_COMBAT := [&"quick_attack", &"full_attack", &"dash", &"double_dash",
	&"half_parry", &"full_parry", &"interact", &"capture"]

## tab id -> Array (SIZE) of entry Dictionaries or null.
var pages: Dictionary = {}


func _init() -> void:
	reset()


static func tabs_for(mode: StringName) -> Array:
	return TABS.filter(func(t: Dictionary) -> bool: return mode in t.modes)


static func default_tab(mode: StringName) -> StringName:
	return tabs_for(mode)[0].id


static func tab_info(tab: StringName) -> Dictionary:
	for t in TABS:
		if t.id == tab:
			return t
	return {}


static func entry(kind: StringName, id: StringName) -> Dictionary:
	return { "kind": kind, "id": id }


func reset() -> void:
	pages = {}
	for t in TABS:
		reset_tab(t.id, false)
	changed.emit()


func reset_tab(tab: StringName, notify: bool = true) -> void:
	var page := []
	page.resize(SIZE)
	if tab == &"combat":
		for i in DEFAULT_COMBAT.size():
			page[i] = entry(&"action", DEFAULT_COMBAT[i])
	pages[tab] = page
	if notify:
		changed.emit()


func page(tab: StringName) -> Array:
	if not pages.has(tab):
		reset_tab(tab, false)
	return pages[tab]


func get_entry(tab: StringName, index: int) -> Variant:
	var p := page(tab)
	return p[index] if index >= 0 and index < p.size() else null


func set_entry(tab: StringName, index: int, e: Variant) -> void:
	if index < 0 or index >= SIZE:
		return
	page(tab)[index] = e
	changed.emit()


## Slot of the first entry of `kind`/`id` on `tab`, or -1.
func find(tab: StringName, kind: StringName, id: StringName) -> int:
	var p := page(tab)
	for i in p.size():
		if p[i] != null and p[i].kind == kind and p[i].id == id:
			return i
	return -1


func first_empty(tab: StringName) -> int:
	return page(tab).find(null)


## Rearranges: the entry at `from` goes to `to`; whatever was at `to` goes to `from`.
func move(tab: StringName, from: int, to: int) -> bool:
	var p := page(tab)
	if from == to or from < 0 or to < 0 or from >= SIZE or to >= SIZE or p[from] == null:
		return false
	var held: Variant = p[to]
	p[to] = p[from]
	p[from] = held
	changed.emit()
	return true


## Puts an item button for `item_id` at `index`. If the tab already has one it moves there
## instead (one button per item). Whatever was at `index` swaps into the old place, or is
## pushed to the first empty slot. Returns false when there is no room.
func place_item(tab: StringName, index: int, item_id: StringName) -> bool:
	if index < 0 or index >= SIZE:
		return false
	var p := page(tab)
	var existing := find(tab, &"item", item_id)
	if existing == index:
		return true
	if existing >= 0:
		return move(tab, existing, index)
	var displaced: Variant = p[index]
	p[index] = entry(&"item", item_id)
	if displaced != null:
		var free := p.find(null)
		if free < 0:
			p[index] = displaced
			return false
		p[free] = displaced
	changed.emit()
	return true


## Removes the entry at `index`. Only item buttons can be taken off: actions and tools always
## have a slot (they can be rearranged, never lost).
func remove(tab: StringName, index: int) -> bool:
	var e: Variant = get_entry(tab, index)
	if e == null or e.kind != &"item":
		return false
	page(tab)[index] = null
	changed.emit()
	return true


## Makes the tool entries on `tab` match the tools carried (item ids, duplicates allowed): tools
## no longer carried lose their slot, new ones take the first empty slot. Existing slots keep
## their place, so a layout the player arranged survives taking a tool out and back.
func sync_tools(tool_ids: Array, tab: StringName = &"tools") -> bool:
	var p := page(tab)
	var want := {}
	for id in tool_ids:
		want[id] = int(want.get(id, 0)) + 1
	var dirty := false
	var have := {}
	for i in p.size():
		var e: Variant = p[i]
		if e == null or e.kind != &"tool":
			continue
		var n := int(have.get(e.id, 0)) + 1
		if n > int(want.get(e.id, 0)):
			p[i] = null
			dirty = true
		else:
			have[e.id] = n
	for id in tool_ids:
		if int(have.get(id, 0)) < int(want[id]):
			var free := p.find(null)
			if free < 0:
				break
			p[free] = entry(&"tool", id)
			have[id] = int(have.get(id, 0)) + 1
			dirty = true
	if dirty:
		changed.emit()
	return dirty


## Item buttons on every tab, as item ids (for tests and the pack's "on hotbar" mark).
func item_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for tab in pages:
		for e in pages[tab]:
			if e != null and e.kind == &"item" and not e.id in out:
				out.append(e.id)
	return out


func to_dict() -> Dictionary:
	var out := {}
	for tab in pages:
		var list := []
		for e in pages[tab]:
			list.append(null if e == null else { "kind": String(e.kind), "id": String(e.id) })
		out[String(tab)] = list
	return out


func from_dict(d: Dictionary) -> void:
	reset()
	for tab in d:
		if tab_info(StringName(tab)).is_empty():
			continue
		var p := []
		p.resize(SIZE)
		var list: Array = d[tab] if d[tab] is Array else []
		for i in mini(list.size(), SIZE):
			var e: Variant = list[i]
			if e is Dictionary and e.has("kind") and e.has("id") \
					and String(e.kind) in ["action", "tool", "item"]:
				p[i] = entry(StringName(e.kind), StringName(e.id))
		pages[StringName(tab)] = p
	# A combat action that went missing (older save) comes back in the first free slot.
	var combat := page(&"combat")
	for id in DEFAULT_COMBAT:
		if find(&"combat", &"action", id) < 0:
			var free := combat.find(null)
			if free >= 0:
				combat[free] = entry(&"action", id)
	changed.emit()
