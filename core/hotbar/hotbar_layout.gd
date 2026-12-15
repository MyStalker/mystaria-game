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
##
## Rows (v05 dock, Morrie's checkpoint 2): each tab has its own number of 12-slot rows
## (MIN_ROWS..MAX_ROWS, DEFAULT_ROWS to start, "- row" / "+ row" in the dock), of which ROWS show
## at once; the rest scroll. A slot index is its place on the whole page (row * COLUMNS + column),
## so keys stay with the slot (Keybinds slot_N) whichever rows are scrolled into view. The view
## (row count, scroll per tab, the layout lock) is saved next to the pages (view_to_dict()).

signal changed
## Scroll or lock changed (saved, but nothing on the page moved).
signal view_changed

## Rows visible at once in the dock.
const ROWS := 2
const COLUMNS := 12
## Slots visible at once (the first two rows of a page; a page can be longer).
const SIZE := ROWS * COLUMNS
const MIN_ROWS := ROWS
const MAX_ROWS := 8
## Rows a tab starts with: two visible and two more to scroll to. A guess (the v05 reference shows
## "ROWS 1-2 / 6" as an example); the player changes it with - row / + row.
const DEFAULT_ROWS := 4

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
## The Tools tab starts with the oil lantern's button in slot 4 (key 4), after the starting
## tools (pickaxe 1, prospector 2, the sword the combat feature adds 3: they fill the first free
## slots). GUESS (R4 lantern): on the bar from the start so the
## shutter is one key away; the player can move or remove it like any item button.
const DEFAULT_LANTERN := &"oil_lantern"
const DEFAULT_LANTERN_SLOT := 3

## tab id -> Array (row_count(tab) * COLUMNS) of entry Dictionaries or null.
var pages: Dictionary = {}
## tab id -> first visible row (0 .. row_count - ROWS).
var scroll: Dictionary = {}
## Dragging can't rearrange the bar while locked (the dock's lock button).
var locked := false
## The lantern button has been offered once (saved in the view). A save from before lanterns
## lived on the hotbar gets it once (seed_lantern); one the player removed stays removed.
var lantern_seeded := true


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
	scroll = {}
	locked = false
	for t in TABS:
		reset_tab(t.id, false)
	changed.emit()


func reset_tab(tab: StringName, notify: bool = true) -> void:
	var page := []
	page.resize(DEFAULT_ROWS * COLUMNS)
	scroll.erase(tab)
	if tab == &"combat":
		for i in DEFAULT_COMBAT.size():
			page[i] = entry(&"action", DEFAULT_COMBAT[i])
	if tab == &"tools":
		page[DEFAULT_LANTERN_SLOT] = entry(&"item", DEFAULT_LANTERN)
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
	if index < 0 or index >= slot_count(tab):
		return
	page(tab)[index] = e
	changed.emit()


# --- Rows and scrolling ---------------------------------------------------------------------------

func row_count(tab: StringName) -> int:
	return int(ceil(page(tab).size() / float(COLUMNS)))


func slot_count(tab: StringName) -> int:
	return page(tab).size()


## Adds an empty row at the end of `tab` (up to MAX_ROWS). Returns false when full.
func add_row(tab: StringName) -> bool:
	if row_count(tab) >= MAX_ROWS:
		return false
	var p := page(tab)
	p.resize(p.size() + COLUMNS)
	changed.emit()
	return true


## Removes the last row of `tab` if it is empty (never below MIN_ROWS; nothing is ever lost).
func remove_row(tab: StringName) -> bool:
	if row_count(tab) <= MIN_ROWS or not last_row_empty(tab):
		return false
	var p := page(tab)
	p.resize(p.size() - COLUMNS)
	set_scroll(tab, get_scroll(tab), false)
	changed.emit()
	return true


func last_row_empty(tab: StringName) -> bool:
	var p := page(tab)
	for i in range(p.size() - COLUMNS, p.size()):
		if i >= 0 and p[i] != null:
			return false
	return true


## First visible row of `tab`.
func get_scroll(tab: StringName) -> int:
	return clampi(int(scroll.get(tab, 0)), 0, max_scroll(tab))


func max_scroll(tab: StringName) -> int:
	return maxi(0, row_count(tab) - ROWS)


## Scrolls `tab` so `row` is the first visible row (clamped). Returns the row it settled on.
func set_scroll(tab: StringName, row: int, notify: bool = true) -> int:
	var r := clampi(row, 0, max_scroll(tab))
	if int(scroll.get(tab, 0)) != r:
		scroll[tab] = r
		if notify:
			view_changed.emit()
	return r


## Row a slot index sits on.
static func row_of(index: int) -> int:
	return index / COLUMNS


func set_locked(on: bool) -> void:
	if locked != on:
		locked = on
		view_changed.emit()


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
	if from == to or from < 0 or to < 0 or from >= p.size() or to >= p.size() or p[from] == null:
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
	if index < 0 or index >= slot_count(tab):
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


## Rows, scroll and lock (saved beside to_dict(); HotbarState).
func view_to_dict() -> Dictionary:
	var r := {}
	var sc := {}
	for tab in pages:
		r[String(tab)] = row_count(tab)
		sc[String(tab)] = get_scroll(tab)
	return { "rows": r, "scroll": sc, "locked": locked, "lantern_seeded": lantern_seeded }


## Applies a saved view. Row counts never drop a row that holds something.
func view_from_dict(v: Dictionary) -> void:
	var r: Dictionary = v.get("rows", {}) if v.get("rows", {}) is Dictionary else {}
	for tab in r:
		var id := StringName(tab)
		if tab_info(id).is_empty() or typeof(r[tab]) not in [TYPE_INT, TYPE_FLOAT]:
			continue
		var want := clampi(int(r[tab]), MIN_ROWS, MAX_ROWS)
		while row_count(id) < want:
			page(id).resize(page(id).size() + COLUMNS)
		while row_count(id) > want and last_row_empty(id):
			page(id).resize(page(id).size() - COLUMNS)
	var sc: Dictionary = v.get("scroll", {}) if v.get("scroll", {}) is Dictionary else {}
	for tab in sc:
		if not tab_info(StringName(tab)).is_empty() and typeof(sc[tab]) in [TYPE_INT, TYPE_FLOAT]:
			set_scroll(StringName(tab), int(sc[tab]), false)
	locked = bool(v.get("locked", false))
	lantern_seeded = bool(v.get("lantern_seeded", false))
	changed.emit()


## Loads pages saved by to_dict(). A page keeps its length (rounded up to whole rows, at least
## DEFAULT_ROWS: older two-row saves gain the new scroll rows); view_from_dict() then applies the
## saved row count.
func from_dict(d: Dictionary) -> void:
	reset()
	for tab in d:
		if tab_info(StringName(tab)).is_empty():
			continue
		var list: Array = d[tab] if d[tab] is Array else []
		var n_rows := clampi(int(ceil(list.size() / float(COLUMNS))), DEFAULT_ROWS, MAX_ROWS)
		var p := []
		p.resize(n_rows * COLUMNS)
		for i in mini(list.size(), p.size()):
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
	lantern_seeded = false
	changed.emit()


## Gives a layout saved before lanterns lived on the hotbar the lantern's button once: slot 4 of
## the Tools tab when free, else its first free slot. Nothing happens when it is already on a tab
## or was offered before. Returns whether it was added.
func seed_lantern() -> bool:
	if lantern_seeded:
		return false
	lantern_seeded = true
	if not DEFAULT_LANTERN in item_ids():
		var p := page(&"tools")
		var at := DEFAULT_LANTERN_SLOT if p[DEFAULT_LANTERN_SLOT] == null else p.find(null)
		if at >= 0:
			p[at] = entry(&"item", DEFAULT_LANTERN)
	changed.emit()
	return true
