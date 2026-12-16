class_name CraftDevDrawer
extends PanelContainer
## Developer controls for the crafting screen (S08): forge and tool-kit grade, minigame speed,
## test switches, free materials, repairs and resets, and what is carried and on the rack. A
## collapsible drawer in plain styling (theme type CraftDrawer) that slides over the right of the
## page when opened from the footer; it reserves no player-facing space.

## Something changed: the screen rebuilds its page and shows `message` ("" for none).
signal changed(message: String)
signal speed_chosen(speed: float)

var session: CraftSession
## Rascal's tool belt, when there is one (in the world): lets a crafted pickaxe be equipped.
var belt: ToolBelt

var _box: VBoxContainer


func _init() -> void:
	theme_type_variation = "CraftDrawer"
	custom_minimum_size = Vector2(UiTokens.CRAFT_DRAWER_WIDTH, 0)
	visible = false
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_box = CraftSkin.vbox(UiTokens.SPACE_S)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_box)


func toggle() -> void:
	visible = not visible
	if visible:
		rebuild()


func rebuild() -> void:
	CraftSkin.clear(_box)
	if session == null:
		return
	var rules := session.rules
	_box.add_child(_heading("Developer controls"))
	_box.add_child(_note("Switches for playtesting. Station and tool quality change how hard the minigames are, never the best grade you can reach."))

	_box.add_child(_heading("Forge (sets every station)"))
	var forge_row := CraftSkin.hbox(UiTokens.SPACE_XS)
	_box.add_child(forge_row)
	var forge_grade := session.workshop.forge_grade(rules)
	for tier in rules.stations.tiers:
		var b := _toggle(CraftGrade.letter(tier.like_grade), forge_grade == tier.like_grade, set_tier.bind(tier.id))
		b.tooltip_text = "%s: %d%% room for error" % [tier.display_name, roundi(tier.tolerance * 100.0)]
		forge_row.add_child(b)

	_box.add_child(_heading("Tool kit (hammer, chisel, tongs, shovel, brush, carving tools)"))
	var kit_row := CraftSkin.hbox(UiTokens.SPACE_XS)
	_box.add_child(kit_row)
	var kit := session.workshop.kit_grade(rules)
	for grade in CraftGrade.ITEM_GRADES:
		kit_row.add_child(_toggle("Grade " + CraftGrade.letter(grade), kit == grade, set_kit.bind(grade)))

	_box.add_child(_heading("Minigame speed"))
	var speed_row := CraftSkin.hbox(UiTokens.SPACE_XS)
	_box.add_child(speed_row)
	for option in rules.speed.speed_options:
		speed_row.add_child(_toggle("%d%%" % roundi(option * 100.0), is_equal_approx(option, session.clock.speed),
			func() -> void: speed_chosen.emit(option)))

	var transmute := CheckBox.new()
	transmute.text = "Transmutation learned (test)"
	transmute.tooltip_text = "Rascal learns transmutation later in the game. This switch shows the button now, for testing."
	transmute.focus_mode = Control.FOCUS_NONE
	transmute.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	transmute.button_pressed = all_transmutations_known()
	transmute.toggled.connect(set_transmutations)
	_box.add_child(transmute)
	var stand_in := CheckBox.new()
	stand_in.text = "Use the stand-in sliders for every step"
	stand_in.tooltip_text = "Skips the real minigames, to test the crafting rules quickly."
	stand_in.focus_mode = Control.FOCUS_NONE
	stand_in.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	stand_in.button_pressed = CraftMinigames.force_stand_in
	stand_in.toggled.connect(func(on: bool) -> void: CraftMinigames.force_stand_in = on)
	_box.add_child(stand_in)

	for spec in [["Give materials for one pickaxe", give_materials, "6 iron ore, 3 coal and 1 wooden handle."],
			["Give expansion materials", give_expansion_materials, "4 tungsten ore, 3 iron ore, 6 coal and 4 Trufula roots, for the Adamantite and Trufula recipes."],
			["Give Adamantite carving tools", give_adamantite_carving_tools, "One Adamantite carving saw, chisel and file (grade C): full speed and baseline wear on Trufula."],
			["Repair every tool", repair_tools, "Every crafting tool copy back to full durability. Real repairs come later."],
			["Refill mana and working stamina", refill, ""],
			["Forget all records and XP", reset_progress, ""]]:
		_box.add_child(CraftSkin.button(spec[0], spec[1], "CraftDevButton", Vector2(0, 36), spec[2]))

	_box.add_child(_heading("Carrying"))
	_list_inventory(session.inventory, true)
	_box.add_child(_heading("On the workshop rack"))
	_list_inventory(session.workshop.rack, false)


func _heading(text: String) -> Label:
	var l := CraftSkin.label(text, "CraftBody", true)
	l.add_theme_font_override("font", UiTheme.ui_font(UiTheme.WGHT_SEMIBOLD))
	l.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE + 2)
	return l


func _note(text: String) -> Label:
	var l := CraftSkin.label(text, "CraftDim", true)
	l.add_theme_font_size_override("font_size", UiTokens.FONT_DENSE)
	return l


func _toggle(text: String, on: bool, action: Callable) -> Button:
	var b := CraftSkin.button(text, action, "CraftDevButton", Vector2(64, 34))
	b.toggle_mode = true
	b.button_pressed = on
	return b


func _list_inventory(inventory: Inventory, carried: bool) -> void:
	var stacks := CraftItems.all_stacks(inventory)
	if stacks.is_empty():
		_box.add_child(_note("nothing"))
	for s in stacks:
		var row := CraftSkin.hbox(UiTokens.SPACE_S)
		_box.add_child(row)
		var l := _note("%d  %s" % [s.qty, s.item.display_name])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var def := CraftItems.def(s.id)
		if carried and belt != null and def is CraftItemDef and def.tool_design == &"pickaxe" and s.grade >= CraftGrade.C:
			row.add_child(CraftSkin.button("Equip", equip_pickaxe.bind(s.id, s.grade), "CraftDevButton", Vector2(64, 28),
				"Carry this pickaxe in place of the current one."))


# --- Actions (also called by tests and captures) -------------------------------------------

func set_tier(tier_id: StringName) -> void:
	session.workshop.set_all_tiers(tier_id)
	_done("")


func set_kit(grade: int) -> void:
	session.workshop.set_kit(session.rules, grade)
	_done("")


func all_transmutations_known() -> bool:
	for recipe in session.catalog.recipe_list():
		for step in recipe.steps:
			if not step.automatic and not session.progress.knows_transmutation(step.operation):
				return false
	return true


func set_transmutations(known: bool) -> void:
	for recipe in session.catalog.recipe_list():
		for step in recipe.steps:
			if not step.automatic:
				session.progress.learn_transmutation(step.operation, known)
	_done("")


func give_materials() -> void:
	for item in [[&"iron_ore", 6], [&"coal", 3], [&"wooden_handle", 1]]:
		session.store.add(item[0], item[1])
	_done("")


func give_expansion_materials() -> void:
	for item in [[&"tungsten_ore", 4], [&"iron_ore", 3], [&"coal", 6], [&"trufula_root", 4]]:
		session.store.add(item[0], item[1])
	_done("Added 4 tungsten ore, 3 iron ore, 6 coal and 4 Trufula roots.")


func give_adamantite_carving_tools() -> void:
	for id in [&"adamantite_carving_saw", &"adamantite_carving_chisel", &"adamantite_file"]:
		CraftItems.add(session.workshop.rack, id, 1, CraftGrade.C)
	session.workshop.wear.sync(session.workshop.tool_places(session.inventory))
	_done("Hung an Adamantite carving saw, chisel and file on the rack.")


func repair_tools() -> void:
	session.workshop.wear.repair_all()
	_done("Every tool is back to full durability.")


func refill() -> void:
	session.vitals.set_mana(session.vitals.max_mana())
	session.stamina.refill()


func reset_progress() -> void:
	var p := session.progress
	p.xp.clear()
	p.best_manual.clear()
	p.records.clear()
	p.transmute_records.clear()
	p.changed.emit()
	_done("")


func equip_pickaxe(item_id: StringName, grade: int) -> void:
	if CraftTools.equip_pickaxe(session.rules, session.inventory, belt, grade, item_id):
		_done("Equipped the %s." % CraftItems.label(item_id, grade))
	else:
		_done("")


func _done(message: String) -> void:
	if visible:
		rebuild.call_deferred()
	changed.emit(message)
