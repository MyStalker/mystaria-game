class_name HudPackPanel
extends PanelContainer
## Bottom-right summary of what Rascal carries: pack slots in use, the quantity of every item in
## the pack, the Shimmer slots, and any counters features report (mining XP). Rebuilds when the
## inventory changes. The full view with every slot is HudInventoryWindow (Tab or I).

var inventory: Inventory
## Load bar (carried weight against capacity), compact.
var weight_bar: UiWeightBar

var _title: Label
var _rows: VBoxContainer
var _shimmer_row: HBoxContainer
var _counters_box: VBoxContainer
var _counters: Dictionary = {}  # key -> { "label": String, "value": int }


func _init() -> void:
	name = "PackPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(190, 0)
	add_theme_stylebox_override("panel", Hud.panel_style())
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	add_child(col)
	_title = Hud.make_label("Pack", 13, Hud.TEXT_DIM)
	col.add_child(_title)
	_rows = VBoxContainer.new()
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override("separation", 1)
	col.add_child(_rows)
	weight_bar = UiWeightBar.new(true)
	col.add_child(weight_bar)
	_shimmer_row = HBoxContainer.new()
	_shimmer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shimmer_row.add_theme_constant_override("separation", 4)
	col.add_child(_shimmer_row)
	_counters_box = VBoxContainer.new()
	_counters_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_counters_box)


func bind(p_inventory: Inventory, p_load: CarryLoad = null) -> void:
	weight_bar.bind(p_load if p_load != null else CarryLoad.new(p_inventory, null))
	if inventory == p_inventory:
		return
	inventory = p_inventory
	inventory.changed.connect(refresh)
	if inventory.shimmer != null:
		inventory.shimmer.changed.connect(refresh)
	refresh()


func set_counter(key: StringName, label: String, value: int) -> void:
	var old: Variant = _counters.get(key)
	if old != null and old.value == value and old.label == label:
		return
	_counters[key] = { "label": label, "value": value }
	_refresh_counters()


## Quantity shown for an item name, or -1 when it has no row. For tests.
func shown_quantity(display_name: String) -> int:
	for row in _rows.get_children():
		if row.get_meta(&"item_name", "") == display_name:
			return row.get_meta(&"qty", -1)
	return -1


func title_text() -> String:
	return _title.text


func counter_text() -> String:
	var parts := PackedStringArray()
	for l in _counters_box.get_children():
		parts.append((l as Label).text)
	return "\n".join(parts)


func refresh() -> void:
	if inventory == null:
		return
	_title.text = "Pack  %d/%d slots%s" % [inventory.used_slots(), inventory.capacity,
			"  FULL" if inventory.free_slots() == 0 else ""]
	_title.add_theme_color_override("font_color", Color(1, 0.6, 0.45) if inventory.free_slots() == 0 else Hud.TEXT_DIM)
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var totals := inventory.totals()
	if totals.is_empty():
		_rows.add_child(Hud.make_label("Nothing carried", 13, Hud.TEXT_DIM))
	for entry in totals:
		_rows.add_child(_item_row(entry.item, entry.qty))
	for c in _shimmer_row.get_children():
		_shimmer_row.remove_child(c)
		c.queue_free()
	_shimmer_row.visible = inventory.shimmer != null and inventory.shimmer.capacity > 0
	if _shimmer_row.visible:
		_shimmer_row.add_child(Hud.make_label("Shimmer", 13, Color(0.75, 0.85, 1.0)))
		for slot in inventory.shimmer.slots:
			_shimmer_row.add_child(_shimmer_slot(slot))


func _item_row(item: ItemDef, qty: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.set_meta(&"item_name", item.display_name)
	row.set_meta(&"qty", qty)
	var swatch := ColorRect.new()
	swatch.color = item.placeholder_color
	swatch.custom_minimum_size = Vector2(10, 10)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(swatch)
	var label := Hud.make_label(item.display_name, 14)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(Hud.make_label(str(qty), 14))
	return row


## A small square per Shimmer slot: empty outline, or the item's colour with its quantity.
func _shimmer_slot(slot: Variant) -> Control:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(26, 20)
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(3)
	style.set_border_width_all(1)
	style.border_color = Color(0.6, 0.75, 1.0, 0.9)
	style.bg_color = Color(slot.item.placeholder_color, 0.85) if slot != null else Color(0.2, 0.25, 0.4, 0.35)
	box.add_theme_stylebox_override("panel", style)
	if slot != null:
		var qty := Hud.make_label(str(slot.qty), 11)
		qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(qty)
		box.tooltip_text = slot.item.display_name
	return box


func _refresh_counters() -> void:
	for c in _counters_box.get_children():
		_counters_box.remove_child(c)
		c.queue_free()
	for key: StringName in _counters:
		var entry: Dictionary = _counters[key]
		_counters_box.add_child(Hud.make_label("%s  %d" % [entry.label, entry.value], 13, Color(0.8, 0.95, 0.75)))
