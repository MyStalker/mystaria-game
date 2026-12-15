class_name ShopScreen
extends Control
## Placeholder stall screen: buy on the left, sell on the right, silver at the top. Mouse only;
## E or Esc closes it (handled by ShopFeature). Everything it shows and does goes through Shop.

signal close_requested

const PANEL_SIZE := Vector2(1200, 600)
const BUY_COLOUR := Color("e8d9a8")
const NOT_TRADED_COLOUR := Color(1, 1, 1, 0.4)

var shop: Shop

## For tests and later art passes: "item_id|grade" -> Button.
var buy_buttons: Dictionary = {}
var sell_buttons: Dictionary = {}
var sell_all_buttons: Dictionary = {}

var _silver_label: Label
var _buy_rows: VBoxContainer
var _sell_rows: VBoxContainer
var _message: Label
var _dirty := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = PANEL_SIZE
	var box := StyleBoxFlat.new()
	box.bg_color = Color("2b2420")
	box.border_color = Color("a87b4f")
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	var header := HBoxContainer.new()
	v.add_child(header)
	var title := Label.new()
	title.text = shop.config.stall_name
	title.add_theme_font_size_override("font_size", 24)
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_silver_label = Label.new()
	_silver_label.add_theme_font_size_override("font_size", 20)
	_silver_label.add_theme_color_override("font_color", Color("d6d9e0"))
	header.add_child(_silver_label)
	var gap := Control.new()
	gap.custom_minimum_size.x = 24
	header.add_child(gap)
	var close_button := Button.new()
	close_button.text = "Close (E)"
	close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_button)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	v.add_child(columns)
	_buy_rows = _column(columns, "Buy", "Materials, bought parts and tools up to grade A.")
	columns.add_child(VSeparator.new())
	_sell_rows = _column(columns, "Sell", "The stall pays half an item's value. Better grades are worth more.")

	_message = Label.new()
	_message.custom_minimum_size.y = 24
	_message.add_theme_color_override("font_color", BUY_COLOUR)
	v.add_child(_message)

	shop.changed.connect(_mark_dirty)
	shop.state.changed.connect(_mark_dirty)
	shop.progress.silver_changed.connect(func(_s: int) -> void: _mark_dirty())
	shop.inventory.changed.connect(_mark_dirty)
	refresh()


func _process(_delta: float) -> void:
	if _dirty:
		refresh()


func _mark_dirty() -> void:
	_dirty = true


## Rebuilds both lists from the shop.
func refresh() -> void:
	_dirty = false
	_silver_label.text = "Silver: %s" % Shop.format_silver(shop.progress.silver)
	_clear(_buy_rows)
	_clear(_sell_rows)
	buy_buttons.clear()
	sell_buttons.clear()
	sell_all_buttons.clear()

	for o in shop.offers():
		var row := _row(_buy_rows, o.item, o.label)
		var info := "" if o.stock < 0 else ("sold out" if o.stock == 0 else "%d left" % o.stock)
		_cell(row, info, 64)
		_cell(row, "%s silver" % Shop.format_silver(o.price), 90)
		var b := Button.new()
		b.text = "Buy"
		b.custom_minimum_size.x = 64
		b.disabled = o.stock == 0 or shop.progress.silver + 0.005 < o.price
		b.tooltip_text = _describe(o.item)
		var id: StringName = o.item_id
		var sold_grade: int = o.grade
		b.pressed.connect(func() -> void: _show(shop.buy(id, 1, sold_grade), "Bought"))
		row.add_child(b)
		buy_buttons[ShopState.key(o.item_id, o.grade)] = b

	var goods := shop.sellables()
	if goods.is_empty():
		_note(_sell_rows, "Your pack is empty.")
	for g in goods:
		var row := _row(_sell_rows, g.item, "%s  ×%d" % [g.label, g.qty])
		var traded: bool = g.price != Shop.NOT_TRADED
		_cell(row, "%s silver" % Shop.format_silver(g.price) if traded else "not bought", 90)
		var id: StringName = g.item_id
		var grade: int = g.grade
		var key := ShopState.key(id, grade)
		var one := Button.new()
		one.text = "Sell"
		one.custom_minimum_size.x = 56
		one.disabled = not traded
		one.pressed.connect(func() -> void: _show(shop.sell(id, grade, 1), "Sold"))
		row.add_child(one)
		sell_buttons[key] = one
		var all := Button.new()
		all.text = "All"
		all.custom_minimum_size.x = 44
		all.disabled = not traded or g.qty < 2
		var qty: int = g.qty
		all.pressed.connect(func() -> void: _show(shop.sell(id, grade, qty), "Sold"))
		row.add_child(all)
		sell_all_buttons[key] = all
		if not traded:
			row.modulate = NOT_TRADED_COLOUR


func _show(result: Dictionary, verb: String) -> void:
	_message.text = ("%s for %s silver." % [verb, Shop.format_silver(result.silver)]) if result.ok else result.reason
	if result.ok and result.get("installed", false):
		_message.text = "Bought for %s silver and installed in your workshop." % Shop.format_silver(result.silver)
	refresh()


func _column(parent: Control, heading: String, hint: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	parent.add_child(col)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 20)
	col.add_child(h)
	var hint_label := Label.new()
	hint_label.text = hint
	hint_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	hint_label.add_theme_font_size_override("font_size", 13)
	col.add_child(hint_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	return rows


func _row(parent: VBoxContainer, item: ItemDef, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var swatch := ColorRect.new()
	swatch.color = item.placeholder_color if item != null else Color.GRAY
	swatch.custom_minimum_size = Vector2(16, 16)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(swatch)
	var name_label := Label.new()
	name_label.text = text
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.tooltip_text = _describe(item)
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name_label)
	return row


func _cell(row: HBoxContainer, text: String, width: float) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = width
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(l)


func _note(parent: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	parent.add_child(l)


static func _clear(container: Node) -> void:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()


static func _describe(item: ItemDef) -> String:
	return item.description if item != null else ""
