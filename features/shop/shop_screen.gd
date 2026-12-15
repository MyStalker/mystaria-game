class_name ShopScreen
extends Control
## Mel's stall, native at the 1920x1080 layout in the dark watercolor theme (COMMERCE_DESIGN.md,
## "Commerce UI approval"). Everything it shows and does goes through Shop; it decides nothing.
##
##   header    stall name, Rascal's silver (with the silver mark), Close
##   filters   the shared UiFilterBar (symbols + search), over both lists
##   Buy       what the stall offers: item slot (rich tooltip), price line (a tariff price says
##             so), stock (∞ for ordinary stock, "N left" for a limited allowance), Buy
##   Sell      what Rascal carries: item slot, the stall's offer and the appraisal, Sell and All
##   deal      the quantity selector and a preview of the hovered or last-used row: appraisal,
##             price or offer, tariff, total and the silver balance before → after
##
## Row buttons trade the deal quantity (1 unless changed). Mouse and keyboard; E or Esc closes
## it (handled by ShopFeature). Favor-gated offers (an offer with "favor_gated": true) show the
## gate and cannot be bought; Favor amounts are not decided, so no amount is shown.

signal close_requested

const MAX_QUANTITY := 99

var shop: Shop

## For tests and later art passes: "item_id|grade" -> Button.
var buy_buttons: Dictionary = {}
var sell_buttons: Dictionary = {}
var sell_all_buttons: Dictionary = {}
var filter_bar: UiFilterBar
var quantity := 1
var close_button: Button

var _silver_label: Label
var _buy_rows: VBoxContainer
var _sell_rows: VBoxContainer
var _message: Label
var _qty_label: Label
var _preview_grid: GridContainer
var _total_grid: GridContainer
var _preview_title: Label
## The row the preview describes: { side (&"buy" / &"sell"), row Dictionary }.
var _preview: Dictionary = {}
var _dirty := true


func _ready() -> void:
	name = "ShopScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiTheme.apply(self)
	var dim := ColorRect.new()
	dim.color = Color(UiTokens.NIGHT, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var frame := UiFrame.new()
	center.add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UiTokens.SPACE_M)
	frame.add_child(v)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", UiTokens.SPACE_L)
	v.add_child(header)
	var title := Label.new()
	title.text = shop.config.stall_name
	title.theme_type_variation = &"DisplayTitle"
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_silver_label = Label.new()
	_silver_label.theme_type_variation = &"DisplayLabel"
	_silver_label.add_theme_font_size_override("font_size", UiTokens.FONT_SECTION)
	_silver_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_silver_label.tooltip_text = "Rascal's silver"
	_silver_label.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_child(_silver_label)
	close_button = Button.new()
	close_button.text = "Close (E)"
	close_button.theme_type_variation = &"SecondaryButton"
	close_button.custom_minimum_size = UiTokens.BUTTON_MIN
	close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_button)

	filter_bar = UiFilterBar.new()
	filter_bar.changed.connect(_apply_filter)
	v.add_child(filter_bar)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	v.add_child(columns)
	_buy_rows = _column(columns, "Buy", "Ordinary stock never runs out (∞); special goods show what is left.")
	_sell_rows = _column(columns, "Sell", "Mel pays half an item's appraisal. Better grades are worth more.")

	v.add_child(_build_deal())
	_message = Label.new()
	_message.theme_type_variation = &"DenseLabel"
	_message.custom_minimum_size.y = UiTokens.FONT_BODY + UiTokens.SPACE_S
	_message.add_theme_color_override("font_color", UiTokens.GOLD)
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
	_silver_label.text = _silver(shop.progress.silver)
	_clear(_buy_rows)
	_clear(_sell_rows)
	buy_buttons.clear()
	sell_buttons.clear()
	sell_all_buttons.clear()
	for o in shop.offers():
		_buy_rows.add_child(_buy_row(o))
	var goods := shop.sellables()
	if goods.is_empty():
		_note(_sell_rows, "Rascal's pack is empty.")
	for g in goods:
		_sell_rows.add_child(_sell_row(g))
	_apply_filter()
	_update_preview()


# --- Rows -------------------------------------------------------------------------------------

## One offer: slot, name and price line, stock, Buy. Tests build rows from any offer Dictionary
## (a Favor-gated one included) through this.
func _buy_row(o: Dictionary) -> Control:
	var gated: bool = o.get("favor_gated", false)
	var lines := PackedStringArray()
	lines.append(("Tariff price %s each" if _is_tariff(o) else "Price %s each") % _silver(o.price))
	var row := _row(o, lines, { "value": shop.value(o.item_id, o.grade) })
	var stock: int = o.stock
	var stock_label := _cell(UiTokens.INFINITY_GLYPH if stock < 0 else ("Sold out" if stock == 0 else "%d left" % stock))
	stock_label.tooltip_text = "Ordinary stock: never runs out" if stock < 0 else "A limited allowance: %d left" % stock
	stock_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(stock_label)
	var b := _action("Buy", &"")
	b.disabled = gated or stock == 0 or not _can_afford(o.price * quantity) or (stock > 0 and stock < quantity)
	if gated:
		b.text = "Favor"
		b.tooltip_text = "Mel keeps this for friends of the stall: it needs her favour."
	var id: StringName = o.item_id
	var grade: int = o.grade
	b.pressed.connect(func() -> void:
		_preview = { "side": &"buy", "row": o }
		_show(shop.buy(id, quantity, grade), "Bought"))
	row.add_child(b)
	buy_buttons[ShopState.key(o.item_id, o.grade)] = b
	_track_hover(row, &"buy", o)
	return row


func _sell_row(g: Dictionary) -> Control:
	var traded: bool = g.price != Shop.NOT_TRADED
	var value := shop.value(g.item_id, g.grade)
	var lines := PackedStringArray()
	lines.append(("Offer %s each" % _silver(g.price)) if traded else "Mel doesn't buy this")
	if traded and value > 0.0:
		lines.append("Appraised %s" % _silver(value))
	var row := _row(g, lines, { "value": value, "offer": g.price if traded else 0.0 }, int(g.qty))
	row.add_child(_cell("×%d" % g.qty))
	var id: StringName = g.item_id
	var grade: int = g.grade
	var key := ShopState.key(id, grade)
	var one := _action("Sell", &"")
	one.disabled = not traded
	one.tooltip_text = "Sell up to the deal quantity"
	var have: int = g.qty
	one.pressed.connect(func() -> void:
		_preview = { "side": &"sell", "row": g }
		_show(shop.sell(id, grade, mini(quantity, have)), "Sold"))
	row.add_child(one)
	sell_buttons[key] = one
	var all := _action("All", &"SecondaryButton")
	all.custom_minimum_size.x = UiTokens.ICON_BUTTON.x * 1.4
	all.disabled = not traded or g.qty < 2
	all.tooltip_text = "Sell all %d" % g.qty
	var qty: int = g.qty
	all.pressed.connect(func() -> void:
		_preview = { "side": &"sell", "row": g }
		_show(shop.sell(id, grade, qty), "Sold"))
	row.add_child(all)
	sell_all_buttons[key] = all
	if not traded:
		row.modulate = Color(1, 1, 1, 0.55)
	_track_hover(row, &"sell", g)
	return row


## Slot (with the rich tooltip), name and detail lines. The row remembers its item and grade
## letter for the filter.
func _row(r: Dictionary, lines: PackedStringArray, inspect_ctx: Dictionary, qty: int = 1) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_M)
	row.custom_minimum_size.y = UiTokens.SHOP_ROW_HEIGHT
	var letter := StringName(CraftGrade.letter(r.grade)) if int(r.grade) >= CraftGrade.F else &""
	row.set_meta(&"item", r.item)
	row.set_meta(&"grade", letter)
	var slot := UiItemSlot.new()
	slot.custom_minimum_size = UiTokens.SMALL_SLOT
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.focus_mode = Control.FOCUS_NONE
	slot.item = r.item
	slot.qty = qty
	slot.grade = letter
	var stack := { "item": r.item, "qty": qty }
	slot.inspect = func() -> Dictionary: return ItemInspection.spec(stack, inspect_ctx)
	row.add_child(slot)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	var name_label := Label.new()
	name_label.text = r.label
	name_label.theme_type_variation = &"DisplayLabel"
	name_label.clip_text = true
	text.add_child(name_label)
	for l in lines:
		var d := Label.new()
		d.text = l
		d.theme_type_variation = &"DisplayLabel"
		d.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
		d.add_theme_color_override("font_color", UiTokens.TEXT_DIM)
		text.add_child(d)
	return row


func _track_hover(row: Control, side: StringName, r: Dictionary) -> void:
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_entered.connect(func() -> void:
		_preview = { "side": side, "row": r }
		_update_preview())


func _is_tariff(o: Dictionary) -> bool:
	var e := shop.config.entry(o.item_id)
	return e != null and e.tariff_price > 0.0 and int(o.grade) == CraftGrade.NONE


# --- Deal: quantity and balance preview -------------------------------------------------------

func _build_deal() -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"IvoryPanel"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UiTokens.SPACE_XL)
	card.add_child(h)
	var qty_box := HBoxContainer.new()
	qty_box.add_theme_constant_override("separation", UiTokens.SPACE_S)
	qty_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(qty_box)
	var ql := Label.new()
	ql.text = "Quantity"
	ql.theme_type_variation = &"InkLabel"
	qty_box.add_child(ql)
	var minus := _action("−", &"SecondaryButton")
	minus.custom_minimum_size.x = UiTokens.ICON_BUTTON.x
	minus.tooltip_text = "One fewer"
	minus.pressed.connect(set_quantity.bind(-1, true))
	qty_box.add_child(minus)
	_qty_label = Label.new()
	_qty_label.theme_type_variation = &"DisplayInkLabel"
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty_label.custom_minimum_size.x = UiTokens.ICON_BUTTON.x
	qty_box.add_child(_qty_label)
	var plus := _action("+", &"SecondaryButton")
	plus.custom_minimum_size.x = UiTokens.ICON_BUTTON.x
	plus.tooltip_text = "One more"
	plus.pressed.connect(set_quantity.bind(1, true))
	qty_box.add_child(plus)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 0)
	h.add_child(right)
	_preview_title = Label.new()
	_preview_title.theme_type_variation = &"DisplayInkLabel"
	right.add_child(_preview_title)
	_preview_grid = GridContainer.new()
	_preview_grid.columns = 6
	_preview_grid.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	right.add_child(_preview_grid)
	_total_grid = GridContainer.new()
	_total_grid.columns = 4
	_total_grid.add_theme_constant_override("h_separation", UiTokens.SPACE_L)
	right.add_child(_total_grid)
	set_quantity(1)
	return card


## Sets the deal quantity (or changes it by `n` when `relative`), clamped to 1..MAX_QUANTITY.
func set_quantity(n: int, relative: bool = false) -> void:
	quantity = clampi(quantity + n if relative else n, 1, MAX_QUANTITY)
	if _qty_label != null:
		_qty_label.text = str(quantity)
	_mark_dirty()


## Shows the deal preview for the offer or sellable with this "item_id|grade" key.
func preview_key(side: StringName, key: String) -> void:
	for r in (shop.offers() if side == &"buy" else shop.sellables()):
		if ShopState.key(r.item_id, r.grade) == key:
			_preview = { "side": side, "row": r }
	_update_preview()


## Lines of the preview for the current row and quantity: [[label, value]]. Empty with no row.
## Appraisal, price or offer, tariff, total and balance are separate lines.
func preview_lines() -> Array:
	if _preview.is_empty():
		return []
	var r: Dictionary = _preview.row
	var out: Array = []
	var value := shop.value(r.item_id, r.grade)
	if value > 0.0:
		out.append(["Appraisal", _silver(value) + " each"])
	if _preview.side == &"buy":
		var tariff := _is_tariff(r)
		out.append(["Tariff price" if tariff else "Price", _silver(r.price) + " each"])
		if tariff and value > 0.0 and r.price > value:
			out.append(["Tariff", "+" + _silver(r.price - value) + " each"])
		var cost := snappedf(r.price * quantity, Shop.CENT)
		out.append(["Total", _silver(cost)])
		out.append(["Silver", "%s → %s" % [_silver(shop.progress.silver), _silver(shop.progress.silver - cost)]])
	else:
		if r.price == Shop.NOT_TRADED:
			out.append(["Offer", "Mel doesn't buy this"])
			return out
		out.append(["Offer", _silver(r.price) + " each"])
		var earned := snappedf(r.price * mini(quantity, int(r.qty)), Shop.CENT)
		out.append(["Total", _silver(earned)])
		out.append(["Silver", "%s → %s" % [_silver(shop.progress.silver), _silver(shop.progress.silver + earned)]])
	return out


func _update_preview() -> void:
	if _preview_grid == null:
		return
	_clear(_preview_grid)
	_clear(_total_grid)
	if _preview.is_empty():
		_preview_title.text = "Point at an item to see the deal before you make it."
		return
	var r: Dictionary = _preview.row
	_preview_title.text = "%s %d × %s" % ["Buying" if _preview.side == &"buy" else "Selling", quantity, r.label]
	# Prices on the first line, then the total and the balance a little larger.
	for line: Array in preview_lines():
		var totals: bool = line[0] in ["Total", "Silver"]
		for i in 2:
			var l := Label.new()
			l.text = line[i]
			l.theme_type_variation = &"DisplayInkLabel"
			l.add_theme_font_size_override("font_size", UiTokens.FONT_BODY if totals else UiTokens.FONT_DENSE + 2)
			if i == 0:
				l.add_theme_color_override("font_color", UiTokens.TEXT_ON_IVORY_DIM)
			(_total_grid if totals else _preview_grid).add_child(l)


# --- Filter -----------------------------------------------------------------------------------

## Hides the rows the filter bar excludes (lists, unlike the pack grid, close up).
func _apply_filter() -> void:
	if filter_bar == null:
		return
	for list in [_buy_rows, _sell_rows]:
		for row in list.get_children():
			if row.has_meta(&"item"):
				(row as Control).visible = filter_bar.matches(row.get_meta(&"item"), row.get_meta(&"grade"))


# --- Pieces -----------------------------------------------------------------------------------

func _show(result: Dictionary, verb: String) -> void:
	_message.text = ("%s for %s silver." % [verb, Shop.format_silver(result.silver)]) if result.ok else result.reason
	if result.ok and result.get("installed", false):
		_message.text = "Bought for %s silver and installed in your workshop." % Shop.format_silver(result.silver)
	refresh()


func message_text() -> String:
	return _message.text


func _can_afford(cost: float) -> bool:
	return shop.progress.silver + Shop.CENT * 0.5 >= snappedf(cost, Shop.CENT)


static func _silver(amount: float) -> String:
	return "%s %s" % [UiTokens.SILVER_GLYPH, Shop.format_silver(amount)]


func _column(parent: Control, heading: String, hint: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = UiTokens.SHOP_LIST_WIDTH
	col.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	parent.add_child(col)
	var h := Label.new()
	h.text = heading
	h.theme_type_variation = &"SectionLabel"
	col.add_child(h)
	var hint_label := Label.new()
	hint_label.text = hint
	hint_label.theme_type_variation = &"DenseLabel"
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = UiTokens.SHOP_ROW_HEIGHT * 5
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", UiTokens.SPACE_XS)
	scroll.add_child(rows)
	return rows


func _action(text: String, variation: StringName) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(UiTokens.BUTTON_MIN.x * 0.6, UiTokens.BUTTON_MIN.y)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _cell(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DisplayLabel"
	l.custom_minimum_size.x = UiTokens.ICON_BUTTON.x * 1.4
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _note(parent: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DenseLabel"
	parent.add_child(l)


static func _clear(container: Node) -> void:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()
