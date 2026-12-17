extends TestCase
## The crafting screen's home page (S08) and its shared chrome (S09): it sits at native 1080p,
## the catalogue filters, searches and folds, the recipe page reads its materials and process
## from the run without changing it, statuses never rely on colour alone, and the developer
## controls stay in a closed drawer.


func _screen(items: Array = [[&"iron_ore", 12], [&"coal", 6], [&"wooden_handle", 2]]) -> CraftScreen:
	CraftSettings.persist = false
	CraftMinigames.force_stand_in = true
	var session := CraftSession.standalone()
	for item in items:
		session.store.add(item[0], item[1])
	var screen := CraftScreen.new()
	screen.session = session
	screen.closable = false
	add_child(screen)
	return screen


func _cleanup(screen: CraftScreen) -> void:
	CraftMinigames.force_stand_in = false
	screen.queue_free()


func _labels(node: Node, out: Array[String] = []) -> Array[String]:
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		_labels(child, out)
	return out


func test_screen_is_native_1080p() -> void:
	var screen := _screen()
	await get_tree().process_frame
	check_native_ui(screen, "the crafting screen")
	check(screen.scale.is_equal_approx(Vector2.ONE), "the crafting screen itself is drawn unscaled")
	check(screen.theme != null, "the screen carries the crafting theme")
	check(not screen.dev_drawer.visible, "developer controls start folded away")
	screen.dev_drawer.toggle()
	check(screen.dev_drawer.visible, "the Developer button opens the drawer")
	_cleanup(screen)


func test_catalogue_filters_searches_and_folds() -> void:
	var screen := _screen()
	await get_tree().process_frame
	var cat := screen._catalogue
	var everything := cat.visible_recipes().size()
	check_eq(everything, screen.session.catalog.recipe_list(true).size(), "All materials lists every recipe")
	cat.filter_material(&"adamantite")
	for r in cat.visible_recipes():
		check_eq(r.material, &"adamantite", "the material filter keeps only that material")
	check(cat.visible_recipes().size() < everything, "and hides the rest")
	cat.filter_material(CraftCatalogue.ALL_MATERIALS)
	cat.set_search("pick")
	check_eq(cat.visible_recipes().map(func(r: CraftRecipe) -> StringName: return r.id), [&"boughsteel_pickaxe"], "search matches names")
	cat.set_search("")
	var shown := cat.rows().size()
	var tools := cat.visible_recipes().filter(func(r: CraftRecipe) -> bool: return CraftCatalogue.category_of(r) == "Tools").size()
	cat.toggle_category("Tools")
	check_eq(cat.rows().size(), shown - tools, "folding a category hides its rows")
	cat.toggle_category("Tools")
	check_eq(cat.rows().size(), shown, "and unfolding brings them back")
	_cleanup(screen)


func test_materials_match_the_run_and_carry_words() -> void:
	var screen := _screen([[&"iron_ore", 3], [&"wooden_handle", 2]])
	await get_tree().process_frame
	screen._select_recipe(&"boughsteel_pickaxe")
	var page := screen._recipe_page
	var needs := page.material_needs()
	var by_id := {}
	for n in needs:
		by_id[n.item_id] = n
	check_eq(by_id[&"iron_ore"].status, CraftSkin.Status.SHORT, "3 of 6 ore is short")
	check_eq(by_id[&"coal"].status, CraftSkin.Status.MISSING, "no coal is missing")
	check_eq(by_id[&"wooden_handle"].status, CraftSkin.Status.READY, "the handle is ready")
	var short_lines := needs.filter(func(n: Dictionary) -> bool: return n.status != CraftSkin.Status.READY).size()
	check_eq(short_lines, page.preview.missing_materials().size(), "the page agrees with the run on what is lacking")
	var words := " ".join(_labels(page))
	for status in [CraftSkin.Status.READY, CraftSkin.Status.SHORT, CraftSkin.Status.MISSING]:
		check(words.contains(CraftSkin.status_word(status)), "status '%s' is written, not only coloured" % CraftSkin.status_word(status))
	check(page._craft.disabled, "Craft waits until everything is in hand")
	_cleanup(screen)


func test_process_nodes_follow_the_chain_length() -> void:
	var screen := _screen()
	await get_tree().process_frame
	for id in [&"boughsteel_billets", &"boughsteel_pickaxe"]:
		screen._select_recipe(id)
		var page := screen._recipe_page
		check_eq(page.nodes().size(), page.preview.entries.size(), "%s: one node per step, however many" % id)
	_cleanup(screen)


## "Up to 99" means crafting up to 99 at once (Stalker, December 16). With no records yet the
## first is played by hand and the rest come from the records it leaves.
func test_up_to_99_at_once_first_by_hand_then_from_its_records() -> void:
	var screen := _screen([[&"iron_ore", 30], [&"coal", 15], [&"wooden_handle", 2]])
	await get_tree().process_frame
	screen._select_recipe(&"boughsteel_billets")
	var page := screen._recipe_page
	check_eq(page.max_quantity(), UiTokens.CRAFT_QUANTITY_MAX, "up to 99 even before any record")
	check(not page.batch_from_records(), "no records yet: the first is played by hand")
	page.set_quantity(150)
	check_eq(page.quantity, UiTokens.CRAFT_QUANTITY_MAX, "never more than 99")
	page.set_quantity(3)
	check_eq(page._craft.text, "Craft 3", "the button says how many")
	check(not page._craft.disabled, "and can be pressed")
	check(page._craft.tooltip_text.contains("first one by hand"), "the tooltip says the first is by hand")
	screen._on_craft(&"boughsteel_billets", 3)
	var first := screen.run
	check_eq(first.batch_more, 2, "two more are waiting for the records")
	for i in 3:
		if i > 0:
			screen._enter_step()
		screen._on_play()
		var game := screen._minigame as CraftStandInMinigame
		game.speed_value = 1.0
		game.precision_value = 1.0
		game.submit()
		await get_tree().process_frame
	check(first.is_finished() and first.outcome == &"completed", "the first was made by hand")
	var item := first.result_item
	var after_one := screen.session.store.count(item)
	screen._finish_batch()
	check_eq(first.batch_made, 2, "the other two came from its records")
	check_eq(screen.session.store.count(item), after_one * 3, "three in all")
	var text := " ".join(_labels(screen))
	check(text.contains("Made 3 of 3"), "the summary says 3 of 3: " + text)
	# Now every step has a record: several at once all come from records.
	screen._go_home()
	screen._select_recipe(&"boughsteel_billets")
	check(screen._recipe_page.batch_from_records(), "with every step recorded, all come from records")
	_cleanup(screen)


## Running out partway through the batch stops it and says how many were made.
func test_a_batch_stops_short_when_materials_run_out() -> void:
	var screen := _screen([[&"iron_ore", 12], [&"coal", 6], [&"wooden_handle", 2]])
	await get_tree().process_frame
	screen._on_craft(&"boughsteel_billets", 99)
	var first := screen.run
	for i in 3:
		if i > 0:
			screen._enter_step()
		screen._on_play()
		var game := screen._minigame as CraftStandInMinigame
		game.speed_value = 1.0
		game.precision_value = 1.0
		game.submit()
		await get_tree().process_frame
	screen._finish_batch()
	check(first.batch_made < 98, "it could not make all 99")
	check(first.batch_error != "", "and says why")
	var text := " ".join(_labels(screen))
	check(text.contains("of 99"), "the summary counts against 99: " + text)
	_cleanup(screen)


func test_scroll_handle_and_grade_marks() -> void:
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(100, 2000)
	var wrapped := CraftScrollBar.wrap(content)
	wrapped.size = Vector2(140, 400)
	add_child(wrapped)
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: CraftScrollBar = wrapped.get_child(1)
	check(bar.needed(), "a long list shows the crystal handle")
	var channel := bar.size.y
	check(bar.handle_rect().size.y <= channel * 0.25 + 1.0 and bar.handle_rect().size.y >= channel * 0.15,
			"the handle stays a short crystal, not the whole track")
	bar.set_ratio(1.0)
	await get_tree().process_frame
	check_near(bar.ratio(), 1.0, 0.01, "dragging to the end scrolls to the end")
	wrapped.queue_free()
	check(CraftSkin.grade_has_cross(CraftGrade.F), "F carries a cross")
	for g in [CraftGrade.C, CraftGrade.B, CraftGrade.A, CraftGrade.S]:
		check(not CraftSkin.grade_has_cross(g), "%s has its letter and colour only" % CraftGrade.letter(g))


func test_failed_chip_has_a_cross() -> void:
	var screen := _screen()
	await get_tree().process_frame
	screen._start_run(&"boughsteel_pickaxe")
	screen._on_play()
	var game := screen._minigame as CraftStandInMinigame
	game.speed_value = 0.1
	game.precision_value = 0.1
	game.submit()
	await get_tree().process_frame
	var chips := screen._step_bar.chip_states()
	check(chips[0].cross, "the failed chip shows a cross as well as F")
	check(not chips[1].cross, "untouched chips do not")
	_cleanup(screen)


func test_craft_warns_when_carrying_less_than_triple_the_coal() -> void:
	var screen := _screen([[&"iron_ore", 12], [&"coal", 4]])
	await get_tree().process_frame
	var warn := screen.coal_warning(&"boughsteel_billets")
	check_eq(warn.get("need"), 3, "billets take 3 coal")
	check_eq(warn.get("suggest"), 9, "the warning asks for three times that")
	screen._on_craft_pressed(&"boughsteel_billets", 1)
	check(screen.run == null, "the craft waits for the player")
	var text := " ".join(_labels(screen))
	check(text.contains("strongly suggest") and text.contains("9 coal"), "the warning suggests 9 coal: %s" % text)
	var go := _find_button(screen, "Craft anyway")
	check(go != null, "the player can still go ahead")
	if go != null:
		go.pressed.emit()
	check(screen.run != null, "and then the craft starts")
	_cleanup(screen)
	var stocked := _screen([[&"iron_ore", 12], [&"coal", 9]])
	await get_tree().process_frame
	check(stocked.coal_warning(&"boughsteel_billets").is_empty(), "no warning with 9 coal")
	_cleanup(stocked)


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for c in node.get_children():
		var b := _find_button(c, text)
		if b != null:
			return b
	return null


func test_recipe_names_use_the_smithing_face_and_light_up_when_chosen() -> void:
	var font := UiTheme.smithing_font()
	check(font != null and (font as FontVariation).base_font.resource_path == UiTokens.FONT_SMITHING, "the smithing face loads")
	var recipe := CraftCatalog.load_default().recipe(&"boughsteel_pickaxe")
	var row := CraftRecipeRow.new()
	add_child(row)
	row.setup(recipe, true, "Boughsteel")
	check(not row.lit(), "an unchosen recipe's letters are at rest")
	row.selected = true
	check(row.lit(), "choosing it lights its letters")
	row.selected = false
	check(not row.lit(), "and they go out when another is chosen")
	row.queue_free()
