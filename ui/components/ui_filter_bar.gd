class_name UiFilterBar
extends HBoxContainer
## Symbol-first, combinable item filters with a search box, shared by the pack window, the shop,
## storage and crafting (INVENTORY_DESIGN.md, "Approved inventory UI direction").
##
## Each symbol is a toggle. Any number can be on at once: an item shows when it matches ANY of
## them, and with none on everything shows. The search box narrows by name on top of that.
## Labels stay available: every symbol's tooltip names it, and `show_labels` prints the name
## beside the symbol (the pack uses symbols only; a narrow screen can do the same).
##
## Filter symbol art is not painted yet. Each symbol is a flat placeholder glyph drawn in code on
## the theme's IconButton (see FilterSymbol below); replace `_draw_glyph` with UiTheme.tex() art
## once it exists.
##
## Owners read `matches(item, grade)` and listen to `changed`; they never hide slots themselves
## (the pack dims excluded slots so stacks keep their places).

signal changed

## id, label, the ItemDef categories it matches (empty: matched by a rule in `_matches_one`).
const FILTERS := [
	{ "id": &"material", "label": "Materials", "categories": [ItemDef.Category.MATERIAL] },
	{ "id": &"tool", "label": "Tools and gear", "categories": [ItemDef.Category.TOOL] },
	{ "id": &"placeable", "label": "Placeables", "categories": [ItemDef.Category.PLACEABLE] },
	{ "id": &"consumable", "label": "Food and medicine", "categories": [ItemDef.Category.CONSUMABLE] },
	{ "id": &"graded", "label": "Graded (crafted)", "categories": [] },
]

## Filter id -> its toggle Button (tests press these).
var buttons: Dictionary = {}
var search_box: LineEdit
var clear_button: Button
var show_labels := false


func _init(p_show_labels: bool = false) -> void:
	show_labels = p_show_labels
	name = "FilterBar"
	add_theme_constant_override("separation", UiTokens.SPACE_XS)
	for f: Dictionary in FILTERS:
		var b := FilterSymbol.new()
		b.symbol = f.id
		b.tooltip_text = f.label
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_ALL
		b.theme_type_variation = &"IconButton"
		b.custom_minimum_size = UiTokens.FILTER_SYMBOL
		if show_labels:
			b.text = "      " + f.label
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggled.connect(func(_on: bool) -> void: changed.emit())
		add_child(b)
		buttons[f.id] = b
	clear_button = Button.new()
	clear_button.text = "All"
	clear_button.tooltip_text = "Show everything (clear the filters)"
	clear_button.theme_type_variation = &"SecondaryButton"
	clear_button.custom_minimum_size = Vector2(UiTokens.FILTER_SYMBOL.x * 1.4, UiTokens.FILTER_SYMBOL.y)
	clear_button.focus_mode = Control.FOCUS_ALL
	clear_button.pressed.connect(clear)
	add_child(clear_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(spacer)
	search_box = LineEdit.new()
	search_box.placeholder_text = "Search"
	search_box.custom_minimum_size = Vector2(220, UiTokens.FILTER_SYMBOL.y)
	search_box.clear_button_enabled = true
	search_box.text_changed.connect(func(_t: String) -> void: changed.emit())
	add_child(search_box)


## Ids of the symbols that are on.
func active() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in buttons:
		if (buttons[id] as Button).button_pressed:
			out.append(id)
	return out


func set_active(id: StringName, on: bool) -> void:
	if buttons.has(id):
		(buttons[id] as Button).button_pressed = on


## Turns every symbol off and empties the search.
func clear() -> void:
	for b: Button in buttons.values():
		b.set_pressed_no_signal(false)
	search_box.text = ""
	changed.emit()


func is_clear() -> bool:
	return active().is_empty() and search_box.text.strip_edges().is_empty()


## Whether an item (with its grade letter, &"" when ungraded) passes the symbols and the search.
func matches(item: ItemDef, grade: StringName = &"") -> bool:
	if item == null:
		return true
	var on := active()
	if not on.is_empty():
		var hit := false
		for id in on:
			if _matches_one(id, item, grade):
				hit = true
				break
		if not hit:
			return false
	var needle := search_box.text.strip_edges().to_lower()
	return needle.is_empty() or item.display_name.to_lower().contains(needle)


static func _matches_one(id: StringName, item: ItemDef, grade: StringName) -> bool:
	if id == &"graded":
		return grade != &""
	for f: Dictionary in FILTERS:
		if f.id == id:
			return item.category in f.categories
	return false


## A filter toggle that draws its placeholder symbol over the theme's IconButton art.
class FilterSymbol:
	extends Button

	var symbol: StringName

	func _ready() -> void:
		toggled.connect(func(_on: bool) -> void: queue_redraw())

	func _make_custom_tooltip(for_text: String) -> Object:
		return UiTooltip.build(for_text)

	func _draw() -> void:
		var g := UiTokens.FILTER_GLYPH
		var origin := Vector2(UiTokens.SPACE_M + g * 0.5, size.y * 0.5) if not text.is_empty() \
				else size * 0.5
		var ink := UiTokens.GOLD if button_pressed else UiTokens.TEXT_DIM
		if disabled:
			ink = UiTokens.TEXT_DISABLED
		_draw_glyph(origin, g, ink)

	## Flat placeholder glyphs (no filter symbol art yet): ore lump, pickaxe, crate, flask, ribbon.
	func _draw_glyph(c: Vector2, g: float, ink: Color) -> void:
		var h := g * 0.5
		match symbol:
			&"material":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-h, h * 0.4), c + Vector2(-h * 0.5, -h * 0.6),
						c + Vector2(h * 0.3, -h * 0.8), c + Vector2(h, -h * 0.1), c + Vector2(h * 0.7, h * 0.7),
						c + Vector2(-h * 0.4, h * 0.8)]), ink)
			&"tool":
				draw_line(c + Vector2(-h * 0.7, h * 0.9), c + Vector2(h * 0.3, -h * 0.4), ink, g * 0.12)
				draw_arc(c + Vector2(h * 0.25, h * 0.15), h * 0.95, -PI * 0.95, -PI * 0.15, 12, ink, g * 0.14)
			&"placeable":
				var r := Rect2(c - Vector2(h, h) * 0.8, Vector2(h, h) * 1.6)
				draw_rect(r, ink, false, g * 0.1)
				draw_line(r.position, r.end, ink, g * 0.08)
				draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), ink, g * 0.08)
			&"consumable":
				draw_rect(Rect2(c + Vector2(-h * 0.2, -h), Vector2(h * 0.4, h * 0.6)), ink)
				draw_circle(c + Vector2(0, h * 0.25), h * 0.65, ink)
			&"graded":
				var p := c - Vector2(h, h)
				draw_colored_polygon(PackedVector2Array([p, p + Vector2(g, 0), p + Vector2(0, g)]), ink)
				var font := UiTheme.ui_font(700)
				var fs := int(g * 0.5)
				draw_string(font, p + Vector2(g * 0.1, g * 0.48), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
						UiTokens.INK)
