class_name CraftScreen
extends Control
## The crafting screen: pick an item, see every step on the bar across the top, play, repeat or
## transmute each step, read the quality review, and (in the test workshop) switch station
## quality and tool kit. Everything it decides comes from CraftRun; this file is presentation.

signal close_requested

enum Mode { HOME, CHOICE, PLAYING, REVIEW, SUMMARY, PRACTICE }

var session: CraftSession
var run: CraftRun
## Rascal's tool belt, when there is one (in the world): lets a crafted pickaxe be equipped.
var belt: ToolBelt
## False for the stand-alone test workshop scene, which has nothing to close back to.
var closable: bool = true
var mode: Mode = Mode.HOME
var selected_recipe: StringName = &""

var _top: VBoxContainer
var _header: PanelContainer
var _header_label: Label
var _step_bar: CraftStepBar
var _body: Control
var _stage: Control
var _vitals: CraftVitalsBar
var _message: Label
var _close_button: Button
var _give_up_button: Button
var _guide_layer: Control
var _guide: CraftGuideCard
var _minigame: CraftMinigame
var _practice_step: Array = []
var _assemble_time := 0.0
var _assembling := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_build_frame()
	CraftAudio.register_cues("res://features/crafting/audio/cues/")
	if session != null:
		open(session)


## Shows the screen for a session.
func open(p_session: CraftSession) -> void:
	session = p_session
	if _body == null:
		return
	session.clock.speed = CraftSettings.minigame_speed(session.rules.speed)
	_vitals.session = session
	if selected_recipe == &"":
		var list := session.catalog.recipe_list(true)
		for r in list:
			if r.id == &"boughsteel_pickaxe":
				selected_recipe = r.id
		if selected_recipe == &"" and not list.is_empty():
			selected_recipe = list[0].id
	run = null
	_go_home()


## True while a step is in play or a melt is waiting: closing now would lose work.
func is_busy() -> bool:
	return mode == Mode.PLAYING or mode == Mode.PRACTICE or _assembling \
			or (run != null and not run.is_finished() and run.carry_active)


func _process(delta: float) -> void:
	if session == null:
		return
	if mode != Mode.PLAYING:
		# Between steps the pool refills in real time.
		session.stamina.regen(delta)
	if _assembling:
		_assemble_time -= delta
		_stage.queue_redraw()
		if _assemble_time <= 0.0:
			_assembling = false
			CraftAudio.play(&"craft_assemble")
			_show_review(run.run_automatic())


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		# Anything else (mid-minigame) falls through to the pause menu, which freezes the minigame.
		if _guide_layer.visible:
			_close_guide()
			get_viewport().set_input_as_handled()
		elif mode == Mode.HOME and closable:
			close_requested.emit()
			get_viewport().set_input_as_handled()


# --- Frame ------------------------------------------------------------------------------------

func _build_frame() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.045, 0.04, 0.055, 0.97)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var root := CraftUi.vbox(0)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_top = CraftUi.vbox(0)
	root.add_child(_top)
	_header = PanelContainer.new()
	_header.add_theme_stylebox_override("panel", CraftUi.panel_style(Color(0.09, 0.085, 0.11, 0.97), 10))
	_top.add_child(_header)
	_header_label = CraftUi.label("Workshop", 20)
	_header.add_child(_header_label)
	_step_bar = CraftStepBar.new()
	_step_bar.visible = false
	_step_bar.guide_pressed.connect(_open_guide)
	_top.add_child(_step_bar)

	_body = Control.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.clip_contents = true
	root.add_child(_body)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.draw.connect(_draw_stage)
	_body.add_child(_stage)

	var footer_panel := PanelContainer.new()
	footer_panel.add_theme_stylebox_override("panel", CraftUi.panel_style(Color(0.09, 0.085, 0.11, 0.97), 8))
	root.add_child(footer_panel)
	var footer := CraftUi.hbox(14)
	footer_panel.add_child(footer)
	_vitals = CraftVitalsBar.new()
	footer.add_child(_vitals)
	_message = CraftUi.label("", 13, CraftUi.WARN, true)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_message)
	_give_up_button = CraftUi.button("Give up this step (F)", _on_give_up, Vector2(170, 34),
		"Abandons the step. Its inputs are lost; half the metal comes back as scrap.")
	_give_up_button.visible = false
	footer.add_child(_give_up_button)
	_close_button = CraftUi.button("Leave the workshop (Esc)", func() -> void: close_requested.emit(), Vector2(190, 34))
	footer.add_child(_close_button)

	_guide_layer = ColorRect.new()
	(_guide_layer as ColorRect).color = Color(0, 0, 0, 0.6)
	_guide_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_guide_layer.visible = false
	add_child(_guide_layer)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = 20
	scroll.offset_bottom = -20
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_guide_layer.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	_guide = CraftGuideCard.new()
	_guide.closed.connect(_close_guide)
	_guide.speed_chosen.connect(_on_speed_chosen)
	center.add_child(_guide)


func _set_mode(p_mode: Mode) -> void:
	mode = p_mode
	var in_run := run != null and mode != Mode.HOME and mode != Mode.PRACTICE
	_step_bar.visible = in_run
	_header.visible = not in_run
	_give_up_button.visible = mode == Mode.PLAYING or mode == Mode.PRACTICE
	_give_up_button.text = "Stop practising" if mode == Mode.PRACTICE else "Give up this step (F)"
	_close_button.visible = closable and mode == Mode.HOME
	if in_run:
		_step_bar.refresh()


func _say(text: String) -> void:
	_message.text = text


func _clear_stage() -> void:
	CraftUi.clear(_stage)
	_minigame = null
	_stage.queue_redraw()


## Puts `content` in the middle of the stage, scrollable if it is tall.
func _center_on_stage(content: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_stage.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	center.add_child(content)


# --- Home: recipes, details, test workshop ------------------------------------------------------

func _go_home() -> void:
	run = null
	_clear_stage()
	_set_mode(Mode.HOME)
	var info := session.progress.level_info(session.rules, session.catalog)
	_header_label.text = "Workshop    Blacksmithing level %d    %d XP (%s: %d of %d, next tier at %d)" % [
		info.level, session.progress.total_xp(&"blacksmithing"), info.tier_name, info.tier_xp, info.tier_total, roundi(info.next_tier_at)]
	var columns := CraftUi.hbox(10)
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	columns.offset_left = 10
	columns.offset_right = -10
	columns.offset_top = 10
	columns.offset_bottom = -10
	_stage.add_child(columns)
	columns.add_child(_build_recipe_list())
	columns.add_child(_build_recipe_detail())
	columns.add_child(_build_test_panel())


func _column(width: float, expand: bool = false) -> Array:
	var panel := CraftUi.panel()
	panel.custom_minimum_size = Vector2(width, 0)
	if expand:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := CraftUi.vbox(6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return [panel, box]


func _build_recipe_list() -> Control:
	var col := _column(230)
	var box: VBoxContainer = col[1]
	box.add_child(CraftUi.label("What to make", 17))
	for recipe in session.catalog.recipe_list(true):
		var unlocked := session.progress.tier_unlocked(session.rules, session.catalog, recipe.profession, recipe.tier)
		var b := CraftUi.button(recipe.display_name, _select_recipe.bind(recipe.id), Vector2(0, 38), recipe.description)
		b.toggle_mode = true
		b.button_pressed = recipe.id == selected_recipe
		b.disabled = not unlocked
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(b)
	_build_unfinished_list(box)
	return col[0]


## Steps put down part-way (a half-carved haft, a half-pressed compact): each keeps its own
## progress and can be picked up again, in any order.
func _build_unfinished_list(box: VBoxContainer) -> void:
	if session.workshop == null or session.workshop.workpieces.is_empty():
		return
	box.add_child(CraftUi.label("Unfinished work", 17))
	for w in session.workshop.workpieces:
		var tip := "Picks up where it was put down. Its materials were used when it was started."
		if not w.mistakes.is_empty():
			tip += "\n" + "\n".join(w.mistakes)
		var b := CraftUi.button(w.describe(), _resume_workpiece.bind(w.id), Vector2(0, 34), tip)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(b)


func _resume_workpiece(workpiece_id: int) -> void:
	var w := session.workshop.workpiece(workpiece_id)
	if w == null:
		_go_home()
		return
	selected_recipe = w.recipe_id
	run = session.resume_run(w)
	if run == null:
		_go_home()
		return
	_step_bar.bind(run, session.rules.grades)
	_say("Picked up: %s." % w.describe())
	_enter_step()


func _select_recipe(recipe_id: StringName) -> void:
	selected_recipe = recipe_id
	_say("")
	_go_home()


func _build_recipe_detail() -> Control:
	var col := _column(420, true)
	var box: VBoxContainer = col[1]
	var recipe := session.catalog.recipe(selected_recipe)
	if recipe == null:
		box.add_child(CraftUi.label("Pick something to make.", 15, CraftUi.MUTED))
		return col[0]
	var grades := session.rules.grades
	var preview := session.start_run(recipe.id)
	box.add_child(CraftUi.label(recipe.display_name, 22))
	box.add_child(CraftUi.label(recipe.description, 13, CraftUi.MUTED, true))

	box.add_child(CraftUi.label("Steps", 16))
	for e in preview.entries:
		var row := CraftUi.hbox(8)
		box.add_child(row)
		var name_label := CraftUi.label(e.step.display_name, 14)
		name_label.custom_minimum_size = Vector2(90, 0)
		row.add_child(name_label)
		if e.status == CraftChainEntry.Status.HELD:
			row.add_child(CraftUi.grade_badge(grades, e.grade, 22))
			row.add_child(CraftUi.label("already made", 13, CraftUi.MUTED))
		elif e.step.automatic:
			row.add_child(CraftUi.label("automatic", 13, CraftUi.MUTED))
		else:
			var best := session.progress.best_manual_grade(e.recipe.id, e.step.id)
			if best >= CraftGrade.C:
				row.add_child(CraftUi.label("best by hand:", 13, CraftUi.MUTED))
				row.add_child(CraftUi.grade_badge(grades, best, 22))
				row.add_child(CraftUi.label("XP %d of %d" % [session.rules.records_xp.xp_paid_at(e.step.xp_value, best), e.step.xp_value], 13, CraftUi.MUTED))
			else:
				row.add_child(CraftUi.label("not made by hand yet. Worth %d XP." % e.step.xp_value, 13, CraftUi.MUTED))

	var missing := preview.missing_materials()
	if missing.is_empty():
		box.add_child(CraftUi.label("You have everything this needs.", 14, CraftUi.GOOD))
	else:
		box.add_child(CraftUi.label("Still needed: " + ", ".join(missing) + ".", 14, CraftUi.WARN, true))

	var actions := CraftUi.hbox(10)
	box.add_child(actions)
	var first_missing := preview.current_step_missing()
	var start := CraftUi.button("Start crafting", _start_run.bind(recipe.id), Vector2(170, 44))
	start.disabled = not first_missing.is_empty()
	start.tooltip_text = "Missing for the first step: " + ", ".join(first_missing) if start.disabled else "Shows every step across the top and starts with the first one."
	actions.add_child(start)
	if preview.can_repeat_all():
		actions.add_child(CraftUi.button("Repeat the whole item", _repeat_whole.bind(recipe.id), Vector2(190, 44),
			"Every remaining step has a usable record: make it again in one click. No XP."))
	actions.add_child(CraftUi.button("Guide", _open_guide, Vector2(80, 44)))

	box.add_child(CraftUi.label("Records", 16))
	var any := false
	for e in preview.entries:
		if e.step.automatic:
			continue
		var records := session.progress.records_for(e.recipe.id, e.step.id)
		var t := session.progress.transmute_record(e.recipe.id, e.step.id)
		if t != null:
			records.append(t)
		for record in records:
			any = true
			var row := CraftUi.hbox(8)
			box.add_child(row)
			var step_label := CraftUi.label(e.step.display_name, 13)
			step_label.custom_minimum_size = Vector2(70, 0)
			row.add_child(step_label)
			row.add_child(CraftUi.grade_badge(grades, record.grade, 22))
			var text := _record_costs(record)
			if record.transmuted:
				text = "transmuted, " + text
			var l := CraftUi.label(text, 12, CraftUi.MUTED, true)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			if not record.transmuted:
				var pin := CraftUi.button("Pinned" if record.pinned else "Pin", _toggle_pin.bind(record), Vector2(64, 26),
					"A pinned record is never dropped to make room for others.")
				pin.toggle_mode = true
				pin.button_pressed = record.pinned
				row.add_child(pin)
	if not any:
		box.add_child(CraftUi.label("None yet. Passing a step by hand stores a record, and a recorded step can be repeated instantly at that grade.", 13, CraftUi.MUTED, true))

	box.add_child(CraftUi.label("Practice", 16))
	box.add_child(CraftUi.label("Try a step freely. Nothing is used up, recorded or paid.", 12, CraftUi.MUTED, true))
	var practice := HFlowContainer.new()
	box.add_child(practice)
	var offered := {}
	for e in preview.entries:
		var key := CraftProgress.key(e.recipe.id, e.step.id)
		if e.step.automatic or offered.has(key):
			continue
		offered[key] = true
		practice.add_child(CraftUi.button(e.step.display_name, _start_practice.bind(e.recipe.id, e.step.id), Vector2(96, 30)))
	return col[0]


func _record_costs(record: CraftRecord) -> String:
	var parts := PackedStringArray()
	parts.append("%s mana" % CraftUi.num(snappedf(record.mana, 0.1)))
	if not record.transmuted:
		parts.append("%s stamina" % CraftUi.num(snappedf(record.stamina, 0.1)))
		parts.append("%s s" % CraftUi.num(snappedf(record.seconds, 0.1)))
	if not record.consumables.is_empty():
		parts.append("extra " + CraftUi.item_list(record.consumables))
	return ", ".join(parts)


func _toggle_pin(record: CraftRecord) -> void:
	session.progress.set_pinned(record, not record.pinned)
	_go_home()


func _build_test_panel() -> Control:
	var col := _column(330)
	var box: VBoxContainer = col[1]
	var rules := session.rules
	box.add_child(CraftUi.label("Test workshop", 17))
	box.add_child(CraftUi.label("Switches for playtesting. Station and tool quality change how hard the minigames are, never the best grade you can reach.", 12, CraftUi.MUTED, true))

	box.add_child(CraftUi.label("Forge (sets every station)", 15))
	box.add_child(CraftUi.label("Normally bought at the shop. A better forge gives more room for error in every minigame.", 12, CraftUi.MUTED, true))
	var forge_row := CraftUi.hbox(6)
	box.add_child(forge_row)
	var forge_grade := session.workshop.forge_grade(rules)
	for tier in rules.stations.tiers:
		var b := CraftUi.button(CraftGrade.letter(tier.like_grade), _set_tier.bind(&"", tier.id), Vector2(58, 28))
		b.toggle_mode = true
		b.button_pressed = forge_grade == tier.like_grade
		b.tooltip_text = "%s: %d%% room for error" % [tier.display_name, roundi(tier.tolerance * 100.0)]
		forge_row.add_child(b)

	box.add_child(CraftUi.label("Tool kit (hammer, chisel, tongs, shovel, brush, carving tools)", 15))
	var kit_row := CraftUi.hbox(6)
	box.add_child(kit_row)
	var kit := session.workshop.kit_grade(rules)
	for grade in CraftGrade.ITEM_GRADES:
		var b := CraftUi.button("Grade " + CraftGrade.letter(grade), _set_kit.bind(grade), Vector2(72, 28))
		b.toggle_mode = true
		b.button_pressed = kit == grade
		kit_row.add_child(b)

	box.add_child(CraftUi.label("Minigame speed", 15))
	var speed_row := CraftUi.hbox(6)
	box.add_child(speed_row)
	for option in rules.speed.speed_options:
		var b := CraftUi.button("%d%%" % roundi(option * 100.0), _on_speed_chosen.bind(option), Vector2(62, 28))
		b.toggle_mode = true
		b.button_pressed = is_equal_approx(option, session.clock.speed)
		speed_row.add_child(b)

	var transmute := CheckBox.new()
	transmute.text = "Transmutation learned (test)"
	transmute.tooltip_text = "Rascal learns transmutation later in the game. This switch shows the button now, for testing."
	transmute.focus_mode = Control.FOCUS_NONE
	transmute.button_pressed = _all_transmutations_known()
	transmute.toggled.connect(_set_transmutations)
	box.add_child(transmute)
	var stand_in := CheckBox.new()
	stand_in.text = "Use the stand-in sliders for every step"
	stand_in.tooltip_text = "Skips the real minigames, to test the crafting rules quickly."
	stand_in.focus_mode = Control.FOCUS_NONE
	stand_in.button_pressed = CraftMinigames.force_stand_in
	stand_in.toggled.connect(func(on: bool) -> void: CraftMinigames.force_stand_in = on)
	box.add_child(stand_in)

	box.add_child(CraftUi.button("Give materials for one pickaxe", _give_materials, Vector2(0, 32), "6 iron ore, 3 coal and 1 wooden handle."))
	box.add_child(CraftUi.button("Give expansion materials", _give_expansion_materials, Vector2(0, 32), "4 tungsten ore, 3 iron ore, 6 coal and 4 Trufula roots, for the Adamantite and Trufula recipes."))
	box.add_child(CraftUi.button("Give Adamantite carving tools", _give_adamantite_carving_tools, Vector2(0, 32), "One Adamantite carving saw, chisel and file (grade C): full speed and baseline wear on Trufula."))
	box.add_child(CraftUi.button("Repair every tool", _repair_tools, Vector2(0, 32), "Test switch: every crafting tool copy back to full durability. Real repairs come later."))
	box.add_child(CraftUi.button("Refill mana and working stamina", _refill, Vector2(0, 32)))
	box.add_child(CraftUi.button("Forget all records and XP", _reset_progress, Vector2(0, 32)))

	box.add_child(CraftUi.label("Carrying", 15))
	_list_inventory(box, session.inventory, true)
	box.add_child(CraftUi.label("On the workshop rack", 15))
	_list_inventory(box, session.workshop.rack, false)
	return col[0]


func _list_inventory(box: VBoxContainer, inventory: Inventory, carried: bool) -> void:
	var stacks := CraftItems.all_stacks(inventory)
	if stacks.is_empty():
		box.add_child(CraftUi.label("  nothing", 12, CraftUi.MUTED))
	for s in stacks:
		var row := CraftUi.hbox(6)
		box.add_child(row)
		var l := CraftUi.label("  %d  %s" % [s.qty, s.item.display_name], 12, CraftUi.TEXT, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var def := CraftItems.def(s.id)
		if carried and belt != null and def is CraftItemDef and def.tool_design == &"pickaxe" and s.grade >= CraftGrade.C:
			row.add_child(CraftUi.button("Equip", _equip_pickaxe.bind(s.id, s.grade), Vector2(60, 24), "Carry this pickaxe in place of the current one."))


func _set_tier(station_kind: StringName, tier_id: StringName) -> void:
	if station_kind == &"":
		session.workshop.set_all_tiers(tier_id)
	else:
		session.workshop.set_tier(station_kind, tier_id)
	_go_home()


func _set_kit(grade: int) -> void:
	session.workshop.set_kit(session.rules, grade)
	_go_home()


func _all_transmutations_known() -> bool:
	for recipe in session.catalog.recipe_list():
		for step in recipe.steps:
			if not step.automatic and not session.progress.knows_transmutation(step.operation):
				return false
	return true


func _set_transmutations(known: bool) -> void:
	for recipe in session.catalog.recipe_list():
		for step in recipe.steps:
			if not step.automatic:
				session.progress.learn_transmutation(step.operation, known)
	_go_home()


func _give_materials() -> void:
	for item in [[&"iron_ore", 6], [&"coal", 3], [&"wooden_handle", 1]]:
		session.store.add(item[0], item[1])
	_say("")
	_go_home()


func _give_expansion_materials() -> void:
	for item in [[&"tungsten_ore", 4], [&"iron_ore", 3], [&"coal", 6], [&"trufula_root", 4]]:
		session.store.add(item[0], item[1])
	_say("Added 4 tungsten ore, 3 iron ore, 6 coal and 4 Trufula roots.")
	_go_home()


func _give_adamantite_carving_tools() -> void:
	for id in [&"adamantite_carving_saw", &"adamantite_carving_chisel", &"adamantite_file"]:
		CraftItems.add(session.workshop.rack, id, 1, CraftGrade.C)
	session.workshop.wear.sync([session.workshop.rack, session.inventory])
	_say("Hung an Adamantite carving saw, chisel and file on the rack.")
	_go_home()


func _repair_tools() -> void:
	session.workshop.wear.repair_all()
	_say("Every tool is back to full durability.")
	_go_home()


func _refill() -> void:
	session.vitals.set_mana(session.vitals.max_mana())
	session.stamina.refill()


func _reset_progress() -> void:
	var p := session.progress
	p.xp.clear()
	p.best_manual.clear()
	p.records.clear()
	p.transmute_records.clear()
	p.changed.emit()
	_go_home()


func _equip_pickaxe(item_id: StringName, grade: int) -> void:
	if CraftTools.equip_pickaxe(session.rules, session.inventory, belt, grade, item_id):
		_say("Equipped the %s." % CraftItems.label(item_id, grade))
	_go_home()


# --- A run --------------------------------------------------------------------------------------

func _start_run(recipe_id: StringName) -> void:
	run = session.start_run(recipe_id)
	_step_bar.bind(run, session.rules.grades)
	_say("")
	_enter_step()


func _repeat_whole(recipe_id: StringName) -> void:
	run = session.start_run(recipe_id)
	_step_bar.bind(run, session.rules.grades)
	var reviews := run.repeat_all()
	_show_summary(reviews)


## Shows whatever the run needs next: the choice for the next step, or home when it is over.
func _enter_step() -> void:
	_clear_stage()
	if run == null or run.is_finished():
		_go_home()
		return
	_set_mode(Mode.CHOICE)
	var e := run.current()
	if e.step.automatic and run.automatic_option().ok:
		# Assembly: a brief fit-and-wedge animation, then the result.
		_assembling = true
		_assemble_time = 0.8
		_stage.queue_redraw()
		return
	_show_choice()


func _show_choice() -> void:
	_clear_stage()
	_set_mode(Mode.CHOICE)
	var e := run.current()
	var grades := session.rules.grades
	var panel := CraftUi.panel(Color(0.11, 0.105, 0.135, 0.99), 18)
	panel.custom_minimum_size = Vector2(560, 0)
	var box := CraftUi.vbox(8)
	panel.add_child(box)
	box.add_child(CraftUi.label("Next step: %s" % e.step.display_name, 22))
	var uses := "Uses " + CraftUi.item_list(e.step.inputs) + "." if not e.step.inputs.is_empty() else "Works the metal from the step before."
	box.add_child(CraftUi.label(uses, 13, CraftUi.MUTED, true))
	var best := run.best_possible(run.index)
	var best_row := CraftUi.hbox(8)
	box.add_child(best_row)
	best_row.add_child(CraftUi.label("Best possible:", 14))
	best_row.add_child(CraftUi.grade_badge(grades, best.grade, 24))
	best_row.add_child(CraftUi.label(best.reason if best.reason != "" else "Nothing limits this step.", 13, CraftUi.MUTED))

	if run.has_input_choice():
		var best_inputs := CheckBox.new()
		best_inputs.text = "Use my best materials (otherwise the lowest grade that will do)"
		best_inputs.tooltip_text = "By default a step uses the lowest grade you hold, so better stock is kept. Tick this to use the best instead: the step can then reach a higher grade."
		best_inputs.focus_mode = Control.FOCUS_NONE
		best_inputs.button_pressed = run.use_best_inputs
		best_inputs.toggled.connect(func(on: bool) -> void:
			run.use_best_inputs = on
			_step_bar.refresh()
			_show_choice())
		box.add_child(best_inputs)

	if e.step.automatic:
		var auto := run.automatic_option()
		box.add_child(CraftUi.label(auto.reason, 14, CraftUi.WARN, true))
		box.add_child(CraftUi.button("Try again", _enter_step, Vector2(160, 40)))
	else:
		var manual := run.manual_option()
		var def := CraftMinigames.find(e.step.operation)
		var real := CraftMinigames.has_real(e.step.operation) and not CraftMinigames.force_stand_in
		var play := CraftUi.button("Play it" if real else "Play it (stand-in sliders)", _on_play, Vector2(260, 44), def.guide_text)
		play.disabled = not manual.ok
		box.add_child(play)
		if not manual.ok:
			box.add_child(CraftUi.label(manual.reason, 13, CraftUi.WARN, true))

		var options := run.repeat_options()
		if not options.is_empty():
			box.add_child(CraftUi.label("Repeat a record (instant, no XP)", 15))
		for option in options:
			var record: CraftRecord = option.record
			var row := CraftUi.hbox(8)
			box.add_child(row)
			row.add_child(CraftUi.grade_badge(grades, record.grade, 30))
			var text := "Repeat at grade %s: %s" % [CraftGrade.letter(record.grade), _record_costs(record)]
			if record.transmuted:
				text = "Transmute again at grade %s: %s" % [CraftGrade.letter(record.grade), _record_costs(record)]
			var b := CraftUi.button(text, _on_repeat.bind(record), Vector2(420, 34), option.reason)
			b.disabled = not option.ok
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.add_child(b)
			if not option.ok:
				box.add_child(CraftUi.label("      " + option.reason, 12, CraftUi.WARN, true))
		if run.can_repeat_all() and run.index < run.entries.size() - 1:
			box.add_child(CraftUi.button("Repeat everything that is left", _on_repeat_rest, Vector2(260, 34)))

		var transmute := run.transmute_option()
		if transmute.visible:
			var b := CraftUi.button("%s (%s mana)" % [session.rules.transmutation.button_label, CraftUi.num(transmute.mana)], _on_transmute, Vector2(320, 40),
				"Perfect speed and accuracy for this step. Needs no tools and no station. Costs real mana, pays no XP, cannot beat its inputs.")
			b.disabled = not transmute.ok
			box.add_child(b)
			if not transmute.ok:
				box.add_child(CraftUi.label(transmute.reason, 13, CraftUi.WARN, true))

	if run.can_stop():
		box.add_child(CraftUi.button("Stop here", _on_stop, Vector2(160, 34), "Keep what has been made so far and finish another time."))
	elif run.carry_active:
		box.add_child(CraftUi.button("Give up (the melt is lost)", _on_give_up, Vector2(220, 34), "Molten metal cannot be stored. Giving up is an F: half the metal comes back as scrap."))
	_center_on_stage(panel)


func _on_play() -> void:
	var ctx := run.begin_manual()
	if ctx == null:
		_say(run.last_error)
		_show_choice()
		return
	_say("")
	_clear_stage()
	_set_mode(Mode.PLAYING)
	CraftAudio.play(&"craft_step_start")
	_open_minigame(ctx, _on_minigame_finished)


func _open_minigame(ctx: CraftMinigameContext, on_finished: Callable) -> void:
	var def := CraftMinigames.find(ctx.operation)
	_minigame = def.scene.instantiate() as CraftMinigame
	_stage.add_child(_minigame)
	_minigame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minigame.finished.connect(on_finished, CONNECT_DEFERRED)
	_minigame.begin(ctx)


func _on_minigame_finished(result: CraftMinigameResult) -> void:
	var review := run.finish_manual(result)
	if review == null and result.suspended:
		var w := run.suspended_workpiece
		_go_home()
		_say("Put down: %s. Pick it up again under Unfinished work." % (w.describe() if w != null else "the work"))
		return
	_show_review(review)


func _on_repeat(record: CraftRecord) -> void:
	var review := run.repeat(record)
	if review == null:
		_say(run.last_error)
		_show_choice()
		return
	_show_review(review)


func _on_repeat_rest() -> void:
	_show_summary(run.repeat_all())


func _on_transmute() -> void:
	var review := run.transmute()
	if review == null:
		_say(run.last_error)
		_show_choice()
		return
	CraftAudio.play(&"craft_transmute")
	_show_review(review)


func _on_stop() -> void:
	run.stop()
	_go_home()


func _on_give_up() -> void:
	if mode == Mode.PRACTICE:
		_go_home()
		return
	if _guide_layer.visible:
		_close_guide()
	var review := run.abandon()
	if review != null:
		_show_review(review)
	else:
		_go_home()


func _show_review(review: CraftStepReview) -> void:
	_clear_stage()
	_set_mode(Mode.REVIEW)
	if review == null:
		_say(run.last_error)
		_show_choice()
		return
	_say("")
	CraftAudio.play(StringName("craft_grade_" + CraftGrade.letter(review.grade).to_lower()))
	if review.new_record:
		CraftAudio.play(&"craft_record")
	var card := CraftReviewCard.new()
	card.show_review(review, session.rules, run.is_finished())
	card.continue_pressed.connect(_enter_step)
	card.stop_pressed.connect(_on_stop)
	card.close_pressed.connect(_go_home)
	_center_on_stage(card)


## After "repeat the whole item": one line per step and what came out.
func _show_summary(reviews: Array[CraftStepReview]) -> void:
	_clear_stage()
	_set_mode(Mode.SUMMARY)
	var grades := session.rules.grades
	var panel := CraftUi.panel(Color(0.11, 0.105, 0.135, 0.99), 18)
	panel.custom_minimum_size = Vector2(520, 0)
	var box := CraftUi.vbox(8)
	panel.add_child(box)
	if reviews.is_empty():
		box.add_child(CraftUi.label("Nothing could be repeated.", 20))
		box.add_child(CraftUi.label(run.last_error, 13, CraftUi.WARN, true))
	else:
		box.add_child(CraftUi.label("Repeated from records", 22))
		for review in reviews:
			var row := CraftUi.hbox(10)
			box.add_child(row)
			row.add_child(CraftUi.grade_badge(grades, review.grade, 26))
			row.add_child(CraftUi.label(review.step_name, 15))
		if run.outcome == &"completed":
			CraftAudio.play(StringName("craft_grade_" + CraftGrade.letter(run.result_grade).to_lower()))
			box.add_child(CraftUi.label("Made: %s." % CraftItems.label(run.result_item, run.result_grade), 16, CraftUi.GOOD))
		box.add_child(CraftUi.label("Repeats charge the recorded costs and pay no XP.", 13, CraftUi.MUTED))
	if run.is_finished():
		box.add_child(CraftUi.button("Done", _go_home, Vector2(140, 40)))
	else:
		box.add_child(CraftUi.label("The rest has no usable record. Carry on by hand.", 13, CraftUi.WARN))
		box.add_child(CraftUi.button("Continue", _enter_step, Vector2(140, 40)))
	_center_on_stage(panel)


# --- Practice ---------------------------------------------------------------------------------

func _start_practice(recipe_id: StringName, step_id: StringName) -> void:
	_practice_step = [recipe_id, step_id]
	_clear_stage()
	_set_mode(Mode.PRACTICE)
	_header_label.text = "Practice: %s. Nothing is used up, recorded or paid." % session.catalog.recipe(recipe_id).step(step_id).display_name
	_say("")
	var ctx := CraftBench.context(recipe_id, step_id, {"session": session})
	_open_minigame(ctx, _on_practice_finished.bind(ctx))


func _on_practice_finished(result: CraftMinigameResult, ctx: CraftMinigameContext) -> void:
	_clear_stage()
	var verdict := CraftBench.judge(session.rules, result)
	CraftAudio.play(StringName("craft_grade_" + CraftGrade.letter(verdict.grade).to_lower()))
	var panel := CraftUi.panel(Color(0.11, 0.105, 0.135, 0.99), 18)
	panel.custom_minimum_size = Vector2(480, 0)
	var box := CraftUi.vbox(8)
	panel.add_child(box)
	var head := CraftUi.hbox(12)
	box.add_child(head)
	head.add_child(CraftUi.grade_badge(session.rules.grades, verdict.grade, 54))
	head.add_child(CraftUi.label("Practice %s: grade %s" % [ctx.step.display_name.to_lower(), CraftGrade.letter(verdict.grade)], 22))
	if result.failed:
		box.add_child(CraftUi.label(result.fail_text if result.fail_text != "" else "The step failed.", 14, CraftUi.WARN, true))
	else:
		box.add_child(CraftUi.label("Score %d: speed %d%%, precision %d%%, %s seconds." % [roundi(verdict.score),
			roundi(result.speed_score * 100.0), roundi(result.precision_score * 100.0), CraftUi.num(snappedf(result.seconds, 0.1))], 14))
	for note in result.notes:
		box.add_child(CraftUi.label(note, 13, CraftUi.MUTED, true))
	box.add_child(CraftUi.label("Nothing was used up, recorded or paid.", 13, CraftUi.MUTED))
	var row := CraftUi.hbox(10)
	box.add_child(row)
	row.add_child(CraftUi.button("Again", _start_practice.bind(_practice_step[0], _practice_step[1]), Vector2(120, 40)))
	row.add_child(CraftUi.button("Done", _go_home, Vector2(120, 40)))
	_center_on_stage(panel)


# --- Guide and speed --------------------------------------------------------------------------

func _open_guide() -> void:
	var recipe: CraftRecipe = run.recipe if run != null else session.catalog.recipe(selected_recipe)
	if recipe == null:
		return
	var chain: Array[CraftChainEntry] = run.entries if run != null else session.start_run(recipe.id).entries
	var lines: Array[String] = []
	if _minigame != null and is_instance_valid(_minigame):
		_minigame.set_paused(true)
		lines = _minigame.guide_lines()
	_guide.show_guide(recipe, chain, session.rules, session.clock.speed, lines)
	_guide_layer.visible = true


func _close_guide() -> void:
	_guide_layer.visible = false
	if _minigame != null and is_instance_valid(_minigame):
		_minigame.set_paused(false)


func _on_speed_chosen(speed: float) -> void:
	CraftSettings.set_minigame_speed(speed)
	session.clock.speed = speed
	if _guide_layer.visible:
		_open_guide()
	elif mode == Mode.HOME:
		_go_home()


# --- Assembly animation -----------------------------------------------------------------------

## Brief fit-and-wedge placeholder: a head sliding down onto a handle.
func _draw_stage() -> void:
	if not _assembling:
		return
	var c := _stage.size * 0.5
	var t := clampf(1.0 - _assemble_time / 0.8, 0.0, 1.0)
	_stage.draw_rect(Rect2(c + Vector2(-6, -70), Vector2(12, 170)), Color(0.7, 0.52, 0.3))
	var drop := lerpf(-150.0, -70.0, t * t)
	_stage.draw_rect(Rect2(c + Vector2(-70, drop - 14), Vector2(140, 28)), Color(0.62, 0.66, 0.72))
	var font := get_theme_default_font()
	_stage.draw_string(font, c + Vector2(-100, 130), "Assembling...", HORIZONTAL_ALIGNMENT_CENTER, 200, 18, CraftUi.TEXT)
