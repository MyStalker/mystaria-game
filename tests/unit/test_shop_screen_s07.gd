extends TestCase
## S07: the stall screen, native at 1080p with the shared filter bar and item tooltip: quantity
## and balance previews, stock as ∞ or an allowance, a Favor gate with no amount, and no legacy
## root. The screen only shows and calls Shop.

const CONFIG := preload("res://data/config/crafting/shop.tres")


func _screen(silver: float) -> ShopScreen:
	var progress := CraftProgress.new()
	progress.silver = silver
	var shop := Shop.new(CONFIG, ShopState.new(CONFIG), progress, Inventory.new(12))
	var s := ShopScreen.new()
	s.shop = shop
	add_child(s)
	return s


func test_quantity_buys_that_many_and_previews_the_balance() -> void:
	var s := _screen(100.0)
	var key := ShopState.key(&"coal", CraftGrade.NONE)
	s.set_quantity(3)
	s.preview_key(&"buy", key)
	var lines := s.preview_lines()
	var by_label := {}
	for l: Array in lines:
		by_label[l[0]] = l[1]
	check(by_label.has("Tariff price") and by_label.has("Appraisal"), "appraisal and tariff price are separate lines: %s" % str(lines))
	check(String(by_label.get("Total", "")).ends_with("30"), "three coal at 10 cost 30")
	check(String(by_label.get("Silver", "")).ends_with("70"), "the balance preview lands on 70")
	s.refresh()
	s.buy_buttons[key].pressed.emit()
	check_eq(CraftItems.count(s.shop.inventory, &"coal"), 3, "Buy takes the deal quantity")
	check_near(s.shop.progress.silver, 70.0, 0.001, "and Shop charged for three")
	s.queue_free()


func test_buy_is_disabled_when_the_quantity_is_unaffordable() -> void:
	var s := _screen(25.0)
	s.set_quantity(3)
	s.refresh()
	check(s.buy_buttons[ShopState.key(&"coal", CraftGrade.NONE)].disabled, "30 silver of coal with 25: disabled")
	s.set_quantity(2)
	s.refresh()
	check(not s.buy_buttons[ShopState.key(&"coal", CraftGrade.NONE)].disabled, "20 silver: allowed")
	s.queue_free()


func test_sell_previews_offer_and_balance() -> void:
	var s := _screen(10.0)
	CraftItems.add(s.shop.inventory, &"boughsteel_pickaxe", 1, CraftGrade.A)
	s.refresh()
	var key := ShopState.key(&"boughsteel_pickaxe", CraftGrade.A)
	s.set_quantity(5)
	s.preview_key(&"sell", key)
	var text := str(s.preview_lines())
	check(text.contains("Offer") and text.contains("Appraisal"), "offer and appraisal shown: " + text)
	s.refresh()
	s.sell_buttons[key].pressed.emit()
	check_eq(CraftItems.count(s.shop.inventory, &"boughsteel_pickaxe"), 0, "Sell sells what he has when the quantity is larger")
	check_near(s.shop.progress.silver, 70.0, 0.001, "for 60")
	s.queue_free()


func test_stock_shows_infinity_or_an_allowance_and_favor_gates() -> void:
	var s := _screen(100.0)
	var coal := Defs.item(&"coal")
	var base := { "item_id": &"coal", "grade": CraftGrade.NONE, "price": 10.0, "label": "Coal", "item": coal }
	var open := base.duplicate()
	open.stock = -1
	var row := s._buy_row(open)
	check(_texts(row).has(UiTokens.INFINITY_GLYPH), "unlimited stock shows ∞")
	row.free()
	var limited := base.duplicate()
	limited.stock = 2
	row = s._buy_row(limited)
	check(_texts(row).has("2 left"), "a limited allowance shows what is left")
	row.free()
	var gated := base.duplicate()
	gated.stock = -1
	gated.favor_gated = true
	row = s._buy_row(gated)
	var b := s.buy_buttons[ShopState.key(&"coal", CraftGrade.NONE)] as Button
	check(b.disabled and b.text == "Favor", "a Favor-gated offer shows the gate and can't be bought")
	check(not b.tooltip_text.contains("0") and not b.tooltip_text.contains("1"), "no Favor amount is shown")
	row.free()
	s.queue_free()


func test_filter_hides_rows_and_rows_have_rich_tooltips() -> void:
	var s := _screen(100.0)
	s.filter_bar.set_active(&"tool", true)
	var coal_row := (s.buy_buttons[ShopState.key(&"coal", CraftGrade.NONE)] as Control).get_parent() as Control
	var pick_row := (s.buy_buttons[ShopState.key(&"boughsteel_pickaxe", CraftGrade.A)] as Control).get_parent() as Control
	check(not coal_row.visible and pick_row.visible, "the tool symbol keeps tools and hides coal")
	var slot := pick_row.get_child(0) as UiItemSlot
	check(slot.inspect.is_valid(), "the row's slot has the rich item tooltip")
	var spec: Dictionary = slot.inspect.call()
	check_eq(spec.get("grade"), &"A", "with its grade")
	check(str(spec.get("props", [])).contains("Value"), "and its appraisal")
	s.queue_free()


func test_screen_is_native() -> void:
	SurvivalFeature.reset_persistent_stats()
	ShopFeature.reset_persistent()
	CraftingFeature.reset_persistent()
	var world: World = load("res://world/world.tscn").instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	await physics_frames(3)
	var f := world.features.get_node_or_null(^"Shop") as ShopFeature
	check(f != null, "shop feature present")
	if f != null:
		f.open()
		await get_tree().process_frame
		check(f.is_open(), "the stall screen opens")
		check_native_ui(f.screen, "the stall screen")
		check_eq(f.screen.size, f.screen.get_viewport().get_visible_rect().size, "it fills the 1080p base area unscaled")
		f.close()
	world.queue_free()
	ShopFeature.reset_persistent()
	CraftingFeature.reset_persistent()
	await get_tree().process_frame


static func _texts(n: Node) -> Array:
	var out: Array = []
	if n is Label:
		out.append((n as Label).text)
	for c in n.get_children():
		out.append_array(_texts(c))
	return out
